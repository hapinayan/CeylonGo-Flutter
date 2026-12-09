import '../../auth/models/api_error.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/services/api_client.dart';
import '../models/discovery_models.dart';

/// Service connecting Homestays, Activities, Tour Guides, and Bike/Bicycle Rentals
/// directly to the CeylonGo Academic MVP FastAPI backend.
class DiscoveryService {
  final ApiClient _api;

  DiscoveryService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  Future<({List<T> items, int? next})> alternativeCatalog<T>({
    required String endpoint,
    required T Function(Map<String, dynamic>) parse,
    required String district,
    required int cursor,
    String? locality,
    String? category,
    int? guests,
    String? checkIn,
    String? checkOut,
    bool stays = false,
    bool nestedListingId = false,
  }) async {
    final result = ApiClient.requireObject(await _api.get(endpoint,
      auth: false,
      queryParameters: {
        'limit': '20',
        if (stays && district.trim().isNotEmpty) 'district': district,
        if (locality != null || (!stays && district.trim().isNotEmpty))
          'destination': locality ?? district,
        if (stays && cursor > 0) 'before_id': '$cursor',
        if (!stays) 'offset': '$cursor',
        (stays ? 'property_type' : 'category'): ?category,
        if (guests != null) 'guests': '$guests',
        'check_in': ?checkIn,
        'check_out': ?checkOut,
      },
    ));
    final next = result[stays ? 'next_before_id' : 'next_offset'];
    if (next != null && (next is! int || (stays
        ? next <= 0 || (cursor > 0 && next >= cursor) : next <= cursor))) {
      throw const FormatException('Invalid alternatives catalog cursor.');
    }
    return (items: _parseItems(result, parse, nestedListingId: nestedListingId),
        next: next as int?);
  }

  // ==========================================================================
  // Homestays
  // ==========================================================================

  Future<List<HomestayListingModel>> searchHomestays({
    String? destination,
    String? minPrice,
    String? maxPrice,
    String? propertyType,
    int? guests,
    int limit = 20,
    int? beforeId,
  }) async {
    final params = <String, String>{
      'limit': limit.toString(),
      if (destination != null && destination.trim().isNotEmpty)
        'destination': destination.trim(),
      if (minPrice != null && minPrice.isNotEmpty) 'min_price': minPrice,
      if (maxPrice != null && maxPrice.isNotEmpty) 'max_price': maxPrice,
      if (propertyType != null && propertyType.isNotEmpty)
        'property_type': propertyType,
      if (guests != null) 'guests': guests.toString(),
      if (beforeId != null) 'before_id': beforeId.toString(),
    };

    final data = await _api.get(
      ApiConstants.homestaysEndpoint,
      queryParameters: params,
      auth: false,
    );
    return _parseItems(data, HomestayListingModel.fromJson);
  }

  Future<HomestayListingModel> getHomestayDetail(int listingId) async {
    final data = await _api.get(
      '${ApiConstants.homestaysEndpoint}/$listingId',
      auth: false,
    );
    return HomestayListingModel.fromJson(ApiClient.requireObject(data));
  }

  Future<HomestayQuoteModel> checkHomestayAvailability({
    required int listingId,
    required String checkIn,
    required String checkOut,
    int guests = 1,
    int? roomId,
  }) async {
    final params = <String, String>{
      'check_in': checkIn,
      'check_out': checkOut,
      'guests': guests.toString(),
      if (roomId != null) 'room_id': roomId.toString(),
    };
    final data = await _api.get(
      '${ApiConstants.homestaysEndpoint}/$listingId/availability',
      queryParameters: params,
      auth: false,
    );
    return HomestayQuoteModel.fromJson(ApiClient.requireObject(data));
  }

  Future<List<HomestayListingModel>> getHomestayWishlist() async {
    final data = await _api.get(ApiConstants.homestaysWishlistEndpoint);
    return _parseItems(data, HomestayListingModel.fromJson);
  }

  Future<bool> setHomestayWishlist(int listingId, {required bool save}) async {
    final url = '${ApiConstants.homestaysEndpoint}/$listingId/wishlist';
    if (save) {
      await _api.put(url);
      return true;
    } else {
      await _api.delete(url);
      return false;
    }
  }

  // ==========================================================================
  // Adventure Activities
  // ==========================================================================

