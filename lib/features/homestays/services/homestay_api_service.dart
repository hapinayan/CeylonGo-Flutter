import '../../../core/services/api_client.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../models/homestay_models.dart';

/// Injectable HTTP client for CeylonGo Homestay Discovery & Booking endpoints:
/// - `GET /api/v1/homestays` (public)
/// - `GET /api/v1/homestays/{homestay_id}` (public)
/// - `GET /api/v1/homestays/{homestay_id}/contact` (public)
/// - `GET /api/v1/homestays/{homestay_id}/availability` (public)
/// - `GET /api/v1/homestays/{homestay_id}/price-preview` (public)
/// - `POST /api/v1/bookings` (authenticated Traveler)
/// - `GET /api/v1/bookings/me` (authenticated Traveler)
/// - `POST /api/v1/bookings/{booking_id}/cancel` (authenticated Traveler)
class HomestayApiService {
  ApiClient get discoveryClient => ApiClient(client: _client, storageService: _storageService, timeoutDuration: timeoutDuration);

  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  HomestayApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _storageService = storageService ?? SecureStorageService();

  Future<HomestayListResponseModel> listHomestays({
    int page = 1,
    int pageSize = 10,
    String? location,
    String? district,
    double? minPrice,
    double? maxPrice,
    int? guests,
    String? name,
    String? sortBy,
    int? beforeId,
  }) async {
    final destination = [location]
        .whereType<String>()
        .map((value) => value.trim())
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    final params = <String, String>{
      'limit': pageSize.toString(),
      if (beforeId != null) 'before_id': beforeId.toString(),
      if (destination.isNotEmpty) 'destination': destination,
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (district != null && district.trim().isNotEmpty) 'district': district.trim(),
      if (sortBy != null && sortBy != 'newest') 'sort_by': sortBy,
      if (minPrice != null) 'min_price': minPrice.toString(),
      if (maxPrice != null) 'max_price': maxPrice.toString(),
      if (guests != null && guests > 0) 'guests': guests.toString(),
    };

    final uri = Uri.parse(ApiConstants.homestaysEndpoint)
        .replace(queryParameters: params);
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return HomestayListResponseModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<HomestayModel> getHomestayDetail(int homestayId) async {
    final uri = Uri.parse(ApiConstants.homestayDetailEndpoint(homestayId));
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return HomestayModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<HomestayProviderContactModel?> getHomestayContact(
    int homestayId,
  ) async => null;

  Future<HomestayAvailabilityModel> checkAvailability({
    required int homestayId,
    required String checkIn,
    required String checkOut,
    int guests = 1,
  }) async {
    final uri = Uri.parse(ApiConstants.homestayAvailabilityEndpoint(homestayId))
        .replace(
          queryParameters: {
            'check_in': checkIn,
            'check_out': checkOut,
            'guests': '$guests',
          },
        );
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return HomestayAvailabilityModel.fromJson(decoded);
  }

  Future<HomestayPricePreviewModel> previewPrice({
    required int homestayId,
    required String checkIn,
    required String checkOut,
    int guests = 1,
  }) async {
    final uri = Uri.parse(ApiConstants.homestayAvailabilityEndpoint(homestayId))
        .replace(
          queryParameters: {
            'check_in': checkIn,
            'check_out': checkOut,
            'guests': '$guests',
          },
        );
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return HomestayPricePreviewModel.fromJson(decoded);
  }

  Future<String> _requireTravelerToken() async {
    final token = await _storageService.getToken();
    if (token == null || token.trim().isEmpty || token.startsWith('demo-')) {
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
        message: 'Traveler account required for homestay bookings.',
      );
    }

    return token.trim();
  }

  String? _lastBookingKey;
  Map<String, dynamic>? _lastBookingBody;

  Future<HomestayBookingModel> createBooking(
    HomestayBookingCreatePayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final key = payload.requestKey ?? UuidGenerator.v4();
    if (_lastBookingKey != key || _lastBookingBody == null) {
      final availability =
          Uri.parse(
            ApiConstants.homestayAvailabilityEndpoint(payload.homestayId),
          ).replace(
            queryParameters: {
              'check_in': payload.checkIn,
              'check_out': payload.checkOut,
              'guests': '${payload.guests}',
            },
          );
      final quote = await _send(
        () => _client.get(availability).timeout(timeoutDuration),
        expectedStatuses: const {200},
      );
      if (quote is! Map<String, dynamic>) throw _invalidResponseError();
      final rooms = quote['available_rooms'];
      if (rooms is! List || rooms.isEmpty) {
        throw const ApiError(
          statusCode: 409,
          code: 'NO_AVAILABILITY',
          message: 'No room is available for those dates and guests.',
        );
      }
      // The aggregate quote uses the lowest rate among available rooms.
      final rate = double.tryParse('${quote['nightly_rate']}');
      final room = rooms.whereType<Map<String, dynamic>>().firstWhere(
        (item) => double.tryParse('${item['nightly_price']}') == rate,
        orElse: () => throw _invalidResponseError(),
      );
      _lastBookingBody = {
        'check_in': payload.checkIn,
        'check_out': payload.checkOut,
        'guests': payload.guests,
        'room_id': room['id'],
        'expected_total': quote['total_amount'],
        'request_key': key,
      };
      _lastBookingKey = key;
    }
    final headers = ApiConstants.authHeaders(token);
    final uri = Uri.parse(
      '${ApiConstants.homestaysEndpoint}/${payload.homestayId}/bookings',
    );
    final decoded = await _send(
      () => _client
          .post(uri, headers: headers, body: jsonEncode(_lastBookingBody))
          .timeout(timeoutDuration),
      expectedStatuses: const {201},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      final online = payload.paymentMethod == 'online';
      final endpoint = online
          ? ApiConstants.simulatedPaymentEndpoint
          : ApiConstants.atLocationPaymentEndpoint;
      final payment = await _send(
        () => _client
            .post(
              Uri.parse(endpoint),
              headers: headers,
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
      return HomestayBookingModel.fromJson({
        ...decoded,
        'payment_method': payment['method'],
        'payment_status': payment['status'],
      });
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<HomestayBookingModel>> getMyBookings() async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myBookingsEndpoint)
        .replace(queryParameters: {'category': 'homestay'});
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.authHeaders(token))
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! List) {
      throw _invalidResponseError();
    }
    return decoded
        .whereType<Map>()
        .map((e) => HomestayBookingModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<HomestayBookingModel> cancelBooking(
    int bookingId, {
    String? reason,
  }) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse('${ApiConstants.bookingsEndpoint}/$bookingId/status');
    final body = <String, dynamic>{
      'to_status': 'cancelled',
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    };
    final decoded = await _send(
      () => _client
          .patch(
            uri,
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode(body),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return HomestayBookingModel.fromJson(decoded);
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
