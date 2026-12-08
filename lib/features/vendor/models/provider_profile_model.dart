import '../../../core/constants/api_constants.dart';
import '../../auth/models/user_model.dart';

/// Strongly-typed user summary returned by `POST /api/v1/providers/login`.
class ProviderUser {
  final int id;
  final String email;
  final String fullName;
  final String role;
  final bool isActive;
  final String businessName;
  final String providerType;
  final String district;
  final String approvalStatus;

  const ProviderUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
    required this.businessName,
    required this.providerType,
    required this.district,
    required this.approvalStatus,
  });

  factory ProviderUser.fromJson(Map<String, dynamic> json) {
    return ProviderUser(
      id: _parseInt(json['id']),
      email: (json['email'] as String?) ?? '',
      fullName: (json['full_name'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'provider',
      isActive: json['is_active'] as bool? ?? false,
      businessName: (json['business_name'] as String?) ?? '',
      providerType: ((json['business_category'] ?? json['provider_type']) as String?) ?? '',
      district: ((json['business_district'] ?? json['district']) as String?) ?? '',
      approvalStatus: (json['approval_status'] as String?) ?? '',
    );
  }

  UserModel toUserModel() {
    return UserModel(
      id: id.toString(),
      fullName: businessName.trim().isNotEmpty ? businessName : fullName,
      email: email,
      role: role,
    );
  }
}

/// Response from `POST /api/v1/providers/login`.
class ProviderLoginResult {
  final String accessToken;
  final String tokenType;
  final ProviderUser user;

  const ProviderLoginResult({
    required this.accessToken,
    required this.tokenType,
    required this.user,
  });

  factory ProviderLoginResult.fromJson(Map<String, dynamic> json) {
    final token = json['access_token'] as String?;
    if (token == null || token.trim().isEmpty) {
      throw const FormatException(
        'Invalid provider login response: missing access_token.',
      );
    }
    final tokenType = (json['token_type'] as String?) ?? '';
    if (tokenType.toLowerCase() != 'bearer') {
      throw FormatException(
        'Invalid token_type: expected "bearer", received "$tokenType".',
      );
    }
    final rawUser = json['user'];
    if (rawUser is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid provider login response: missing user object.',
      );
    }
    return ProviderLoginResult(
      accessToken: token,
      tokenType: tokenType,
      user: ProviderUser.fromJson(rawUser),
    );
  }
}

/// Strongly-typed profile returned by `GET /api/v1/providers/me` and
/// `PATCH /api/v1/providers/me` (`ProviderMeResponse`).
class ProviderProfile {
  final int id;
  final int userId;
  final String email;
  final String fullName;
  final String role;
  final bool isActive;
  final String businessName;
  final String providerType;
  final String phone;
  final String? secondaryPhone;
  final String district;
  final String? description;
  final String? businessRegistrationNumber;
  final String approvalStatus;
  final bool hasPendingProfileChange;
  final String? businessProvince;
  final String? businessDistrict;
  final String? businessCity;
  final String? businessLandmark;
  final String? businessPostalCode;
  final DateTime? createdAt;

  const ProviderProfile({
    required this.id,
    required this.userId,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
    required this.businessName,
    required this.providerType,
    required this.phone,
    this.secondaryPhone,
    required this.district,
    this.description,
    this.businessRegistrationNumber,
    required this.approvalStatus,
    this.hasPendingProfileChange = false,
    this.businessProvince,
    this.businessDistrict,
    this.businessCity,
    this.businessLandmark,
    this.businessPostalCode,
    this.createdAt,
  });

