library;

import '../../../core/constants/api_constants.dart';

/// Resolves relative backend image paths to full URLs.
String resolveImageUrl(String? path) {
  if (path == null || path.trim().isEmpty) return '';
  final trimmed = path.trim();
  final parsedUri = Uri.tryParse(trimmed);
  final imagePath = parsedUri?.hasAuthority == true
      ? parsedUri!.path
      : (trimmed.startsWith('/') ? trimmed : '/$trimmed');
  if (RegExp(r'^/api(?:/v1)?/listings/233/photos/231/?$').hasMatch(imagePath)) {
    return '';
  }
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  final base = ApiConstants.baseUrl;
  if (trimmed.startsWith('/')) {
    return '$base$trimmed';
  }
  return '$base/$trimmed';
}

/// Helper converting day numbers (0-6) into standard day names.
String dayOfWeekToString(int day) {
  switch (day) {
    case 0:
      return 'Monday';
    case 1:
      return 'Tuesday';
    case 2:
      return 'Wednesday';
    case 3:
      return 'Thursday';
    case 4:
      return 'Friday';
    case 5:
      return 'Saturday';
    case 6:
      return 'Sunday';
    default:
      return 'Day $day';
  }
}

class ArtisanBusinessImageModel {
  final int id;
  final int artisanListingId;
  final String imageUrl;
  final String? caption;
  final int displayOrder;
  final bool isPrimary;

  const ArtisanBusinessImageModel({
    required this.id,
    required this.artisanListingId,
    required this.imageUrl,
    this.caption,
    this.displayOrder = 0,
    this.isPrimary = false,
  });

  String get fullImageUrl => resolveImageUrl(imageUrl);

  factory ArtisanBusinessImageModel.fromJson(Map<String, dynamic> json) {
    return ArtisanBusinessImageModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      artisanListingId: json['artisan_listing_id'] is int
          ? json['artisan_listing_id'] as int
          : int.tryParse('${json['artisan_listing_id']}') ?? 0,
      imageUrl: (json['image_url'] ?? '').toString(),
      caption: json['caption'] as String?,
      displayOrder: json['display_order'] is int
          ? json['display_order'] as int
          : int.tryParse('${json['display_order']}') ?? 0,
      isPrimary: json['is_cover'] == true || json['is_primary'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'artisan_listing_id': artisanListingId,
    'image_url': imageUrl,
    'caption': caption,
    'display_order': displayOrder,
    'is_primary': isPrimary,
  };
}

class ArtisanBusinessHourModel {
  final int id;
  final int artisanListingId;
  final int dayOfWeek;
  final String? openTime;
  final String? closeTime;
  final bool isClosed;

  const ArtisanBusinessHourModel({
    required this.id,
    required this.artisanListingId,
    required this.dayOfWeek,
    this.openTime,
    this.closeTime,
    this.isClosed = false,
  });

  String get dayName => dayOfWeekToString(dayOfWeek);

  String get formattedHours {
    if (isClosed) return 'Closed';
    if (openTime != null && closeTime != null) {
      return '$openTime - $closeTime';
    }
    return 'Open';
  }

  factory ArtisanBusinessHourModel.fromJson(Map<String, dynamic> json) {
    return ArtisanBusinessHourModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      artisanListingId: json['artisan_listing_id'] is int
          ? json['artisan_listing_id'] as int
          : int.tryParse('${json['artisan_listing_id']}') ?? 0,
      dayOfWeek: json['day_of_week'] is int
          ? json['day_of_week'] as int
          : int.tryParse('${json['day_of_week']}') ?? 0,
      openTime: json['open_time'] as String?,
      closeTime: json['close_time'] as String?,
      isClosed: json['is_closed'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'artisan_listing_id': artisanListingId,
    'day_of_week': dayOfWeek,
    'open_time': openTime,
    'close_time': closeTime,
    'is_closed': isClosed,
  };
}

class ArtisanListingSummary {
  final int id;
  final int providerProfileId;
  final String title;
  final String craftCategory;
  final String district;
  final String city;
  final double? latitude;
  final double? longitude;
  final String? coverImageUrl;
  final bool isActive;
  final bool isVerified;
  final bool isFeatured;
  final String approvalStatus;
  final double? averageRating;
  final int totalReviews;
  final String visitMode;
  final List<String>? openingDays;
  final String? openingTime;
  final String? closingTime;
  final String? visitorInstructions;
  final double? distanceKm;

