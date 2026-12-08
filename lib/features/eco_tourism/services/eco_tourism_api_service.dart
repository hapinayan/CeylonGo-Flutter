import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../models/eco_experience_models.dart';

/// Injectable HTTP client for verified CeylonGo Eco-Tourism Discovery,
/// Availability & Reservations:
/// - `GET /api/v1/eco-experiences` (public)
/// - `GET /api/v1/eco-experiences/{experience_id}` (public)
/// - `GET /api/v1/eco-experiences/{experience_id}/availability` (public)
/// - `POST /api/v1/eco-reservations` (authenticated Traveler)
/// - `GET /api/v1/eco-reservations/me` (authenticated Traveler)
/// - `POST /api/v1/eco-reservations/{booking_id}/cancel` (authenticated Traveler)
class EcoTourismApiService {
  final http.Client _client;
  final SecureStorageService _storageService;
  final Duration timeoutDuration;

  EcoTourismApiService({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _storageService = storageService ?? SecureStorageService();

  Future<EcoExperiencePaginationModel> listEcoExperiences({
    int page = 1,
    int pageSize = 12,
    String? search,
    String? category,
    String? district,
    bool ecoBadgeOnly = false,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'page_size': pageSize.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (category != null && category.trim().isNotEmpty)
        'category': category.trim(),
      if (district != null && district.trim().isNotEmpty)
        'district': district.trim(),
      if (ecoBadgeOnly) 'eco_badge_only': 'true',
    };

    final uri = Uri.parse(ApiConstants.ecoExperiencesEndpoint).replace(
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
      return EcoExperiencePaginationModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<EcoExperienceDetailModel> getEcoExperienceDetail(
    int experienceId,
  ) async {
    final uri =
        Uri.parse(ApiConstants.ecoExperienceDetailEndpoint(experienceId));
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
      return EcoExperienceDetailModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<EcoSlotModel>> getAvailability(
    int experienceId, {
    String? day,
    int page = 1,
    int pageSize = 20,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'page_size': pageSize.toString(),
      if (day != null && day.trim().isNotEmpty) 'day': day.trim(),
    };
    final uri =
        Uri.parse(ApiConstants.ecoExperienceAvailabilityEndpoint(experienceId))
            .replace(queryParameters: params);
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
          .map((e) => EcoSlotModel.fromJson(Map<String, dynamic>.from(e)))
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
        message: 'Traveler account required for eco-tourism reservations.',
      );
    }

    return token.trim();
  }

  Future<EcoReservationModel> createReservation(
    EcoReservationCreatePayload payload,
  ) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.ecoReservationsEndpoint);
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
      return EcoReservationModel.fromJson(decoded);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<List<EcoReservationModel>> getMyReservations({
    int page = 1,
    int pageSize = 20,
  }) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.myEcoReservationsEndpoint).replace(
      queryParameters: {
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
    if (decoded is! List) {
      throw _invalidResponseError();
    }
    try {
      return decoded
          .whereType<Map>()
          .map(
            (e) => EcoReservationModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<EcoReservationModel> cancelReservation(
    int bookingId, {
    String? reason,
  }) async {
    final token = await _requireTravelerToken();
    final uri = Uri.parse(ApiConstants.cancelEcoReservationEndpoint(bookingId));
    final body = <String, dynamic>{
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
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
      return EcoReservationModel.fromJson(decoded);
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
