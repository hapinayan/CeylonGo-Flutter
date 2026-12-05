import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../models/tour_guide_models.dart';

/// Injectable HTTP client for CeylonGo Local Tour Guide Discovery & Booking:
/// - `GET /api/v1/tour-guides` (public)
/// - `GET /api/v1/tour-guides/categories` (public)
/// - `GET /api/v1/tour-guides/{guide_id}` (public)
/// - `GET /api/v1/tour-guides/{guide_id}/availability` (public)
/// - `POST /api/v1/tour-guides/{guide_id}/price-preview` (public)
/// - `GET /api/v1/tour-guides/{guide_id}/contact` (public / optional auth)
/// - `POST /api/v1/tour-guides/{guide_id}/bookings` (authenticated Traveler)
/// - `GET /api/v1/tour-guide-bookings/me` (authenticated Traveler)
/// - `POST /api/v1/tour-guide-bookings/{booking_id}/cancel` (authenticated Traveler)
class TourGuideApiService {
  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  TourGuideApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _storageService = storageService ?? SecureStorageService();

  Future<TourGuideListResponseModel> listTourGuides({
    int page = 1,
    int pageSize = 10,
    int? offset,
    String? q,
    String? district,
    String? language,
    String? category,
    String sortBy = 'recommended',
    bool availableOnly = false,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'page_size': pageSize.toString(),
      'limit': pageSize.toString(),
      if (offset != null) 'offset': offset.toString(),
      'sort_by': sortBy,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (district != null && district.trim().isNotEmpty) ...{
        'destination': district.trim(),
        'district': district.trim(),
      },
      if (language != null && language.trim().isNotEmpty)
        'language': language.trim(),
      if (category != null && category.trim().isNotEmpty)
        'category': category.trim(),
      if (availableOnly) 'available_only': 'true',
    };

    final uri = Uri.parse(ApiConstants.tourGuidesEndpoint)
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
      return TourGuideListResponseModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<GuideCategoryInfoModel>> listCategories() async {
    final uri = Uri.parse(ApiConstants.tourGuideCategoriesEndpoint);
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
        .map(
          (e) => GuideCategoryInfoModel.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
  }

  Future<TourGuideDetailModel> getTourGuideDetail(int guideId) async {
    final uri = Uri.parse(ApiConstants.tourGuideDetailEndpoint(guideId));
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
      return TourGuideDetailModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<TourGuideAvailabilityCalendarModel> getAvailabilityCalendar(
    int guideId, {
    String? dateFrom,
    String? dateTo,
  }) async {
    final params = <String, String>{
      if (dateFrom != null && dateFrom.trim().isNotEmpty)
        'date_from': dateFrom.trim(),
      if (dateTo != null && dateTo.trim().isNotEmpty) 'date_to': dateTo.trim(),
    };
    final uri = Uri.parse(ApiConstants.tourGuideAvailabilityEndpoint(guideId))
        .replace(queryParameters: params.isEmpty ? null : params);
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return TourGuideAvailabilityCalendarModel.fromJson(decoded);
  }

  Future<TourGuidePricePreviewModel> previewPrice(
    int guideId,
    TourGuidePricePreviewRequestPayload payload,
  ) async {
    final uri = Uri.parse(ApiConstants.tourGuidePricePreviewEndpoint(guideId));
    final decoded = await _send(
      () => _client
          .post(
            uri,
            headers: ApiConstants.defaultHeaders,
            body: jsonEncode(payload.toJson()),
          )
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return TourGuidePricePreviewModel.fromJson(decoded);
  }

  Future<TourGuideContactModel> getContact(int guideId) async {
    final uri = Uri.parse(ApiConstants.tourGuideContactEndpoint(guideId));
    final decoded = await _send(
      () => _client
          .get(uri, headers: ApiConstants.defaultHeaders)
          .timeout(timeoutDuration),
      expectedStatuses: const {200},
    );
    if (decoded is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    return TourGuideContactModel.fromJson(decoded);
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
        message: 'Traveler account required for tour guide bookings.',
      );
    }

    return token.trim();
  }

  Future<TourGuideBookingModel> createBooking(
    int guideId,
    TourGuideBookingCreatePayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.tourGuideBookingsEndpoint(guideId));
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
      return TourGuideBookingModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<TourGuideBookingListResponseModel> getMyBookings({
    String bucket = 'all',
    int page = 1,
    int pageSize = 20,
  }) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myTourGuideBookingsEndpoint).replace(
      queryParameters: {
        'bucket': bucket,
        'page': page.toString(),
        'page_size': pageSize.toString(),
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
      return TourGuideBookingListResponseModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<TourGuideBookingModel> cancelBooking(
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
    final uri = Uri.parse(
      ApiConstants.cancelTourGuideBookingEndpoint(bookingId),
    );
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
    final bookingRaw = decoded['booking'];
    if (bookingRaw is! Map<String, dynamic>) {
      throw _invalidResponseError();
    }
    try {
      return TourGuideBookingModel.fromJson(bookingRaw);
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
      if (expectedStatuses.contains(response.statusCode)) {
        return _decodeBody(response.body);
      }
      Map<String, dynamic> errMap = <String, dynamic>{};
      if (response.body.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            errMap = decoded;
          } else if (decoded is Map) {
            errMap = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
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