  factory ProviderProfile.fromJson(Map<String, dynamic> json) {
    final rawCreatedAt = json['created_at'] as String?;
    return ProviderProfile(
      id: _parseInt(json['id']),
      userId: _parseInt(json['user_id']),
      email: (json['email'] as String?) ?? '',
      fullName: (json['full_name'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'provider',
      isActive: json['is_active'] as bool? ?? true,
      businessName: (json['business_name'] as String?) ?? '',
      providerType: ((json['business_category'] ?? json['provider_type']) as String?) ?? '',
      phone: ((json['business_phone'] ?? json['phone']) as String?) ?? '',
      secondaryPhone: _nullableTrimmed(json['secondary_phone']),
      district: ((json['business_district'] ?? json['district']) as String?) ?? '',
      description: _nullableTrimmed(json['business_description'] ?? json['description']),
      businessRegistrationNumber: _nullableTrimmed(
        json['business_registration_number'],
      ),
      approvalStatus: (json['approval_status'] as String?) ?? '',
      hasPendingProfileChange: json['profile_change'] is Map && json['profile_change']['status'] == 'pending',
      businessProvince: _nullableTrimmed(json['business_province']),
      businessDistrict: _nullableTrimmed(json['business_district']),
      businessCity: _nullableTrimmed(json['business_city']),
      businessLandmark: _nullableTrimmed(json['business_landmark']),
      businessPostalCode: _nullableTrimmed(json['business_postal_code']),
      createdAt: rawCreatedAt != null ? DateTime.tryParse(rawCreatedAt) : null,
    );
  }

  UserModel toUserModel() {
    return UserModel(
      id: userId.toString(),
      fullName: businessName.trim().isNotEmpty ? businessName : fullName,
      email: email,
      role: role,
    );
  }
}

/// Generates a partial PATCH payload matching `ProviderProfileUpdateRequest`
/// containing only fields modified compared to [original].
class ProviderProfilePatch {
  final String businessName;
  final String phone;
  final String secondaryPhone;
  final String district;
  final String description;
  final String businessProvince;
  final String businessDistrict;
  final String businessCity;
  final String businessLandmark;
  final String businessPostalCode;

  const ProviderProfilePatch({
    required this.businessName,
    required this.phone,
    required this.secondaryPhone,
    required this.district,
    required this.description,
    required this.businessProvince,
    required this.businessDistrict,
    required this.businessCity,
    required this.businessLandmark,
    required this.businessPostalCode,
  });

  Map<String, dynamic> diffAgainst(ProviderProfile original) {
    final patch = <String, dynamic>{};

    void addIfChanged(String key, String nextVal, String? prevVal) {
      final cleanNext = nextVal.trim();
      final cleanPrev = (prevVal ?? '').trim();
      if (cleanNext != cleanPrev) {
        patch[key] = cleanNext.isEmpty ? null : cleanNext;
      }
    }

    if (ApiConstants.academicMvp) {
      if (businessName.trim() != original.businessName.trim()) {
        patch['business_name'] = businessName.trim();
      }
      if (phone.trim() != original.phone.trim()) patch['business_phone'] = phone.trim();
      final nextDistrict = businessDistrict.trim() != (original.businessDistrict ?? '').trim()
          ? businessDistrict.trim()
          : district.trim();
      if (nextDistrict.isNotEmpty && nextDistrict != original.district.trim()) {
        patch['business_district'] = nextDistrict;
      }
      addIfChanged('business_description', description, original.description);
      return patch;
    }

    if (businessName.trim() != original.businessName.trim()) {
      patch['business_name'] = businessName.trim();
    }
    if (phone.trim() != original.phone.trim()) {
      patch['phone'] = phone.trim();
    }
    addIfChanged('secondary_phone', secondaryPhone, original.secondaryPhone);
    if (district.trim() != original.district.trim()) {
      patch['district'] = district.trim();
    }
    addIfChanged('description', description, original.description);
    addIfChanged(
      'business_province',
      businessProvince,
      original.businessProvince,
    );
    addIfChanged(
      'business_district',
      businessDistrict,
      original.businessDistrict,
    );
    addIfChanged('business_city', businessCity, original.businessCity);
    addIfChanged(
      'business_landmark',
      businessLandmark,
      original.businessLandmark,
    );
    addIfChanged(
      'business_postal_code',
      businessPostalCode,
      original.businessPostalCode,
    );

    return patch;
  }
}

/// Client-side validators aligned with `ProviderProfileUpdateRequest` and
/// `ProviderPasswordChangeRequest` in CeylonGo-Backend.
class ProviderValidators {
  static final RegExp _sriLankanPhoneRegex = RegExp(
    r'^(?:\+94|0094|94)?(0?[1-9]\d{8})$',
  );

  static String? validateBusinessName(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < 2) {
      return 'Business name must be at least 2 characters.';
    }
    if (text.length > 150) {
      return 'Business name cannot exceed 150 characters.';
    }
    return null;
  }

  static String? validatePhone(String? value, {required bool requiredField}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return requiredField ? 'Primary phone number is required.' : null;
    }
    if (text.length < 9 && requiredField) {
      return 'Phone number must be at least 9 characters.';
    }
    if (text.length > 25) {
      return 'Phone number cannot exceed 25 characters.';
    }
    final cleaned = text.replaceAll(RegExp(r'[\s\-]'), '');
    if (!_sriLankanPhoneRegex.hasMatch(cleaned)) {
      return 'Enter a valid Sri Lankan phone number (e.g. 0771234567 or +94771234567).';
    }
    return null;
  }

