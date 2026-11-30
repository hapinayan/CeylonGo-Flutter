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

class RentalLocationModel {
  final int id;
  final int providerId;
  final String locationName;
  final String? address;
  final String? city;
  final String district;

  const RentalLocationModel({
    required this.id,
    required this.providerId,
    required this.locationName,
    this.address,
    this.city,
    required this.district,
  });

  factory RentalLocationModel.fromJson(Map<String, dynamic> json) {
    return RentalLocationModel(
      id: _parseInt(json['id']),
      providerId: _parseInt(json['provider_id']),
      locationName: (json['location_name'] ?? '').toString(),
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      district: (json['district'] ?? '').toString(),
    );
  }

  String get displayLabel {
    final parts = <String>[
      if (locationName.trim().isNotEmpty) locationName.trim(),
      if (city != null && city!.trim().isNotEmpty) city!.trim(),
      if (district.trim().isNotEmpty) district.trim(),
    ];
    return parts.isEmpty ? 'Pickup Hub' : parts.join(', ');
  }
}

class RentalVehicleImageModel {
  final int id;
  final int vehicleId;
  final String imageUrl;
  final String? caption;
  final int displayOrder;
  final bool isPrimary;

  const RentalVehicleImageModel({
    required this.id,
    required this.vehicleId,
    required this.imageUrl,
    this.caption,
    required this.displayOrder,
    required this.isPrimary,
  });

  factory RentalVehicleImageModel.fromJson(Map<String, dynamic> json) {
    return RentalVehicleImageModel(
      id: _parseInt(json['id']),
      vehicleId: _parseInt(json['vehicle_id']),
      imageUrl: (json['image_url'] ?? '').toString(),
      caption: json['caption']?.toString(),
      displayOrder: _parseInt(json['display_order']),
      isPrimary: _parseBool(json['is_primary']),
    );
  }
}

class RentalRatePlanModel {
  final int id;
  final int vehicleId;
  final String planName;
  final String durationType;
  final double rate;
  final String currency;
  final int? includedKmPerDay;
  final double? extraKmCharge;
  final bool isActive;

  const RentalRatePlanModel({
    required this.id,
    required this.vehicleId,
    required this.planName,
    required this.durationType,
    required this.rate,
    required this.currency,
    this.includedKmPerDay,
    this.extraKmCharge,
    required this.isActive,
  });

  factory RentalRatePlanModel.fromJson(Map<String, dynamic> json) {
    return RentalRatePlanModel(
      id: _parseInt(json['id']),
      vehicleId: _parseInt(json['vehicle_id']),
      planName: (json['plan_name'] ?? '').toString(),
      durationType: (json['duration_type'] ?? 'daily').toString(),
      rate: _parseDouble(json['rate']),
      currency: (json['currency'] ?? 'LKR').toString(),
      includedKmPerDay: _parseNullableInt(json['included_km_per_day']),
      extraKmCharge: _parseNullableDouble(json['extra_km_charge']),
      isActive: _parseBool(json['is_active'], fallback: true),
    );
  }
}

class RentalInsuranceSummaryModel {
  final bool isInsured;
  final String insuranceStatus;
  final String? policyNumberMasked;
  final String? expiryDate;
  final String? insuranceProvider;

  const RentalInsuranceSummaryModel({
    required this.isInsured,
    required this.insuranceStatus,
    this.policyNumberMasked,
    this.expiryDate,
    this.insuranceProvider,
  });

  factory RentalInsuranceSummaryModel.fromJson(Map<String, dynamic> json) {
    return RentalInsuranceSummaryModel(
      isInsured: _parseBool(json['is_insured']),
      insuranceStatus: (json['insurance_status'] ?? 'not_provided').toString(),
      policyNumberMasked: json['policy_number_masked']?.toString(),
      expiryDate: json['expiry_date']?.toString(),
      insuranceProvider: json['insurance_provider']?.toString(),
    );
  }
}

class RentalHelmetInfoModel {
  final bool helmetProvided;
  final int? helmetCount;
  final bool requiresHelmet;
  final String? notes;

  const RentalHelmetInfoModel({
    required this.helmetProvided,
    this.helmetCount,
    required this.requiresHelmet,
    this.notes,
  });

