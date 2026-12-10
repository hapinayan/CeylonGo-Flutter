import '../../../core/services/api_client.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../auth/models/api_error.dart';
import '../models/provider_profile_model.dart';

/// Production HTTP client for CeylonGo FastAPI Provider endpoints:
/// - `POST /api/v1/providers/login`
/// - `GET /api/v1/providers/me`
/// - `PATCH /api/v1/providers/me`
/// - `POST /api/v1/providers/change-password`
class ProviderApiService {
  final http.Client _client;
  final Duration timeoutDuration;

  ProviderApiService({
    http.Client? client,
    this.timeoutDuration = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  Future<ProviderLoginResult> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse(ApiConstants.providerLoginEndpoint);
    final payload = {'email': email.trim().toLowerCase(), 'password': password};

    try {
      final response = await _client
          .post(
            url,
            headers: ApiConstants.defaultHeaders,
            body: jsonEncode(payload),
          )
          .timeout(timeoutDuration);

      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderLoginResult.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  Future<void> logout(String accessToken) async {
    await _client.post(
      Uri.parse(ApiConstants.providerLogoutEndpoint),
      headers: ApiConstants.authHeaders(accessToken),
    ).timeout(timeoutDuration);
  }

  Future<ProviderProfile> getProfile(String accessToken) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerMeEndpoint);

    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);

      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderProfile.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  Future<ProviderProfile> updateProfile({
    required String accessToken,
    required Map<String, dynamic> patchData,
  }) async {
    _ensureToken(accessToken);
    if (patchData.isEmpty) {
      throw const ApiError(
        statusCode: 422,
        code: 'NO_CHANGES',
        message: 'No profile fields were modified.',
      );
    }
    final url = Uri.parse(ApiConstants.providerMeEndpoint);

    try {
      final response = await _client
          .patch(
            url,
            headers: ApiConstants.authHeaders(accessToken),
            body: jsonEncode(patchData),
          )
          .timeout(timeoutDuration);

      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderProfile.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  Future<String> changePassword({
    required String accessToken,
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
    void Function()? onLoginRequired,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerChangePasswordEndpoint);
    final payload = {
      'current_password': currentPassword,
      'new_password': newPassword,
      'confirm_password': confirmNewPassword,
    };

    try {
      final response = await _client
          .post(
            url,
            headers: ApiConstants.authHeaders(accessToken),
            body: jsonEncode(payload),
          )
          .timeout(timeoutDuration);

      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        if (data['login_required'] == true) onLoginRequired?.call();
        return (data['message'] as String?) ?? 'Password changed successfully';
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  /// Fetches provider dashboard summary (`GET /api/v1/provider/dashboard`).
  Future<ProviderSharedDashboardModel> getDashboard(String accessToken) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerDashboardEndpoint);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderSharedDashboardModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  /// Fetches provider notifications (`GET /api/v1/providers/me/notifications`).
  Future<ProviderNotificationListModel> getNotifications(
    String accessToken, {
    bool unreadOnly = false,
    int page = 1,
    int pageSize = 20,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerNotificationsEndpoint).replace(
      queryParameters: {
        'unread_only': unreadOnly.toString(),
        'page': page.toString(),
        'page_size': pageSize.toString(),
      },
    );
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderNotificationListModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  /// Marks a single provider notification read (`PATCH /api/v1/providers/me/notifications/{id}/read`).
  Future<ProviderNotificationItemModel> markNotificationRead(
    String accessToken,
    int notificationId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      ApiConstants.providerNotificationReadEndpoint(notificationId),
    );
    try {
      final response = await _client
          .patch(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderNotificationItemModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  /// Marks all provider notifications read (`POST /api/v1/providers/me/notifications/read-all`).
  Future<void> markAllNotificationsRead(String accessToken) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerNotificationsReadAllEndpoint);
    try {
      final response = await _client
          .post(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) return;
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  /// Fetches paginated provider bookings (`GET /api/v1/provider/bookings`).
  Future<ProviderRealBookingPageModel> getProviderBookings(
    String accessToken, {
    int page = 1,
    int pageSize = 20,
    String? state,
    String? query,
  }) async {
    _ensureToken(accessToken);
    final params = <String, String>{
      'limit': pageSize.toString(),
      'offset': ((page - 1) * pageSize).toString(),
      if (state != null && state.trim().isNotEmpty) 'status': state.trim(),
    };
    final url = Uri.parse(ApiConstants.providerBookingsEndpoint)
        .replace(queryParameters: params);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, _decodeJson(response));
      }
      final rows = jsonDecode(utf8.decode(response.bodyBytes));
      if (rows is! List) {
        throw const FormatException('Invalid bookings response.');
      }
      final items = rows
          .whereType<Map<String, dynamic>>()
          .map(ProviderRealBookingModel.fromJson)
          .where((booking) {
            final term = query?.trim().toLowerCase() ?? '';
            return term.isEmpty ||
                booking.id.toString().contains(term) ||
                booking.title.toLowerCase().contains(term);
          })
          .toList();
      return ProviderRealBookingPageModel(
        items: items,
        page: page,
        pageSize: pageSize,
        hasMore: rows.length == pageSize,
      );
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  /// Fetches booking detail + status history (`GET /api/v1/provider/bookings/{id}`).
  Future<ProviderRealBookingDetailModel> getProviderBookingDetail(
    String accessToken,
    int bookingId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      ApiConstants.providerBookingDetailEndpoint(bookingId),
    );
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderRealBookingDetailModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  /// Performs a booking action (`PATCH /api/v1/bookings/{id}/status`).
  Future<void> performBookingAction(
    String accessToken, {
    required int bookingId,
    required String action,
    String? reason,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse('${ApiConstants.bookingsEndpoint}/$bookingId/status');
    final body = <String, dynamic>{
      'to_status': switch (action) {
        'accept' => 'confirmed',
        'reject' => 'rejected',
        'cancel' => 'cancelled',
        'complete' => 'completed',
        _ => throw ArgumentError.value(action),
      },
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    };
    try {
      final response = await _client
          .patch(
            url,
            headers: ApiConstants.authHeaders(accessToken),
            body: jsonEncode(body),
          )
          .timeout(timeoutDuration);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return;
      }
      final data = _decodeJson(response);
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  /// Fetches provider-owned listings via verified category-specific endpoints.
  Future<List<ProviderRealListingModel>> getProviderListingsByCategory(
    String accessToken, {
    required String providerType,
  }) async {
    _ensureToken(accessToken);
    final categories = switch (providerType.trim().toLowerCase()) {
      'activity' => const {'adventure'},
      'rental' || 'vehicle_rental' => const {'bike', 'bicycle'},
      'tour_guide' => const {'guide'},
      'artisan' => const {'artisan'},
      'homestay' => const {'homestay'},
      _ => const <String>{},
    };
    final url = Uri.parse(ApiConstants.providerListingsEndpoint);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, _decodeJson(response));
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const FormatException('Invalid listings response.');
      }
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ProviderRealListingModel.fromMvpJson)
          .where(
            (listing) =>
                categories.isEmpty ||
                categories.contains(listing.rawJson['category']),
          )
          .toList();
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  Future<ProviderRealListingModel> saveListing(
    String token,
    Map<String, dynamic> fields, {
    int? listingId,
  }) => _sendListingMutation(
    token,
    method: listingId == null ? 'POST' : 'PATCH',
    endpoint: listingId == null
        ? ApiConstants.providerListingsEndpoint
        : '${ApiConstants.providerListingsEndpoint}/$listingId',
    body: fields,
    category: 'mvp',
  );

  Future<ProviderRealListingModel> saveListingEvidence(
    String token, int listingId, {required String notes, required List<dynamic> links}
  ) => _sendListingMutation(
    token,
    method: 'PUT',
    endpoint: '${ApiConstants.providerListingsEndpoint}/$listingId/evidence',
    category: 'mvp',
    body: {'notes': notes, 'links': links},
  );

  Future<ProviderRealListingModel> changeListingPublication(
    String token,
    int listingId,
    String action,
  ) => _sendListingMutation(
    token,
    method: 'POST',
    endpoint: '${ApiConstants.providerListingsEndpoint}/$listingId/$action',
    category: 'mvp',
  );

  Future<List<ProviderRealImageModel>> getListingPhotos(
    String token,
    int listingId,
  ) => ApiClient.guardRequest(() async {
    _ensureToken(token);
    final uri = Uri.parse(
      '${ApiConstants.providerListingsEndpoint}/$listingId',
    );
    final response = await _client
        .get(uri, headers: ApiConstants.authHeaders(token))
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode != 200) {
      throw _parseApiError(response.statusCode, data);
    }
    final listing = ProviderRealListingModel.fromMvpJson(data);
    final rows = listing.rawJson['media'];
    if (rows == null) return const [];
    if (rows is! List) throw ApiError.generic(502, 'Invalid listing photo data.');
    return rows
        .map((row) => ProviderRealImageModel.fromListingPhoto(listingId, ApiClient.requireObject(row)))
        .toList();
  }, timeoutDuration);

  Future<ProviderRealImageModel> uploadListingPhoto(
    String token,
    int listingId, {
    required String filePath,
    Uint8List? bytesOverride,
    String? filenameOverride,
  }) => _uploadMultipartImage(
    token,
    endpoint: '${ApiConstants.providerListingsEndpoint}/$listingId/photos',
    filePath: filePath,
    primaryFieldName: '',
    isPrimary: false,
    listingId: listingId,
    bytesOverride: bytesOverride,
    filenameOverride: filenameOverride,
  );

  Future<void> removeListingPhoto(String token, int listingId, int photoId) =>
      _deleteResource(
        token,
        '${ApiConstants.providerListingsEndpoint}/$listingId/photos/$photoId',
      );

  // ---------------------------------------------------------------------------
  // Category-specific Listing Create / Edit / Delete / Photo APIs
  // ---------------------------------------------------------------------------

  Future<ProviderRealListingModel> createActivity(
    String accessToken,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'POST',
    endpoint: ApiConstants.providerActivitiesEndpoint,
    category: 'activity',
    body: payload,
  );

  Future<ProviderRealListingModel> updateActivity(
    String accessToken,
    int activityId,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'PATCH',
    endpoint: ApiConstants.providerActivityDetailEndpoint(activityId),
    category: 'activity',
    body: payload,
  );

  Future<ProviderRealListingModel> submitActivity(
    String accessToken,
    int activityId,
  ) => _sendListingMutation(
    accessToken,
    method: 'POST',
    endpoint: ApiConstants.providerActivitySubmitEndpoint(activityId),
    category: 'activity',
  );

  Future<ProviderRealListingModel> createRentalVehicle(
    String accessToken,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'POST',
    endpoint: ApiConstants.providerRentalsVehiclesEndpoint,
    category: 'rental',
    body: payload,
  );

  Future<ProviderRealListingModel> updateRentalVehicle(
    String accessToken,
    int vehicleId,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'PATCH',
    endpoint: ApiConstants.providerRentalsVehicleDetailEndpoint(vehicleId),
    category: 'rental',
    body: payload,
  );

  Future<void> retireRentalVehicle(String accessToken, int vehicleId) =>
      _deleteResource(
        accessToken,
        ApiConstants.providerRentalsVehicleDetailEndpoint(vehicleId),
      );

  Future<List<ProviderRealImageModel>> getRentalVehicleImages(
    String accessToken,
    int vehicleId,
  ) => _fetchImageList(
    accessToken,
    ApiConstants.providerRentalsVehicleImagesEndpoint(vehicleId),
  );

  Future<ProviderRealImageModel> addRentalVehicleImageUrl(
    String accessToken,
    int vehicleId, {
    required String imageUrl,
    String? caption,
    bool isPrimary = false,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      ApiConstants.providerRentalsVehicleImagesEndpoint(vehicleId),
    );
    try {
      final response = await _client
          .post(
            url,
            headers: ApiConstants.authHeaders(accessToken),
            body: jsonEncode({
              'image_url': imageUrl.trim(),
              if (caption != null && caption.trim().isNotEmpty)
                'caption': caption.trim(),
              'is_primary': isPrimary,
            }),
          )
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ProviderRealImageModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<void> deleteRentalVehicleImage(
    String accessToken,
    int vehicleId,
    int imageId,
  ) => _deleteResource(
    accessToken,
    ApiConstants.providerRentalsVehicleImageDeleteEndpoint(vehicleId, imageId),
  );

  Future<ProviderRealListingModel> createArtisanListing(
    String accessToken,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'POST',
    endpoint: ApiConstants.providerArtisanListingCreateEndpoint,
    category: 'artisan',
    body: payload,
  );

  Future<ProviderRealListingModel> updateArtisanListing(
    String accessToken,
    int listingId,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'PUT',
    endpoint: ApiConstants.providerArtisanListingDetailEndpoint(listingId),
    category: 'artisan',
    body: payload,
  );

  Future<void> deleteArtisanListing(String accessToken, int listingId) =>
      _deleteResource(
        accessToken,
        ApiConstants.providerArtisanListingDetailEndpoint(listingId),
      );

  Future<List<ProviderRealImageModel>> getArtisanListingImages(
    String accessToken,
    int listingId,
  ) => _fetchImageList(
    accessToken,
    ApiConstants.providerArtisanListingImagesEndpoint(listingId),
  );

  Future<ProviderRealImageModel> uploadArtisanListingImage(
    String accessToken,
    int listingId, {
    required String filePath,
    String? caption,
    bool isPrimary = false,
    Uint8List? bytesOverride,
    String? filenameOverride,
  }) => _uploadMultipartImage(
    accessToken,
    endpoint: ApiConstants.providerArtisanListingImagesEndpoint(listingId),
    filePath: filePath,
    primaryFieldName: 'is_primary',
    isPrimary: isPrimary,
    caption: caption,
    bytesOverride: bytesOverride,
    filenameOverride: filenameOverride,
  );

  Future<void> deleteArtisanListingImage(
    String accessToken,
    int listingId,
    int imageId,
  ) => _deleteResource(
    accessToken,
    ApiConstants.providerArtisanListingImageDeleteEndpoint(listingId, imageId),
  );

  Future<ProviderRealListingModel> createTourGuideProfile(
    String accessToken,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'POST',
    endpoint: ApiConstants.providerTourGuideMeEndpoint,
    category: 'tour_guide',
    body: payload,
  );

  Future<ProviderRealListingModel> updateTourGuideProfile(
    String accessToken,
    Map<String, dynamic> payload,
  ) => _sendListingMutation(
    accessToken,
    method: 'PATCH',
    endpoint: ApiConstants.providerTourGuideMeEndpoint,
    category: 'tour_guide',
    body: payload,
  );

  Future<List<ProviderRealImageModel>> getTourGuideImages(String accessToken) =>
      _fetchImageList(
        accessToken,
        ApiConstants.providerTourGuideImagesEndpoint,
      );

  Future<ProviderRealImageModel> uploadTourGuideImage(
    String accessToken, {
    required String filePath,
    String? caption,
    bool isProfile = false,
    Uint8List? bytesOverride,
    String? filenameOverride,
  }) => _uploadMultipartImage(
    accessToken,
    endpoint: ApiConstants.providerTourGuideImagesEndpoint,
    filePath: filePath,
    primaryFieldName: 'is_profile',
    isPrimary: isProfile,
    caption: caption,
    bytesOverride: bytesOverride,
    filenameOverride: filenameOverride,
  );

  Future<void> deleteTourGuideImage(String accessToken, int imageId) =>
      _deleteResource(
        accessToken,
        ApiConstants.providerTourGuideImageDeleteEndpoint(imageId),
      );

  // ---------------------------------------------------------------------------
  // Provider Reviews & Availability APIs
  // ---------------------------------------------------------------------------

  Future<ProviderRealReviewListModel> getProviderReviews(
    String accessToken, {
    int? listingId,
    int? minRating,
    String sortBy = 'newest',
    int page = 1,
    int pageSize = 20,
  }) async {
    _ensureToken(accessToken);
    final query = <String, String>{
      'sort_by': sortBy,
      'page': page.toString(),
      'page_size': pageSize.toString(),
      if (listingId != null) 'listing_id': listingId.toString(),
      if (minRating != null) 'min_rating': minRating.toString(),
    };
    final url = Uri.parse(ApiConstants.providerReviewsEndpoint)
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderRealReviewListModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<ProviderRealReviewSummaryModel> getProviderReviewSummary(
    String accessToken,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerReviewsSummaryEndpoint);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode == 200) {
        return ProviderRealReviewSummaryModel.fromJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<List<ProviderRealAvailabilityItemModel>> getTourGuideAvailability(
    String accessToken, {
    String? dateFrom,
    String? dateTo,
  }) async {
    _ensureToken(accessToken);
    final query = <String, String>{'date_from': ?dateFrom, 'date_to': ?dateTo};
    final url = Uri.parse(ApiConstants.providerTourGuideAvailabilityEndpoint)
        .replace(queryParameters: query.isEmpty ? null : query);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, _decodeJson(response));
      }
      final trimmed = utf8.decode(response.bodyBytes).trim();
      if (trimmed.isEmpty) return const [];
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (e) => ProviderRealAvailabilityItemModel.fromTourGuideJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }
      return const [];
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<List<ProviderRealAvailabilityItemModel>> getListingAvailability(
    String token,
    int listingId,
  ) => ApiClient.guardRequest(() async {
    _ensureToken(token);
    final url =
        '${ApiConstants.providerListingsEndpoint}/$listingId/availability';
    final result = <ProviderRealAvailabilityItemModel>[];
    for (var offset = 0; ; offset += 100) {
      final response = await _client
          .get(
            Uri.parse(
              url,
            ).replace(queryParameters: {'limit': '100', 'offset': '$offset'}),
            headers: ApiConstants.authHeaders(token),
          )
          .timeout(timeoutDuration);
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, _decodeJson(response));
      }
      final rows = ApiClient.decodeResponse(response);
      if (rows is! List) {
        throw const FormatException('Invalid availability response.');
      }
      result.addAll(
        rows.map((row) => ProviderRealAvailabilityItemModel.fromMvpSlot(
          ApiClient.requireObject(row),
        )),
      );
      if (rows.length < 100) return result;
    }
  }, timeoutDuration);

  Future<void> updateListingSlot(
    String token,
    int listingId,
    ProviderRealAvailabilityItemModel slot,
    bool isOpen,
  ) => ApiClient.guardRequest(() async {
    _ensureToken(token);
    final data = slot.slotPayload;
    if (data == null) {
      throw const FormatException('Missing availability slot details.');
    }
    final url = Uri.parse(
      '${ApiConstants.providerListingsEndpoint}/$listingId/availability/${slot.id}',
    );
    final response = await _client
        .put(
          url,
          headers: ApiConstants.authHeaders(token),
          body: jsonEncode({...data, 'is_open': isOpen}),
        )
        .timeout(timeoutDuration);
    if (response.statusCode != 200) {
      throw _parseApiError(response.statusCode, _decodeJson(response));
    }
    ApiClient.requireObject(ApiClient.decodeResponse(response));
  }, timeoutDuration);

  Future<ProviderRealAvailabilityItemModel> createTourGuideAvailability(
    String accessToken, {
    required String availableDate,
    required bool isAvailable,
    String? notes,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(ApiConstants.providerTourGuideAvailabilityEndpoint);
    try {
      final response = await _client
          .post(
            url,
            headers: ApiConstants.authHeaders(accessToken),
            body: jsonEncode({
              'available_date': availableDate,
              'is_available': isAvailable,
              if (notes != null && notes.trim().isNotEmpty)
                'notes': notes.trim(),
            }),
          )
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ProviderRealAvailabilityItemModel.fromTourGuideJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<void> deleteTourGuideAvailability(String accessToken, int slotId) =>
      _deleteResource(
        accessToken,
        ApiConstants.providerTourGuideAvailabilitySlotEndpoint(slotId),
      );

  Future<List<ProviderRealAvailabilityItemModel>> getRentalVehicleBlocks(
    String accessToken,
    int vehicleId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      ApiConstants.providerRentalsVehicleBlocksEndpoint(vehicleId),
    );
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, _decodeJson(response));
      }
      final trimmed = utf8.decode(response.bodyBytes).trim();
      if (trimmed.isEmpty) return const [];
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (e) => ProviderRealAvailabilityItemModel.fromRentalBlockJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }
      return const [];
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<ProviderRealAvailabilityItemModel> createRentalVehicleBlock(
    String accessToken,
    int vehicleId, {
    required String startDatetime,
    required String endDatetime,
    String blockType = 'manual_block',
    String? reason,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      ApiConstants.providerRentalsVehicleBlocksEndpoint(vehicleId),
    );
    try {
      final response = await _client
          .post(
            url,
            headers: ApiConstants.authHeaders(accessToken),
            body: jsonEncode({
              'start_datetime': startDatetime,
              'end_datetime': endDatetime,
              'block_type': blockType,
              if (reason != null && reason.trim().isNotEmpty)
                'reason': reason.trim(),
              'is_active': true,
            }),
          )
          .timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ProviderRealAvailabilityItemModel.fromRentalBlockJson(data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<void> deleteRentalVehicleBlock(
    String accessToken,
    int vehicleId,
    int blockId,
  ) => _deleteResource(
    accessToken,
    ApiConstants.providerRentalsVehicleBlockDeleteEndpoint(vehicleId, blockId),
  );

  Future<ProviderRealListingModel> _sendListingMutation(
    String accessToken, {
    required String method,
    required String endpoint,
    required String category,
    Map<String, dynamic>? body,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(endpoint);
    final headers = ApiConstants.authHeaders(accessToken);
    final encoded = body != null ? jsonEncode(body) : null;
    try {
      late final http.Response response;
      if (method == 'POST') {
        response = await _client
            .post(url, headers: headers, body: encoded)
            .timeout(timeoutDuration);
      } else if (method == 'PUT') {
        response = await _client
            .put(url, headers: headers, body: encoded)
            .timeout(timeoutDuration);
      } else {
        response = await _client
            .patch(url, headers: headers, body: encoded)
            .timeout(timeoutDuration);
      }
      final data = _decodeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return category == 'mvp'
            ? ProviderRealListingModel.fromMvpJson(data)
            : ProviderRealListingModel.fromCategoryJson(category, data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<List<ProviderRealImageModel>> _fetchImageList(
    String accessToken,
    String endpoint,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(endpoint);
    try {
      final response = await _client
          .get(url, headers: ApiConstants.authHeaders(accessToken))
          .timeout(timeoutDuration);
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, _decodeJson(response));
      }
      final trimmed = utf8.decode(response.bodyBytes).trim();
      if (trimmed.isEmpty) return const [];
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (e) =>
                  ProviderRealImageModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
      }
      return const [];
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }

  Future<ProviderRealImageModel> _uploadMultipartImage(
    String accessToken, {
    required String endpoint,
    required String filePath,
    required String primaryFieldName,
    required bool isPrimary,
    String? caption,
    Uint8List? bytesOverride,
    String? filenameOverride,
    int? listingId,
  }) async {
    _ensureToken(accessToken);
    final req = http.MultipartRequest('POST', Uri.parse(endpoint));
    req.headers['Authorization'] = 'Bearer $accessToken';
    req.headers['Accept'] = 'application/json';
    if (primaryFieldName.isNotEmpty) {
      req.fields[primaryFieldName] = isPrimary.toString();
    }
    if (caption != null && caption.trim().isNotEmpty) {
      req.fields['caption'] = caption.trim();
    }
    final filename = filenameOverride ?? filePath.split(RegExp(r'[/\\]')).last;
    if (bytesOverride != null) {
      req.files.add(
        http.MultipartFile.fromBytes('file', bytesOverride, filename: filename),
      );
    } else {
      req.files.add(
        await http.MultipartFile.fromPath('file', filePath, filename: filename),
      );
    }
    try {
      final streamed = await _client.send(req).timeout(timeoutDuration);
      final response = await http.Response.fromStream(streamed).timeout(timeoutDuration);
      final data = _decodeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return listingId == null
            ? ProviderRealImageModel.fromJson(data)
            : ProviderRealImageModel.fromListingPhoto(listingId, data);
      }
      throw _parseApiError(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<void> _deleteResource(String accessToken, String endpoint) async {
    _ensureToken(accessToken);
    try {
      final response = await _client
          .delete(
            Uri.parse(endpoint),
            headers: ApiConstants.authHeaders(accessToken),
          )
          .timeout(timeoutDuration);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return;
      }
      throw _parseApiError(response.statusCode, _decodeJson(response));
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  void _ensureToken(String accessToken) {
    if (accessToken.trim().isEmpty) {
      throw const ApiError(
        statusCode: 401,
        code: 'UNAUTHORIZED',
        message: 'Your provider session has expired. Please sign in again.',
      );
    }
  }

  Map<String, dynamic> _decodeJson(http.Response response) {
    if (response.bodyBytes.isEmpty) {
      return {};
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      // Malformed error bodies still retain the original HTTP status.
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      throw ApiError.generic(502, 'The server returned an invalid response.');
    }
    return {};
  }

  /// Parses both standard CeylonGo `error` envelopes and FastAPI `detail`
  /// responses (string or Pydantic validation error list).
  ApiError _parseApiError(int statusCode, Map<String, dynamic> json) {
    if (json['error'] is Map<String, dynamic>) {
      return ApiError.fromJson(statusCode, json);
    }

    final detail = json['detail'];
    if (detail is String && detail.trim().isNotEmpty) {
      return ApiError(
        statusCode: statusCode,
        code: _codeForStatus(statusCode),
        message: detail.trim(),
      );
    }

    if (detail is Map && detail['code'] == 'insufficient_wallet_balance') {
      final required = detail['required_commission'];
      final shortfall = detail['shortfall'];
      return ApiError(
        statusCode: statusCode,
        code: 'INSUFFICIENT_WALLET_BALANCE',
        message:
            'Insufficient wallet balance. Commission: LKR $required. Shortfall: LKR $shortfall.',
      );
    }

    if (detail is List && detail.isNotEmpty) {
      final fields = <String, String>{};
      final messages = <String>[];
      for (final item in detail) {
        if (item is Map) {
          final msg = item['msg']?.toString() ?? 'Validation error';
          messages.add(msg);
          final loc = item['loc'];
          if (loc is List && loc.isNotEmpty) {
            fields[loc.last.toString()] = msg;
          }
        }
      }
      return ApiError(
        statusCode: statusCode,
        code: 'VALIDATION_ERROR',
        message: messages.isNotEmpty
            ? messages.first
            : 'Please check the submitted values.',
        fields: fields,
      );
    }

    return ApiError(
      statusCode: statusCode,
      code: _codeForStatus(statusCode),
      message: _defaultMessageForStatus(statusCode),
    );
  }

  String _codeForStatus(int status) {
    switch (status) {
      case 400:
        return 'BAD_REQUEST';
      case 401:
        return 'UNAUTHORIZED';
      case 403:
        return 'FORBIDDEN';
      case 404:
        return 'NOT_FOUND';
      case 422:
        return 'VALIDATION_ERROR';
      case 429:
        return 'RATE_LIMITED';
      default:
        return status >= 500 ? 'INTERNAL_ERROR' : 'API_ERROR';
    }
  }

  String _defaultMessageForStatus(int status) {
    switch (status) {
      case 400:
      case 422:
        return 'Please check the submitted values and try again.';
      case 401:
        return 'Session expired or invalid credentials. Please sign in again.';
      case 403:
        return 'Access restricted to approved provider accounts.';
      case 404:
        return 'Requested provider resource was not found.';
      case 429:
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        return 'Server error ($status). Please try again later.';
    }
  }

  // ============================================================================
  // Artisan Visit Settings, Appointment Slots & Paid Listing Subscription
  // ============================================================================

  Future<Map<String, dynamic>> getArtisanVisitSettings(
    String accessToken,
    int listingId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/visit-settings',
    );
    final response = await _client
        .get(url, headers: ApiConstants.authHeaders(accessToken))
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode == 200) return data;
    throw _parseApiError(response.statusCode, data);
  }

  Future<Map<String, dynamic>> updateArtisanVisitSettings(
    String accessToken,
    int listingId,
    Map<String, dynamic> payload,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/visit-settings',
    );
    final response = await _client
        .put(
          url,
          headers: ApiConstants.authHeaders(accessToken),
          body: jsonEncode(payload),
        )
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode == 200) return data;
    throw _parseApiError(response.statusCode, data);
  }

  Future<List<Map<String, dynamic>>> getArtisanSlots(
    String accessToken,
    int listingId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/slots',
    );
    final response = await _client
        .get(url, headers: ApiConstants.authHeaders(accessToken))
        .timeout(timeoutDuration);
    if (response.statusCode == 200) {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    }
    throw _parseApiError(response.statusCode, _decodeJson(response));
  }

  Future<Map<String, dynamic>> createArtisanSlot(
    String accessToken,
    int listingId,
    Map<String, dynamic> payload,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/slots',
    );
    final response = await _client
        .post(
          url,
          headers: ApiConstants.authHeaders(accessToken),
          body: jsonEncode(payload),
        )
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode == 201 || response.statusCode == 200) return data;
    throw _parseApiError(response.statusCode, data);
  }

  Future<Map<String, dynamic>> updateArtisanSlot(
    String accessToken,
    int listingId,
    int slotId,
    Map<String, dynamic> payload,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/slots/$slotId',
    );
    final response = await _client
        .patch(
          url,
          headers: ApiConstants.authHeaders(accessToken),
          body: jsonEncode(payload),
        )
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode == 200) return data;
    throw _parseApiError(response.statusCode, data);
  }

  Future<void> deleteArtisanSlot(
    String accessToken,
    int listingId,
    int slotId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/slots/$slotId',
    );
    final response = await _client
        .delete(url, headers: ApiConstants.authHeaders(accessToken))
        .timeout(timeoutDuration);
    if (response.statusCode == 204 || response.statusCode == 200) return;
    throw _parseApiError(response.statusCode, _decodeJson(response));
  }

  Future<Map<String, dynamic>> getArtisanSubscription(
    String accessToken,
    int listingId,
  ) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/subscription',
    );
    final response = await _client
        .get(url, headers: ApiConstants.authHeaders(accessToken))
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode == 200) return data;
    throw _parseApiError(response.statusCode, data);
  }

  Future<Map<String, dynamic>> payArtisanSubscription(
    String accessToken,
    int listingId, {
    required bool confirmPayment,
    required String requestKey,
  }) async {
    _ensureToken(accessToken);
    final url = Uri.parse(
      '${ApiConstants.apiV1}/provider/listings/$listingId/subscription/pay',
    );
    final response = await _client
        .post(
          url,
          headers: ApiConstants.authHeaders(accessToken),
          body: jsonEncode({
            'confirm_payment': confirmPayment,
            'request_key': requestKey,
          }),
        )
        .timeout(timeoutDuration);
    final data = _decodeJson(response);
    if (response.statusCode == 200) return data;
    throw _parseApiError(response.statusCode, data);
  }
}