  Future<List<ActivityListingModel>> searchActivities({
    String? destination,
    String? category,
    String? date,
    int? participants,
    String sort = 'newest',
    int limit = 20,
    int offset = 0,
  }) async {
    final params = <String, String>{
      'sort': sort,
      'limit': limit.toString(),
      'offset': offset.toString(),
      if (destination != null && destination.trim().isNotEmpty)
        'destination': destination.trim(),
      if (category != null && category.isNotEmpty) 'category': category,
      if (date != null && date.isNotEmpty) 'date': date,
      if (participants != null) 'participants': participants.toString(),
    };

    final data = await _api.get(
      ApiConstants.activitiesEndpoint,
      queryParameters: params,
      auth: false,
    );
    return _parseItems(data, ActivityListingModel.fromJson);
  }

  Future<ActivityListingModel> getActivityDetail(int listingId) async {
    final data = await _api.get(
      '${ApiConstants.activitiesEndpoint}/$listingId',
      auth: false,
    );
    return ActivityListingModel.fromJson(ApiClient.requireObject(data));
  }

  Future<List<ActivitySlotModel>> getActivityAvailability({
    required int listingId,
    String? date,
    int? participants,
    int? limit,
    int? offset,
  }) async {
    final params = <String, String>{
      if (date != null && date.isNotEmpty) 'date': date,
      if (participants != null) 'participants': participants.toString(),
      if (limit != null) 'limit': '$limit',
      if (offset != null) 'offset': '$offset',
    };
    final data = await _api.get(
      '${ApiConstants.activitiesEndpoint}/$listingId/availability',
      queryParameters: params,
      auth: false,
    );
    return _parseRows(data, ActivitySlotModel.fromJson);
  }

  Future<List<ActivityListingModel>> getActivityWishlist({bool allPages = false}) async {
    if (!allPages) {
      final data = await _api.get(ApiConstants.activitiesWishlistEndpoint);
      return _parseItems(data, ActivityListingModel.fromJson);
    }
    final items = <ActivityListingModel>[];
    int? offset = 0;
    do {
      final data = ApiClient.requireObject(await _api.get(
        ApiConstants.activitiesWishlistEndpoint,
        queryParameters: {'limit': '100', 'offset': '$offset'},
      ));
      items.addAll(_parseItems(data, ActivityListingModel.fromJson));
      final next = data['next_offset'];
      if (next != null && (next is! int || next <= offset!)) {
        throw const FormatException('Invalid activity wishlist cursor.');
      }
      offset = next as int?;
    } while (offset != null);
    return items;
  }

  Future<bool> setActivityWishlist(int listingId, {required bool save}) async {
    final url = '${ApiConstants.activitiesEndpoint}/$listingId/wishlist';
    if (save) {
      await _api.put(url);
      return true;
    } else {
      await _api.delete(url);
      return false;
    }
  }

  // ==========================================================================
  // Tour Guides
  // ==========================================================================

  Future<List<TourGuideListingModel>> searchTourGuides({
    String? destination,
    int limit = 20,
    int offset = 0,
  }) async {
    final params = <String, String>{
      'limit': limit.toString(),
      'offset': offset.toString(),
      if (destination != null && destination.trim().isNotEmpty)
        'destination': destination.trim(),
    };
    final data = await _api.get(
      ApiConstants.tourGuidesEndpoint,
      queryParameters: params,
      auth: false,
    );
    return _parseItems(
      data,
      TourGuideListingModel.fromJson,
      nestedListingId: true,
    );
  }

  Future<TourGuideListingModel> getTourGuideDetail(int listingId) async {
    final data = await _api.get(
      '${ApiConstants.tourGuidesEndpoint}/$listingId',
      auth: false,
    );
    return TourGuideListingModel.fromJson(ApiClient.requireObject(data));
  }

  Future<List<GuideSlotModel>> getTourGuideAvailability({
    required int listingId,
    required int packageId,
    String? date,
    int participants = 1,
    int? limit,
    int? offset,
  }) async {
    final params = <String, String>{
      'limit': ?limit?.toString(),
      'offset': ?offset?.toString(),
      'package_id': packageId.toString(),
      'participants': participants.toString(),
      if (date != null && date.isNotEmpty) 'date': date,
    };
    final data = await _api.get(
      '${ApiConstants.tourGuidesEndpoint}/$listingId/availability',
      queryParameters: params,
      auth: false,
    );
    return _parseRows(data, GuideSlotModel.fromJson);
  }

  Future<List<TourGuideListingModel>> getTourGuideWishlist() async {
    final data = await _api.get(ApiConstants.tourGuidesWishlistEndpoint);
    return _parseItems(
      data,
      TourGuideListingModel.fromJson,
      nestedListingId: true,
    );
  }

