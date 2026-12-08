import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ceylongo/features/reviews/models/review_models.dart';
import 'package:ceylongo/features/reviews/widgets/review_form_sheet.dart';

void main() {
  group('Review models', () {
    test('parses zero-review summary with null average_rating', () {
      final summary = ListingRatingSummary.fromJson({
        'listing_id': 144,
        'average_rating': null,
        'total_reviews': 0,
        'breakdown': {
          'five_star': 0,
          'four_star': 0,
          'three_star': 0,
          'two_star': 0,
          'one_star': 0,
        },
      });
      expect(summary.listingId, 144);
      expect(summary.averageRating, isNull);
      expect(summary.totalReviews, 0);
    });

    test('parses populated PublicListingReviewsResponse and ProviderReviewsResponse', () {
      final pub = PublicListingReviewsResponse.fromJson({
        'summary': {
          'listing_id': 182,
          'average_rating': 4.5,
          'total_reviews': 2,
          'breakdown': {'five_star': 1, 'four_star': 1},
        },
        'items': [
          {
            'id': 10,
            'listing_id': 182,
            'rating': 5,
            'comment': 'Smooth ride',
            'reviewer_name': 'Amaya',
            'verified_booking': true,
            'created_at': '2026-12-08T10:00:00Z',
          }
        ],
        'total': 2,
        'page': 1,
        'limit': 5,
        'pages': 1,
      });
      expect(pub.summary.averageRating, 4.5);
      expect(pub.items.first.verifiedBooking, isTrue);
      expect(pub.items.first.reviewerName, 'Amaya');

      final prov = ProviderReviewsResponse.fromJson({
        'summary': {'listing_id': 0, 'average_rating': 4.5, 'total_reviews': 2},
        'items': [
          {
            'id': 10,
            'listing_id': 182,
            'listing_title': 'Yamaha FZ-S',
            'service_category': 'bike',
            'reviewer_name': 'Amaya',
            'rating': 5,
            'comment': 'Smooth ride',
            'created_at': '2026-12-08T10:00:00Z',
          }
        ],
        'total': 1,
      });
      expect(prov.summary.totalReviews, 2);
      expect(prov.items.first.listingTitle, 'Yamaha FZ-S');
    });
  });

  testWidgets('ReviewFormSheet renders 5 stars and updates rating description', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReviewFormSheet(
            bookingId: 10,
            serviceName: 'Test Homestay',
            bookingReference: 'STAY-10',
          ),
        ),
      ),
    );

    expect(find.text('Rate & Review'), findsOneWidget);
    expect(find.text('Select 1 to 5 stars'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.star_border).last);
    await tester.pump();
    expect(find.text('5 Stars — Excellent'), findsOneWidget);
  });
}
