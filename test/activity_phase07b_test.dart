import 'dart:async';
import 'dart:convert';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/bookings/services/booking_payment_service.dart';
import 'package:ceylongo/features/categories/models/discovery_models.dart';
import 'package:ceylongo/features/categories/screens/activities_category_screen.dart';
import 'package:ceylongo/features/categories/screens/activity_detail_screen.dart';
import 'package:ceylongo/features/categories/services/discovery_service.dart';
import 'package:ceylongo/features/categories/widgets/category_page_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> getToken() async => 'mock-token';

  @override
  Future<UserModel?> getUser() async => null;
}

http.Response _json(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

Map<String, Object> _listing(int id, String title, String district) => {
  'id': id,
  'title': title,
  'district': district,
  'locality': 'Lagoon',
  'price_per_participant': '2500.00',
  'latitude': 7.7105,
  'longitude': 81.7082,
  'activity': {
    'category': 'water-activities',
    'min_participants': 1,
    'max_participants': 3,
  },
  'photos': [],
};

void main() {
  testWidgets(
    'automatic district clears while manual district and other filters persist',
    (tester) async {
      final requests = <Map<String, String>>[];
      final stale = Completer<http.Response>();
      final api = ApiClient(
        client: MockClient((request) async {
          requests.add(request.url.queryParameters);
          if (requests.length == 1) return stale.future;
          return _json({
            'items': [
              _listing(230, '[QA-SP] Lagoon Kayaking Check', 'Vavuniya'),
              _listing(27, 'A different district', 'Jaffna'),
            ],
          });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ActivitiesCategoryScreen(apiClient: api)),
      );
      await tester.enterText(
        find.byKey(const Key('activities_search')),
        ' vAVUNIYA ',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(requests.last['destination'], 'Vavuniya');
      expect(find.text('Vavuniya').first.hitTestable(), findsOneWidget);
      expect(find.text('[QA-SP] Lagoon Kayaking Check'), findsOneWidget);
      expect(find.text('A different district'), findsNothing);
      stale.complete(
        _json({
          'items': [_listing(19, 'Stale result', 'Galle')],
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stale result'), findsNothing);

      await tester.tap(find.byKey(const Key('activities_category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Water activities').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('activities_sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Price high to low').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(requests.last['destination'], isNull);
      expect(requests.last['category'], 'water-activities');
      expect(requests.last['sort'], 'price_desc');

      final search = find.byKey(const Key('activities_search'));
      await tester.enterText(search, 'Jaffna');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(requests.last['destination'], 'Jaffna');
      await tester.enterText(search, '[QA-SP]');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(requests.last['destination'], isNull);
      expect(find.text('[QA-SP] Lagoon Kayaking Check'), findsOneWidget);

      await tester.enterText(search, 'Vavuniya');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(CategoryChipFilterRow),
          matching: find.text('Vavuniya'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(requests.last['destination'], 'Vavuniya');
      expect(requests.last['category'], 'water-activities');
      expect(requests.last['sort'], 'price_desc');
      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();
      expect(requests.last, {'limit': '20', 'sort': 'newest', 'offset': '0'});
    },
  );

  testWidgets('literal title search follows server cursors and deduplicates', (
    tester,
  ) async {
    final offsets = <String?>[];
    final api = ApiClient(
      client: MockClient((request) async {
        final offset = request.url.queryParameters['offset'];
        offsets.add(offset);
        expect(request.url.queryParameters['destination'], isNull);
        final qa = _listing(230, '[QA-SP] Lagoon Kayaking Check', 'Ampara');
        return _json(switch (offset) {
          '0' => {
            'items': [_listing(1, 'Hiking', 'Galle')],
            'next_offset': 20,
          },
          '20' => {
            'items': [qa],
            'next_offset': 40,
          },
          _ => {
            'items': [qa, _listing(231, '[QA-SP] Cycling', 'Colombo')],
          },
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: ActivitiesCategoryScreen(apiClient: api)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('activities_search')),
      '[qa-sp]',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(offsets, ['0', '20']);
    await tester.tap(find.text('Load more activities'));
    await tester.pumpAndSettle();
    expect(offsets, ['0', '20', '40']);
    expect(find.text('[QA-SP] Lagoon Kayaking Check'), findsOneWidget);
    expect(find.textContaining('per person'), findsWidgets);
    expect(find.text('View Details'), findsWidgets);
    await tester.enterText(
      find.byKey(const Key('activities_search')),
      'cycling',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(offsets, ['0', '20', '40']);
    expect(find.text('[QA-SP] Cycling'), findsOneWidget);
    expect(find.text('[QA-SP] Lagoon Kayaking Check'), findsNothing);
  });

  testWidgets(
    'new text shares an in-flight page and failed pages retry the same offset',
    (tester) async {
      final pending = Completer<http.Response>();
      final offsets = <String?>[];
      final api = ApiClient(
        client: MockClient((request) async {
          final offset = request.url.queryParameters['offset'];
          offsets.add(offset);
          if (offset == '0') return pending.future;
          if (offsets.length == 2) return _json({'detail': 'Retry'}, 503);
          return _json({
            'items': [_listing(2, 'Cycling', 'Galle')],
          });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: ActivitiesCategoryScreen(apiClient: api)),
      );
      final search = find.byKey(const Key('activities_search'));
      await tester.enterText(search, 'hiking');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(search, 'cycling');
      await tester.pump(const Duration(milliseconds: 300));
      expect(offsets, ['0']);
      pending.complete(
        _json({
          'items': [_listing(1, 'Hiking', 'Galle')],
          'next_offset': 20,
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hiking'), findsNothing);
      expect(offsets, ['0', '20']);
      await tester.tap(find.text('Unable to load activities. Retry'));
      await tester.pumpAndSettle();
      expect(offsets, ['0', '20', '20']);
      expect(find.text('Cycling'), findsOneWidget);
    },
  );

  testWidgets(
    'Colombo date, paged quotes, conflict refresh, and Maps fallback',
    (tester) async {
      final storage = _Storage();
      final offsets = <String?>[];
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      var launches = 0;
      messenger.setMockMethodCallHandler(launcher, (call) async {
        expect(call.method, 'launch');
        launches++;
        return false;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
      var conflicts = 0;
      var saved = false;
      final api = ApiClient(
        storageService: storage,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/availability')) {
            final params = request.url.queryParameters;
            expect(params['date'], '2026-12-24');
            expect(params['participants'], '1');
            offsets.add(params['offset']);
            if (conflicts > 0) return _json([]);
            final slot = {
              'id': 100,
              'date': '2026-12-24',
              'starts_at': '2026-12-23T19:30:00Z',
              'ends_at': '2026-12-23T21:30:00Z',
              'remaining_capacity': 3,
              'available': true,
              'total_amount': '2500.00',
            };
            return _json(
              params['offset'] == '0'
                  ? List.filled(100, {...slot, 'available': false})
                  : [slot],
            );
          }
          if (request.url.path.endsWith('/activities/wishlist')) {
            return _json({'items': []});
          }
          if (request.url.path.endsWith('/230/wishlist')) {
            expect(request.method, 'PUT');
            saved = true;
            return _json({'saved': true});
          }
          if (request.url.path.endsWith('/bookings')) {
            expect(request.method, 'POST');
            final body = jsonDecode(request.body) as Map;
            expect(body['slot_id'], 100);
            expect(body['expected_total'], '2500.00');
            conflicts++;
            return _json({'detail': 'Session was just booked'}, 409);
          }
          return _json({
            ..._listing(230, 'Lagoon Kayaking', 'Batticaloa'),
            'photos': [
              {'image_url': '/api/v1/listings/230/photos/228'},
            ],
          });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ActivityDetailScreen(
            listingId: 230,
            storageService: storage,
            discoveryService: DiscoveryService(apiClient: api),
            bookingService: BookingPaymentService(apiClient: api),
            now: () => DateTime.utc(2026, 12, 23, 19),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(offsets, ['0', '100']);
      expect(find.text('No image available'), findsOneWidget);
      await tester.tap(find.byTooltip('Save to wishlist'));
      await tester.pumpAndSettle();
      expect(saved, isTrue);
      expect(find.byTooltip('Remove from wishlist'), findsOneWidget);
      await tester.ensureVisible(find.text('Get Directions'));
      await tester.tap(find.text('Get Directions'));
      await tester.pumpAndSettle();
      expect(launches, 1);
      expect(find.textContaining('Could not open Google Maps'), findsOneWidget);
      await tester.ensureVisible(find.text('Copy Maps Link'));
      await tester.tap(find.text('Copy Maps Link'));
      await tester.pumpAndSettle();
      final url = Uri.parse(copied!);
      expect(url.path, '/maps/dir/');
      expect(url.queryParameters['destination'], '7.7105,81.7082');
      // Let the queued Maps snackbars clear the viewport before tapping booking.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final book = find.byKey(const Key('activity_book_btn'));
      await tester.ensureVisible(book);
      await tester.pumpAndSettle();
      expect(find.text('Booking summary'), findsOneWidget);
      expect(find.text('01:00 \u2013 03:00 (Asia/Colombo)'), findsWidgets);
      await tester.tap(book);
      await tester.pumpAndSettle();
      expect(conflicts, 1);
      expect(offsets.last, '0');
      expect(tester.widget<ElevatedButton>(book).onPressed, isNull);
      expect(find.text('Session was just booked'), findsOneWidget);
    },
  );

  testWidgets('authenticated My Activity Bookings opens the correct route', (
    tester,
  ) async {
    final api = ApiClient(
      client: MockClient((_) async => _json({'items': []})),
    );
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          '/activity/bookings': (_) =>
              const Scaffold(body: Text('Activity history route')),
        },
        home: ActivitiesCategoryScreen(
          apiClient: api,
          storageService: _Storage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Activity Bookings'));
    await tester.pumpAndSettle();
    expect(find.text('Activity history route'), findsOneWidget);
  });

  test('known QA photo allows an alternate image and keeps the listing', () {
    final listing = ActivityListingModel.fromJson({
      ..._listing(230, 'Lagoon Kayaking', 'Batticaloa'),
      'latitude': 'Infinity',
      'photos': [
        {'image_url': '/api/listings/230/photos/228'},
        {'image_url': '/api/v1/listings/230/photos/228'},
        {'image_url': '/api/v1/listings/230/photos/700'},
      ],
    });
    expect(listing.id, 230);
    expect(listing.hasValidCoordinates, isFalse);
    expect(listing.displayCoverImageUrl, endsWith('/photos/700'));
    final other = ActivityListingModel.fromJson({
      ..._listing(231, 'Another Activity', 'Batticaloa'),
      'photos': [
        {'image_url': '/api/listings/231/photos/228'},
        {'image_url': '/api/listings/230/photos/228'},
      ],
    });
    expect(other.displayCoverImageUrl, endsWith('/listings/231/photos/228'));
    final sharedUrl = ActivityListingModel.fromJson({
      ..._listing(231, 'Another Activity', 'Batticaloa'),
      'photos': [
        {'image_url': '/api/listings/230/photos/228'},
      ],
    });
    expect(
      sharedUrl.displayCoverImageUrl,
      endsWith('/listings/230/photos/228'),
    );
  });
}