  const ArtisanListingSummary({
    required this.id,
    required this.providerProfileId,
    required this.title,
    required this.craftCategory,
    required this.district,
    required this.city,
    this.latitude,
    this.longitude,
    this.coverImageUrl,
    this.isActive = true,
    this.isVerified = false,
    this.isFeatured = false,
    this.approvalStatus = 'approved',
    this.averageRating,
    this.totalReviews = 0,
    this.visitMode = 'walk_in',
    this.openingDays,
    this.openingTime,
    this.closingTime,
    this.visitorInstructions,
    this.distanceKm,
  });

  String get fullCoverImageUrl => resolveImageUrl(coverImageUrl);

  bool get hasCoordinates => latitude != null && longitude != null;

  factory ArtisanListingSummary.fromJson(Map<String, dynamic> json) {
    return ArtisanListingSummary(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      providerProfileId: json['provider_profile_id'] is int
          ? json['provider_profile_id'] as int
          : int.tryParse('${json['provider_profile_id']}') ?? 0,
      title: (json['title'] ?? '').toString(),
      craftCategory: (json['craft_category'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      latitude: json['latitude'] != null
          ? double.tryParse('${json['latitude']}')
          : null,
      longitude: json['longitude'] != null
          ? double.tryParse('${json['longitude']}')
          : null,
      coverImageUrl: json['cover_image_url'] as String?,
      isActive: json['is_active'] == true,
      isVerified: json['is_verified'] == true,
      isFeatured: json['is_featured'] == true,
      approvalStatus: (json['approval_status'] ?? 'approved').toString(),
      averageRating: json['average_rating'] != null
          ? double.tryParse('${json['average_rating']}')
          : null,
      totalReviews: json['total_reviews'] is int
          ? json['total_reviews'] as int
          : int.tryParse('${json['total_reviews']}') ?? 0,
      visitMode: (json['visit_mode'] ?? 'walk_in').toString(),
      openingDays: (json['opening_days'] is List)
          ? (json['opening_days'] as List).map((e) => e.toString()).toList()
          : null,
      openingTime: json['opening_time'] as String?,
      closingTime: json['closing_time'] as String?,
      visitorInstructions: json['visitor_instructions'] as String?,
      distanceKm: json['distance_km'] != null
          ? double.tryParse('${json['distance_km']}')
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'provider_profile_id': providerProfileId,
    'title': title,
    'craft_category': craftCategory,
    'district': district,
    'city': city,
    'latitude': latitude,
    'longitude': longitude,
    'cover_image_url': coverImageUrl,
    'is_active': isActive,
    'is_verified': isVerified,
    'is_featured': isFeatured,
    'approval_status': approvalStatus,
    'average_rating': averageRating,
    'total_reviews': totalReviews,
    'distance_km': distanceKm,
  };
}

class ArtisanListingResponse extends ArtisanListingSummary {
  final String? description;
  final String? address;
  final String? phone;
  final String? whatsappNumber;
  final String? whatsappLink;
  final String? email;
  final String? websiteUrl;
  final String? openingHours;
  final String verificationStatus;
  final String? providerBusinessName;
  final String? businessType;
  final String? businessBackground;
  final String? artisanInformation;
  final Map<String, String> socialLinks;
  final List<ArtisanBusinessImageModel> images;
  final List<ArtisanBusinessHourModel> businessHours;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ArtisanListingResponse({
    required super.id,
    required super.providerProfileId,
    required super.title,
    required super.craftCategory,
    required super.district,
    required super.city,
    super.latitude,
    super.longitude,
    super.coverImageUrl,
    super.isActive = true,
    super.isVerified = false,
    super.isFeatured = false,
    super.approvalStatus = 'approved',
    super.averageRating,
    super.totalReviews = 0,
    super.visitMode = 'walk_in',
    super.openingDays,
    super.openingTime,
    super.closingTime,
    super.visitorInstructions,
    super.distanceKm,
    this.description,
    this.address,
    this.phone,
    this.whatsappNumber,
    this.whatsappLink,
    this.email,
    this.websiteUrl,
    this.openingHours,
    this.verificationStatus = 'unverified',
    this.providerBusinessName,
    this.businessType,
    this.businessBackground,
    this.artisanInformation,
    this.socialLinks = const {},
    this.images = const [],
    this.businessHours = const [],
    this.createdAt,
    this.updatedAt,
  });

  factory ArtisanListingResponse.fromJson(Map<String, dynamic> json) {
    final rawImages = [
      if (json['images'] case final List images) ...images,
      if (json['business_images'] case final List images) ...images,
    ];
    final imageList = <ArtisanBusinessImageModel>[];
    final seenImageUrls = <String>{};
    for (final img in rawImages.whereType<Map<String, dynamic>>()) {
      final image = ArtisanBusinessImageModel.fromJson(img);
      if (seenImageUrls.add(image.fullImageUrl)) {
        imageList.add(image);
      }
    }

    final rawHours = json['business_hours'];
    final hourList = <ArtisanBusinessHourModel>[];
    if (rawHours is List) {
      for (final h in rawHours) {
        if (h is Map<String, dynamic>) {
          hourList.add(ArtisanBusinessHourModel.fromJson(h));
        }
      }
      hourList.sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    }

    return ArtisanListingResponse(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      providerProfileId: json['provider_profile_id'] is int
          ? json['provider_profile_id'] as int
          : int.tryParse('${json['provider_profile_id']}') ?? 0,
      title: (json['title'] ?? '').toString(),
      craftCategory: (json['craft_category'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      latitude: json['latitude'] != null
          ? double.tryParse('${json['latitude']}')
          : null,
      longitude: json['longitude'] != null
          ? double.tryParse('${json['longitude']}')
          : null,
      coverImageUrl: json['cover_image_url'] as String?,
      isActive: json['is_active'] == true,
      isVerified: json['is_verified'] == true,
      isFeatured: json['is_featured'] == true,
      approvalStatus: (json['approval_status'] ?? 'approved').toString(),
      averageRating: json['average_rating'] != null
          ? double.tryParse('${json['average_rating']}')
          : null,
      totalReviews: json['total_reviews'] is int
          ? json['total_reviews'] as int
          : int.tryParse('${json['total_reviews']}') ?? 0,
      visitMode: (json['visit_mode'] ?? 'walk_in').toString(),
      openingDays: (json['opening_days'] is List)
          ? (json['opening_days'] as List).map((e) => e.toString()).toList()
          : null,
      openingTime: json['opening_time'] as String?,
      closingTime: json['closing_time'] as String?,
      visitorInstructions: json['visitor_instructions'] as String?,
      description: json['description'] as String?,
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      whatsappNumber: json['whatsapp_number'] as String?,
      whatsappLink: json['whatsapp_link'] as String?,
      email: json['email'] as String?,
      websiteUrl: json['website_url'] as String?,
      openingHours: json['opening_hours'] as String?,
      verificationStatus: (json['verification_status'] ?? 'unverified')
          .toString(),
      providerBusinessName: json['provider_business_name'] as String?,
      businessType: json['business_type'] as String?,
      businessBackground: json['business_background'] as String?,
      artisanInformation: json['artisan_information'] as String?,
      socialLinks: {
        if (json['social_links'] case final Map links)
          for (final entry in links.entries)
            if (entry.key is String &&
                entry.value is String &&
                (entry.key as String).trim().isNotEmpty &&
                (entry.value as String).trim().isNotEmpty)
              (entry.key as String).trim(): (entry.value as String).trim(),
      },
      images: imageList,
      businessHours: hourList,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse('${json['created_at']}')
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse('${json['updated_at']}')
          : null,
    );
  }
}

class ArtisanListingPagination {
  final List<ArtisanListingSummary> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;

  const ArtisanListingPagination({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
  });

  factory ArtisanListingPagination.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final itemList = <ArtisanListingSummary>[];
    if (rawItems is List) {
      for (final itm in rawItems) {
        if (itm is Map<String, dynamic>) {
          itemList.add(ArtisanListingSummary.fromJson(itm));
        }
      }
    }
    return ArtisanListingPagination(
      items: itemList,
      total: json['total'] is int
          ? json['total'] as int
          : int.tryParse('${json['total']}') ?? 0,
      page: json['page'] is int
          ? json['page'] as int
          : int.tryParse('${json['page']}') ?? 1,
      pageSize: json['page_size'] is int
          ? json['page_size'] as int
          : int.tryParse('${json['page_size']}') ?? 12,
      totalPages: json['total_pages'] is int
          ? json['total_pages'] as int
          : int.tryParse('${json['total_pages']}') ?? 0,
    );
  }
}

class ArtisanNearbyListingPagination {
  final List<ArtisanListingSummary> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;
  final double originLatitude;
  final double originLongitude;
  final double radiusKm;

  const ArtisanNearbyListingPagination({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    required this.originLatitude,
    required this.originLongitude,
    required this.radiusKm,
  });

  factory ArtisanNearbyListingPagination.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final itemList = <ArtisanListingSummary>[];
    if (rawItems is List) {
      for (final itm in rawItems) {
        if (itm is Map<String, dynamic>) {
          itemList.add(ArtisanListingSummary.fromJson(itm));
        }
      }
    }
    return ArtisanNearbyListingPagination(
      items: itemList,
      total: json['total'] is int
          ? json['total'] as int
          : int.tryParse('${json['total']}') ?? 0,
      page: json['page'] is int
          ? json['page'] as int
          : int.tryParse('${json['page']}') ?? 1,
      pageSize: json['page_size'] is int
          ? json['page_size'] as int
          : int.tryParse('${json['page_size']}') ?? 12,
      totalPages: json['total_pages'] is int
          ? json['total_pages'] as int
          : int.tryParse('${json['total_pages']}') ?? 0,
      originLatitude: json['origin_latitude'] != null
          ? double.tryParse('${json['origin_latitude']}') ?? 0.0
          : 0.0,
      originLongitude: json['origin_longitude'] != null
          ? double.tryParse('${json['origin_longitude']}') ?? 0.0
          : 0.0,
      radiusKm: json['radius_km'] != null
          ? double.tryParse('${json['radius_km']}') ?? 50.0
          : 50.0,
    );
  }
}
class ArtisanSlotModel {
  final int id;
  final int listingId;
  final String slotDate;
  final String startTime;
  final String endTime;
  final int maxVisitors;
  final int bookedVisitors;
  final int remainingVisitors;
  final bool isOpen;
  final bool hasBookings;

  const ArtisanSlotModel({
    required this.id,
    required this.listingId,
    required this.slotDate,
    required this.startTime,
    required this.endTime,
    required this.maxVisitors,
    required this.bookedVisitors,
    required this.remainingVisitors,
    required this.isOpen,
    this.hasBookings = false,
  });

  factory ArtisanSlotModel.fromJson(Map<String, dynamic> json) {
    return ArtisanSlotModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      listingId: json['listing_id'] is int
          ? json['listing_id'] as int
          : int.tryParse('${json['listing_id']}') ?? 0,
      slotDate: (json['slot_date'] ?? '').toString(),
      startTime: (json['start_time'] ?? '').toString(),
      endTime: (json['end_time'] ?? '').toString(),
      maxVisitors: json['max_visitors'] is int
          ? json['max_visitors'] as int
          : int.tryParse('${json['max_visitors']}') ?? 1,
      bookedVisitors: json['booked_visitors'] is int
          ? json['booked_visitors'] as int
          : int.tryParse('${json['booked_visitors']}') ?? 0,
      remainingVisitors: json['remaining_visitors'] is int
          ? json['remaining_visitors'] as int
          : int.tryParse('${json['remaining_visitors']}') ?? 0,
      isOpen: json['is_open'] == true,
      hasBookings: json['has_bookings'] == true,
    );
  }
}