  factory RentalHelmetInfoModel.fromJson(Map<String, dynamic> json) {
    return RentalHelmetInfoModel(
      helmetProvided: _parseBool(json['helmet_provided']),
      helmetCount: _parseNullableInt(json['helmet_count']),
      requiresHelmet: _parseBool(json['requires_helmet']),
      notes: json['notes']?.toString(),
    );
  }
}

class RentalVehicleSummaryModel {
  final int id;
  final int providerId;
  final String? providerBusinessName;
  final bool isProviderVerified;
  final String vehicleType;
  final String vehicleName;
  final String? description;
  final double pricePerDay;
  final String currency;
  final String status;
  final int? modelYear;
  final int seatingCapacity;
  final String transmission;
  final String fuelType;
  final String? district;
  final String? city;
  final int? locationId;
  final String? locationName;
  final String? primaryImageUrl;
  final String? cancellationPolicy;
  final int freeCancellationHours;
  final double? securityDeposit;
  final bool isInsured;
  final String? insuranceStatus;
  final String fuelPolicy;

  const RentalVehicleSummaryModel({
    required this.id,
    required this.providerId,
    this.providerBusinessName,
    required this.isProviderVerified,
    required this.vehicleType,
    required this.vehicleName,
    this.description,
    required this.pricePerDay,
    required this.currency,
    required this.status,
    this.modelYear,
    required this.seatingCapacity,
    required this.transmission,
    required this.fuelType,
    this.district,
    this.city,
    this.locationId,
    this.locationName,
    this.primaryImageUrl,
    this.cancellationPolicy,
    required this.freeCancellationHours,
    this.securityDeposit,
    required this.isInsured,
    this.insuranceStatus,
    required this.fuelPolicy,
  });

  factory RentalVehicleSummaryModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    final name = json['vehicle_name']?.toString().trim() ?? '';
    if (id == null || name.isEmpty) {
      throw const FormatException('Invalid rental vehicle summary payload.');
    }

    return RentalVehicleSummaryModel(
      id: id,
      providerId: _parseInt(json['provider_id']),
      providerBusinessName: json['provider_business_name']?.toString(),
      isProviderVerified: _parseBool(json['is_provider_verified']),
      vehicleType: (json['vehicle_type'] ?? 'bike').toString(),
      vehicleName: name,
      description: json['description']?.toString(),
      pricePerDay: _parseDouble(json['price_per_day']),
      currency: (json['currency'] ?? 'LKR').toString(),
      status: (json['status'] ?? 'available').toString(),
      modelYear: _parseNullableInt(json['model_year']),
      seatingCapacity: _parseInt(json['seating_capacity'], fallback: 2),
      transmission: (json['transmission'] ?? 'manual').toString(),
      fuelType: (json['fuel_type'] ?? 'petrol').toString(),
      district: json['district']?.toString(),
      city: json['city']?.toString(),
      locationId: _parseNullableInt(json['location_id']),
      locationName: json['location_name']?.toString(),
      primaryImageUrl: json['primary_image_url']?.toString(),
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours:
          _parseInt(json['free_cancellation_hours'], fallback: 24),
      securityDeposit: _parseNullableDouble(json['security_deposit']),
      isInsured: _parseBool(json['is_insured']),
      insuranceStatus: json['insurance_status']?.toString(),
      fuelPolicy: (json['fuel_policy'] ?? 'same_to_same').toString(),
    );
  }

  bool get isAvailable => status.trim().toLowerCase() == 'available';

  String get displayTypeLabel {
    switch (vehicleType.trim().toLowerCase()) {
      case 'tuk_tuk':
        return 'Tuk-Tuk';
      case 'bicycle':
        return 'Bicycle';
      case 'bike':
      default:
        return 'Bike / Scooter';
    }
  }

  String get displayLocation {
    final parts = <String>[
      if (city != null && city!.trim().isNotEmpty) city!.trim(),
      if (district != null &&
          district!.trim().isNotEmpty &&
          district!.trim().toLowerCase() != (city ?? '').trim().toLowerCase())
        district!.trim(),
    ];
    if (parts.isEmpty && locationName != null && locationName!.trim().isNotEmpty) {
      return locationName!.trim();
    }
    return parts.isEmpty ? 'Sri Lanka' : parts.join(', ');
  }
}

