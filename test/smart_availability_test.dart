import 'dart:async';
import 'dart:convert';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/categories/screens/activity_detail_screen.dart';
import 'package:ceylongo/features/categories/screens/homestay_detail_screen.dart';
import 'package:ceylongo/features/categories/screens/tour_guide_detail_screen.dart';
import 'package:ceylongo/features/categories/services/availability_suggestions_service.dart';
import 'package:ceylongo/features/categories/services/discovery_service.dart';
import 'package:ceylongo/features/categories/widgets/availability_suggestions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Guest extends SecureStorageService {
  @override
  Future<String?> getToken() async => null;
}

DateTime _now() => DateTime.utc(2026, 12, 23, 19);
http.Response _json(Object value) => http.Response(jsonEncode(value), 200);

Map<String, Object> _slot(
  int id, {
  bool available = true,
  int capacity = 3,
  String date = '2026-12-25',
}) => {
  'id': id,
  'package_id': 7,
  'available': available,
  'capacity': capacity,
  'remaining_capacity': capacity,
  'date': date,
  'starts_at': '${date}T01:30:00Z',
  'ends_at': '${date}T03:30:00Z',
  'total_amount': '3200.00',
  'currency': 'LKR',
};

void main() {
  test('Guide alternatives reject closed, busy and insufficient quotes and page to next window', () async {
    final offsets = <String?>[];
    final discovery = DiscoveryService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          final query = request.url.queryParameters;
          expect(query['participants'], '2');
          expect(query['package_id'], '7');
          offsets.add(query['offset']);
          return _json(
            query['offset'] == '0'
                ? List.generate(100, (i) => _slot(i + 1, available: false))
                : [
                    _slot(101, capacity: 1),
                    _slot(102),
                    _slot(103, date: '2027-02-06'),
                  ],
          );
        }),
      ),
    );
    final options = await AvailabilitySuggestionsService(discovery, _now)
        .guides(
          listing: 170,
          package: 7,
          people: 2,
          from: DateTime.utc(2026, 12, 24),
          until: DateTime.utc(2027, 1, 23),
          cancelled: () => false,
        )
        .toList();
    expect(options.map((option) => option.slotId), [102]);
    expect(offsets, ['0', '100']);
    expect(colomboDay(_now()), DateTime.utc(2026, 12, 24));
  });

  test(
    'Homestay suggestions preserve three nights, specific room and guests',
    () async {
      final discovery = DiscoveryService(
        apiClient: ApiClient(
          client: MockClient((request) async {
            final query = request.url.queryParameters;
            expect(query['room_id'], '3');
            expect(query['guests'], '4');
            final start = DateTime.parse(query['check_in']!);
            final end = DateTime.parse(query['check_out']!);
            expect(end.difference(start).inDays, 3);
            return _json({
              'listing_id': 1,
              'check_in': query['check_in'],
              'check_out': query['check_out'],
              'guests': 4,
              'nights': 3,
              'nightly_rate': '1000.00',
              'available_rooms': start.day == 25
                  ? [
                      {
                        'id': 3,
                        'label': 'Family room',
                        'capacity': 4,
                        'is_active': true,
                      },
                    ]
                  : [],
            });
          }),
        ),
      );
      final options = await AvailabilitySuggestionsService(discovery, _now)
          .stays(
            listing: 1,
            guests: 4,
            nights: 3,
            room: 3,
            from: DateTime.utc(2026, 12, 24),
            until: DateTime.utc(2026, 12, 27),
            cancelled: () => false,
          )
          .toList();
      expect(options.single.day, DateTime.utc(2026, 12, 25));
      expect(options.single.checkOut, DateTime.utc(2026, 12, 28));
      expect(options.single.roomId, 3);
    },
  );

  testWidgets(
    'activity suggestion never enables booking until freshly quoted',
    (tester) async {
      final fresh = Completer<http.Response>();
      final requests = <String?>[];
      final api = ApiClient(
        client: MockClient((request) async {
          if (!request.url.path.endsWith('/availability')) {
            return _json({
              'id': 27,
              'title': 'Kayaking',
              'price_per_participant': '3200',
              'activity': {'min_participants': 1, 'max_participants': 3},
              'photos': [],
            });
          }
          final date = request.url.queryParameters['date'];
          requests.add(date);
          if (date == null) return _json([_slot(123)]);
          if (date == '2026-12-25') return fresh.future;
          return _json([]);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ActivityDetailScreen(
            listingId: 27,
            now: _now,
            storageService: _Guest(),
            discoveryService: DiscoveryService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final book = find.byKey(const Key('activity_book_btn'));
      expect(tester.widget<ElevatedButton>(book).onPressed, isNull);
      final option = find.textContaining('7:00 AM');
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pump();
      expect(requests, ['2026-12-24', null, '2026-12-25']);
      expect(tester.widget<ElevatedButton>(book).onPressed, isNull);
      fresh.complete(_json([_slot(123)]));
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(book).onPressed, isNotNull);
    },
  );

  testWidgets(
    'QA guide keeps identity until another available package or listing is selected',
    (tester) async {
      final retrieved = <String>[];
      Map<String, Object> guide(int id) => {
        'listing': {'id': id, 'title': 'Guide $id', 'district': 'Batticaloa'},
        'packages': [
          {
            'id': id == 231 ? 6 : 7,
            'title': 'Heritage walk',
            'price': '3200',
            'max_people': 4,
            'duration_hours': 2,
            'pricing_type': 'per_group',
          },
        ],
      };
      final api = ApiClient(
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/tour-guides')) {
            return _json({
              'items': [guide(66)],
            });
          }
          if (path.endsWith('/availability')) {
            return _json(path.contains('/231/') ? [] : [_slot(40)]);
          }
          final id = int.parse(path.split('/').last);
          retrieved.add('$id');
          return _json(guide(id));
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TourGuideDetailScreen(
            listingId: 231,
            now: _now,
            storageService: _Guest(),
            discoveryService: DiscoveryService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('No available sessions'), findsOneWidget);
      final others = find.text('Check alternative packages or listings');
      await tester.ensureVisible(others);
      await tester.tap(others);
      await tester.pumpAndSettle();
      expect(retrieved, ['231']);
      final suggestion = find.text('Guide 66 · Heritage walk');
      await tester.ensureVisible(suggestion);
      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      expect(retrieved, ['231', '66']);
      expect(find.text('Booking summary'), findsOneWidget);
    },
  );

  testWidgets(
    'retry keeps alternatives distinct and disposal drops stale results',
    (tester) async {
      final pending = Completer<void>();
      var tries = 0;
      Stream<BookingAlternative> search(
        DateTime from,
        DateTime until,
        bool Function() cancelled,
      ) async* {
        tries++;
        if (tries == 1) throw StateError('offline');
        await pending.future;
        if (!cancelled()) yield BookingAlternative(day: from, label: 'Stale');
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AvailabilitySuggestions(
              from: DateTime.utc(2026, 12, 24),
              until: DateTime.utc(2027, 2, 1),
              search: search,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not check alternative dates.'), findsOneWidget);
      await tester.tap(find.text('Retry alternatives'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      pending.complete();
      await tester.pumpAndSettle();
      expect(tries, 2);
      expect(find.text('Stale'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'homestay suggestions show 3 dates, load more, and refresh quote before enabling booking',
    (tester) async {
      final fresh = Completer<http.Response>();
      var freshRequested = false;
      final availableDays = {
        '2026-12-26',
        '2026-12-27',
        '2026-12-28',
        '2026-12-29',
      };
      final api = ApiClient(
        client: MockClient((request) async {
          if (!request.url.path.endsWith('/availability')) {
            return _json({
              'id': 1,
              'provider_id': 2,
              'title': 'Hillside Homestay',
              'district': 'Kandy',
              'locality': 'Kandy',
              'price': '4500.00',
              'currency': 'LKR',
              'media': [],
              'units': [
                {
                  'id': 11,
                  'listing_id': 1,
                  'label': 'Garden Room',
                  'capacity': 3,
                  'is_active': true,
                  'nightly_price': '4500.00',
                },
              ],
            });
          }
          final checkIn = request.url.queryParameters['check_in']!;
          final checkOut = request.url.queryParameters['check_out']!;
          final payload = {
            'listing_id': 1,
            'check_in': checkIn,
            'check_out': checkOut,
            'guests': 1,
            'nights': 1,
            'nightly_rate': '4500.00',
            'currency': 'LKR',
            'available_rooms': availableDays.contains(checkIn)
                ? [
                    {
                      'id': 11,
                      'listing_id': 1,
                      'label': 'Garden Room',
                      'capacity': 3,
                      'is_active': true,
                      'nightly_price': '4500.00',
                    },
                  ]
                : [],
          };
          if (checkIn == '2026-12-26' && freshRequested) return fresh.future;
          return _json(payload);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: HomestayDetailScreen(
            listingId: 1,
            now: _now,
            storageService: _Guest(),
            discoveryService: DiscoveryService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final book = find.byKey(const Key('homestay_book_btn'));
      expect(tester.widget<ElevatedButton>(book).onPressed, isNull);
      expect(find.text('Garden Room'), findsNWidgets(3));
      final more = find.text('View More Available Dates');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('Garden Room'), findsNWidgets(4));
      freshRequested = true;
      await tester.ensureVisible(find.text('Garden Room').first);
      await tester.tap(find.text('Garden Room').first);
      await tester.pump();
      expect(tester.widget<ElevatedButton>(book).onPressed, isNull);
      fresh.complete(
        _json({
          'listing_id': 1,
          'check_in': '2026-12-26',
          'check_out': '2026-12-27',
          'guests': 1,
          'nights': 1,
          'nightly_rate': '4500.00',
          'currency': 'LKR',
          'available_rooms': [
            {
              'id': 11,
              'listing_id': 1,
              'label': 'Garden Room',
              'capacity': 3,
              'is_active': true,
              'nightly_price': '4500.00',
            },
          ],
        }),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('homestay_booking_summary')), findsOneWidget);
      expect(find.text('2026-12-26'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(book).onPressed, isNotNull);
    },
  );

  testWidgets(
    'guide suggests another active package on the same guide before other listings',
    (tester) async {
      final api = ApiClient(
        client: MockClient((request) async {
          if (!request.url.path.endsWith('/availability')) {
            return _json({
              'listing': {
                'id': 60,
                'title': 'Galle Fort Guide',
                'district': 'Galle',
              },
              'packages': [
                {
                  'id': 6,
                  'title': 'Morning Walk',
                  'price': '3200',
                  'max_people': 4,
                  'duration_hours': 2,
                  'pricing_type': 'per_group',
                },
                {
                  'id': 7,
                  'title': 'Sunset Walk',
                  'price': '4000',
                  'max_people': 4,
                  'duration_hours': 2,
                  'pricing_type': 'per_group',
                },
              ],
            });
          }
          final pkg = request.url.queryParameters['package_id'];
          return _json(pkg == '7' ? [_slot(55)] : []);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TourGuideDetailScreen(
            listingId: 60,
            now: _now,
            storageService: _Guest(),
            discoveryService: DiscoveryService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final others = find.text('Check alternative packages or listings');
      await tester.ensureVisible(others);
      await tester.tap(others);
      await tester.pumpAndSettle();
      final altPkg = find.text('Sunset Walk').last;
      await tester.ensureVisible(altPkg);
      await tester.tap(altPkg);
      await tester.pumpAndSettle();
      expect(find.text('Booking summary'), findsOneWidget);
      expect(
        tester
            .widget<ElevatedButton>(find.byKey(const Key('guide_book_btn')))
            .onPressed,
        isNotNull,
      );
    },
  );
}