  static String? validateDistrict(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < 2) {
      return 'District must be at least 2 characters.';
    }
    if (text.length > 80) {
      return 'District cannot exceed 80 characters.';
    }
    return null;
  }

  static String? validateMaxLength(
    String? value, {
    required String fieldLabel,
    required int maxLength,
  }) {
    final text = value?.trim() ?? '';
    if (text.length > maxLength) {
      return '$fieldLabel cannot exceed $maxLength characters.';
    }
    return null;
  }

  static String? validateCurrentPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Current password is required.';
    }
    return null;
  }

  static String? validateNewPassword(
    String? value, {
    required String currentPassword,
  }) {
    if (value == null || value.isEmpty) {
      return 'New password is required.';
    }
    if (value.trim().length < 12) {
      return 'New password must be at least 12 characters.';
    }
    if (value.length > 128) {
      return 'New password cannot exceed 128 characters.';
    }
    if (currentPassword.isNotEmpty && value == currentPassword) {
      return 'New password must be different from your current password.';
    }
    return null;
  }

  static String? validateConfirmNewPassword(
    String? value, {
    required String newPassword,
  }) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your new password.';
    }
    if (value != newPassword) {
      return 'Confirmation password does not match.';
    }
    return null;
  }
}

int _parseInt(dynamic raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? 0;
  return 0;
}

String? _nullableTrimmed(dynamic raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  return s.isEmpty ? null : s;
}

class ProviderNotificationItemModel {
  final int id;
  final int userId;
  final String title;
  final String message;
  final String notificationType;
  final String? referenceModule;
  final int? referenceId;
  final bool isRead;
  final DateTime? createdAt;

