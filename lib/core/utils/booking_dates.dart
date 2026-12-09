/// The booking API stores scheduling timestamps in UTC, including values
/// serialized without an offset. Calendar dates have no timezone.
DateTime? parseBookingTimestamp(Object? value) {
  if (value is! String) return null;
  if (value.length == 10) return DateTime.tryParse('${value}T00:00:00Z');
  final hasOffset = RegExp(r'(?:[zZ]|[+-]\d{2}(?::?\d{2})?)$').hasMatch(value);
  return DateTime.tryParse(hasOffset ? value : '${value}Z');
}

DateTime colomboBookingTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 5, minutes: 30));

String formatBookingDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String formatBookingEndpoint(
  DateTime? timestamp, {
  required bool calendarDate,
  required bool showTime,
}) {
  if (timestamp == null) return 'Date unavailable';
  final local = calendarDate ? timestamp : colomboBookingTime(timestamp);
  final day = formatBookingDate(local);
  if (calendarDate || !showTime) return day;
  return '$day ${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}
