import '../models/artisan_listing_model.dart';

const _colomboOffset = Duration(hours: 5, minutes: 30);

class GroupedOpeningHoursRow {
  final int startDay;
  final int endDay;
  final String dayLabel;
  final String hoursLabel;
  final bool isClosed;

  const GroupedOpeningHoursRow({
    required this.startDay,
    required this.endDay,
    required this.dayLabel,
    required this.hoursLabel,
    required this.isClosed,
  });
}

class ArtisanOpenStatus {
  final bool isOpen;
  final String label;

  const ArtisanOpenStatus({required this.isOpen, required this.label});
}

class _TimePeriod {
  final int openMinutes;
  final int closeMinutes;

  const _TimePeriod(this.openMinutes, this.closeMinutes);

  bool get isOvernight => closeMinutes <= openMinutes;

  String get formatted =>
      '${formatArtisanClockMinutes(openMinutes)} – ${formatArtisanClockMinutes(closeMinutes)}';
}

/// Converts any [DateTime] instant to Sri Lanka (Asia/Colombo, UTC+05:30) wall clock.
DateTime toColomboClock(DateTime instant) {
  final shifted = instant.toUtc().add(_colomboOffset);
  return DateTime.utc(
    shifted.year,
    shifted.month,
    shifted.day,
    shifted.hour,
    shifted.minute,
    shifted.second,
  );
}

/// Parses an HH:mm or HH:mm:ss time string into minutes since midnight (0..1439).
int? parseArtisanClockMinutes(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final match = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(trimmed);
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  return hour * 60 + minute;
}

/// Formats minutes since midnight into readable 12-hour AM/PM format (e.g. 9:00 AM).
String formatArtisanClockMinutes(int totalMinutes) {
  final normalized = ((totalMinutes % 1440) + 1440) % 1440;
  final hour24 = normalized ~/ 60;
  final minute = normalized % 60;
  final period = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minStr = minute.toString().padLeft(2, '0');
  return '$hour12:$minStr $period';
}

Map<int, List<_TimePeriod>?> _normalizeScheduleByDay(
  List<ArtisanBusinessHourModel> hours,
) {
  // null value means explicitly closed; non-empty list means open periods.
  final grouped = <int, List<_TimePeriod>>{};
  final explicitlyClosed = <int>{};

  for (final entry in hours) {
    if (entry.dayOfWeek < 0 || entry.dayOfWeek > 6) continue;
    if (entry.isClosed) {
      explicitlyClosed.add(entry.dayOfWeek);
      continue;
    }
    final openMin = parseArtisanClockMinutes(entry.openTime);
    final closeMin = parseArtisanClockMinutes(entry.closeTime);
    if (openMin == null || closeMin == null) continue;
    grouped
        .putIfAbsent(entry.dayOfWeek, () => <_TimePeriod>[])
        .add(_TimePeriod(openMin, closeMin));
  }

  final result = <int, List<_TimePeriod>?>{};
  for (var day = 0; day < 7; day++) {
    final periods = grouped[day];
    if (periods != null && periods.isNotEmpty) {
      periods.sort((a, b) {
        final cmp = a.openMinutes.compareTo(b.openMinutes);
        return cmp != 0 ? cmp : a.closeMinutes.compareTo(b.closeMinutes);
      });
      result[day] = periods;
    } else if (explicitlyClosed.contains(day)) {
      result[day] = null;
    }
  }
  return result;
}

/// Groups consecutive weekdays that share identical opening/closing schedules or closed status.
List<GroupedOpeningHoursRow> groupArtisanOpeningHours(
  List<ArtisanBusinessHourModel> hours,
) {
  if (hours.isEmpty) return const [];
  final byDay = _normalizeScheduleByDay(hours);
  if (byDay.isEmpty) return const [];

  final sortedDays = byDay.keys.toList()..sort();
  final rows = <GroupedOpeningHoursRow>[];

  int? runStart;
  int? runEnd;
  String? runLabel;
  bool runClosed = false;

  void flush() {
    final start = runStart;
    final end = runEnd;
    final label = runLabel;
    if (start == null || end == null || label == null) return;
    final dayLabel = start == end
        ? dayOfWeekToString(start)
        : '${dayOfWeekToString(start)} – ${dayOfWeekToString(end)}';
    rows.add(
      GroupedOpeningHoursRow(
        startDay: start,
        endDay: end,
        dayLabel: dayLabel,
        hoursLabel: label,
        isClosed: runClosed,
      ),
    );
  }

  for (final day in sortedDays) {
    final periods = byDay[day];
    final isClosed = periods == null;
    final label = isClosed
        ? 'Closed'
        : periods.map((p) => p.formatted).join(', ');

    if (runStart != null &&
        runEnd == day - 1 &&
        runClosed == isClosed &&
        runLabel == label) {
      runEnd = day;
    } else {
      flush();
      runStart = day;
      runEnd = day;
      runLabel = label;
      runClosed = isClosed;
    }
  }
  flush();

  return rows;
}

/// Evaluates whether the workshop is currently Open Now or Closed in Asia/Colombo time.
/// Returns null if no authoritative structured schedule applies to the current day.
ArtisanOpenStatus? evaluateArtisanOpenStatus(
  List<ArtisanBusinessHourModel> hours,
  DateTime now,
) {
  if (hours.isEmpty) return null;
  final byDay = _normalizeScheduleByDay(hours);
  if (byDay.isEmpty) return null;

  final colombo = toColomboClock(now);
  final today = colombo.weekday - 1; // 0 = Monday .. 6 = Sunday
  final yesterday = (today + 6) % 7;
  final nowMinutes = colombo.hour * 60 + colombo.minute;

  // Check overnight carryover from yesterday first.
  final yesterdayPeriods = byDay[yesterday];
  if (yesterdayPeriods != null) {
    for (final p in yesterdayPeriods) {
      if (p.isOvernight && nowMinutes < p.closeMinutes) {
        return const ArtisanOpenStatus(isOpen: true, label: 'Open Now');
      }
    }
  }

  // Check today's configured periods.
  if (!byDay.containsKey(today)) {
    return null;
  }

  final todayPeriods = byDay[today];
  if (todayPeriods == null) {
    return const ArtisanOpenStatus(isOpen: false, label: 'Closed');
  }

  for (final p in todayPeriods) {
    if (p.isOvernight) {
      if (nowMinutes >= p.openMinutes) {
        return const ArtisanOpenStatus(isOpen: true, label: 'Open Now');
      }
    } else {
      if (nowMinutes >= p.openMinutes && nowMinutes < p.closeMinutes) {
        return const ArtisanOpenStatus(isOpen: true, label: 'Open Now');
      }
    }
  }

  return const ArtisanOpenStatus(isOpen: false, label: 'Closed');
}
