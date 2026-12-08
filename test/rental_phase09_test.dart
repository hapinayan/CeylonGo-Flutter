import 'dart:async';
import 'dart:convert';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/categories/models/discovery_models.dart';
import 'package:ceylongo/features/categories/screens/rental_detail_screen.dart';
import 'package:ceylongo/features/categories/services/discovery_service.dart';
import 'package:ceylongo/features/categories/services/availability_suggestions_service.dart';
import 'package:ceylongo/features/categories/widgets/availability_suggestions.dart';
import 'package:ceylongo/features/categories/widgets/rental_listing_image.dart';
import 'package:ceylongo/features/categories/widgets/rental_time_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Guest extends SecureStorageService {
  @override
  Future<String?> getToken() async => null;
}

void main() {
  testWidgets(
    'time sheet has compact full-range controls, cancel, midnight and noon',
    (tester) async {
      TimeOfDay? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => selected = await showRentalTimeSheet(
                  context,
                  title: 'Pickup time',
                  initialTime: const TimeOfDay(hour: 0, minute: 7),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      Future<void> confirm() async {
        final button = find.text('Confirm Time');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text('Selected time: 12:07 AM'), findsOneWidget);
      expect(find.byKey(const Key('rental_time_custom_minute')), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.textContaining('Quick times'), findsNothing);
      expect(find.byKey(const Key('rental_time_minute')), findsOneWidget);
      final minuteSelector = tester.widget<DropdownButton<int>>(
        find.byKey(const Key('rental_time_minute')),
      );
      expect(minuteSelector.items, hasLength(60));
      expect(
        tester
            .widget<DropdownButton<int>>(
              find.byKey(const Key('rental_time_hour')),
            )
            .items,
        hasLength(12),
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
      await open();
      expect(find.text('Selected time: 12:07 AM'), findsOneWidget);
      await tester.tap(find.byKey(const Key('rental_time_minute')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('59'),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('59').last);
      await tester.pumpAndSettle();
      expect(find.text('Selected time: 12:59 AM'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
      await open();
      expect(find.text('Selected time: 12:07 AM'), findsOneWidget);
      await confirm();
      expect(selected, const TimeOfDay(hour: 0, minute: 7));
      await open();
      final pm = find.text('PM');
      await tester.ensureVisible(pm);
      await tester.tap(pm);
      await tester.pumpAndSettle();
      await confirm();
      expect(selected, const TimeOfDay(hour: 12, minute: 7));
    },
  );

  testWidgets('rental search times out, retries and shows a verified result', (
    tester,
  ) async {
    final hanging = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AvailabilitySuggestions(
            from: DateTime.utc(2026, 12, 9),
            until: DateTime.utc(2026, 12, 10),
            searchTimeout: const Duration(seconds: 2),
            allowCancellation: true,
            search: (from, until, cancelled) async* {
              if (++attempts == 1) await hanging.future;
              if (!cancelled()) {
                yield BookingAlternative(day: from, label: 'Verified quote');
              }
            },
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Cancel search'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Availability search timed out.'), findsOneWidget);
    await tester.tap(find.text('Retry alternatives'));
    await tester.pumpAndSettle();
    expect(find.text('Verified quote'), findsOneWidget);
    hanging.complete();
    await tester.pumpAndSettle();
    expect(find.text('Verified quote'), findsOneWidget);
  });

  testWidgets(
    'verified incorrect photo displays a labelled scooter placeholder',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RentalListingImage(
              listingId: 182,
              vehicleType: 'bike',
              urls: ['/api/listings/182/photos/180'],
            ),
          ),
        ),
      );
      expect(find.text('No image available'), findsOneWidget);
      expect(find.byIcon(Icons.two_wheeler_rounded), findsOneWidget);
    },
  );

  testWidgets('pickup and overnight return edits send exact Colombo instants', (
    tester,
  ) async {
    final windows = <(DateTime, DateTime)>[];
    final api = ApiClient(
      client: MockClient((request) async {
        if (!request.url.path.endsWith('/calculate-quote')) {
          return http.Response(
            jsonEncode({
              'id': 50,
              'vehicle_name': 'Bicycle',
              'vehicle_type': 'bicycle',
              'price_per_day': '1000',
            }),
            200,
          );
        }
        final input = jsonDecode(request.body) as Map<String, dynamic>;
        windows.add((
          DateTime.parse(input['pickup_at']),
          DateTime.parse(input['return_at']),
        ));
        return http.Response(
          jsonEncode({
            'vehicle_id': 50,
            ...input,
            'is_available': true,
            'available_quantity': 1,
            'duration_days': 1,
            'duration_hours': 24,
            'rate': '1000',
            'total_price': '1000',
            'currency': 'LKR',
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RentalDetailScreen(
          vehicleId: 50,
          storageService: _Guest(),
          discoveryService: DiscoveryService(apiClient: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = windows.single;
    Future<void> pick(String label, int hour, bool pm) async {
      final button = find.byKey(Key(label));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      final hourDropdown = find.byKey(const Key('rental_time_hour'));
      await tester.tap(hourDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(hour.toString().padLeft(2, '0')).last);
      await tester.pumpAndSettle();
      final meridiem = find.text(pm ? 'PM' : 'AM').last;
      await tester.tap(meridiem);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Confirm Time'));
      await tester.tap(find.text('Confirm Time'));
      await tester.pumpAndSettle();
    }

    await pick('rental_pickup_time', 4, true);
    expect(windows.last.$1, initial.$1.add(const Duration(hours: 7)));
    await pick('rental_return_time', 8, false);
    expect(windows.last.$2, initial.$2.subtract(const Duration(hours: 1)));
    expect(
      windows.last.$2.difference(windows.last.$1),
      const Duration(hours: 16),
    );
    await pick('rental_pickup_time', 9, false);
    await pick('rental_return_time', 4, true);
    final returnDate = find.byKey(const Key('rental_return_date'));
    await tester.ensureVisible(returnDate);
    await tester.tap(returnDate);
    await tester.pumpAndSettle();
    final dialog = find.byType(DatePickerDialog);
    final colombo = initial.$1.add(const Duration(hours: 5, minutes: 30));
    Navigator.of(tester.element(dialog))
        .pop(DateTime(colombo.year, colombo.month, colombo.day));
    await tester.pumpAndSettle();
    expect(windows.last.$1, initial.$1);
    expect(
      windows.last.$2.difference(windows.last.$1),
      const Duration(hours: 7),
    );
  });

  test('QA fallback matches only the reviewed rental and photo pair', () {
    expect(isRentalQaPhoto(232, '/api/listings/232/photos/230'), isTrue);
    expect(isRentalQaPhoto(235, '/api/v1/listings/235/photos/232'), isTrue);
    expect(isRentalQaPhoto(182, '/api/v1/listings/235/photos/232'), isFalse);
    expect(isRentalQaPhoto(235, '/api/v1/listings/235/photos/233'), isFalse);
  });

  testWidgets(
    'rental alternative preserves duration and requires a fresh quote',
    (tester) async {
      var requests = 0;
      final confirmation = Completer<void>();
      final windows = <(DateTime, DateTime, int)>[];
      final api = ApiClient(
        client: MockClient((request) async {
          if (!request.url.path.endsWith('/calculate-quote')) {
            return http.Response(
              jsonEncode({
                'id': 235,
                'vehicle_name': 'Lagoon Bicycle',
                'vehicle_type': 'bicycle',
                'price_per_day': '1000',
                'primary_image_url': '/api/v1/listings/235/photos/232',
              }),
              200,
            );
          }
          final body = jsonDecode(request.body) as Map;
          final pickup = DateTime.parse(body['pickup_at'] as String);
          final returned = DateTime.parse(body['return_at'] as String);
          final quantity = body['quantity'] as int;
          windows.add((pickup, returned, quantity));
          final index = ++requests;
          if (index > 2 && pickup == windows[1].$1) await confirmation.future;
          return http.Response(
            jsonEncode({
              'vehicle_id': 235,
              ...body,
              'is_available': index >= 2,
              'available_quantity': index >= 2 ? 1 : 0,
              'currency': 'LKR',
              'duration_hours': 24,
              'duration_days': 1,
              'rate': '1000',
              'total_price': '1000',
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: RentalDetailScreen(
            vehicleId: 235,
            storageService: _Guest(),
            discoveryService: DiscoveryService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No image available'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('rental_pickup_time')),
          matching: find.text('9:00 AM'),
        ),
        findsOneWidget,
      );
      expect(requests, 1);
      final findDates = find.text('Find available dates');
      await tester.ensureVisible(findDates);
      await tester.tap(findDates);
      await tester.pumpAndSettle();
      expect(requests, inInclusiveRange(4, 8));
      expect(windows[1].$1.difference(windows[0].$1), const Duration(hours: 3));
      expect(windows.map((window) => window.$1).toSet(), hasLength(requests));
      final suggestion = find.textContaining('1 available').first;
      await tester.ensureVisible(suggestion);
      await tester.tap(suggestion);
      await tester.pump();
      expect(windows.where((window) => window == windows[1]), hasLength(2));
      expect(windows.last, windows[1]);
      expect(
        windows.last.$2.difference(windows.last.$1),
        const Duration(days: 1),
      );
      expect(windows.last.$3, 1);
      expect(find.text('Total'), findsNothing);
      confirmation.complete();
      await tester.pumpAndSettle();
      expect(find.text('Total'), findsOneWidget);
    },
  );

  testWidgets(
    'other vehicles can use the original interval and duplicate candidates are skipped',
    (tester) async {
      final quotes = <(int, String, String, int)>[];
      final searches = <Map<String, String>>[];
      Map<String, Object> vehicle(int id) => {
        'id': id,
        'vehicle_name': 'Bicycle $id',
        'vehicle_type': 'bicycle',
        'category': 'bicycle',
        'district': 'Batticaloa',
        'price_per_day': '1000',
      };
      http.Response response(Object body) =>
          http.Response(jsonEncode(body), 200);
      final client = ApiClient(
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/rental-vehicles')) {
            final q = request.url.queryParameters;
            searches.add(q);
            final items = searches.length == 1
                ? [vehicle(235), vehicle(236), vehicle(236)]
                : [];
            return response({'page': 1, 'pages': 1, 'items': items});
          }
          if (!path.endsWith('/calculate-quote')) return response(vehicle(235));
          final id = int.parse(
            request.url.pathSegments[request.url.pathSegments.length - 2],
          );
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          quotes.add((
            id,
            body['pickup_at'] as String,
            body['return_at'] as String,
            body['quantity'] as int,
          ));
          return response({
            'vehicle_id': id,
            ...body,
            'is_available': id == 236,
            'available_quantity': id == 236 ? 2 : 1,
            'currency': 'LKR',
            'duration_hours': 24,
            'duration_days': 1,
            'rate': '1000',
            'total_price': '2000',
          });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: RentalDetailScreen(
            vehicleId: 235,
            initialQuantity: 2,
            storageService: _Guest(),
            discoveryService: DiscoveryService(apiClient: client),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Rental quantity and time help'), findsOneWidget);
      expect(find.text('Only 1 vehicle available'), findsOneWidget);
      final original = quotes.first;
      expect(quotes.where((q) => q == original), hasLength(1));
      expect(quotes.length, lessThanOrEqualTo(60));
      final alternate = find.text('Explore similar vehicles');
      await tester.ensureVisible(alternate);
      await tester.tap(alternate);
      await tester.pumpAndSettle();
      expect(searches.first['pickup_at'], original.$2);
      expect(searches.first['return_at'], original.$3);
      expect(searches.first['quantity'], '2');
      expect(searches.first['district'], 'Batticaloa');
      expect(searches.first['vehicle_type'], 'bicycle');
      expect(quotes.where((q) => q.$1 == 236), [
        (236, original.$2, original.$3, 2),
      ]);
      expect(quotes.where((q) => q == original), hasLength(1));
    },
  );
}