  const ProviderNotificationItemModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.notificationType,
    this.referenceModule,
    this.referenceId,
    required this.isRead,
    this.createdAt,
  });

  factory ProviderNotificationItemModel.fromJson(Map<String, dynamic> json) {
    return ProviderNotificationItemModel(
      id: _parseInt(json['id']),
      userId: _parseInt(json['user_id']),
      title: (json['title'] as String?) ?? 'Notification',
      message: (json['message'] as String?) ?? '',
      notificationType: (json['notification_type'] as String?) ?? 'system',
      referenceModule: _nullableTrimmed(json['reference_module']),
      referenceId: json['reference_id'] != null
          ? _parseInt(json['reference_id'])
          : null,
      isRead: json['is_read'] == true,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  ProviderNotificationItemModel copyWith({bool? isRead}) {
    return ProviderNotificationItemModel(
      id: id,
      userId: userId,
      title: title,
      message: message,
      notificationType: notificationType,
      referenceModule: referenceModule,
      referenceId: referenceId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

class ProviderNotificationListModel {
  final List<ProviderNotificationItemModel> items;
  final int unreadCount;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;

  const ProviderNotificationListModel({
    required this.items,
    required this.unreadCount,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
  });

  factory ProviderNotificationListModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (e) => ProviderNotificationItemModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <ProviderNotificationItemModel>[];
    return ProviderNotificationListModel(
      items: items,
      unreadCount: _parseInt(json['unread_count']),
      total: _parseInt(json['total']),
      page: _parseInt(json['page']),
      pageSize: _parseInt(json['page_size']),
      totalPages: _parseInt(json['total_pages']),
    );
  }
}

class ProviderListingMetricsModel {
  final int total;
  final int active;
  final int pending;

  const ProviderListingMetricsModel({
    this.total = 0,
    this.active = 0,
    this.pending = 0,
  });

  factory ProviderListingMetricsModel.fromJson(Map<String, dynamic> json) {
    return ProviderListingMetricsModel(
      total: _parseInt(json['total']),
      active: _parseInt(json['active']),
      pending: _parseInt(json['pending']),
    );
  }
}

class ProviderBookingMetricsModel {
  final int total;
  final int pending;
  final int confirmed;
  final int completed;
  final int cancelled;

  const ProviderBookingMetricsModel({
    this.total = 0,
    this.pending = 0,
    this.confirmed = 0,
    this.completed = 0,
    this.cancelled = 0,
  });

  factory ProviderBookingMetricsModel.fromJson(Map<String, dynamic> json) {
    return ProviderBookingMetricsModel(
      total: _parseInt(json['total']),
      pending: _parseInt(json['pending']),
      confirmed: _parseInt(json['confirmed']),
      completed: _parseInt(json['completed']),
      cancelled: _parseInt(json['cancelled']),
    );
  }
}

class ProviderRecentBookingModel {
  final int id;
  final String? bookingDate;
  final String? customerName;
  final String status;
  final double? totalPrice;
  final String currency;

  const ProviderRecentBookingModel({
    required this.id,
    this.bookingDate,
    this.customerName,
    required this.status,
    this.totalPrice,
    this.currency = 'LKR',
  });

  factory ProviderRecentBookingModel.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['total_amount'] ?? json['total_price'];
    final parsedPrice = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice?.toString() ?? '');
    return ProviderRecentBookingModel(
      id: _parseInt(json['id']),
      bookingDate: _nullableTrimmed(json['starts_at'] ?? json['booking_date']),
      customerName: _nullableTrimmed(json['customer_name']),
      status: (json['status'] as String?) ?? 'pending',
      totalPrice: parsedPrice,
      currency: (json['currency'] as String?) ?? 'LKR',
    );
  }
}

class ProviderSharedDashboardModel {
  final double? walletBalance;
  final String businessName;
  final String providerType;
  final String district;
  final ProviderListingMetricsModel listings;
  final ProviderBookingMetricsModel bookings;
  final List<ProviderRecentBookingModel> recentBookings;

  const ProviderSharedDashboardModel({
    this.walletBalance,
    required this.businessName,
    required this.providerType,
    required this.district,
    required this.listings,
    required this.bookings,
    required this.recentBookings,
  });

  factory ProviderSharedDashboardModel.fromJson(Map<String, dynamic> json) {
    final provider = json['provider'] is Map
        ? Map<String, dynamic>.from(json['provider'] as Map)
        : const <String, dynamic>{};
    final listings = json['listings'] is Map
        ? Map<String, dynamic>.from(json['listings'] as Map)
        : const <String, dynamic>{};
    final bookings = json['bookings'] is Map
        ? Map<String, dynamic>.from(json['bookings'] as Map)
        : const <String, dynamic>{};
    final rawRecent = json['recent_bookings'];
    final recent = rawRecent is List
        ? rawRecent
              .whereType<Map>()
              .map(
                (e) => ProviderRecentBookingModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <ProviderRecentBookingModel>[];
    return ProviderSharedDashboardModel(
      walletBalance: double.tryParse('${json['wallet_balance']}'),
      businessName: (provider['business_name'] as String?) ?? 'Provider',
      providerType: (provider['provider_type'] as String?) ?? '',
      district: (provider['district'] as String?) ?? 'Sri Lanka',
      listings: ProviderListingMetricsModel.fromJson(
        json.containsKey('total_services')
            ? {
                'total': json['total_services'],
                'active': json['published_services'],
                'pending': json['pending_verification_services'],
              }
            : listings,
      ),
      bookings: ProviderBookingMetricsModel.fromJson(
        json.containsKey('total_bookings')
            ? {
                'total': json['total_bookings'],
                'pending': json['pending_bookings'],
                'confirmed': json['confirmed_bookings'],
                'completed': json['completed_bookings'],
                'cancelled': json['cancelled_bookings'],
              }
            : bookings,
      ),
      recentBookings: recent,
    );
  }
}

class ProviderRealBookingModel {
  final int id;
  final int listingId;
  final String title;
  final String status;
  final String? paymentStatus;
  final double totalPrice;
  final String currency;
  final String? starts;
  final String? ends;
  final DateTime? createdAt;
  final List<String> actions;
  final String? paymentMethod;

  const ProviderRealBookingModel({
    required this.id,
    required this.listingId,
    required this.title,
    required this.status,
    this.paymentStatus,
    required this.totalPrice,
    this.currency = 'LKR',
    this.starts,
    this.ends,
    this.createdAt,
    this.actions = const [],
    this.paymentMethod,
  });

  factory ProviderRealBookingModel.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['total_amount'] ?? json['total_price'];
    final price = rawPrice is num
        ? rawPrice.toDouble()
        : (double.tryParse(rawPrice?.toString() ?? '') ?? 0.0);
    final rawActions = json['actions'];
    final payments = json['payments'];
    final payment = payments is List && payments.isNotEmpty
        ? payments.last
        : null;
    final actions = rawActions is List
        ? rawActions.map((e) => e.toString().toLowerCase()).toList()
        : switch (json['status']) {
            'pending' => [
              if (payment is Map && payment['status'] != 'demo_failed')
                'accept',
              'reject',
            ],
            'confirmed' => ['cancel'],
            _ => const <String>[],
          };
    return ProviderRealBookingModel(
      id: _parseInt(json['id']),
      listingId: _parseInt(json['listing_id']),
      title: (json['title'] as String?) ?? 'Booking #${_parseInt(json['id'])}',
      status: (json['status'] as String?) ?? 'pending',
      paymentStatus: _nullableTrimmed(
        payment is Map ? payment['status'] : json['payment_status'],
      ),
      totalPrice: price,
      currency: (json['currency'] as String?) ?? 'LKR',
      starts: _nullableTrimmed(json['starts_at'] ?? json['starts']),
      ends: _nullableTrimmed(json['ends_at'] ?? json['ends']),
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      actions: actions,
      paymentMethod: _nullableTrimmed(
        payment is Map ? payment['method'] : json['payment_method'],
      ),
    );
  }
}

class ProviderRealBookingPageModel {
  final List<ProviderRealBookingModel> items;
  final int page;
  final int pageSize;
  final bool hasMore;

  const ProviderRealBookingPageModel({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.hasMore,
  });

  factory ProviderRealBookingPageModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (e) => ProviderRealBookingModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <ProviderRealBookingModel>[];
    return ProviderRealBookingPageModel(
      items: items,
      page: _parseInt(json['page']),
      pageSize: _parseInt(json['page_size']),
      hasMore: json['has_more'] == true,
    );
  }
}

