import '../../../core/constants/api_constants.dart';
import '../../categories/models/discovery_models.dart' show HomestayRoomModel;

class HomestayImageModel {
  final int id;
  final String imageUrl;
  final bool isPrimary;

  const HomestayImageModel({
    required this.id,
    required this.imageUrl,
    this.isPrimary = false,
  });

  String get resolvedUrl {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '${ApiConstants.baseUrl}$trimmed';
    }
    return '${ApiConstants.baseUrl}/$trimmed';
  }

  factory HomestayImageModel.fromJson(Map<String, dynamic> json) {
    return HomestayImageModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      imageUrl: (json['image_url'] ?? '').toString(),
      isPrimary: json['is_primary'] == true,
    );
  }
}

class HomestayAmenityModel {
  final int id;
  final String name;

  const HomestayAmenityModel({required this.id, required this.name});

  factory HomestayAmenityModel.fromJson(Map<String, dynamic> json) {
    return HomestayAmenityModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
    );
  }
}

class HomestayModel {
  final int id;
  final String name;
  final String? description;
  final String location;
  final String? province;
  final String? district;
  final String? city;
  final String? address;
  final double? latitude;
  final double? longitude;
  final double pricePerNight;
  final int maxGuests;
  final bool isActive;
  final String? checkInTime;
  final String? checkOutTime;
  final String approvalStatus;
  final String verificationStatus;
  final String? cancellationPolicy;
  final int freeCancellationHours;
  final bool isSponsored;
  final double? discountPercent;
  final double? discountAmount;
  final double? discountedPricePerNight;
  final List<HomestayImageModel> images;
  final List<HomestayRoomModel> units;
  final String? hostName;
  final List<HomestayAmenityModel> amenities;

  const HomestayModel({
    required this.id,
    required this.name,
    this.description,
    required this.location,
    this.province,
    this.district,
    this.city,
    this.address,
    this.latitude,
    this.longitude,
    required this.pricePerNight,
    required this.maxGuests,
    this.isActive = true,
    this.checkInTime,
    this.checkOutTime,
    this.approvalStatus = 'approved',
    this.verificationStatus = 'verified',
    this.cancellationPolicy,
    this.freeCancellationHours = 24,
    this.isSponsored = false,
    this.discountPercent,
    this.discountAmount,
    this.discountedPricePerNight,
    this.images = const [],
    this.units = const [],
    this.hostName,
    this.amenities = const [],
  });

  String? get primaryImageUrl {
    if (images.isEmpty) return null;
    for (final img in images) {
      if (img.isPrimary && img.resolvedUrl.isNotEmpty) {
        return img.resolvedUrl;
      }
    }
    final first = images.first.resolvedUrl;
    return first.isEmpty ? null : first;
  }

  String get displayLocation {
    final parts = <String>[
      if (city != null && city!.trim().isNotEmpty) city!.trim(),
      if (district != null &&
          district!.trim().isNotEmpty &&
          district!.trim().toLowerCase() != city?.trim().toLowerCase())
        district!.trim(),
    ];
    if (parts.isNotEmpty) return parts.join(', ');
    return location.trim().isNotEmpty ? location.trim() : 'Sri Lanka';
  }