class RentalVehicleListResponseModel {
  final int total;
  final int page;
  final int limit;
  final int pages;
  final List<RentalVehicleSummaryModel> items;

  const RentalVehicleListResponseModel({
    required this.total,
    required this.page,
    required this.limit,
    required this.pages,
    required this.items,
  });

  factory RentalVehicleListResponseModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items list in rental vehicles response.');
    }
    return RentalVehicleListResponseModel(
      total: _parseInt(json['total'], fallback: rawItems.length),
      page: _parseInt(json['page'], fallback: 1),
      limit: _parseInt(json['limit'], fallback: 20),
      pages: _parseInt(json['pages'], fallback: 1),
      items: rawItems
          .whereType<Map>()
          .map(
            (e) => RentalVehicleSummaryModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
    );
  }

  bool get hasMore => page < pages;
}

class RentalVehicleDetailModel {
  final int id;
  final int providerId;
  final String? providerBusinessName;
  final bool isProviderVerified;
  final String vehicleType;
  final String vehicleName;
  final String? description;
  final double pricePerDay;
  final String currency;
  final String status;
  final int? modelYear;
  final int seatingCapacity;
  final String transmission;
  final String fuelType;
  final String? district;
  final String? city;
  final int? locationId;
  final RentalLocationModel? location;
  final String? cancellationPolicy;
  final int freeCancellationHours;
  final double securityDeposit;
  final String securityDepositTerms;
  final RentalInsuranceSummaryModel? insurance;
  final String fuelPolicy;
  final RentalHelmetInfoModel? helmets;
  final String? primaryImageUrl;
  final List<RentalVehicleImageModel> images;
  final List<RentalRatePlanModel> ratePlans;

  const RentalVehicleDetailModel({
    required this.id,
    required this.providerId,
    this.providerBusinessName,
    required this.isProviderVerified,
    required this.vehicleType,
    required this.vehicleName,
    this.description,
    required this.pricePerDay,
    required this.currency,
    required this.status,
    this.modelYear,
    required this.seatingCapacity,
    required this.transmission,
    required this.fuelType,
    this.district,
    this.city,
    this.locationId,
    this.location,
    this.cancellationPolicy,
    required this.freeCancellationHours,
    required this.securityDeposit,
    required this.securityDepositTerms,
    this.insurance,
    required this.fuelPolicy,
    this.helmets,
    this.primaryImageUrl,
    this.images = const [],
    this.ratePlans = const [],
  });

  factory RentalVehicleDetailModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    final name = json['vehicle_name']?.toString().trim() ?? '';
    if (id == null || name.isEmpty) {
      throw const FormatException('Invalid rental vehicle detail payload.');
    }

    final rawLoc = json['location'];
    final rawIns = json['insurance'];
    final rawHelmets = json['helmets'];
    final rawImages = json['images'];
    final rawPlans = json['rate_plans'];