class ProviderBookingHistoryEntry {
  final String? previousStatus;
  final String status;
  final DateTime? occurredAt;

  const ProviderBookingHistoryEntry({
    this.previousStatus,
    required this.status,
    this.occurredAt,
  });

  factory ProviderBookingHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ProviderBookingHistoryEntry(
      previousStatus: _nullableTrimmed(json['previous_status']),
      status: (json['status'] as String?) ?? '',
      occurredAt: json['occurred_at'] is String
          ? DateTime.tryParse(json['occurred_at'] as String)
          : null,
    );
  }
}

class ProviderRealBookingDetailModel {
  final ProviderRealBookingModel booking;
  final List<ProviderBookingHistoryEntry> history;
  final bool hasMoreHistory;

  const ProviderRealBookingDetailModel({
    required this.booking,
    this.history = const [],
    this.hasMoreHistory = false,
  });

  factory ProviderRealBookingDetailModel.fromJson(Map<String, dynamic> json) {
    final rawHistory = json['history'];
    final history = rawHistory is List
        ? rawHistory
              .whereType<Map>()
              .map(
                (e) => ProviderBookingHistoryEntry.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <ProviderBookingHistoryEntry>[];
    return ProviderRealBookingDetailModel(
      booking: ProviderRealBookingModel.fromJson(json),
      history: history,
      hasMoreHistory: json['has_more_history'] == true,
    );
  }
}

class ProviderRealImageModel {
  final int id;
  final String imageUrl;
  final String? caption;
  final bool isPrimary;
  final int displayOrder;

  const ProviderRealImageModel({
    required this.id,
    required this.imageUrl,
    this.caption,
    this.isPrimary = false,
    this.displayOrder = 0,
  });

  factory ProviderRealImageModel.fromListingPhoto(
    int listingId,
    Map<String, dynamic> json,
  ) {
    final id = _parseInt(json['id']);
    return ProviderRealImageModel(
      id: id,
      imageUrl: ApiConstants.resolveMediaUrl(
        '/api/v1/provider/listings/$listingId/photos/$id',
      ),
      caption: _nullableTrimmed(json['alt_text']),
      displayOrder: _parseInt(json['sort_order']),
    );
  }

