import '../models/discovery_models.dart';
import 'discovery_service.dart';

DateTime colomboDay(DateTime instant) {
  final local = instant.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(local.year, local.month, local.day);
}

DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
String bookingDay(DateTime date) => date.toIso8601String().substring(0, 10);

class BookingAlternative {
  final DateTime day;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final DateTime? checkOut;
  final int? slotId;
  final int? packageId;
  final int? roomId;
  final int? listingId;
  final String? label;

  const BookingAlternative({
    required this.day,
    this.startsAt,
    this.endsAt,
    this.checkOut,
    this.slotId,
    this.packageId,
    this.roomId,
    this.listingId,
    this.label,
  });
}

typedef AlternativeSearch = Stream<BookingAlternative> Function(
  DateTime from,
  DateTime until,
  bool Function() cancelled,
);

class AvailabilitySuggestionsService {
  final DiscoveryService discovery;
  final DateTime Function() now;

  const AvailabilitySuggestionsService(this.discovery, this.now);

  Stream<T> _pages<T>(
    Future<List<T>> Function(int offset) load,
    bool Function() cancelled,
  ) async* {
    const pageSize = 100;
    for (var offset = 0; !cancelled(); offset += pageSize) {
      final page = await load(offset);
      if (cancelled()) return;
      for (final item in page) {
        if (cancelled()) return;
        yield item;
      }
      if (page.length < pageSize) return;
    }
  }

  bool _validTime(DateTime start, DateTime end, String amount) {
    final total = double.tryParse(amount);
    return start.isUtc &&
        end.isUtc &&
        start.isAfter(now()) &&
        end.isAfter(start) &&
        total != null &&
        total.isFinite &&
        total > 0;
  }

  Stream<BookingAlternative> guides({
    required int listing,
    required int package,
    required int people,
    required DateTime from,
    required DateTime until,
    required bool Function() cancelled,
    String? label,
    int? alternateListing,
  }) async* {
    final ids = <int>{};
    await for (final slot in _pages(
      (offset) => discovery.getTourGuideAvailability(
        listingId: listing,
        packageId: package,
        participants: people,
        limit: 100,
        offset: offset,
      ),
      cancelled,
    )) {
      if (cancelled()) return;
      final day = colomboDay(slot.startsAt);
      if (!day.isBefore(until)) return;
      if (day.isBefore(from) ||
          !slot.available ||
          slot.capacity < people ||
          slot.id <= 0 ||
          slot.packageId != package ||
          slot.currency != 'LKR' ||
          !_validTime(slot.startsAt, slot.endsAt, slot.totalAmount) ||
          !ids.add(slot.id)) {
        continue;
      }
      yield BookingAlternative(
        day: day,
        startsAt: slot.startsAt,
        endsAt: slot.endsAt,
        slotId: slot.id,
        packageId: package,
        label: label,
        listingId: alternateListing,
      );
    }
  }

  Stream<BookingAlternative> activities({
    required int listing,
    required int people,
    required DateTime from,
    required DateTime until,
    required bool Function() cancelled,
    String? label,
    int? alternateListing,
  }) async* {
    final ids = <int>{};
    await for (final slot in _pages(
      (offset) => discovery.getActivityAvailability(
        listingId: listing,
        participants: people,
        limit: 100,
        offset: offset,
      ),
      cancelled,
    )) {
      if (cancelled()) return;
      final day = colomboDay(slot.startsAt);
      if (!day.isBefore(until)) return;
      if (day.isBefore(from) ||
          !slot.available ||
          slot.remainingCapacity < people ||
          slot.id <= 0 ||
          slot.currency != 'LKR' ||
          slot.date != bookingDay(day) ||
          !_validTime(slot.startsAt, slot.endsAt, slot.totalAmount) ||
          !ids.add(slot.id)) {
        continue;
      }
      yield BookingAlternative(
        day: day,
        startsAt: slot.startsAt,
        endsAt: slot.endsAt,
        slotId: slot.id,
        label: label,
        listingId: alternateListing,
      );
    }
  }

  Stream<BookingAlternative> stays({
    required int listing,
    required int guests,
    required int nights,
    required DateTime from,
    required DateTime until,
    required bool Function() cancelled,
    int? room,
    String? roomType,
    String? label,
    int? alternateListing,
  }) async* {
    final lastCheckout = colomboDay(now()).add(const Duration(days: 365));
    for (
      var day = from;
      day.isBefore(until) && !cancelled();
      day = day.add(const Duration(days: 1))
    ) {
      final checkout = day.add(Duration(days: nights));
      if (checkout.isAfter(lastCheckout)) return;
      final quote = await discovery.checkHomestayAvailability(
        listingId: listing,
        checkIn: bookingDay(day),
        checkOut: bookingDay(checkout),
        guests: guests,
        roomId: room,
      );
      if (cancelled()) return;
      if (quote.listingId != listing ||
          quote.checkIn != bookingDay(day) ||
          quote.checkOut != bookingDay(checkout) ||
          quote.nights != nights ||
          quote.guests != guests ||
          quote.currency != 'LKR') {
        throw const FormatException('Invalid alternative stay quote.');
      }
      final available = quote.availableRooms.where((candidate) {
        final rate = candidate.nightlyPrice ?? quote.nightlyRate;
        final total = homestayTotal(rate, nights);
        return candidate.id > 0 &&
            candidate.isActive &&
            candidate.capacity >= guests &&
            (room == null || candidate.id == room) &&
            (roomType == null || candidate.roomType == roomType) &&
            total != null &&
            (double.tryParse(total) ?? 0) > 0;
      }).firstOrNull;
      if (available != null) {
        yield BookingAlternative(
          day: day,
          checkOut: checkout,
          roomId: available.id,
          label: label ?? available.label,
          listingId: alternateListing,
        );
      }
    }
  }

  Stream<T> candidates<T>(
    Future<({List<T> items, int? next})> Function(int cursor) load,
    int Function(T) id, bool Function() cancelled,
  ) async* {
    final seen = <int>{};
    int? cursor = 0;
    while (cursor != null && !cancelled()) {
      final page = await load(cursor);
      if (cancelled()) return;
      for (final item in page.items) {
        if (seen.add(id(item))) yield item;
      }
      cursor = page.next;
    }
  }
}