    return RentalVehicleDetailModel(
      id: id,
      providerId: _parseInt(json['provider_id']),
      providerBusinessName: json['provider_business_name']?.toString(),
      isProviderVerified: _parseBool(json['is_provider_verified']),
      vehicleType: (json['vehicle_type'] ?? 'bike').toString(),
      vehicleName: name,
      description: json['description']?.toString(),
      pricePerDay: _parseDouble(json['price_per_day']),
      currency: (json['currency'] ?? 'LKR').toString(),
      status: (json['status'] ?? 'available').toString(),
      modelYear: _parseNullableInt(json['model_year']),
      seatingCapacity: _parseInt(json['seating_capacity'], fallback: 2),
      transmission: (json['transmission'] ?? 'manual').toString(),
      fuelType: (json['fuel_type'] ?? 'petrol').toString(),
      district: json['district']?.toString(),
      city: json['city']?.toString(),
      locationId: _parseNullableInt(json['location_id']),
      location: rawLoc is Map
          ? RentalLocationModel.fromJson(Map<String, dynamic>.from(rawLoc))
          : null,
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours:
          _parseInt(json['free_cancellation_hours'], fallback: 24),
      securityDeposit: _parseDouble(json['security_deposit']),
      securityDepositTerms: (json['security_deposit_terms'] ??
              'Refundable security deposit collected at vehicle pickup.')
          .toString(),
      insurance: rawIns is Map
          ? RentalInsuranceSummaryModel.fromJson(
              Map<String, dynamic>.from(rawIns),
            )
          : null,
      fuelPolicy: (json['fuel_policy'] ?? 'same_to_same').toString(),
      helmets: rawHelmets is Map
          ? RentalHelmetInfoModel.fromJson(
              Map<String, dynamic>.from(rawHelmets),
            )
          : null,
      primaryImageUrl: json['primary_image_url']?.toString(),
      images: rawImages is List
          ? rawImages
              .whereType<Map>()
              .map(
                (e) => RentalVehicleImageModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : const [],
      ratePlans: rawPlans is List
          ? rawPlans
              .whereType<Map>()
              .map(
                (e) => RentalRatePlanModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : const [],
    );
  }

  bool get isAvailable => status.trim().toLowerCase() == 'available';

  String? get coverImageUrl {
    if (primaryImageUrl != null && primaryImageUrl!.trim().isNotEmpty) {
      return primaryImageUrl;
    }
    for (final img in images) {
      if (img.isPrimary && img.imageUrl.trim().isNotEmpty) return img.imageUrl;
    }
    return images.isNotEmpty && images.first.imageUrl.trim().isNotEmpty
        ? images.first.imageUrl
        : null;
  }

  String get displayTypeLabel {
    switch (vehicleType.trim().toLowerCase()) {
      case 'tuk_tuk':
        return 'Tuk-Tuk';
      case 'bicycle':
        return 'Bicycle';
      case 'bike':
      default:
        return 'Bike / Scooter';
    }
  }

  String get displayLocation {
    final parts = <String>[
      if (city != null && city!.trim().isNotEmpty) city!.trim(),
      if (district != null &&
          district!.trim().isNotEmpty &&
          district!.trim().toLowerCase() != (city ?? '').trim().toLowerCase())
        district!.trim(),
    ];
    if (parts.isEmpty && location != null) {
      return location!.displayLabel;
    }
    return parts.isEmpty ? 'Sri Lanka' : parts.join(', ');
  }
}

class RentalDateValidationModel {
  final int vehicleId;
  final bool isValid;
  final double durationHours;
  final int durationDays;
  final String collisionType;
  final String? errorMessage;

  const RentalDateValidationModel({
    required this.vehicleId,
    required this.isValid,
    required this.durationHours,
    required this.durationDays,
    required this.collisionType,
    this.errorMessage,
  });

  factory RentalDateValidationModel.fromJson(Map<String, dynamic> json) {
    return RentalDateValidationModel(
      vehicleId: _parseInt(json['vehicle_id']),
      isValid: _parseBool(json['is_valid']),
      durationHours: _parseDouble(json['duration_hours']),
      durationDays: _parseInt(json['duration_days'], fallback: 1),
      collisionType: (json['collision_type'] ?? 'none').toString(),
      errorMessage: json['error_message']?.toString(),
    );
  }
}

class RentalQuoteModel {
  final int vehicleId;
  final double durationHours;
  final int durationDays;
  final String selectedPlanName;
  final String durationType;
  final double rate;
  final double basePrice;
  final double totalPrice;
  final String currency;
  final int? includedKm;
  final double? extraKmCharge;
  final double? securityDeposit;
  final String? cancellationPolicy;
  final int freeCancellationHours;
  final bool isInsured;
  final String? insuranceStatus;
  final String fuelPolicy;

  const RentalQuoteModel({
    required this.vehicleId,
    required this.durationHours,
    required this.durationDays,
    required this.selectedPlanName,
    required this.durationType,
    required this.rate,
    required this.basePrice,
    required this.totalPrice,
    required this.currency,
    this.includedKm,
    this.extraKmCharge,
    this.securityDeposit,
    this.cancellationPolicy,
    required this.freeCancellationHours,
    required this.isInsured,
    this.insuranceStatus,
    required this.fuelPolicy,
  });