  factory ProviderRealImageModel.fromJson(Map<String, dynamic> json) {
    return ProviderRealImageModel(
      id: _parseInt(json['id']),
      imageUrl: _nullableTrimmed(json['image_url']) ?? '',
      caption: _nullableTrimmed(json['caption']),
      isPrimary: json['is_primary'] == true || json['is_profile'] == true,
      displayOrder: _parseInt(json['display_order']),
    );
  }
}

class ProviderRealListingModel {
  final int id;
  final String category;
  final String title;
  final String location;
  final String status;
  final double? price;
  final String currency;
  final String? description;
  final Map<String, dynamic> rawJson;

  const ProviderRealListingModel({
    required this.id,
    required this.category,
    required this.title,
    required this.location,
    required this.status,
    this.price,
    this.currency = 'LKR',
    this.description,
    this.rawJson = const {},
  });

  factory ProviderRealListingModel.fromMvpJson(Map<String, dynamic> response) {
    final listing = response['listing'];
    if (listing is! Map<String, dynamic>) {
      throw const FormatException('Missing listing in provider response.');
    }
    final category = switch (listing['category']) {
      'adventure' => 'activity',
      'guide' => 'tour_guide',
      'bike' || 'bicycle' => 'rental',
      final String value => value,
      _ => '',
    };
    return ProviderRealListingModel.fromCategoryJson(category, {
      ...listing,
      'approval_status': response['verification_status'],
      'is_published': response['is_published'],
      'details': response['details'],
      'homestay_metadata': response['homestay_metadata'],
    });
  }

  factory ProviderRealListingModel.fromCategoryJson(
    String category,
    Map<String, dynamic> json,
  ) {
    final title =
        _nullableTrimmed(json['title']) ??
        _nullableTrimmed(json['vehicle_name']) ??
        _nullableTrimmed(json['business_name']) ??
        _nullableTrimmed(json['full_name']) ??
        'Listing #${_parseInt(json['id'])}';
    final city =
        _nullableTrimmed(json['city']) ??
        _nullableTrimmed(json['base_city']) ??
        _nullableTrimmed(json['locality']) ??
        _nullableTrimmed(json['location_name']);
    final district =
        _nullableTrimmed(json['district']) ??
        _nullableTrimmed(json['base_district']);
    final location = [
      ?city,
      if (district != null && district != city) district,
    ].join(', ');

    final rawPrice =
        json['price_per_day'] ??
        json['daily_rate'] ??
        json['price_per_person'] ??
        json['base_price'] ??
        json['price'];
    final parsedPrice = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice?.toString() ?? '');

    final status =
        _nullableTrimmed(json['approval_status']) ??
        _nullableTrimmed(json['status']) ??
        (json['is_active'] == false ? 'inactive' : 'active');

    return ProviderRealListingModel(
      id: _parseInt(json['id']),
      category: category,
      title: title,
      location: location.isNotEmpty ? location : 'Sri Lanka',
      status: status,
      price: parsedPrice,
      currency: _nullableTrimmed(json['currency']) ?? 'LKR',
      description:
          _nullableTrimmed(json['business_description'] ?? json['description']) ??
          _nullableTrimmed(json['bio']),
      rawJson: Map<String, dynamic>.from(json),
    );
  }
}

class ProviderRealReviewItemModel {
  final int id;
  final double rating;
  final String? title;
  final String? comment;
  final String reviewerName;
  final bool isVerifiedBooking;
  final DateTime? createdAt;
  final String? listingTitle;
  final String? moduleType;

  const ProviderRealReviewItemModel({
    required this.id,
    required this.rating,
    this.title,
    this.comment,
    required this.reviewerName,
    this.isVerifiedBooking = false,
    this.createdAt,
    this.listingTitle,
    this.moduleType,
  });

  factory ProviderRealReviewItemModel.fromJson(Map<String, dynamic> json) {
    final rawRating = json['rating'];
    final rating = rawRating is num
        ? rawRating.toDouble()
        : (double.tryParse(rawRating?.toString() ?? '') ?? 0.0);
    return ProviderRealReviewItemModel(
      id: _parseInt(json['id']),
      rating: rating,
      title: _nullableTrimmed(json['title']),
      comment: _nullableTrimmed(json['comment']),
      reviewerName: _nullableTrimmed(json['reviewer_name']) ?? 'Traveler',
      isVerifiedBooking: json['is_verified_booking'] == true,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      listingTitle: _nullableTrimmed(json['listing_title']),
      moduleType: _nullableTrimmed(json['module_type']),
    );
  }
}