  Future<bool> setTourGuideWishlist(int listingId, {required bool save}) async {
    final url = '${ApiConstants.tourGuidesEndpoint}/$listingId/wishlist';
    if (save) {
      await _api.put(url);
      return true;
    } else {
      await _api.delete(url);
      return false;
    }
  }

  // ==========================================================================
  // Bike & Bicycle Rentals
  // ==========================================================================

  Future<List<RentalVehicleModel>> searchRentals({
    String? district,
    String? city,
    String? vehicleType, // 'bike' | 'bicycle'
    int page = 1,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (district != null && district.trim().isNotEmpty)
        'district': district.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (vehicleType != null && vehicleType.isNotEmpty)
        'vehicle_type': vehicleType,
    };
    final data = await _api.get(
      ApiConstants.rentalVehiclesEndpoint,
      queryParameters: params,
      auth: false,
    );
    return _parseItems(data, RentalVehicleModel.fromJson);
  }

  Future<({List<RentalVehicleModel> items, bool more})> availableRentalPage({
    required int page,
    required String vehicleType,
    required String district,
    required DateTime pickup,
    required DateTime returned,
    required int quantity,
  }) async {
    final result = ApiClient.requireObject(await _api.get(
      ApiConstants.rentalVehiclesEndpoint, auth: false,
      queryParameters: {
        'page': '$page', 'limit': '20', 'vehicle_type': vehicleType,
        if (district.trim().isNotEmpty) 'district': district,
        'pickup_at': pickup.toUtc().toIso8601String(),
        'return_at': returned.toUtc().toIso8601String(), 'quantity': '$quantity',
      },
    ));
    if (result['page'] != page || result['pages'] is! int) {
      throw const FormatException('Invalid rental alternatives page.');
    }
    return (items: _parseItems(result, RentalVehicleModel.fromJson),
        more: page < (result['pages'] as int));
  }

  Future<RentalVehicleModel> getRentalDetail(int vehicleId) async {
    final data = await _api.get(
      '${ApiConstants.rentalVehiclesEndpoint}/$vehicleId',
      auth: false,
    );
    return RentalVehicleModel.fromJson(ApiClient.requireObject(data));
  }

  Future<RentalQuoteModel> calculateRentalQuote({
    required int vehicleId,
    required DateTime pickupAt,
    required DateTime returnAt,
    int quantity = 1,
  }) async {
    final data = await _api.post(
      '${ApiConstants.rentalVehiclesEndpoint}/$vehicleId/calculate-quote',
      body: {
        'pickup_at': pickupAt.toUtc().toIso8601String(),
        'return_at': returnAt.toUtc().toIso8601String(),
        'quantity': quantity,
      },
      auth: false,
    );
    return RentalQuoteModel.fromJson(ApiClient.requireObject(data));
  }

  Future<List<RentalVehicleModel>> getRentalWishlist() async {
    final data = await _api.get(ApiConstants.rentalWishlistEndpoint);
    return _parseItems(data, RentalVehicleModel.fromJson);
  }

  Future<bool> setRentalWishlist(int vehicleId, {required bool save}) async {
    final url = '${ApiConstants.rentalWishlistEndpoint}/$vehicleId';
    if (save) {
      await _api.post(url);
      return true;
    } else {
      await _api.delete(url);
      return false;
    }
  }

  List<T> _parseItems<T>(
    dynamic data,
    T Function(Map<String, dynamic>) fromJson, {
    bool nestedListingId = false,
  }) {
    return _parseRows(
      ApiClient.requireObject(data)['items'],
      fromJson,
      nestedListingId: nestedListingId,
    );
  }

  List<T> _parseRows<T>(
    Object? data,
    T Function(Map<String, dynamic>) fromJson, {
    bool nestedListingId = false,
  }) {
    if (data is! List) {
      throw ApiError.generic(502, 'The server returned an invalid discovery list.');
    }
    try {
      return data.map((row) {
        final object = ApiClient.requireObject(row);
        // GuideDetails wraps the listing. Legacy guide rows are flat.
        final listing = nestedListingId && object.containsKey('listing')
            ? ApiClient.requireObject(object['listing'])
            : object;
        if ((int.tryParse(listing['id']?.toString() ?? '') ?? 0) <= 0) {
          throw ApiError.generic(502, 'The server returned an invalid discovery item.');
        }
        return fromJson(object);
      }).toList();
    } on FormatException {
      throw ApiError.generic(502, 'The server returned an invalid discovery item.');
    }
  }
}