  factory RentalQuoteModel.fromJson(Map<String, dynamic> json) {
    return RentalQuoteModel(
      vehicleId: _parseInt(json['vehicle_id']),
      durationHours: _parseDouble(json['duration_hours']),
      durationDays: _parseInt(json['duration_days'], fallback: 1),
      selectedPlanName: (json['selected_plan_name'] ?? 'Daily Rate').toString(),
      durationType: (json['duration_type'] ?? 'daily').toString(),
      rate: _parseDouble(json['rate']),
      basePrice: _parseDouble(json['base_price']),
      totalPrice: _parseDouble(json['total_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      includedKm: _parseNullableInt(json['included_km']),
      extraKmCharge: _parseNullableDouble(json['extra_km_charge']),
      securityDeposit: _parseNullableDouble(json['security_deposit']),
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours:
          _parseInt(json['free_cancellation_hours'], fallback: 24),
      isInsured: _parseBool(json['is_insured']),
      insuranceStatus: json['insurance_status']?.toString(),
      fuelPolicy: (json['fuel_policy'] ?? 'same_to_same').toString(),
    );
  }
}

class RentalProviderContactModel {
  final int providerId;
  final String businessName;
  final String phone;
  final String? secondaryPhone;
  final String district;
  final String? city;
  final bool isVerified;

  const RentalProviderContactModel({
    required this.providerId,
    required this.businessName,
    required this.phone,
    this.secondaryPhone,
    required this.district,
    this.city,
    required this.isVerified,
  });

  factory RentalProviderContactModel.fromJson(Map<String, dynamic> json) {
    return RentalProviderContactModel(
      providerId: _parseInt(json['provider_id']),
      businessName: (json['business_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      secondaryPhone: json['secondary_phone']?.toString(),
      district: (json['district'] ?? '').toString(),
      city: json['city']?.toString(),
      isVerified: _parseBool(json['is_verified']),
    );
  }
}

class RentalBookingCreatePayload {
  final int vehicleId;
  final String pickupAtIso;
  final String returnAtIso;
  final int? pickupLocationId;
  final int? returnLocationId;
  final String paymentMethod;
  final bool selfDriveAgreementAccepted;
  final int? passengerCount;

  const RentalBookingCreatePayload({
    required this.vehicleId,
    required this.pickupAtIso,
    required this.returnAtIso,
    this.pickupLocationId,
    this.returnLocationId,
    this.paymentMethod = 'pay_at_location',
    this.selfDriveAgreementAccepted = false,
    this.passengerCount,
  });

  Map<String, dynamic> toJson() {
    return {
      'vehicle_id': vehicleId,
      'pickup_at': pickupAtIso,
      'return_at': returnAtIso,
      if (pickupLocationId != null) 'pickup_location_id': pickupLocationId,
      if (returnLocationId != null) 'return_location_id': returnLocationId,
      'payment_method': paymentMethod,
      'self_drive_agreement_accepted': selfDriveAgreementAccepted,
      if (passengerCount != null) 'passenger_count': passengerCount,
    };
  }
}

class RentalBookingModel {
  final int id;
  final String? bookingReference;
  final int vehicleId;
  final String pickupAt;
  final String returnAt;
  final double totalPrice;
  final String status;
  final String currency;
  final String paymentMethod;
  final String paymentStatus;
  final double securityDeposit;
  final String? cancellationReason;

  const RentalBookingModel({
    required this.id,
    this.bookingReference,
    required this.vehicleId,
    required this.pickupAt,
    required this.returnAt,
    required this.totalPrice,
    required this.status,
    required this.currency,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.securityDeposit,
    this.cancellationReason,
  });

  factory RentalBookingModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Invalid rental booking payload.');
    }
    return RentalBookingModel(
      id: id,
      bookingReference: json['booking_reference']?.toString(),
      vehicleId: _parseInt(json['vehicle_id']),
      pickupAt: (json['pickup_at'] ?? '').toString(),
      returnAt: (json['return_at'] ?? '').toString(),
      totalPrice: _parseDouble(json['total_price']),
      status: (json['status'] ?? 'pending').toString(),
      currency: (json['currency'] ?? 'LKR').toString(),
      paymentMethod: (json['payment_method'] ?? 'pay_at_location').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      securityDeposit: _parseDouble(json['security_deposit']),
      cancellationReason: json['cancellation_reason']?.toString(),
    );
  }
}

class RentalBookingHistoryItemModel {
  final int id;
  final String? bookingReference;
  final int vehicleId;
  final String vehicleName;
  final String vehicleType;
  final String? coverImageUrl;
  final String? pickupLocationName;
  final String? returnLocationName;
  final String? providerBusinessName;
  final String pickupAt;
  final String returnAt;
  final double totalPrice;
  final String currency;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final int freeCancellationHours;
  final String? cancellationReason;

  const RentalBookingHistoryItemModel({
    required this.id,
    this.bookingReference,
    required this.vehicleId,
    required this.vehicleName,
    required this.vehicleType,
    this.coverImageUrl,
    this.pickupLocationName,
    this.returnLocationName,
    this.providerBusinessName,
    required this.pickupAt,
    required this.returnAt,
    required this.totalPrice,
    required this.currency,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.freeCancellationHours,
    this.cancellationReason,
  });

  factory RentalBookingHistoryItemModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Invalid rental booking history item.');
    }
    return RentalBookingHistoryItemModel(
      id: id,
      bookingReference: json['booking_reference']?.toString(),
      vehicleId: _parseInt(json['vehicle_id']),
      vehicleName: (json['vehicle_name'] ?? 'Rental Vehicle').toString(),
      vehicleType: (json['vehicle_type'] ?? 'bike').toString(),
      coverImageUrl: json['cover_image_url']?.toString(),
      pickupLocationName: json['pickup_location_name']?.toString(),
      returnLocationName: json['return_location_name']?.toString(),
      providerBusinessName: json['provider_business_name']?.toString(),
      pickupAt: (json['pickup_at'] ?? '').toString(),
      returnAt: (json['return_at'] ?? '').toString(),
      totalPrice: _parseDouble(json['total_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      status: (json['status'] ?? 'pending').toString(),
      paymentMethod: (json['payment_method'] ?? 'pay_at_location').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      freeCancellationHours:
          _parseInt(json['free_cancellation_hours'], fallback: 24),
      cancellationReason: json['cancellation_reason']?.toString(),
    );
  }

  bool get canCancel {
    final normalized = status.trim().toLowerCase();
    return normalized == 'pending' || normalized == 'confirmed';
  }
}

class RentalBookingHistoryListResponseModel {
  final int total;
  final int page;
  final int limit;
  final int pages;
  final List<RentalBookingHistoryItemModel> items;

  const RentalBookingHistoryListResponseModel({
    required this.total,
    required this.page,
    required this.limit,
    required this.pages,
    required this.items,
  });

  factory RentalBookingHistoryListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException(
        'Missing items list in rental booking history response.',
      );
    }
    return RentalBookingHistoryListResponseModel(
      total: _parseInt(json['total'], fallback: rawItems.length),
      page: _parseInt(json['page'], fallback: 1),
      limit: _parseInt(json['limit'], fallback: 20),
      pages: _parseInt(json['pages'], fallback: 1),
      items: rawItems
          .whereType<Map>()
          .map(
            (e) => RentalBookingHistoryItemModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
    );
  }
}

class RentalEligibilityModel {
  final int id;
  final int userId;
  final String driverLicenseNumberMasked;
  final String licenseCountry;
  final DateTime licenseExpiryDate;
  final String? dateOfBirthMasked;
  final bool hasIdp;
  final String? idpNumberMasked;
  final bool hasRecognitionPermit;
  final String? recognitionPermitNumberMasked;
  final String verificationStatus;
  final DateTime? reviewedAt;
  final String? rejectionReason;
  final bool isEligibleForMotorcycles;
  final bool isEligibleForTuktuks;
  final bool isEligibleForBicycles;
  final DateTime? createdAt;

