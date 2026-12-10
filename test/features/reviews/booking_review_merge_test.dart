import 'dart:convert';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/bookings/models/booking_listing.dart';
import 'package:ceylongo/features/bookings/models/booking_models.dart';
import 'package:ceylongo/features/bookings/screens/my_bookings_screen.dart';
import 'package:ceylongo/features/bookings/services/booking_payment_service.dart';
import 'package:ceylongo/features/reviews/services/reviews_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> getToken() async => 'fixture-traveler-token';
}

class _BookingService extends BookingPaymentService {
  _BookingService(String status)
    : record = BookingRecord.fromJson({
        'id': 109,
        'listing_id': 22,
        'booking_reference': 'HS-109',
        'status': status,
        'starts_at': '2026-12-10T18:30:00',
        'ends_at': '2026-12-11T18:30:00',
      });

  final BookingRecord record;

  @override
  Future<List<BookingRecord>> getMyBookings({
    int limit = 50,
    int? beforeId,
    String? category,
  }) async => [record];

  @override
  Future<BookingRecord> getHomestayBookingDetails(
    int listingId,
    int bookingId,
  ) async => record;

  @override
  Future<BookingListing> getPublicBookingListing(int listingId) async =>
      const BookingListing(title: 'Banyan Homestay', category: 'homestay');
}

Future<void> _openDetails(
  WidgetTester tester,
  String status,
  ReviewsService service,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MyBookingsScreen(
        service: _BookingService(status),
        reviewsService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('View booking details'));
  await tester.pumpAndSettle();
  expect(find.text('2026-12-11 to 2026-12-12'), findsWidgets);
}

void main() {
  const reviewAction = 'Rate & Review / View My Review';

  testWidgets(
    'completed booking shows a review using the same traveler session',
    (tester) async {
      final methods = <String>[];
      final service = ReviewsService(
        apiClient: ApiClient(
          storageService: _Storage(),
          client: MockClient((request) async {
            expect(request.url.path, '/api/v1/bookings/109/review');
            expect(
              request.headers['authorization'],
              'Bearer fixture-traveler-token',
            );
            methods.add(request.method);
            const headers = {'content-type': 'application/json'};
            if (request.method == 'GET') {
              return http.Response(
                '{"detail":"No review found for this booking."}',
                404,
                headers: headers,
              );
            }
            expect(jsonDecode(request.body), {
              'rating': 5,
              'comment': 'Lovely stay',
            });
            return http.Response(
              jsonEncode({
                'id': 8,
                'booking_id': 109,
                'listing_id': 22,
                'rating': 5,
                'comment': 'Lovely stay',
                'status': 'published',
              }),
              201,
              headers: headers,
            );
          }),
        ),
      );
      await _openDetails(tester, 'completed', service);
      expect(find.text('Cancel Booking'), findsNothing);
      expect(find.text('Select Payment Method'), findsNothing);
      await tester.ensureVisible(find.text(reviewAction));
      await tester.tap(find.text(reviewAction));
      await tester.pumpAndSettle();
      expect(methods, ['GET']);
      expect(find.text('Banyan Homestay'), findsWidgets);
      await tester.tap(find.byIcon(Icons.star_border).last);
      await tester.enterText(find.byType(TextField), 'Lovely stay');
      final submit = find.text('Submit Review');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(methods, ['GET', 'POST']);
      expect(
        find.text('Thank you! Your review has been saved.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'pending booking retains payment and cancellation without a review action',
    (tester) async {
      final service = ReviewsService(
        apiClient: ApiClient(
          client: MockClient(
            (_) async => throw StateError('Unexpected review request'),
          ),
        ),
      );
      await _openDetails(tester, 'pending', service);
      expect(find.text(reviewAction), findsNothing);
      expect(find.text('Select Payment Method'), findsOneWidget);
      expect(find.text('Cancel Booking'), findsOneWidget);
    },
  );
}