class ProviderRealReviewListModel {
  final List<ProviderRealReviewItemModel> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalPages;

  const ProviderRealReviewListModel({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalPages,
  });

  factory ProviderRealReviewListModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map(
                (e) => ProviderRealReviewItemModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
        : const <ProviderRealReviewItemModel>[];
    return ProviderRealReviewListModel(
      items: items,
      total: _parseInt(json['total']),
      page: _parseInt(json['page']),
      pageSize: _parseInt(json['page_size']),
      totalPages: _parseInt(json['total_pages']),
    );
  }
}

class ProviderRealReviewSummaryModel {
  final double averageRating;
  final int totalReviews;
  final Map<int, int> distribution;

  const ProviderRealReviewSummaryModel({
    required this.averageRating,
    required this.totalReviews,
    required this.distribution,
  });

  factory ProviderRealReviewSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawAvg = json['average_rating'];
    final avg = rawAvg is num
        ? rawAvg.toDouble()
        : (double.tryParse(rawAvg?.toString() ?? '') ?? 0.0);
    final rawDist = json['distribution'] is Map
        ? Map<String, dynamic>.from(json['distribution'] as Map)
        : const <String, dynamic>{};
    return ProviderRealReviewSummaryModel(
      averageRating: avg,
      totalReviews: _parseInt(json['total_reviews']),
      distribution: {
        5: _parseInt(rawDist['stars_5']),
        4: _parseInt(rawDist['stars_4']),
        3: _parseInt(rawDist['stars_3']),
        2: _parseInt(rawDist['stars_2']),
        1: _parseInt(rawDist['stars_1']),
      },
    );
  }
}

class ProviderRealAvailabilityItemModel {
  final int id;
  final Map<String, dynamic>? slotPayload;
  final DateTime date;
  final DateTime? endDate;
  final bool isAvailable;
  final String? notes;

  const ProviderRealAvailabilityItemModel({
    required this.id,
    this.slotPayload,
    required this.date,
    this.endDate,
    required this.isAvailable,
    this.notes,
  });

  factory ProviderRealAvailabilityItemModel.fromMvpSlot(
    Map<String, dynamic> json,
  ) {
    DateTime localCalendarTime(String value) {
      final withZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(value);
      return DateTime.parse(withZone ? value : '${value}Z')
          .toUtc().add(const Duration(hours: 5, minutes: 30));
    }
    final start = localCalendarTime(json['starts_at'] as String);
    final end = localCalendarTime(json['ends_at'] as String);
    final lastDay = end.subtract(const Duration(microseconds: 1));
    return ProviderRealAvailabilityItemModel(
      id: _parseInt(json['id']),
      date: DateTime(start.year, start.month, start.day),
      endDate: DateTime(lastDay.year, lastDay.month, lastDay.day),
      isAvailable: json['is_open'] == true,
      slotPayload: {
        'unit_id': json['unit_id'],
        'starts_at': json['starts_at'],
        'ends_at': json['ends_at'],
        'capacity': json['capacity'],
      },
    );
  }

  factory ProviderRealAvailabilityItemModel.fromTourGuideJson(
    Map<String, dynamic> json,
  ) {
    final parsed =
        DateTime.tryParse(json['available_date']?.toString() ?? '') ??
        DateTime.now();
    return ProviderRealAvailabilityItemModel(
      id: _parseInt(json['id']),
      date: DateTime(parsed.year, parsed.month, parsed.day),
      isAvailable: json['is_available'] == true,
      notes: _nullableTrimmed(json['notes']),
    );
  }

  factory ProviderRealAvailabilityItemModel.fromRentalBlockJson(
    Map<String, dynamic> json,
  ) {
    final start =
        DateTime.tryParse(json['start_datetime']?.toString() ?? '') ??
        DateTime.now();
    final end = DateTime.tryParse(json['end_datetime']?.toString() ?? '');
    return ProviderRealAvailabilityItemModel(
      id: _parseInt(json['id']),
      date: DateTime(start.year, start.month, start.day),
      endDate: end != null ? DateTime(end.year, end.month, end.day) : null,
      isAvailable: json['is_active'] == false,
      notes:
          _nullableTrimmed(json['reason']) ??
          _nullableTrimmed(json['block_type']),
    );
  }
}
