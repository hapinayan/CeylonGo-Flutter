import 'package:ceylongo/features/bookings/models/booking_listing.dart';
import 'package:ceylongo/features/bookings/models/booking_models.dart';
import 'package:ceylongo/features/bookings/screens/my_bookings_screen.dart';
import 'package:ceylongo/features/bookings/services/booking_payment_service.dart';
import 'package:ceylongo/features/bookings/widgets/booking_payment_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BookingRecord booking({
  int id = 109,
  String start = '2026-12-10T18:30:00',
  String end = '2026-12-11T18:30:00',
}) => BookingRecord.fromJson({
  'id': id,
  'listing_id': 42,
  'starts_at': start,
  'ends_at': end,
  'created_at': '2026-12-09T07:00:00',
  'status': 'pending',
  'quantity': 2,
  'booking_reference': 'REF-$id',
  'total_amount': '4200.00',
});

class _Service extends BookingPaymentService {
  _Service(this.category);

  final String? category;
  int paymentRequests = 0;
  int listingReads = 0;
  int detailReads = 0;
  PaymentRecord? payment;

  @override
  Future<List<BookingRecord>> getMyBookings({
    int limit = 50,
    int? beforeId,
    String? category,
  }) async => [booking(), booking(id: 110)];

  @override
  Future<BookingListing> getPublicBookingListing(int listingId) async {
    listingReads++;
    if (category == null) throw StateError('Unavailable');
    return BookingListing(title: 'Actual listing', category: category);
  }

  @override
  Future<BookingRecord> getBookingDetails(int bookingId) async {
    detailReads++;
    final result = booking(id: bookingId);
    return payment == null ? result : result.withPayment(payment!);
  }

  @override
  Future<BookingRecord> getHomestayBookingDetails(
    int listingId,
    int bookingId,
  ) => getBookingDetails(bookingId);

  @override
  Future<PaymentRecord> processSimulatedPayment({
    required int bookingId,
    required String requestKey,
    required int attemptNo,
    required String simulateOutcome,
  }) async {
    paymentRequests++;
    return payment = PaymentRecord(
      id: 1,
      bookingId: bookingId,
      requestKey: requestKey,
      attemptNo: attemptNo,
      method: 'simulated',
      status: 'demo_succeeded',
      displayAmount: '4200.00',
    );
  }
}

void main() {
  test(
    'converts UTC, naive UTC and explicit offsets to the Colombo stay date',
    () {
      for (final start in [
        '2026-12-10T18:30:00',
        '2026-12-10T18:30:00Z',
        '2026-12-11T00:00:00+05:30',
      ]) {
        expect(
          booking(start: start).scheduleLabel(showTime: false),
          '2026-12-11 to 2026-12-12',
        );
      }
      expect(
        booking(start: '2026-12-10T19:15:00Z').scheduleLabel(showTime: true),
        '2026-12-11 00:45 to 2026-12-12 00:00 (Sri Lanka time)',
      );
      expect(
        booking(
          start: '2026-12-11',
          end: '2026-12-12',
        ).scheduleLabel(showTime: true),
        '2026-12-11 to 2026-12-12',
      );
    },
  );

  test('missing dates are displayed as unavailable', () {
    final result = BookingRecord.fromJson({'id': 1, 'listing_id': 42});
    expect(result.scheduleLabel(showTime: true), 'Dates unavailable');
  });

  test('listing information uses actual media and inventory labels', () {
    final result = BookingListing.fromJson({
      'title': ' Guest house ',
      'category': 'homestay',
      'media': [
        {'sort_order': 2, 'image_url': '/second'},
        {'sort_order': 1, 'image_url': '/cover'},
        {'sort_order': 0, 'image_url': ''},
      ],
      'units': [
        {'id': 5, 'label': 'Garden room'},
        {'id': 6, 'label': ''},
      ],
    });
    expect(result.title, 'Guest house');
    expect(result.imageUrl, '/cover');
    expect(result.unitLabels, {5: 'Garden room'});
    expect(BookingListing.fromJson({}).title, isNull);
  });

  for (final (category, label) in [
    ('homestay', 'Homestay'),
    ('adventure', 'Activity'),
    ('guide', 'Local Guide'),
    ('bike', 'Bike Rental'),
    ('bicycle', 'Bicycle Rental'),
    (null, null),
  ]) {
    testWidgets(
      'booking history and details for ${category ?? 'missing listing'}',
      (tester) async {
        final service = _Service(category);
        await tester.pumpWidget(
          MaterialApp(home: MyBookingsScreen(service: service)),
        );
        await tester.pumpAndSettle();
        expect(service.listingReads, 1);
        expect(service.detailReads, 0);
        expect(
          find.text(label ?? 'Listing details unavailable'),
          findsNWidgets(2),
        );
        expect(find.text('REF-109'), findsOneWidget);
        final expectedSchedule = category == 'homestay'
            ? '2026-12-11 to 2026-12-12'
            : '2026-12-11 00:00 to 2026-12-12 00:00 (Sri Lanka time)';
        expect(find.text(expectedSchedule), findsNWidgets(2));
        await tester.tap(find.text('View booking details').first);
        await tester.pumpAndSettle();
        expect(find.text('Cancel Booking'), findsOneWidget);
        expect(find.text('Not selected yet'), findsOneWidget);
        expect(service.detailReads, 1);
      },
    );
  }

  for (final exit in ['Done', 'View My Bookings', 'System Back']) {
    testWidgets('$exit clears the submitted booking form', (tester) async {
      final service = _Service('homestay');
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Booking form')),
          routes: {
            '/home': (_) => const Scaffold(body: Text('Main Home')),
            '/bookings': (_) => const Scaffold(body: Text('Booking history')),
          },
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => BookingPaymentScreen(
            booking: booking(),
            service: service,
            serviceTitle: 'Guest house',
            summarySubtitle: '2 guests',
            dateOnly: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final simulate = find.byKey(const Key('simulate_payment_success_btn'));
      await tester.ensureVisible(simulate);
      await tester.tap(simulate);
      await tester.pumpAndSettle();
      expect(
        find.text('Booking Request Submitted Successfully'),
        findsOneWidget,
      );
      expect(find.text('Provider confirmation is pending.'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(service.paymentRequests, 1);
      if (exit == 'System Back') {
        await tester.binding.handlePopRoute();
      } else {
        final button = find.text(exit);
        await tester.ensureVisible(button);
        await tester.tap(button);
      }
      await tester.pumpAndSettle();
      if (exit != 'Done') {
        expect(find.text('Booking history'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(find.text('Main Home'), findsOneWidget);
      expect(find.text('Booking form', skipOffstage: false), findsNothing);
      expect(navigator.currentState!.canPop(), isFalse);
      expect(service.paymentRequests, 1);
    });
  }
}
