class RatingBreakdown {
  final int fiveStar;
  final int fourStar;
  final int threeStar;
  final int twoStar;
  final int oneStar;

  const RatingBreakdown({
    this.fiveStar = 0,
    this.fourStar = 0,
    this.threeStar = 0,
    this.twoStar = 0,
    this.oneStar = 0,
  });

  factory RatingBreakdown.fromJson(Map<String, dynamic> json) {
    return RatingBreakdown(
      fiveStar: (json['five_star'] as num?)?.toInt() ?? 0,
      fourStar: (json['four_star'] as num?)?.toInt() ?? 0,
      threeStar: (json['three_star'] as num?)?.toInt() ?? 0,
      twoStar: (json['two_star'] as num?)?.toInt() ?? 0,
      oneStar: (json['one_star'] as num?)?.toInt() ?? 0,
    );
  }
}

class ListingRatingSummary {
  final int listingId;
  final double? averageRating;
  final int totalReviews;
  final RatingBreakdown breakdown;

  const ListingRatingSummary({
    required this.listingId,
    this.averageRating,
    this.totalReviews = 0,
    this.breakdown = const RatingBreakdown(),
  });

  factory ListingRatingSummary.fromJson(Map<String, dynamic> json) {
    return ListingRatingSummary(
      listingId: (json['listing_id'] as num?)?.toInt() ?? 0,
      averageRating: (json['average_rating'] as num?)?.toDouble(),
      totalReviews: (json['total_reviews'] as num?)?.toInt() ?? 0,
      breakdown: json['breakdown'] is Map<String, dynamic>
          ? RatingBreakdown.fromJson(json['breakdown'] as Map<String, dynamic>)
          : const RatingBreakdown(),
    );
  }
}

class PublicReviewItem {
  final int id;
  final int listingId;
  final int rating;
  final String? comment;
  final String reviewerName;
  final bool verifiedBooking;
  final DateTime createdAt;

  const PublicReviewItem({
    required this.id,
    required this.listingId,
    required this.rating,
    this.comment,
    required this.reviewerName,
    this.verifiedBooking = true,
    required this.createdAt,
  });

  factory PublicReviewItem.fromJson(Map<String, dynamic> json) {
    return PublicReviewItem(
      id: (json['id'] as num).toInt(),
      listingId: (json['listing_id'] as num).toInt(),
      rating: (json['rating'] as num).toInt(),
      comment: json['comment'] as String?,
      reviewerName: (json['reviewer_name'] as String?) ?? 'Traveler',
      verifiedBooking: (json['verified_booking'] as bool?) ?? true,
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class PublicListingReviewsResponse {
  final ListingRatingSummary summary;
  final List<PublicReviewItem> items;
  final int total;
  final int page;
  final int limit;
  final int pages;

  const PublicListingReviewsResponse({
    required this.summary,
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.pages,
  });

  factory PublicListingReviewsResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];
    return PublicListingReviewsResponse(
      summary: ListingRatingSummary.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? const {},
      ),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(PublicReviewItem.fromJson)
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 10,
      pages: (json['pages'] as num?)?.toInt() ?? 0,
    );
  }
}

class TravelerReviewItem {
  final int id;
  final int bookingId;
  final String? bookingReference;
  final int listingId;
  final String listingTitle;
  final String serviceCategory;
  final String? primaryImageUrl;
  final int rating;
  final String? comment;
  final String status;
  final String? moderationReason;
  final DateTime createdAt;

  const TravelerReviewItem({
    required this.id,
    required this.bookingId,
    this.bookingReference,
    required this.listingId,
    required this.listingTitle,
    required this.serviceCategory,
    this.primaryImageUrl,
    required this.rating,
    this.comment,
    required this.status,
    this.moderationReason,
    required this.createdAt,
  });

  factory TravelerReviewItem.fromJson(Map<String, dynamic> json) {
    return TravelerReviewItem(
      id: (json['id'] as num).toInt(),
      bookingId: (json['booking_id'] as num).toInt(),
      bookingReference: json['booking_reference'] as String?,
      listingId: (json['listing_id'] as num).toInt(),
      listingTitle: (json['listing_title'] as String?) ?? 'Service',
      serviceCategory: (json['service_category'] as String?) ?? '',
      primaryImageUrl: json['primary_image_url'] as String?,
      rating: (json['rating'] as num).toInt(),
      comment: json['comment'] as String?,
      status: (json['status'] as String?) ?? 'published',
      moderationReason: json['moderation_reason'] as String?,
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ProviderReviewItem {
  final int id;
  final int listingId;
  final String listingTitle;
  final String serviceCategory;
  final String reviewerName;
  final int rating;
  final String? comment;
  final DateTime createdAt;

  const ProviderReviewItem({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.serviceCategory,
    required this.reviewerName,
    required this.rating,
    this.comment,
    required this.createdAt,
  });

  factory ProviderReviewItem.fromJson(Map<String, dynamic> json) {
    return ProviderReviewItem(
      id: (json['id'] as num).toInt(),
      listingId: (json['listing_id'] as num).toInt(),
      listingTitle: (json['listing_title'] as String?) ?? 'Service',
      serviceCategory: (json['service_category'] as String?) ?? '',
      reviewerName: (json['reviewer_name'] as String?) ?? 'Traveler',
      rating: (json['rating'] as num).toInt(),
      comment: json['comment'] as String?,
      createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ProviderReviewsResponse {
  final ListingRatingSummary summary;
  final List<ProviderReviewItem> items;
  final int total;

  const ProviderReviewsResponse({
    required this.summary,
    required this.items,
    required this.total,
  });

  factory ProviderReviewsResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];
    return ProviderReviewsResponse(
      summary: ListingRatingSummary.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? const {},
      ),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(ProviderReviewItem.fromJson)
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }
}