  const RentalEligibilityModel({
    required this.id,
    required this.userId,
    required this.driverLicenseNumberMasked,
    required this.licenseCountry,
    required this.licenseExpiryDate,
    this.dateOfBirthMasked,
    required this.hasIdp,
    this.idpNumberMasked,
    this.hasRecognitionPermit = false,
    this.recognitionPermitNumberMasked,
    required this.verificationStatus,
    this.reviewedAt,
    this.rejectionReason,
    required this.isEligibleForMotorcycles,
    required this.isEligibleForTuktuks,
    this.isEligibleForBicycles = true,
    this.createdAt,
  });

  String get normalizedStatus => verificationStatus.trim().toLowerCase();
  bool get isApproved => normalizedStatus == 'approved';
  bool get isPending => normalizedStatus == 'pending';
  bool get isRejected => normalizedStatus == 'rejected';
  bool get isExpired => normalizedStatus == 'expired';
  bool get isUnregistered => normalizedStatus == 'unregistered';

  bool isEligibleForVehicle(String vehicleType) {
    final type = vehicleType.trim().toLowerCase();
    if (type == 'bicycle') return isEligibleForBicycles;
    if (type == 'tuk_tuk') return isEligibleForTuktuks;
    return isEligibleForMotorcycles;
  }

  bool coversReturnDate(DateTime returnDate) {
    final expiry = DateTime(
      licenseExpiryDate.year,
      licenseExpiryDate.month,
      licenseExpiryDate.day,
    );
    final ret = DateTime(returnDate.year, returnDate.month, returnDate.day);
    return !expiry.isBefore(ret);
  }

