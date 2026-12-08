/// Converts a date's displayed calendar components to a UTC calendar day.
DateTime homestayUtcCalendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

/// Converts a stored calendar day to the local representation used by pickers.
DateTime homestayPickerCalendarDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

bool homestayCalendarDayIsAfter(DateTime first, DateTime second) =>
    homestayUtcCalendarDay(first).isAfter(homestayUtcCalendarDay(second));

DateTime nextHomestayUtcCalendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day + 1);