  static double? _toDouble(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString());
  }

  factory HomestayModel.fromJson(Map<String, dynamic> json) {
    final id = int.tryParse('${json['id']}');
    final name = (json['name'] ?? json['title'])?.toString().trim();
    if (id == null || name == null || name.isEmpty) {
      throw const FormatException('Invalid homestay payload.');
    }

    final rawImages = json['images'] ?? json['media'];
    final images = <HomestayImageModel>[];
    if (rawImages is List) {
      for (final item in rawImages) {
        if (item is Map<String, dynamic>) {
          images.add(HomestayImageModel.fromJson(item));
        } else if (item is Map) {
          images.add(
            HomestayImageModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawUnits = json['units'];
    final units = rawUnits is List
        ? rawUnits.whereType<Map<String, dynamic>>().map(HomestayRoomModel.fromJson).toList()
        : const <HomestayRoomModel>[];
    final host = json['host'];
    final rawAmenities = json['amenities'];
    final amenities = <HomestayAmenityModel>[];
    if (rawAmenities is List) {
      for (final item in rawAmenities) {
        if (item is String) {
          amenities.add(HomestayAmenityModel(id: 0, name: item));
        } else if (item is Map<String, dynamic>) {
          amenities.add(HomestayAmenityModel.fromJson(item));
        } else if (item is Map) {
          amenities.add(
            HomestayAmenityModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return HomestayModel(
      id: id,
      name: name,
      description: json['description']?.toString(),
      location: (json['location'] ?? '').toString(),
      province: json['province']?.toString(),
      district: json['district']?.toString(),
      city: (json['city'] ?? json['locality'])?.toString(),
      address: json['address']?.toString(),
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      pricePerNight: _toDouble(json['price_per_night'] ?? json['price']) ?? 0.0,
      maxGuests: (json['max_guests'] as num?)?.toInt() ?? (units.isEmpty ? 0 : units.map((room) => room.capacity).reduce((a, b) => a > b ? a : b)),
      isActive: json['is_active'] != false,
      checkInTime: json['check_in_time']?.toString(),
      checkOutTime: json['check_out_time']?.toString(),
      approvalStatus: (json['approval_status'] ?? 'approved').toString(),
      verificationStatus: (json['verification_status'] ?? 'verified')
          .toString(),
      cancellationPolicy: json['cancellation_policy']?.toString(),
      freeCancellationHours:
          (json['free_cancellation_hours'] as num?)?.toInt() ?? 24,
      isSponsored: json['is_sponsored'] == true,
      discountPercent: _toDouble(json['discount_percent']),
      discountAmount: _toDouble(json['discount_amount']),
      discountedPricePerNight: _toDouble(json['discounted_price_per_night']),
      images: images,
      units: units,
      hostName: host is Map ? host['business_name']?.toString() : null,
      amenities: amenities,
    );
  }
}

class HomestayListResponseModel {
  final List<HomestayModel> items;
  final int? nextBeforeId;
  final int total;
  final int page;
  final int pageSize;

  const HomestayListResponseModel({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    this.nextBeforeId,
  });

  bool get hasMore => nextBeforeId != null;

  factory HomestayListResponseModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = <HomestayModel>[];
    if (rawItems is! List) {
      throw const FormatException('Missing homestay items.');
    }
    for (final item in rawItems) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid homestay item.');
      }
      items.add(HomestayModel.fromJson(item));
    }
    return HomestayListResponseModel(
      items: items,
      nextBeforeId: int.tryParse('${json['next_before_id']}'),
      total: (json['total'] as num?)?.toInt() ?? items.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['page_size'] as num?)?.toInt() ?? 10,
    );
  }
}

class HomestayProviderContactModel {
  final int homestayId;
  final String businessName;
  final String phone;
  final String? secondaryPhone;
  final String? businessDistrict;
  final String? businessCity;
  final String? description;

  const HomestayProviderContactModel({
    required this.homestayId,
    required this.businessName,
    required this.phone,
    this.secondaryPhone,
    this.businessDistrict,
    this.businessCity,
    this.description,
  });

  factory HomestayProviderContactModel.fromJson(Map<String, dynamic> json) {
    return HomestayProviderContactModel(
      homestayId: (json['homestay_id'] as num?)?.toInt() ?? 0,
      businessName: (json['business_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      secondaryPhone: json['secondary_phone']?.toString(),
      businessDistrict: json['business_district']?.toString(),
      businessCity: json['business_city']?.toString(),
      description: json['description']?.toString(),
    );
  }
}

class HomestayAvailabilityModel {
  final int homestayId;
  final String checkIn;
  final String checkOut;
  final bool available;

  const HomestayAvailabilityModel({
    required this.homestayId,
    required this.checkIn,
    required this.checkOut,
    required this.available,
  });

  factory HomestayAvailabilityModel.fromJson(Map<String, dynamic> json) {
    return HomestayAvailabilityModel(
      homestayId:
          ((json['listing_id'] ?? json['homestay_id']) as num?)?.toInt() ?? 0,
      checkIn: (json['check_in'] ?? json['starts_at'] ?? '').toString(),
      checkOut: (json['check_out'] ?? json['ends_at'] ?? '').toString(),
      available: json['available_rooms'] is List
          ? (json['available_rooms'] as List).isNotEmpty
          : json['available'] == true,
    );
  }
}

class HomestayPricePreviewModel {
  final int homestayId;
  final String checkIn;
  final String checkOut;
  final int nights;
  final double pricePerNight;
  final double originalPrice;
  final double discountAmount;
  final double finalPrice;
  final double savings;

  const HomestayPricePreviewModel({
    required this.homestayId,
    required this.checkIn,
    required this.checkOut,
    required this.nights,
    required this.pricePerNight,
    required this.originalPrice,
    required this.discountAmount,
    required this.finalPrice,
    required this.savings,
  });

  factory HomestayPricePreviewModel.fromJson(Map<String, dynamic> json) {
    return HomestayPricePreviewModel(
      homestayId:
          ((json['listing_id'] ?? json['homestay_id']) as num?)?.toInt() ?? 0,
      checkIn: (json['check_in'] ?? json['starts_at'] ?? '').toString(),
      checkOut: (json['check_out'] ?? json['ends_at'] ?? '').toString(),
      nights: (json['nights'] as num?)?.toInt() ?? 1,
      pricePerNight:
          HomestayModel._toDouble(
            json['nightly_rate'] ?? json['price_per_night'],
          ) ??
          0.0,
      originalPrice:
          HomestayModel._toDouble(
            json['total_amount'] ?? json['original_price'],
          ) ??
          0.0,
      discountAmount: HomestayModel._toDouble(json['discount_amount']) ?? 0.0,
      finalPrice:
          HomestayModel._toDouble(
            json['total_amount'] ?? json['final_price'],
          ) ??
          0.0,
      savings: HomestayModel._toDouble(json['savings']) ?? 0.0,
    );
  }
}

class HomestayBookingCreatePayload {
  final int homestayId;
  final String checkIn;
  final String checkOut;
  final int guests;
  final String paymentMethod;
  final String? requestKey;
  final String? paymentKey;

  const HomestayBookingCreatePayload({
    required this.homestayId,
    required this.checkIn,
    required this.checkOut,
    required this.guests,
    this.paymentMethod = 'pay_at_location',
    this.requestKey,
    this.paymentKey,
  });

  Map<String, dynamic> toJson() => {
    'homestay_id': homestayId,
    'check_in': checkIn,
    'check_out': checkOut,
    'guests': guests,
    'payment_method': paymentMethod,
  };
}

class HomestayBookingModel {
  final int id;
  final int homestayId;
  final int userId;
  final String checkIn;
  final String checkOut;
  final int guests;
  final double totalPrice;
  final String status;
  final String currency;
  final String paymentMethod;
  final String paymentStatus;
  final double? nightlyRateSnapshot;
  final String? cancellationPolicySnapshot;
  final int freeCancellationHoursSnapshot;
  final String? cancellationReason;
  final String? homestayName;
  final DateTime? createdAt;

  const HomestayBookingModel({
    required this.id,
    required this.homestayId,
    required this.userId,
    required this.checkIn,
    required this.checkOut,
    required this.guests,
    required this.totalPrice,
    required this.status,
    this.currency = 'LKR',
    this.paymentMethod = 'pay_at_location',
    this.paymentStatus = 'unpaid',
    this.nightlyRateSnapshot,
    this.cancellationPolicySnapshot,
    this.freeCancellationHoursSnapshot = 24,
    this.cancellationReason,
    this.homestayName,
    this.createdAt,
  });

  bool get isCancellable =>
      status == 'pending' ||
      status == 'awaiting_payment' ||
      status == 'confirmed';

  String get statusLabel => switch (status) {
    'pending' => 'Pending Approval',
    'awaiting_payment' => 'Awaiting Payment',
    'confirmed' => 'Confirmed',
    'in_progress' => 'In Progress',
    'completed' => 'Completed',
    'cancelled' => 'Cancelled',
    'rejected' => 'Rejected',
    'expired' => 'Expired',
    _ => status,
  };

  factory HomestayBookingModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num?)?.toInt();
    if (id == null) {
      throw const FormatException('Invalid booking payload.');
    }
    return HomestayBookingModel(
      id: id,
      homestayId:
          ((json['listing_id'] ?? json['homestay_id']) as num?)?.toInt() ?? 0,
      userId: ((json['traveler_id'] ?? json['user_id']) as num?)?.toInt() ?? 0,
      checkIn: (json['check_in'] ?? json['starts_at'] ?? '').toString(),
      checkOut: (json['check_out'] ?? json['ends_at'] ?? '').toString(),
      guests: ((json['quantity'] ?? json['guests']) as num?)?.toInt() ?? 1,
      totalPrice:
          HomestayModel._toDouble(
            json['total_amount'] ?? json['total_price'],
          ) ??
          0.0,
      status: (json['status'] ?? 'pending').toString(),
      currency: (json['currency'] ?? 'LKR').toString(),
      paymentMethod: (json['payment_method'] ?? 'pay_at_location').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      nightlyRateSnapshot: HomestayModel._toDouble(
        json['nightly_rate_snapshot'],
      ),
      cancellationPolicySnapshot: json['cancellation_policy_snapshot']
          ?.toString(),
      freeCancellationHoursSnapshot:
          (json['free_cancellation_hours_snapshot'] as num?)?.toInt() ?? 24,
      cancellationReason: json['cancellation_reason']?.toString(),
      homestayName: json['homestay_name']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}