  factory RentalEligibilityModel.fromJson(Map<String, dynamic> json) {
    final rawExpiry = (json['license_expiry_date'] ?? '').toString();
    final parsedExpiry = DateTime.tryParse(rawExpiry);
    if (parsedExpiry == null) {
      throw const FormatException(
        'Missing valid license_expiry_date in rental eligibility response.',
      );
    }
    return RentalEligibilityModel(
      id: _parseInt(json['id']),
      userId: _parseInt(json['user_id']),
      driverLicenseNumberMasked:
          (json['driver_license_number_masked'] ?? '').toString(),
      licenseCountry: (json['license_country'] ?? 'None').toString(),
      licenseExpiryDate: parsedExpiry,
      dateOfBirthMasked: json['date_of_birth_masked']?.toString(),
      hasIdp: _parseBool(json['has_idp']),
      idpNumberMasked: json['idp_number_masked']?.toString(),
      hasRecognitionPermit: _parseBool(json['has_recognition_permit']),
      recognitionPermitNumberMasked:
          json['recognition_permit_number_masked']?.toString(),
      verificationStatus:
          (json['verification_status'] ?? 'unregistered').toString(),
      reviewedAt: json['reviewed_at'] is String
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
      rejectionReason: json['rejection_reason']?.toString(),
      isEligibleForMotorcycles: _parseBool(json['is_eligible_for_motorcycles']),
      isEligibleForTuktuks: _parseBool(json['is_eligible_for_tuktuks']),
      isEligibleForBicycles: _parseBool(
        json['is_eligible_for_bicycles'],
        fallback: true,
      ),
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

class RentalEligibilitySubmitPayload {
  final String driverLicenseNumber;
  final String licenseCountry;
  final DateTime licenseExpiryDate;
  final DateTime? dateOfBirth;
  final String? idpNumber;
  final String? recognitionPermitNumber;

  const RentalEligibilitySubmitPayload({
    required this.driverLicenseNumber,
    required this.licenseCountry,
    required this.licenseExpiryDate,
    this.dateOfBirth,
    this.idpNumber,
    this.recognitionPermitNumber,
  });

  static String _formatDateOnly(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'driver_license_number': driverLicenseNumber.trim(),
      'license_country': licenseCountry.trim(),
      'license_expiry_date': _formatDateOnly(licenseExpiryDate),
    };
    if (dateOfBirth != null) {
      map['date_of_birth'] = _formatDateOnly(dateOfBirth!);
    }
    if (idpNumber != null && idpNumber!.trim().isNotEmpty) {
      map['idp_number'] = idpNumber!.trim();
    }
    if (recognitionPermitNumber != null &&
        recognitionPermitNumber!.trim().isNotEmpty) {
      map['recognition_permit_number'] = recognitionPermitNumber!.trim();
    }
    return map;
  }
}
