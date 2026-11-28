double _parseDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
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

class EcoExperienceImageModel {
  final int id;
  final String imageUrl;
  final String? caption;
  final bool isPrimary;
  final int sortOrder;

  const EcoExperienceImageModel({
    required this.id,
    required this.imageUrl,
    this.caption,
    required this.isPrimary,
    required this.sortOrder,
  });

  factory EcoExperienceImageModel.fromJson(Map<String, dynamic> json) {
    return EcoExperienceImageModel(
      id: _parseInt(json['id']),
      imageUrl: (json['image_url'] ?? '').toString(),
      caption: json['caption']?.toString(),
      isPrimary: _parseBool(json['is_primary']),
      sortOrder: _parseInt(json['sort_order']),
    );
  }
}

class EcoSafetyRuleModel {
  final int id;
  final String ruleType;
  final String title;
  final String description;
  final bool isMandatory;

  const EcoSafetyRuleModel({
    required this.id,
    required this.ruleType,
    required this.title,
    required this.description,
    required this.isMandatory,
  });

  factory EcoSafetyRuleModel.fromJson(Map<String, dynamic> json) {
    return EcoSafetyRuleModel(
      id: _parseInt(json['id']),
      ruleType: (json['rule_type'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      isMandatory: _parseBool(json['is_mandatory'], fallback: true),
    );
  }
}

class EcoExperienceSummaryModel {
  final int id;
  final int providerProfileId;
  final String title;
  final String ecoCategory;
  final String district;
  final String city;
  final double durationHours;
  final String pricingType;
  final double basePrice;
  final String currency;
  final int maxGroupSize;
  final bool hasVerifiedEcoBadge;
  final String? sponsoredTrackingToken;
  final String? providerBusinessName;

  const EcoExperienceSummaryModel({
    required this.id,
    required this.providerProfileId,
    required this.title,
    required this.ecoCategory,
    required this.district,
    required this.city,
    required this.durationHours,
    required this.pricingType,
    required this.basePrice,
    required this.currency,
    required this.maxGroupSize,
    required this.hasVerifiedEcoBadge,
    this.sponsoredTrackingToken,
    this.providerBusinessName,
  });

  factory EcoExperienceSummaryModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    final title = json['title']?.toString().trim() ?? '';
    if (id == null || title.isEmpty) {
      throw const FormatException('Invalid eco experience summary payload.');
    }
    return EcoExperienceSummaryModel(
      id: id,
      providerProfileId: _parseInt(json['provider_profile_id']),
      title: title,
      ecoCategory: (json['eco_category'] ?? '').toString(),
      district: (json['district'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      durationHours: _parseDouble(json['duration_hours']),
      pricingType: (json['pricing_type'] ?? 'per_person').toString(),
      basePrice: _parseDouble(json['base_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      maxGroupSize: _parseInt(json['max_group_size'], fallback: 1),
      hasVerifiedEcoBadge: _parseBool(json['has_verified_eco_badge']),
      sponsoredTrackingToken: json['sponsored_tracking_token']?.toString(),
      providerBusinessName: json['provider_business_name']?.toString(),
    );
  }

  String get displayLocation {
    final parts = <String>[
      if (city.trim().isNotEmpty) city.trim(),
      if (district.trim().isNotEmpty &&
          district.trim().toLowerCase() != city.trim().toLowerCase())
        district.trim(),
    ];
    return parts.isEmpty ? 'Sri Lanka' : parts.join(', ');
  }
}

class EcoExperiencePaginationModel {
  final List<EcoExperienceSummaryModel> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;

  const EcoExperiencePaginationModel({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
  });

  factory EcoExperiencePaginationModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items list in eco response.');
    }
    return EcoExperiencePaginationModel(
      items: rawItems
          .whereType<Map>()
          .map(
            (e) => EcoExperienceSummaryModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      total: _parseInt(json['total'], fallback: rawItems.length),
      page: _parseInt(json['page'], fallback: 1),
      pageSize: _parseInt(json['page_size'], fallback: 12),
      totalPages: _parseInt(json['total_pages'], fallback: 1),
    );
  }

  bool get hasMore => page < totalPages;
}

class EcoExperienceDetailModel {
  final int id;
  final int providerProfileId;
  final String title;
  final String ecoCategory;
  final String? description;
  final String? itinerary;
  final double durationHours;
  final String district;
  final String city;
  final String meetingPoint;
  final String? directionsInfo;
  final String pricingType;
  final double basePrice;
  final String currency;
  final int maxGroupSize;
  final int minParticipants;
  final int? minAge;
  final String environmentalGuidelines;
  final String wildlifeSafetySummary;
  final String? conservationFactualContribution;
  final bool protectedAreaPermitRequired;
  final bool certifiedGuideRequired;
  final String? permitDetails;
  final String? cancellationPolicy;
  final int freeCancellationHours;
  final bool hasVerifiedEcoBadge;
  final String? sponsoredTrackingToken;
  final String? providerBusinessName;
  final String? providerPhone;
  final List<EcoExperienceImageModel> images;
  final List<EcoSafetyRuleModel> safetyRules;

  const EcoExperienceDetailModel({
    required this.id,
    required this.providerProfileId,
    required this.title,
    required this.ecoCategory,
    this.description,
    this.itinerary,
    required this.durationHours,
    required this.district,
    required this.city,
    required this.meetingPoint,
    this.directionsInfo,
    required this.pricingType,
    required this.basePrice,
    required this.currency,
    required this.maxGroupSize,
    required this.minParticipants,
    this.minAge,
    required this.environmentalGuidelines,
    required this.wildlifeSafetySummary,
    this.conservationFactualContribution,
    required this.protectedAreaPermitRequired,
    required this.certifiedGuideRequired,
    this.permitDetails,
    this.cancellationPolicy,
    required this.freeCancellationHours,
    required this.hasVerifiedEcoBadge,
    this.sponsoredTrackingToken,
    this.providerBusinessName,
    this.providerPhone,
    this.images = const [],
    this.safetyRules = const [],
  });

  factory EcoExperienceDetailModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    final title = json['title']?.toString().trim() ?? '';
    if (id == null || title.isEmpty) {
      throw const FormatException('Invalid eco experience detail payload.');
    }

    final rawImages = json['images'];
    final rawRules = json['safety_rules'];

    return EcoExperienceDetailModel(
      id: id,
      providerProfileId: _parseInt(json['provider_profile_id']),
      title: title,
      ecoCategory: (json['eco_category'] ?? '').toString(),
      description: json['description']?.toString(),
      itinerary: json['itinerary']?.toString(),
      durationHours: _parseDouble(json['duration_hours']),
      district: (json['district'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      meetingPoint: (json['meeting_point'] ?? '').toString(),
      directionsInfo: json['directions_info']?.toString(),
      pricingType: (json['pricing_type'] ?? 'per_person').toString(),
      basePrice: _parseDouble(json['base_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      maxGroupSize: _parseInt(json['max_group_size'], fallback: 1),
      minParticipants: _parseInt(json['min_participants'], fallback: 1),
      minAge: _parseNullableInt(json['min_age']),
      environmentalGuidelines:
          (json['environmental_guidelines'] ?? '').toString(),
      wildlifeSafetySummary: (json['wildlife_safety_summary'] ?? '').toString(),
      conservationFactualContribution:
          json['conservation_factual_contribution']?.toString(),
      protectedAreaPermitRequired:
          _parseBool(json['protected_area_permit_required']),
      certifiedGuideRequired: _parseBool(json['certified_guide_required']),
      permitDetails: json['permit_details']?.toString(),
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours:
          _parseInt(json['free_cancellation_hours'], fallback: 24),
      hasVerifiedEcoBadge: _parseBool(json['has_verified_eco_badge']),
      sponsoredTrackingToken: json['sponsored_tracking_token']?.toString(),
      providerBusinessName: json['provider_business_name']?.toString(),
      providerPhone: json['provider_phone']?.toString(),
      images: rawImages is List
          ? rawImages
              .whereType<Map>()
              .map(
                (e) => EcoExperienceImageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : const [],
      safetyRules: rawRules is List
          ? rawRules
              .whereType<Map>()
              .map(
                (e) => EcoSafetyRuleModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : const [],
    );
  }

  String? get primaryImageUrl {
    for (final img in images) {
      if (img.isPrimary && img.imageUrl.trim().isNotEmpty) return img.imageUrl;
    }
    return images.isNotEmpty && images.first.imageUrl.trim().isNotEmpty
        ? images.first.imageUrl
        : null;
  }

  String get displayLocation {
    final parts = <String>[
      if (city.trim().isNotEmpty) city.trim(),
      if (district.trim().isNotEmpty &&
          district.trim().toLowerCase() != city.trim().toLowerCase())
        district.trim(),
    ];
    return parts.isEmpty ? 'Sri Lanka' : parts.join(', ');
  }
}

class EcoSlotModel {
  final int id;
  final int experienceId;
  final String startsAt;
  final String endsAt;
  final int capacity;
  final int availablePlaces;
  final bool isOpen;

  const EcoSlotModel({
    required this.id,
    required this.experienceId,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.availablePlaces,
    required this.isOpen,
  });

  factory EcoSlotModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Invalid eco slot payload.');
    }
    return EcoSlotModel(
      id: id,
      experienceId: _parseInt(json['experience_id']),
      startsAt: (json['starts_at'] ?? '').toString(),
      endsAt: (json['ends_at'] ?? '').toString(),
      capacity: _parseInt(json['capacity']),
      availablePlaces: _parseInt(json['available_places']),
      isOpen: _parseBool(json['is_open'], fallback: true),
    );
  }

  bool get isSelectable => isOpen && availablePlaces > 0;
}

class EcoReservationCreatePayload {
  final int slotId;
  final int participants;
  final bool acceptsSafetyRules;
  final String? sponsoredTrackingToken;
  final List<int>? participantAges;

  const EcoReservationCreatePayload({
    required this.slotId,
    required this.participants,
    this.acceptsSafetyRules = false,
    this.sponsoredTrackingToken,
    this.participantAges,
  });

  Map<String, dynamic> toJson() {
    return {
      'slot_id': slotId,
      'participants': participants,
      'accepts_safety_rules': acceptsSafetyRules,
      if (sponsoredTrackingToken != null &&
          sponsoredTrackingToken!.trim().isNotEmpty)
        'sponsored_tracking_token': sponsoredTrackingToken!.trim(),
      if (participantAges != null && participantAges!.isNotEmpty)
        'participant_ages': participantAges,
    };
  }
}

class EcoReservationModel {
  final int id;
  final String module;
  final String reference;
  final int experienceId;
  final int slotId;
  final int participants;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final double total;
  final String currency;
  final String startsAt;
  final String endsAt;

  const EcoReservationModel({
    required this.id,
    required this.module,
    required this.reference,
    required this.experienceId,
    required this.slotId,
    required this.participants,
    required this.status,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.total,
    required this.currency,
    required this.startsAt,
    required this.endsAt,
  });

  factory EcoReservationModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Invalid eco reservation payload.');
    }
    return EcoReservationModel(
      id: id,
      module: (json['module'] ?? 'eco_experience').toString(),
      reference: (json['reference'] ?? '#$id').toString(),
      experienceId: _parseInt(json['experience_id']),
      slotId: _parseInt(json['slot_id']),
      participants: _parseInt(json['participants'], fallback: 1),
      status: (json['status'] ?? 'requested').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      paymentMethod: (json['payment_method'] ?? 'pay_at_location').toString(),
      total: _parseDouble(json['total']),
      currency: (json['currency'] ?? 'LKR').toString(),
      startsAt: (json['starts_at'] ?? '').toString(),
      endsAt: (json['ends_at'] ?? '').toString(),
    );
  }

  bool get canCancel {
    final s = status.trim().toLowerCase();
    return s != 'cancelled' && s != 'completed' && s != 'rejected';
  }
}
