import 'dart:convert';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/categories/screens/local_guides_category_screen.dart';
import 'package:ceylongo/features/categories/screens/tour_guide_detail_screen.dart';
import 'package:ceylongo/features/categories/services/discovery_service.dart';
import 'package:ceylongo/features/categories/widgets/category_page_scaffold.dart';
import 'package:ceylongo/features/tour_guides/models/tour_guide_models.dart';
import 'package:ceylongo/features/tour_guides/services/tour_guide_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Guest extends SecureStorageService {
  @override
  Future<String?> getToken() async => null;
}

Map<String, Object> guide(int id, String district, String town) => {
  'listing': {
    'id': id,
    'title': 'Guide $id',
    'district': district,
    'locality': town,
    'latitude': 7.5,
    'longitude': 81.5,
    'media': [
      {'image_url': '/api/listings/231/photos/229'},
    ],
  },
  'profile': {
    'languages': [
      {
        'language_code': id == 231 ? 'ta' : 'en',
        'language_name': id == 231 ? 'Tamil' : 'English',
      },
    ],
  },
  'packages': [
    {
      'id': 249,
      'title': 'Walk',
      'price': 6000,
      'pricing_type': 'per_group',
      'max_people': 4,
      'duration_hours': 2,
    },
    {
      'id': 250,
      'title': 'Cycle',
      'price': 7000,
      'pricing_type': 'per_person',
      'max_people': 4,
      'duration_hours': 2,
    },
  ],
};

http.Response json(Object value) => http.Response(jsonEncode(value), 200);

void main() {
  test('the known swatch is scoped to guide 231 and price retains the package unit', () {
    final qa = TourGuideSummaryModel.fromJson(
      guide(231, 'Batticaloa', 'Kallady'),
    );
    final other = TourGuideSummaryModel.fromJson(guide(57, 'Badulla', 'Ella'));
    expect(qa.primaryImageUrl, isNull);
    expect(other.primaryImageUrl, isNotNull);
    expect(qa.minPackagePrice, 6000);
    expect(qa.minPackagePricingType, 'per_group');
  });

  testWidgets(
    'all districts, exact district selection, and town and title across pages',
    (tester) async {
      final pages = <String?>[];
      final api = TourGuideApiService(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/57')) {
            return json(guide(57, 'Badulla', 'Ella'));
          }
          if (request.url.path.endsWith('/availability')) return json([]);
          final offset = request.url.queryParameters['offset'];
          pages.add(offset);
          return offset == '0'
              ? json({
                  'items': [guide(231, 'Batticaloa', 'Kallady')],
                  'next_offset': 1,
                })
              : json({
                  'items': [guide(57, 'Badulla', 'Ella')],
                });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: LocalGuidesCategoryScreen(
            guideService: api,
            storageService: _Guest(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      CategoryChipFilterRow chips() =>
          tester.widget(find.byType(CategoryChipFilterRow));
      expect(chips().options.toSet(), hasLength(26));
      expect(chips().options, isNot(contains('Ella')));
      Future<void> search(String term) async {
        await tester.enterText(
          find.byKey(const Key('guides_search_field')),
          term,
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
      }

      await search('  BATTICALOA ');
      expect(chips().selected, 'Batticaloa');
      await search('Ella');
      expect(chips().selected, 'All');
      expect(find.text('Guide 57'), findsOneWidget);
      await search(' GUIDE   231 ');
      expect(find.text('Guide 231'), findsOneWidget);
      expect(find.text('From LKR 6,000 per group'), findsOneWidget);
      await search('');
      await tester.tap(find.text('All languages'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(find.text('Guide 57'), findsOneWidget);
      expect(find.text('Guide 231'), findsNothing);
      expect(pages, ['0', '1']);
      for (final action in ['guide_details_btn_57', 'guide_book_btn_57']) {
        final button = find.byKey(Key(action));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        final screen = tester.widget<TourGuideDetailScreen>(
          find.byType(TourGuideDetailScreen),
        );
        expect(screen.listingId, 57);
        expect(screen.openBooking, action == 'guide_book_btn_57');
        Navigator.of(tester.element(find.byType(TourGuideDetailScreen))).pop();
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'date-scoped quotes show Colombo time and preserve group totals',
    (tester) async {
      final queries = <Map<String, String>>[];
      final client = ApiClient(
        client: MockClient((request) async {
          if (!request.url.path.endsWith('/availability')) {
            return json(guide(231, 'Batticaloa', 'Kallady'));
          }
          final query = request.url.queryParameters;
          queries.add(query);
          if (query['date'] != '2026-12-24') return json([]);
          final packageId = int.parse(query['package_id']!);
          return json([
            {
              'id': 100,
              'package_id': packageId,
              'available': true,
              'capacity': 4,
              'starts_at': '2026-12-23T20:30:00Z',
              'ends_at': '2026-12-23T22:30:00Z',
              'total_amount': packageId == 249
                  ? 6000
                  : 7000 * int.parse(query['participants']!),
            },
          ]);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TourGuideDetailScreen(
            listingId: 231,
            now: () => DateTime.utc(2026, 12, 23, 19),
            discoveryService: DiscoveryService(apiClient: client),
            storageService: _Guest(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(queries.single['date'], '2026-12-24');
      expect(find.textContaining('2:00 AM'), findsWidgets);
      expect(find.text('Total: LKR 6,000'), findsOneWidget);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      String? copied;
      var launchAttempts = 0;
      messenger.setMockMethodCallHandler(launcher, (_) async {
        launchAttempts++;
        return false;
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(launcher, null);
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });
      await tester.ensureVisible(find.text('Get Directions'));
      await tester.tap(find.text('Get Directions'));
      await tester.pumpAndSettle();
      expect(launchAttempts, 1);
      expect(find.textContaining('Could not open Maps'), findsOneWidget);
      await tester.tap(find.text('Copy Maps Link'));
      await tester.pumpAndSettle();
      expect(Uri.parse(copied!).queryParameters['destination'], '7.5,81.5');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final plus = find.widgetWithIcon(IconButton, Icons.add_circle_outline);
      await tester.ensureVisible(plus);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(find.text('Total: LKR 6,000'), findsOneWidget);
      await tester.ensureVisible(find.text('Cycle'));
      await tester.tap(find.text('Cycle'));
      await tester.pumpAndSettle();
      expect(queries.last['participants'], '2');
      expect(find.text('Total: LKR 14,000'), findsOneWidget);
      final date = find.textContaining('Select Date:');
      await tester.ensureVisible(date);
      await tester.tap(date);
      await tester.pumpAndSettle();
      await tester.tap(find.text('25'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(queries.any((query) => query['date'] == '2026-12-25'), isTrue);
      expect(find.textContaining('No available sessions'), findsOneWidget);
      expect(find.text('Booking summary'), findsNothing);
      expect(
        tester
            .widget<ElevatedButton>(find.byKey(const Key('guide_book_btn')))
            .onPressed,
        isNull,
      );
    },
  );
}
