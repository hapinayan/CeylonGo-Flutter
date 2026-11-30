import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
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
  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  HomestayApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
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
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'page_size': pageSize.toString(),
      if (location != null && location.trim().isNotEmpty)
        'location': location.trim(),
      if (district != null && district.trim().isNotEmpty)
        'district': district.trim(),
      if (minPrice != null) 'min_price': minPrice.toString(),
      if (maxPrice != null) 'max_price': maxPrice.toString(),
      if (guests != null && guests > 0) 'guests': guests.toString(),
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (sortBy != null && sortBy.trim().isNotEmpty) 'sort_by': sortBy.trim(),
    };

    final uri = Uri.parse(ApiConstants.homestaysEndpoint).replace(
      queryParameters: params,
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
  ) async {
    final uri = Uri.parse(ApiConstants.homestayContactEndpoint(homestayId));
    try {
      final decoded = await _send(
        () => _client
            .get(uri, headers: ApiConstants.defaultHeaders)
            .timeout(timeoutDuration),
        expectedStatuses: const {200},
      );
      if (decoded is Map<String, dynamic>) {
        return HomestayProviderContactModel.fromJson(decoded);
      }
      return null;
    } on ApiError catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<HomestayAvailabilityModel> checkAvailability({
    required int homestayId,
    required String checkIn,
    required String checkOut,
  }) async {
    final uri = Uri.parse(
      ApiConstants.homestayAvailabilityEndpoint(homestayId),
    ).replace(
      queryParameters: {
        'check_in': checkIn,
        'check_out': checkOut,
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
  }) async {
    final uri = Uri.parse(
      ApiConstants.homestayPricePreviewEndpoint(homestayId),
    ).replace(
      queryParameters: {
        'check_in': checkIn,
        'check_out': checkOut,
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

  Future<HomestayBookingModel> createBooking(
    HomestayBookingCreatePayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.bookingsEndpoint);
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
      return HomestayBookingModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<HomestayBookingModel>> getMyBookings() async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myBookingsEndpoint);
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
    final uri = Uri.parse(ApiConstants.cancelBookingEndpoint(bookingId));
    final body = <String, dynamic>{
      if (reason != null && reason.trim().isNotEmpty)
        'cancellation_reason': reason.trim(),
    };
    final decoded = await _send(
      () => _client
          .post(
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
      final decoded = _decodeBody(response.body);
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
