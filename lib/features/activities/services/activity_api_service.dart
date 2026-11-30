import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../models/activity_models.dart';

/// Injectable HTTP client for verified CeylonGo Activity Slots & Bookings:
/// - `GET /api/v1/activities/{activity_id}/slots` (public)
/// - `POST /api/v1/activity-bookings` (authenticated Traveler)
/// - `GET /api/v1/activity-bookings/me` (authenticated Traveler)
/// - `POST /api/v1/activity-bookings/{booking_id}/cancel` (authenticated Traveler)
///
/// Note: Public activity listing (`GET /api/v1/activities`) and detail
/// (`GET /api/v1/activities/{activity_id}`) endpoints are not implemented in
/// `CeylonGo-Backend` and therefore not called here.
class ActivityApiService {
  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  ActivityApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _storageService = storageService ?? SecureStorageService();

  Future<List<ActivitySlotAvailabilityModel>> getPublicActivitySlots(
    int activityId,
  ) async {
    final uri = Uri.parse(ApiConstants.activitySlotsEndpoint(activityId));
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
            (e) => ActivitySlotAvailabilityModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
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
    final uri = Uri.parse(ApiConstants.activityBookingsEndpoint);
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode(payload.toJson()),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {201},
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

  Future<List<ActivityBookingModel>> getMyBookings() async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myActivityBookingsEndpoint);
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
    final uri = Uri.parse(ApiConstants.cancelActivityBookingEndpoint(bookingId));
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode({'reason': cleanedReason}),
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
      final decoded = _decodeBody(response.body);
      if (expectedStatuses.contains(response.statusCode)) {
        return decoded;
      }
      final errMap =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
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
