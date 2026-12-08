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

/// Verified FastAPI `ActivitySlotAvailability` response from
/// `GET /api/v1/activities/{activity_id}/slots`.
class ActivitySlotAvailabilityModel {
  final int id;
  final int activityId;
  final String startsAt;
  final String endsAt;
  final int capacity;
  final int reservedCount;
  final int availablePlaces;
  final bool isAvailable;
  final String? totalAmount;

  const ActivitySlotAvailabilityModel({
    required this.id,
    required this.activityId,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.reservedCount,
    required this.availablePlaces,
    required this.isAvailable,
    this.totalAmount,
  });

  factory ActivitySlotAvailabilityModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    final activityId = _parseNullableInt(json['activity_id']);
    if (id == null || activityId == null) {
      throw const FormatException('Invalid activity slot payload.');
    }
    return ActivitySlotAvailabilityModel(
      id: id,
      activityId: activityId,
      startsAt: (json['starts_at'] ?? '').toString(),
      endsAt: (json['ends_at'] ?? '').toString(),
      capacity: _parseInt(json['capacity']),
      reservedCount: _parseInt(json['reserved_count']),
      availablePlaces: _parseInt(
        json['remaining_capacity'] ?? json['available_places'],
      ),
      totalAmount: json['total_amount']?.toString(),
      isAvailable: _parseBool(json['available'] ?? json['is_available']),
    );
  }
}

/// Activity booking inputs for the shared `POST /api/v1/bookings` route.
class ActivityBookingCreatePayload {
  final int activitySlotId;
  final int? listingId;
  final String? startsAt;
  final String? endsAt;
  final String? requestKey;
  final String? paymentKey;
  final String? expectedTotal;
  final int participants;
  final String paymentMethod;

  const ActivityBookingCreatePayload({
    required this.activitySlotId,
    this.listingId,
    this.startsAt,
    this.endsAt,
    this.requestKey,
    this.paymentKey,
    this.expectedTotal,
    required this.participants,
    this.paymentMethod = 'pay_at_location',
  });

  Map<String, dynamic> toJson() {
    return {
      'activity_slot_id': activitySlotId,
      'participants': participants,
      'payment_method': paymentMethod,
    };
  }
}

/// Verified FastAPI `ActivityBookingResponse` from
/// `POST /api/v1/activity-bookings`, `GET /api/v1/activity-bookings/me`, and
/// `POST /api/v1/activity-bookings/{booking_id}/cancel`.
class ActivityBookingModel {
  final int id;
  final int activitySlotId;
  final int userId;
  final int participants;
  final double totalPrice;
  final String currency;
  final String paymentMethod;
  final String paymentStatus;
  final String bookingStatus;
  final String? cancellationReason;
  final String? cancelledAt;
  final String createdAt;
  final String updatedAt;

  const ActivityBookingModel({
    required this.id,
    required this.activitySlotId,
    required this.userId,
    required this.participants,
    required this.totalPrice,
    required this.currency,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.bookingStatus,
    this.cancellationReason,
    this.cancelledAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ActivityBookingModel.fromJson(Map<String, dynamic> json) {
    final id = _parseNullableInt(json['id']);
    if (id == null) {
      throw const FormatException('Invalid activity booking payload.');
    }
    return ActivityBookingModel(
      id: id,
      activitySlotId: _parseInt(json['slot_id'] ?? json['activity_slot_id']),
      userId: _parseInt(json['traveler_id'] ?? json['user_id']),
      participants: _parseInt(
        json['quantity'] ?? json['participants'],
        fallback: 1,
      ),
      totalPrice: _parseDouble(json['total_amount'] ?? json['total_price']),
      currency: (json['currency'] ?? 'LKR').toString(),
      paymentMethod: (json['payment_method'] ?? 'pay_at_location').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      bookingStatus: (json['status'] ?? json['booking_status'] ?? 'confirmed')
          .toString(),
      cancellationReason: json['cancellation_reason']?.toString(),
      cancelledAt: json['cancelled_at']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  bool get canCancel {
    final normalized = bookingStatus.trim().toLowerCase();
    return (normalized == 'pending' || normalized == 'confirmed') &&
        paymentMethod == 'pay_at_location' &&
        paymentStatus == 'unpaid';
  }
}
