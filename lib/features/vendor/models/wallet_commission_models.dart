enum WalletTransactionType {
  topUp,
  commissionFreeBooking,
  commissionDeduction,
  commissionRefund,
}

class WalletCommissionPolicy {
  static const String currency = 'LKR';
  static const int freeBookingAllowance = 3;
  static const int commissionPercent = 10;
  static const int minTopUpLkr = 100;
  static const int maxTopUpLkr = 500000;

  /// Calculates 10% commission in whole LKR using half-up integer rounding.
  /// Example: 1254 -> 125, 1255 -> 126.
  static int calculateCommissionLkr(int bookingAmountLkr) {
    if (bookingAmountLkr <= 0) return 0;
    return (bookingAmountLkr * commissionPercent + 50) ~/ 100;
  }
}

class DemoWalletTransaction {
  final String id;
  final WalletTransactionType type;
  final String? bookingId;
  final String title;
  final int bookingAmountLkr;
  final int amountDeltaLkr;
  final int commissionRatePercent;
  final int balanceAfterLkr;
  final String note;
  final DateTime createdAt;

  const DemoWalletTransaction({
    required this.id,
    required this.type,
    this.bookingId,
    required this.title,
    required this.bookingAmountLkr,
    required this.amountDeltaLkr,
    required this.commissionRatePercent,
    required this.balanceAfterLkr,
    required this.note,
    required this.createdAt,
  });
}

class DemoWalletOperationResult {
  final bool success;
  final bool wasFreeBooking;
  final bool insufficientBalance;
  final bool duplicateRejected;
  final int commissionChargedLkr;
  final String message;
  final DemoWalletTransaction? transaction;

  const DemoWalletOperationResult({
    required this.success,
    this.wasFreeBooking = false,
    this.insufficientBalance = false,
    this.duplicateRejected = false,
    this.commissionChargedLkr = 0,
    required this.message,
    this.transaction,
  });
}

class ProviderWalletSummary {
  final String currency;
  final double balance;
  final double totalTopUps;
  final double netCommissionPaid;
  final int freeBookingsRemaining;

  ProviderWalletSummary.fromJson(Map<String, dynamic> json)
    : currency =
          _asString(json['currency']) ??
          (throw const FormatException('Missing wallet currency')),
      balance = _walletAmount(json['balance']),
      totalTopUps = _walletAmount(json['total_top_ups']),
      netCommissionPaid = _walletAmount(json['net_commission_paid']),
      freeBookingsRemaining =
          _asInt(json['free_bookings_remaining']) ??
          (throw const FormatException('Missing free booking count'));
}

class ProviderWalletTransaction {
  final String description;
  final double amount;
  final DateTime createdAt;

  ProviderWalletTransaction.fromJson(Map<String, dynamic> json)
    : description =
          _asString(json['description']) ??
          (throw const FormatException('Missing transaction description')),
      amount = _walletAmount(json['amount']),
      createdAt =
          _parseDate(json['created_at']) ??
          (throw const FormatException('Missing transaction date'));
}

class ProviderWalletTransactionPage {
  final int total;
  final List<ProviderWalletTransaction> items;

  ProviderWalletTransactionPage.fromJson(Map<String, dynamic> json)
    : total =
          _asInt(json['total']) ??
          (throw const FormatException('Missing transaction count')),
      items = switch (json['items']) {
        List<Object?> rows => [
          for (final row in rows)
            if (row is Map<String, dynamic>)
              ProviderWalletTransaction.fromJson(row)
            else
              throw const FormatException('Invalid wallet transaction'),
        ],
        _ => throw const FormatException('Missing wallet transactions'),
      };
}

double _walletAmount(dynamic value) =>
    _asDouble(value) ?? (throw const FormatException('Invalid wallet amount'));

double? _asDouble(dynamic value) {
  if (value is num && value.isFinite) return value.toDouble();
  if (value is String) {
    final p = double.tryParse(value.trim());
    if (p != null && p.isFinite) return p;
  }
  return null;
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num && value.isFinite) return value.round();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

String? _asString(dynamic value) {
  if (value is String) {
    final t = value.trim();
    return t.isEmpty ? null : t;
  }
  return null;
}

DateTime? _parseDate(dynamic value) {
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value.trim());
  }
  return null;
}
