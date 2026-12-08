import '../../../core/constants/api_constants.dart';
import '../../../core/services/api_client.dart';
import '../models/review_models.dart';

class ReviewsService {
  final ApiClient _api;

  ReviewsService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  String get _v1 => ApiConstants.apiV1;

  Future<PublicListingReviewsResponse> getListingReviews(
    int listingId, {
    int page = 1,
    int limit = 5,
  }) async {
    final data = await _api.get(
      '$_v1/listings/$listingId/reviews',
      queryParameters: {'page': '$page', 'limit': '$limit'},
      auth: false,
    );
    return PublicListingReviewsResponse.fromJson(
      (data as Map<String, dynamic>?) ?? const {},
    );
  }

  Future<TravelerReviewItem> getBookingReview(int bookingId) async {
    final data = await _api.get('$_v1/bookings/$bookingId/review');
    return TravelerReviewItem.fromJson(data as Map<String, dynamic>);
  }

  Future<TravelerReviewItem> createBookingReview(
    int bookingId,
    int rating,
    String? comment,
  ) async {
    final clean = comment?.trim();
    final data = await _api.post(
      '$_v1/bookings/$bookingId/review',
      body: {
        'rating': rating,
        'comment': (clean != null && clean.isNotEmpty) ? clean : null,
      },
    );
    return TravelerReviewItem.fromJson(data as Map<String, dynamic>);
  }

  Future<TravelerReviewItem> updateReview(
    int reviewId,
    int rating,
    String? comment,
  ) async {
    final clean = comment?.trim();
    final data = await _api.patch(
      '$_v1/reviews/$reviewId',
      body: {
        'rating': rating,
        'comment': (clean != null && clean.isNotEmpty) ? clean : null,
      },
    );
    return TravelerReviewItem.fromJson(data as Map<String, dynamic>);
  }

  Future<TravelerReviewItem> withdrawReview(int reviewId) async {
    final data = await _api.delete('$_v1/reviews/$reviewId');
    return TravelerReviewItem.fromJson(data as Map<String, dynamic>);
  }

  Future<List<TravelerReviewItem>> getMyReviews({int page = 1, int limit = 50}) async {
    final data = await _api.get(
      '$_v1/reviews/my',
      queryParameters: {'page': '$page', 'limit': '$limit'},
    );
    final raw = (data?['items'] as List<dynamic>?) ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(TravelerReviewItem.fromJson)
        .toList();
  }

  Future<ProviderReviewsResponse> getProviderReviews({
    String? category,
    int? rating,
    int? listingId,
    int page = 1,
    int limit = 50,
  }) async {
    final params = <String, String>{'page': '$page', 'limit': '$limit'};
    if (category != null && category.isNotEmpty) params['category'] = category;
    if (rating != null) params['rating'] = '$rating';
    if (listingId != null) params['listing_id'] = '$listingId';
    final data = await _api.get('$_v1/provider/reviews', queryParameters: params);
    return ProviderReviewsResponse.fromJson(
      (data as Map<String, dynamic>?) ?? const {},
    );
  }
}
