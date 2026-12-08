import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../models/activity_models.dart';

/// Injectable HTTP client for verified CeylonGo Activity Slots & Bookings:
/// - `GET /api/v1/activities/{activity_id}/availability` (public)
/// - `POST /api/v1/bookings` (authenticated Traveler)
/// - `GET /api/v1/activity-bookings/me` (authenticated Traveler)
/// - `POST /api/v1/activity-bookings/{booking_id}/cancel` (authenticated Traveler)

class ActivityApiService {
  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  ActivityApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _storageService = storageService ?? SecureStorageService();

  Future<List<ActivitySlotAvailabilityModel>> getPublicActivitySlots(
    int activityId, {
    int? participants,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.activitiesEndpoint}/$activityId/availability',
    ).replace(queryParameters: participants == null ? null : {
      'participants': participants.toString(),
    });
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! List) {
      throw _invalidResponseError();
    }
    try {
      return decoded
          .whereType<Map>()
          .map(
            (e) => ActivitySlotAvailabilityModel.fromJson({
              ...Map<String, dynamic>.from(e),
              'activity_id': activityId,
            }),
          )
          .toList();
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<String> _requireTravelerToken() async {
    String? token;
    try {
      token = await _storageService.getToken();
    } catch (_) {}

    if (token == null ||
        token.trim().isEmpty ||
        token.trim().startsWith('demo-')) {
      throw const ApiError(
        statusCode: 401,
        code: 'UNAUTHORIZED',
        message: 'Please sign in to your traveler account to continue.',
      );
    }

    String? role;
    try {
      final user = await _storageService.getUser();
      role = user?.role.trim().toLowerCase();
    } catch (_) {}

    if (role == 'provider' || role == 'vendor' || role == 'admin') {
      throw const ApiError(
        statusCode: 403,
        code: 'FORBIDDEN',
        message: 'Traveler account required for activity bookings.',
      );
    }

    return token.trim();
  }

  Future<ActivityBookingModel> createBooking(
    ActivityBookingCreatePayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.bookingsEndpoint);
    if (payload.listingId == null ||
        payload.startsAt == null ||
        payload.endsAt == null) {
      throw const ApiError(
        statusCode: 422,
        code: 'INVALID_SLOT',
        message: 'Select an available activity slot.',
      );
    }
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode({
              'listing_id': payload.listingId,
              'slot_id': payload.activitySlotId,
              'starts_at': payload.startsAt,
              'ends_at': payload.endsAt,
              'quantity': payload.participants,
              if (payload.expectedTotal != null) 'expected_total': payload.expectedTotal,
              'request_key': payload.requestKey ?? UuidGenerator.v4(),
            }),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {201},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      final online = payload.paymentMethod == 'online';
      final paymentUri = Uri.parse(
        online
            ? ApiConstants.simulatedPaymentEndpoint
            : ApiConstants.atLocationPaymentEndpoint,
      );
      final payment = await _send(
        () => _client
            .post(
              paymentUri,
              headers: ApiConstants.authHeaders(token),
              body: jsonEncode({
                'booking_id': decoded['id'],
                'request_key': payload.paymentKey ?? UuidGenerator.v4(),
                if (online) 'attempt_no': 1,
                if (online) 'simulate_outcome': 'success',
              }),
            )
            .timeout(timeoutDuration),
        expectedStatuses: const {200},
      );
      if (payment is! Map<String, dynamic>) throw _invalidResponseError();
      return ActivityBookingModel.fromJson({
        ...decoded,
        'payment_status': payment['status'],
        'payment_method': payment['method'],
      });
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<ActivityBookingModel>> getMyBookings() async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myBookingsEndpoint)
        .replace(queryParameters: {'category': 'adventure'});
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.authHeaders(token))
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! List) {
      throw _invalidResponseError();
    }
    try {
      return decoded
          .whereType<Map>()
          .map(
            (e) => ActivityBookingModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<ActivityBookingModel> cancelBooking(
    int bookingId, {
    required String reason,
  }) async {
    final cleanedReason = reason.trim();
    if (cleanedReason.length < 5) {
      throw const ApiError(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        message: 'Cancellation reason must be at least 5 characters.',
      );
    }
    final token = await _requireTravelerToken();
    final uri = Uri.parse('${ApiConstants.bookingsEndpoint}/$bookingId/status');
    final decoded = await _send(
      () => _client
          .patch(
            uri,
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode({
              'to_status': 'cancelled',
              'reason': cleanedReason,
            }),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return ActivityBookingModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<dynamic> _send(
    Future<http.Response> Function() requestFn, {
    required Set<int> expectedStatuses,
  }) async {
    try {
      final response = await requestFn();
      final decoded = _decodeBody(utf8.decode(response.bodyBytes));
      if (expectedStatuses.contains(response.statusCode)) {
        return decoded;
      }
      final errMap = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
      throw ApiError.fromJson(response.statusCode, errMap);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  dynamic _decodeBody(String body) {
    if (body.trim().isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(body);
    } catch (_) {
      throw _invalidResponseError();
    }
  }

  ApiError _invalidResponseError() => const ApiError(
    statusCode: 500,
    code: 'MALFORMED_RESPONSE',
    message: 'Unexpected response format from CeylonGo server.',
  );
}
