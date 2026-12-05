import '../../../core/constants/api_constants.dart';

double _parseDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

double? _parseNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

int _parseInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

int? _parseNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

bool _parseBool(dynamic value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  if (value is num) return value != 0;
  return fallback;
}

class GuideCategoryInfoModel {
  final String slug;
  final String name;
  final String examples;

  const GuideCategoryInfoModel({
    required this.slug,
    required this.name,
    required this.examples,
  });

  factory GuideCategoryInfoModel.fromJson(Map<String, dynamic> json) {
    return GuideCategoryInfoModel(
      slug: (json['slug'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      examples: (json['examples'] ?? '').toString(),
    );
  }
}

class TourGuideLanguageModel {
  final String languageCode;
  final String languageName;
  final String proficiencyLevel;
  final bool isPrimary;

  const TourGuideLanguageModel({
    required this.languageCode,
    required this.languageName,
    required this.proficiencyLevel,
    required this.isPrimary,
  });

  factory TourGuideLanguageModel.fromJson(Map<String, dynamic> json) {
    return TourGuideLanguageModel(
      languageCode: (json['language_code'] ?? '').toString(),
      languageName: (json['language_name'] ?? '').toString(),
      proficiencyLevel: (json['proficiency_level'] ?? 'fluent').toString(),
      isPrimary: _parseBool(json['is_primary']),
    );
  }
}

class TourGuideServiceAreaModel {
  final String province;
  final String district;
  final String city;
  final bool isPrimary;

  const TourGuideServiceAreaModel({
    required this.province,
    required this.district,
    required this.city,
    required this.isPrimary,
  });

  factory TourGuideServiceAreaModel.fromJson(Map<String, dynamic> json) {
    return TourGuideServiceAreaModel(
      province: (json['province'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      isPrimary: _parseBool(json['is_primary']),
    );
  }

  String get displayLabel {
    final parts = <String>[
      if (city.trim().isNotEmpty) city.trim(),
      if (district.trim().isNotEmpty) district.trim(),
    ];
    if (parts.isEmpty && province.trim().isNotEmpty) return province.trim();
    return parts.join(', ');
  }
}

class TourGuideImageModel {
  final int id;
  final String imageUrl;
  final String? caption;
  final int displayOrder;
  final bool isProfile;

  const TourGuideImageModel({
    required this.id,
    required this.imageUrl,
    this.caption,
    required this.displayOrder,
    required this.isProfile,
  });

  factory TourGuideImageModel.fromJson(Map<String, dynamic> json) {
    final rawUrl = (json['image_url'] ?? json['url'] ?? '').toString();
    return TourGuideImageModel(
      id: _parseInt(json['id']),
      imageUrl: rawUrl.trim().isNotEmpty
          ? ApiConstants.resolveMediaUrl(rawUrl)
          : '',
      caption: json['caption']?.toString() ?? json['alt_text']?.toString(),
      displayOrder: _parseInt(json['display_order'] ?? json['sort_order']),
      isProfile: _parseBool(json['is_profile']),
    );
  }
}

class TourGuideCredentialBadgeModel {
  final int id;
  final String credentialType;
  final String title;
  final String issuingAuthority;
  final String? expiryDate;
  final bool verified;

  const TourGuideCredentialBadgeModel({
    required this.id,
    required this.credentialType,
    required this.title,
    required this.issuingAuthority,
    this.expiryDate,
    required this.verified,
  });

  factory TourGuideCredentialBadgeModel.fromJson(Map<String, dynamic> json) {
    return TourGuideCredentialBadgeModel(
      id: _parseInt(json['id']),
      credentialType: (json['credential_type'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      issuingAuthority: (json['issuing_authority'] ?? '').toString(),
      expiryDate: json['expiry_date']?.toString(),
      verified: _parseBool(json['verified'], fallback: true),
    );
  }
}

class TourGuidePackageModel {
  final int id;
  final int tourGuideId;
  final String title;
  final String description;
  final String? itinerary;
  final double durationHours;
  final String pricingType;
  final double price;
  final String currency;
  final int maxPeople;
  final String? includedServices;
  final String? excludedServices;
  final String meetingPoint;
  final String? meetingInstructions;
  final String durationCategory;

  const TourGuidePackageModel({
    required this.id,
    required this.tourGuideId,
    required this.title,
    required this.description,
    this.itinerary,
    required this.durationHours,
    required this.pricingType,
    required this.price,
    required this.currency,
    required this.maxPeople,
    this.includedServices,
    this.excludedServices,
    required this.meetingPoint,
    this.meetingInstructions,
    required this.durationCategory,
  });

  factory TourGuidePackageModel.fromJson(Map<String, dynamic> json) {
    return TourGuidePackageModel(
      id: _parseInt(json['id']),
      tourGuideId: _parseInt(json['tour_guide_id']),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      itinerary: json['itinerary']?.toString(),
      durationHours: _parseDouble(json['duration_hours']),
      pricingType: (json['pricing_type'] ?? 'per_person').toString(),
      price: _parseDouble(json['price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      maxPeople: _parseInt(json['max_people'], fallback: 1),
      includedServices: json['included_services']?.toString(),
      excludedServices: json['excluded_services']?.toString(),
      meetingPoint: (json['meeting_point'] ?? '').toString(),
      meetingInstructions: json['meeting_instructions']?.toString(),
      durationCategory: (json['duration_category'] ?? '').toString(),
    );
  }
}

class TourGuideSummaryModel {
  final int id;
  final String businessName;
  final String displayName;
  final String bio;
  final int yearsOfExperience;
  final int? verifiedYearsOfExperience;
  final bool experienceIsVerified;
  final String experienceLabel;
  final String? specialties;
  final List<String> categories;
  final double? hourlyRate;
  final double dailyRate;
  final String currency;
  final String baseCity;
  final String baseDistrict;
  final bool isAvailable;
  final bool isVerified;
  final String verificationStatus;
  final double ratingAverage;
  final int reviewCount;
  final int maxGroupSize;
  final String? primaryImageUrl;
  final List<TourGuideLanguageModel> languages;
  final List<TourGuideServiceAreaModel> serviceAreas;
  final int activePackagesCount;
  final double? minPackagePrice;

  const TourGuideSummaryModel({
    required this.id,
    required this.businessName,
    required this.displayName,
    required this.bio,
    required this.yearsOfExperience,
    this.verifiedYearsOfExperience,
    required this.experienceIsVerified,
    required this.experienceLabel,
    this.specialties,
    this.categories = const [],
    this.hourlyRate,
    required this.dailyRate,
    required this.currency,
    required this.baseCity,
    required this.baseDistrict,
    required this.isAvailable,
    required this.isVerified,
    required this.verificationStatus,
    required this.ratingAverage,
    required this.reviewCount,
    required this.maxGroupSize,
    this.primaryImageUrl,
    this.languages = const [],
    this.serviceAreas = const [],
    required this.activePackagesCount,
    this.minPackagePrice,
  });

  factory TourGuideSummaryModel.fromJson(Map<String, dynamic> json) {
    if (json['listing'] is Map) {
      return _fromMvpJson(json);
    }
    final id = _parseNullableInt(json['id']);
    final displayName = json['display_name']?.toString().trim() ?? '';
    final businessName = json['business_name']?.toString().trim() ?? '';
    if (id == null || (displayName.isEmpty && businessName.isEmpty)) {
      throw const FormatException('Invalid tour guide summary payload.');
    }

    final rawCategories = json['categories'];
    final categories = rawCategories is List
        ? rawCategories.map((e) => e.toString()).toList()
        : const <String>[];

    final rawLangs = json['languages'];
    final languages = rawLangs is List
        ? rawLangs
              .whereType<Map>()
              .map(
                (e) => TourGuideLanguageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideLanguageModel>[];

    final rawAreas = json['service_areas'];
    final serviceAreas = rawAreas is List
        ? rawAreas
              .whereType<Map>()
              .map(
                (e) => TourGuideServiceAreaModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideServiceAreaModel>[];

    return TourGuideSummaryModel(
      id: id,
      businessName: businessName.isNotEmpty ? businessName : displayName,
      displayName: displayName.isNotEmpty ? displayName : businessName,
      bio: (json['bio'] ?? '').toString(),
      yearsOfExperience: _parseInt(json['years_of_experience']),
      verifiedYearsOfExperience: _parseNullableInt(
        json['verified_years_of_experience'],
      ),
      experienceIsVerified: _parseBool(json['experience_is_verified']),
      experienceLabel: (json['experience_label'] ?? '').toString(),
      specialties: json['specialties']?.toString(),
      categories: categories,
      hourlyRate: _parseNullableDouble(json['hourly_rate']),
      dailyRate: _parseDouble(json['daily_rate']),
      currency: (json['currency'] ?? 'LKR').toString(),
      baseCity: (json['base_city'] ?? '').toString(),
      baseDistrict: (json['base_district'] ?? '').toString(),
      isAvailable: _parseBool(json['is_available']),
      isVerified: _parseBool(json['is_verified']),
      verificationStatus: (json['verification_status'] ?? 'unverified')
          .toString(),
      ratingAverage: _parseDouble(json['rating_average']),
      reviewCount: _parseInt(json['review_count']),
      maxGroupSize: _parseInt(json['max_group_size'], fallback: 1),
      primaryImageUrl:
          json['primary_image_url'] != null &&
              json['primary_image_url'].toString().trim().isNotEmpty
          ? ApiConstants.resolveMediaUrl(json['primary_image_url'].toString())
          : null,
      languages: languages,
      serviceAreas: serviceAreas,
      activePackagesCount: _parseInt(json['active_packages_count']),
      minPackagePrice: _parseNullableDouble(json['min_package_price']),
    );
  }

  static TourGuideSummaryModel _fromMvpJson(Map<String, dynamic> json) {
    final listing = Map<String, dynamic>.from(json['listing'] as Map);
    final profile = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : const <String, dynamic>{};

    final id = _parseNullableInt(listing['id']);
    final title = listing['title']?.toString().trim() ?? '';
    final providerName = json['provider_name']?.toString().trim() ?? '';
    if (id == null || (title.isEmpty && providerName.isEmpty)) {
      throw const FormatException('Invalid MVP tour guide summary payload.');
    }

    final rawCategories = profile['categories'];
    final categories = rawCategories is List
        ? rawCategories.map((e) => e.toString()).toList()
        : const <String>[];

    final rawLangs = profile['languages'];
    final languages = rawLangs is List
        ? rawLangs
              .whereType<Map>()
              .map(
                (e) => TourGuideLanguageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideLanguageModel>[];

    final rawAreas = profile['service_areas'];
    final serviceAreas = rawAreas is List
        ? rawAreas
              .whereType<Map>()
              .map(
                (e) => TourGuideServiceAreaModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideServiceAreaModel>[];

    String? primaryImageUrl;
    final rawMedia = listing['media'];
    if (rawMedia is List) {
      for (final item in rawMedia) {
        if (item is Map) {
          final url = (item['image_url'] ?? item['url'])?.toString().trim();
          if (url != null && url.isNotEmpty) {
            primaryImageUrl = ApiConstants.resolveMediaUrl(url);
            break;
          }
        }
      }
    }

    int activePackagesCount = 0;
    double? minPackagePrice;
    int maxGroupSize = 1;
    final rawPkgs = json['packages'];
    if (rawPkgs is List) {
      for (final pkg in rawPkgs) {
        if (pkg is Map) {
          final isActive = pkg['is_active'] != false;
          if (isActive) {
            activePackagesCount++;
            final price = _parseNullableDouble(pkg['price']);
            if (price != null &&
                (minPackagePrice == null || price < minPackagePrice)) {
              minPackagePrice = price;
            }
          }
          final maxPeople = _parseInt(pkg['max_people'], fallback: 1);
          if (maxPeople > maxGroupSize) maxGroupSize = maxPeople;
        }
      }
    }

    final years = _parseInt(profile['years_of_experience']);
    final approval = (listing['approval_status'] ?? 'approved').toString();

    return TourGuideSummaryModel(
      id: id,
      businessName: providerName.isNotEmpty ? providerName : title,
      displayName: title.isNotEmpty ? title : providerName,
      bio: (listing['description'] ?? '').toString(),
      yearsOfExperience: years,
      experienceIsVerified: approval.toLowerCase() == 'approved',
      experienceLabel: years > 0 ? '$years years experience' : '',
      categories: categories,
      dailyRate: _parseDouble(listing['price']),
      currency: (listing['currency'] ?? 'LKR').toString(),
      baseCity: (listing['locality'] ?? '').toString(),
      baseDistrict: (listing['district'] ?? '').toString(),
      isAvailable: listing['is_active'] != false,
      isVerified: approval.toLowerCase() == 'approved',
      verificationStatus: approval,
      ratingAverage: 0.0,
      reviewCount: 0,
      maxGroupSize: maxGroupSize,
      primaryImageUrl: primaryImageUrl,
      languages: languages,
      serviceAreas: serviceAreas,
      activePackagesCount: activePackagesCount,
      minPackagePrice: minPackagePrice,
    );
  }

  String get displayLocation {
    final parts = <String>[
      if (baseCity.trim().isNotEmpty) baseCity.trim(),
      if (baseDistrict.trim().isNotEmpty &&
          baseDistrict.trim().toLowerCase() != baseCity.trim().toLowerCase())
        baseDistrict.trim(),
    ];
    return parts.isEmpty ? 'Sri Lanka' : parts.join(', ');
  }
}

class TourGuideListResponseModel {
  final List<TourGuideSummaryModel> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;
  final int? nextOffset;
  final bool hasMore;

  const TourGuideListResponseModel({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    this.nextOffset,
    required this.hasMore,
  });

  factory TourGuideListResponseModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items list in tour guide response.');
    }
    final nextOffset = _parseNullableInt(json['next_offset']);
    return TourGuideListResponseModel(
      items: rawItems
          .whereType<Map>()
          .map(
            (e) => TourGuideSummaryModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      total: _parseInt(json['total'], fallback: rawItems.length),
      page: _parseInt(json['page'], fallback: 1),
      pageSize: _parseInt(json['page_size'] ?? json['limit'], fallback: 20),
      totalPages: _parseInt(json['total_pages'], fallback: 1),
      nextOffset: nextOffset,
      hasMore: _parseBool(json['has_more']) || nextOffset != null,
    );
  }
}

class TourGuideDetailModel {
  final int id;
  final String businessName;
  final String displayName;
  final String bio;
  final int yearsOfExperience;
  final int? verifiedYearsOfExperience;
  final bool experienceIsVerified;
  final String experienceLabel;
  final String? specialties;
  final List<String> categories;
  final String? licenseType;
  final double? hourlyRate;
  final double dailyRate;
  final String currency;
  final String baseCity;
  final String baseDistrict;
  final bool isAvailable;
  final bool isVerified;
  final String verificationStatus;
  final double ratingAverage;
  final int reviewCount;
  final String? cancellationPolicy;
  final int freeCancellationHours;
  final int maxGroupSize;
  final List<TourGuideImageModel> images;
  final List<TourGuideLanguageModel> languages;
  final List<TourGuideServiceAreaModel> serviceAreas;
  final List<TourGuideCredentialBadgeModel> verifiedCredentials;
  final List<TourGuidePackageModel> packages;

  const TourGuideDetailModel({
    required this.id,
    required this.businessName,
    required this.displayName,
    required this.bio,
    required this.yearsOfExperience,
    this.verifiedYearsOfExperience,
    required this.experienceIsVerified,
    required this.experienceLabel,
    this.specialties,
    this.categories = const [],
    this.licenseType,
    this.hourlyRate,
    required this.dailyRate,
    required this.currency,
    required this.baseCity,
    required this.baseDistrict,
    required this.isAvailable,
    required this.isVerified,
    required this.verificationStatus,
    required this.ratingAverage,
    required this.reviewCount,
    this.cancellationPolicy,
    required this.freeCancellationHours,
    required this.maxGroupSize,
    this.images = const [],
    this.languages = const [],
    this.serviceAreas = const [],
    this.verifiedCredentials = const [],
    this.packages = const [],
  });

  factory TourGuideDetailModel.fromJson(Map<String, dynamic> json) {
    if (json['listing'] is Map) {
      return _fromMvpJson(json);
    }
    final id = _parseNullableInt(json['id']);
    final displayName = json['display_name']?.toString().trim() ?? '';
    final businessName = json['business_name']?.toString().trim() ?? '';
    if (id == null || (displayName.isEmpty && businessName.isEmpty)) {
      throw const FormatException('Invalid tour guide detail payload.');
    }

    final rawCategories = json['categories'];
    final categories = rawCategories is List
        ? rawCategories.map((e) => e.toString()).toList()
        : const <String>[];

    final rawImages = json['images'];
    final images = rawImages is List
        ? rawImages
              .whereType<Map>()
              .map(
                (e) =>
                    TourGuideImageModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <TourGuideImageModel>[];

    final rawLangs = json['languages'];
    final languages = rawLangs is List
        ? rawLangs
              .whereType<Map>()
              .map(
                (e) => TourGuideLanguageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideLanguageModel>[];

    final rawAreas = json['service_areas'];
    final serviceAreas = rawAreas is List
        ? rawAreas
              .whereType<Map>()
              .map(
                (e) => TourGuideServiceAreaModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideServiceAreaModel>[];

    final rawCreds = json['verified_credentials'];
    final verifiedCredentials = rawCreds is List
        ? rawCreds
              .whereType<Map>()
              .map(
                (e) => TourGuideCredentialBadgeModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideCredentialBadgeModel>[];

    final rawPkgs = json['packages'];
    final packages = rawPkgs is List
        ? rawPkgs
              .whereType<Map>()
              .map(
                (e) => TourGuidePackageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuidePackageModel>[];

    return TourGuideDetailModel(
      id: id,
      businessName: businessName.isNotEmpty ? businessName : displayName,
      displayName: displayName.isNotEmpty ? displayName : businessName,
      bio: (json['bio'] ?? '').toString(),
      yearsOfExperience: _parseInt(json['years_of_experience']),
      verifiedYearsOfExperience: _parseNullableInt(
        json['verified_years_of_experience'],
      ),
      experienceIsVerified: _parseBool(json['experience_is_verified']),
      experienceLabel: (json['experience_label'] ?? '').toString(),
      specialties: json['specialties']?.toString(),
      categories: categories,
      licenseType: json['license_type']?.toString(),
      hourlyRate: _parseNullableDouble(json['hourly_rate']),
      dailyRate: _parseDouble(json['daily_rate']),
      currency: (json['currency'] ?? 'LKR').toString(),
      baseCity: (json['base_city'] ?? '').toString(),
      baseDistrict: (json['base_district'] ?? '').toString(),
      isAvailable: _parseBool(json['is_available']),
      isVerified: _parseBool(json['is_verified']),
      verificationStatus: (json['verification_status'] ?? 'unverified')
          .toString(),
      ratingAverage: _parseDouble(json['rating_average']),
      reviewCount: _parseInt(json['review_count']),
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours: _parseInt(
        json['free_cancellation_hours'],
        fallback: 24,
      ),
      maxGroupSize: _parseInt(json['max_group_size'], fallback: 1),
      images: images,
      languages: languages,
      serviceAreas: serviceAreas,
      verifiedCredentials: verifiedCredentials,
      packages: packages,
    );
  }

  static TourGuideDetailModel _fromMvpJson(Map<String, dynamic> json) {
    final listing = Map<String, dynamic>.from(json['listing'] as Map);
    final profile = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : const <String, dynamic>{};

    final id = _parseNullableInt(listing['id']);
    final title = listing['title']?.toString().trim() ?? '';
    final providerName = json['provider_name']?.toString().trim() ?? '';
    if (id == null || (title.isEmpty && providerName.isEmpty)) {
      throw const FormatException('Invalid MVP tour guide detail payload.');
    }

    final rawCategories = profile['categories'];
    final categories = rawCategories is List
        ? rawCategories.map((e) => e.toString()).toList()
        : const <String>[];

    final rawMedia = listing['media'];
    final images = <TourGuideImageModel>[];
    if (rawMedia is List) {
      for (int i = 0; i < rawMedia.length; i++) {
        final item = rawMedia[i];
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          images.add(
            TourGuideImageModel.fromJson({
              ...map,
              'is_profile': map['is_profile'] ?? (i == 0),
            }),
          );
        }
      }
    }

    final rawLangs = profile['languages'];
    final languages = rawLangs is List
        ? rawLangs
              .whereType<Map>()
              .map(
                (e) => TourGuideLanguageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideLanguageModel>[];

    final rawAreas = profile['service_areas'];
    final serviceAreas = rawAreas is List
        ? rawAreas
              .whereType<Map>()
              .map(
                (e) => TourGuideServiceAreaModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideServiceAreaModel>[];

    final rawPkgs = json['packages'];
    final packages = rawPkgs is List
        ? rawPkgs
              .whereType<Map>()
              .map(
                (e) => TourGuidePackageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuidePackageModel>[];

    int maxGroupSize = 1;
    for (final p in packages) {
      if (p.maxPeople > maxGroupSize) maxGroupSize = p.maxPeople;
    }

    final years = _parseInt(profile['years_of_experience']);
    final approval = (listing['approval_status'] ?? 'approved').toString();

    return TourGuideDetailModel(
      id: id,
      businessName: providerName.isNotEmpty ? providerName : title,
      displayName: title.isNotEmpty ? title : providerName,
      bio: (listing['description'] ?? '').toString(),
      yearsOfExperience: years,
      experienceIsVerified: approval.toLowerCase() == 'approved',
      experienceLabel: years > 0 ? '$years years experience' : '',
      categories: categories,
      dailyRate: _parseDouble(listing['price']),
      currency: (listing['currency'] ?? 'LKR').toString(),
      baseCity: (listing['locality'] ?? '').toString(),
      baseDistrict: (listing['district'] ?? '').toString(),
      isAvailable: listing['is_active'] != false,
      isVerified: approval.toLowerCase() == 'approved',
      verificationStatus: approval,
      ratingAverage: 0.0,
      reviewCount: 0,
      cancellationPolicy: profile['cancellation_policy']?.toString(),
      freeCancellationHours: 24,
      maxGroupSize: maxGroupSize,
      images: images,
      languages: languages,
      serviceAreas: serviceAreas,
      packages: packages,
    );
  }

  String? get primaryImageUrl {
    for (final img in images) {
      if (img.isProfile && img.imageUrl.trim().isNotEmpty) return img.imageUrl;
    }
    return images.isNotEmpty && images.first.imageUrl.trim().isNotEmpty
        ? images.first.imageUrl
        : null;
  }

  String get displayLocation {
    final parts = <String>[
      if (baseCity.trim().isNotEmpty) baseCity.trim(),
      if (baseDistrict.trim().isNotEmpty &&
          baseDistrict.trim().toLowerCase() != baseCity.trim().toLowerCase())
        baseDistrict.trim(),
    ];
    return parts.isEmpty ? 'Sri Lanka' : parts.join(', ');
  }
}

class TourGuideAvailabilityDayModel {
  final String date;
  final String status;
  final bool isBookable;

  const TourGuideAvailabilityDayModel({
    required this.date,
    required this.status,
    required this.isBookable,
  });

  factory TourGuideAvailabilityDayModel.fromJson(Map<String, dynamic> json) {
    return TourGuideAvailabilityDayModel(
      date: (json['date'] ?? '').toString(),
      status: (json['status'] ?? 'unavailable').toString(),
      isBookable: _parseBool(json['is_bookable']),
    );
  }
}

class TourGuideAvailabilityCalendarModel {
  final int tourGuideId;
  final String dateFrom;
  final String dateTo;
  final bool guideIsAvailable;
  final List<TourGuideAvailabilityDayModel> days;

  const TourGuideAvailabilityCalendarModel({
    required this.tourGuideId,
    required this.dateFrom,
    required this.dateTo,
    required this.guideIsAvailable,
    this.days = const [],
  });

  factory TourGuideAvailabilityCalendarModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawDays = json['days'];
    final days = rawDays is List
        ? rawDays
              .whereType<Map>()
              .map(
                (e) => TourGuideAvailabilityDayModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <TourGuideAvailabilityDayModel>[];

    return TourGuideAvailabilityCalendarModel(
      tourGuideId: _parseInt(json['tour_guide_id']),
      dateFrom: (json['date_from'] ?? '').toString(),
      dateTo: (json['date_to'] ?? '').toString(),
      guideIsAvailable: _parseBool(json['guide_is_available']),
      days: days,
    );
  }
}

class TourGuidePricePreviewRequestPayload {
  final int? packageId;
  final String rateType;
  final int numberOfPeople;
  final double? durationHours;
  final int? durationDays;
  final String? bookingDate;
  final String? startTime;

  const TourGuidePricePreviewRequestPayload({
    this.packageId,
    required this.rateType,
    required this.numberOfPeople,
    this.durationHours,
    this.durationDays,
    this.bookingDate,
    this.startTime,
  });

  Map<String, dynamic> toJson() {
    return {
      if (rateType == 'package' && packageId != null) 'package_id': packageId,
      'rate_type': rateType,
      'number_of_people': numberOfPeople,
      if (rateType == 'hourly' && durationHours != null)
        'duration_hours': durationHours,
      if (rateType == 'daily' && durationDays != null)
        'duration_days': durationDays,
      if (bookingDate != null && bookingDate!.trim().isNotEmpty)
        'booking_date': bookingDate!.trim(),
      if (startTime != null && startTime!.trim().isNotEmpty)
        'start_time': startTime!.trim(),
    };
  }
}

class TourGuidePricePreviewModel {
  final int tourGuideId;
  final int? packageId;
  final String? packageTitle;
  final String rateType;
  final String pricingType;
  final double unitPrice;
  final String quantityDescription;
  final int numberOfPeople;
  final int maxGroupSize;
  final double durationHours;
  final String durationCategory;
  final double subtotal;
  final double totalPrice;
  final String currency;
  final bool? isAvailableForRequestedWindow;
  final String? availabilityNote;
  final String? cancellationPolicy;
  final int freeCancellationHours;

  const TourGuidePricePreviewModel({
    required this.tourGuideId,
    this.packageId,
    this.packageTitle,
    required this.rateType,
    required this.pricingType,
    required this.unitPrice,
    required this.quantityDescription,
    required this.numberOfPeople,
    required this.maxGroupSize,
    required this.durationHours,
    required this.durationCategory,
    required this.subtotal,
    required this.totalPrice,
    required this.currency,
    this.isAvailableForRequestedWindow,
    this.availabilityNote,
    this.cancellationPolicy,
    required this.freeCancellationHours,
  });

  factory TourGuidePricePreviewModel.fromJson(Map<String, dynamic> json) {
    return TourGuidePricePreviewModel(
      tourGuideId: _parseInt(json['tour_guide_id']),
      packageId: _parseNullableInt(json['package_id']),
      packageTitle: json['package_title']?.toString(),
      rateType: (json['rate_type'] ?? 'daily').toString(),
      pricingType: (json['pricing_type'] ?? '').toString(),
      unitPrice: _parseDouble(json['unit_price']),
      quantityDescription: (json['quantity_description'] ?? '').toString(),
      numberOfPeople: _parseInt(json['number_of_people'], fallback: 1),
      maxGroupSize: _parseInt(json['max_group_size'], fallback: 1),
      durationHours: _parseDouble(json['duration_hours']),
      durationCategory: (json['duration_category'] ?? '').toString(),
      subtotal: _parseDouble(json['subtotal']),
      totalPrice: _parseDouble(json['total_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      isAvailableForRequestedWindow:
          json['is_available_for_requested_window'] is bool
          ? json['is_available_for_requested_window'] as bool
          : null,
      availabilityNote: json['availability_note']?.toString(),
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours: _parseInt(
        json['free_cancellation_hours'],
        fallback: 24,
      ),
    );
  }
}

class TourGuideContactModel {
  final int tourGuideId;
  final String businessName;
  final String displayName;
  final bool isAuthenticatedView;
  final bool requiresAuthenticationForDirectContact;
  final String phone;
  final String? secondaryPhone;
  final List<String> availableChannels;
  final String privacyNote;

  const TourGuideContactModel({
    required this.tourGuideId,
    required this.businessName,
    required this.displayName,
    required this.isAuthenticatedView,
    required this.requiresAuthenticationForDirectContact,
    required this.phone,
    this.secondaryPhone,
    this.availableChannels = const [],
    required this.privacyNote,
  });

  factory TourGuideContactModel.fromJson(Map<String, dynamic> json) {
    final rawChannels = json['available_channels'];
    return TourGuideContactModel(
      tourGuideId: _parseInt(json['tour_guide_id']),
      businessName: (json['business_name'] ?? '').toString(),
      displayName: (json['display_name'] ?? '').toString(),
      isAuthenticatedView: _parseBool(json['is_authenticated_view']),
      requiresAuthenticationForDirectContact: _parseBool(
        json['requires_authentication_for_direct_contact'],
      ),
      phone: (json['phone'] ?? '').toString(),
      secondaryPhone: json['secondary_phone']?.toString(),
      availableChannels: rawChannels is List
          ? rawChannels.map((e) => e.toString()).toList()
          : const [],
      privacyNote: (json['privacy_note'] ?? '').toString(),
    );
  }
}

class TourGuideBookingCreatePayload {
  final int? packageId;
  final String rateType;
  final String bookingDate;
  final String startTime;
  final double? durationHours;
  final int? durationDays;
  final int numberOfPeople;
  final String? pickupLocation;
  final String? specialRequests;
  final String paymentMethod;

  const TourGuideBookingCreatePayload({
    this.packageId,
    required this.rateType,
    required this.bookingDate,
    this.startTime = '08:00:00',
    this.durationHours,
    this.durationDays,
    required this.numberOfPeople,
    this.pickupLocation,
    this.specialRequests,
    this.paymentMethod = 'pay_at_location',
  });

  Map<String, dynamic> toJson() {
    return {
      if (rateType == 'package' && packageId != null) 'package_id': packageId,
      'rate_type': rateType,
      'booking_date': bookingDate,
      'start_time': startTime,
      if (rateType == 'hourly' && durationHours != null)
        'duration_hours': durationHours,
      if (rateType == 'daily' && durationDays != null)
        'duration_days': durationDays,
      'number_of_people': numberOfPeople,
      if (pickupLocation != null && pickupLocation!.trim().isNotEmpty)
        'pickup_location': pickupLocation!.trim(),
      if (specialRequests != null && specialRequests!.trim().isNotEmpty)
        'special_requests': specialRequests!.trim(),
      'payment_method': paymentMethod,
    };
  }
}

class TourGuideBookingModel {
  final int id;
  final String? bookingReference;
  final int tourGuideId;
  final String guideBusinessName;
  final String guideDisplayName;
  final String guideBaseCity;
  final String guideBaseDistrict;
  final int? packageId;
  final String? packageTitle;
  final String bookingDate;
  final String startDatetime;
  final String endDatetime;
  final int numberOfPeople;
  final String? pickupLocation;
  final String? specialRequests;
  final double totalPrice;
  final String currency;
  final String bookingStatus;
  final String paymentMethod;
  final String paymentStatus;
  final String? cancellationPolicySnapshot;
  final int freeCancellationHoursSnapshot;
  final String? cancellationReason;

  const TourGuideBookingModel({
    required this.id,
    this.bookingReference,
    required this.tourGuideId,
    required this.guideBusinessName,
    required this.guideDisplayName,
    required this.guideBaseCity,
    required this.guideBaseDistrict,
    this.packageId,
    this.packageTitle,
    required this.bookingDate,
    required this.startDatetime,
    required this.endDatetime,
    required this.numberOfPeople,
    this.pickupLocation,
    this.specialRequests,
    required this.totalPrice,
    required this.currency,
    required this.bookingStatus,
    required this.paymentMethod,
    required this.paymentStatus,
    this.cancellationPolicySnapshot,
    required this.freeCancellationHoursSnapshot,
    this.cancellationReason,
  });

  factory TourGuideBookingModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Invalid tour guide booking payload.');
    }
    return TourGuideBookingModel(
      id: id,
      bookingReference: json['booking_reference']?.toString(),
      tourGuideId: _parseInt(json['tour_guide_id']),
      guideBusinessName: (json['guide_business_name'] ?? '').toString(),
      guideDisplayName: (json['guide_display_name'] ?? '').toString(),
      guideBaseCity: (json['guide_base_city'] ?? '').toString(),
      guideBaseDistrict: (json['guide_base_district'] ?? '').toString(),
      packageId: _parseNullableInt(json['package_id']),
      packageTitle: json['package_title']?.toString(),
      bookingDate: (json['booking_date'] ?? '').toString(),
      startDatetime: (json['start_datetime'] ?? '').toString(),
      endDatetime: (json['end_datetime'] ?? '').toString(),
      numberOfPeople: _parseInt(json['number_of_people'], fallback: 1),
      pickupLocation: json['pickup_location']?.toString(),
      specialRequests: json['special_requests']?.toString(),
      totalPrice: _parseDouble(json['total_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      bookingStatus: (json['booking_status'] ?? 'pending').toString(),
      paymentMethod: (json['payment_method'] ?? 'pay_at_location').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      cancellationPolicySnapshot: json['cancellation_policy_snapshot']
          ?.toString(),
      freeCancellationHoursSnapshot: _parseInt(
        json['free_cancellation_hours_snapshot'],
        fallback: 24,
      ),
      cancellationReason: json['cancellation_reason']?.toString(),
    );
  }

  bool get canCancel {
    final normalized = bookingStatus.trim().toLowerCase();
    return normalized == 'pending' || normalized == 'confirmed';
  }
}

class TourGuideBookingListResponseModel {
  final List<TourGuideBookingModel> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;
  final bool hasMore;

  const TourGuideBookingListResponseModel({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    required this.hasMore,
  });

  factory TourGuideBookingListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException(
        'Missing items list in tour guide booking response.',
      );
    }
    return TourGuideBookingListResponseModel(
      items: rawItems
          .whereType<Map>()
          .map(
            (e) => TourGuideBookingModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
      total: _parseInt(json['total'], fallback: rawItems.length),
      page: _parseInt(json['page'], fallback: 1),
      pageSize: _parseInt(json['page_size'], fallback: 20),
      totalPages: _parseInt(json['total_pages'], fallback: 1),
      hasMore: _parseBool(json['has_more']),
    );
  }
}
