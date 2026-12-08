import '../../../core/services/api_client.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../models/rental_vehicle_models.dart';

/// Injectable HTTP client for CeylonGo Vehicle Rental Discovery & Booking:
/// - `GET /api/v1/rental-vehicles` (public)
/// - `GET /api/v1/rental-vehicles/{vehicle_id}` (public)
/// - `GET /api/v1/rental-vehicles/{vehicle_id}/locations` (public)
/// - `POST /api/v1/rental-vehicles/{vehicle_id}/calculate-quote` (public)
/// - `GET /api/v1/rental-vehicles/{vehicle_id}/provider-contact` (public)
/// - `POST /api/v1/rental-bookings/validate-dates` (public)
/// - `POST /api/v1/rental-bookings` (authenticated Traveler)
/// - `GET /api/v1/rental-bookings/me` (authenticated Traveler)
/// - `PATCH /api/v1/rental-bookings/{booking_id}/cancel` (authenticated Traveler)
class RentalVehicleApiService {
  ApiClient get discoveryClient => ApiClient(client: _client, storageService: _storageService, timeoutDuration: timeoutDuration);

  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  RentalVehicleApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _storageService = storageService ?? SecureStorageService();

  Future<Set<String>> listVehicleCategories() async {
    final decoded = await _send(
      () => _client.get(
        Uri.parse(ApiConstants.rentalVehicleCategoriesEndpoint),
        headers: ApiConstants.defaultHeaders,
      ).timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! List) throw _invalidResponseError();
    return decoded.whereType<Map>()
        .map((entry) => entry['category'])
        .whereType<String>()
        .toSet();
  }

  Future<RentalVehicleListResponseModel> listVehicles({
    int page = 1,
    int limit = 10,
    String? district,
    String? city,
    String? vehicleType,
    String sortBy = 'newest',
    bool verifiedOnly = false,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      'sort_by': sortBy,
      if (district != null && district.trim().isNotEmpty)
        'district': district.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (vehicleType != null && vehicleType.trim().isNotEmpty)
        'vehicle_type': vehicleType.trim(),
      if (verifiedOnly) 'verified_only': 'true',
    };

    final uri = Uri.parse(ApiConstants.rentalVehiclesEndpoint).replace(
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
      return RentalVehicleListResponseModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<RentalVehicleDetailModel> getVehicleDetail(int vehicleId) async {
    final uri = Uri.parse(ApiConstants.rentalVehicleDetailEndpoint(vehicleId));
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
      return RentalVehicleDetailModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<RentalLocationModel>> getVehicleLocations(int vehicleId) async {
    final uri =
        Uri.parse(ApiConstants.rentalVehicleLocationsEndpoint(vehicleId));
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! List) {
      throw _invalidResponseError();
    }
    return decoded
        .whereType<Map>()
        .map((e) => RentalLocationModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<RentalProviderContactModel> getProviderContact(int vehicleId) async {
    final uri =
        Uri.parse(ApiConstants.rentalVehicleProviderContactEndpoint(vehicleId));
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return RentalProviderContactModel.fromJson(decoded);
  }

  Future<RentalDateValidationModel> validateDates({
    required int vehicleId,
    required String pickupAtIso,
    required String returnAtIso,
  }) async {
    final uri = Uri.parse(ApiConstants.rentalBookingValidateDatesEndpoint);
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.defaultHeaders,
            body: jsonEncode({
              'vehicle_id': vehicleId,
              'pickup_at': pickupAtIso,
              'return_at': returnAtIso,
            }),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return RentalDateValidationModel.fromJson(decoded);
  }

  Future<RentalQuoteModel> calculateQuote({
    required int vehicleId,
    required String pickupAtIso,
    required String returnAtIso,
  }) async {
    final uri = Uri.parse(ApiConstants.rentalVehicleQuoteEndpoint(vehicleId));
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.defaultHeaders,
            body: jsonEncode({
              'pickup_at': pickupAtIso,
              'return_at': returnAtIso,
            }),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return RentalQuoteModel.fromJson(decoded);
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
        message: 'Traveler account required for vehicle rental bookings.',
      );
    }

    return token.trim();
  }

  Future<RentalBookingModel> createBooking(
    RentalBookingCreatePayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.rentalBookingsEndpoint);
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
      return RentalBookingModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<RentalBookingHistoryListResponseModel> getMyBookings({
    String statusFilter = 'all',
    int page = 1,
    int limit = 20,
  }) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myRentalBookingsEndpoint).replace(
      queryParameters: {
        'status_filter': statusFilter,
        'page': page.toString(),
        'limit': limit.toString(),
      },
    );
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.authHeaders(token))
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return RentalBookingHistoryListResponseModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<RentalBookingModel> cancelBooking(int bookingId) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.cancelRentalBookingEndpoint(bookingId));
    final decoded = await _send(
      () => _client
          .patch(uri, headers: ApiConstants.authHeaders(token))
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return RentalBookingModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  /// Fetches the authenticated traveler's driving license & category eligibility
  /// (`GET /api/v1/rental-eligibility/me`).
  Future<RentalEligibilityModel> getMyEligibility() async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.rentalEligibilityMeEndpoint);
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.authHeaders(token))
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return RentalEligibilityModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  /// Submits or resubmits traveler driving license details
  /// (`POST /api/v1/rental-eligibility/license`). Resets status to `pending`.
  Future<RentalEligibilityModel> submitDrivingLicense(
    RentalEligibilitySubmitPayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.rentalEligibilityLicenseEndpoint);
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode(payload.toJson()),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {200, 201},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return RentalEligibilityModel.fromJson(decoded);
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
