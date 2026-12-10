import 'package:ceylongo/features/vehicle_rentals/screens/rental_vehicle_detail_screen.dart';
import 'package:ceylongo/features/categories/screens/homestays_category_screen.dart';
import 'package:ceylongo/features/categories/widgets/category_page_scaffold.dart';
import 'package:ceylongo/features/categories/screens/rentals_category_screen.dart';

import 'dart:typed_data';

import 'package:ceylongo/features/activities/models/activity_models.dart';
import 'package:ceylongo/features/activities/services/activity_api_service.dart';
import 'package:ceylongo/features/map/services/map_api_service.dart';
import 'package:ceylongo/features/weather/services/weather_api_service.dart';
import 'package:ceylongo/features/vendor/models/provider_identity_models.dart';
import 'package:ceylongo/features/vendor/services/provider_identity_service.dart';
import 'package:ceylongo/features/vendor/services/real_earnings_api_service.dart';
import 'package:ceylongo/features/recommendations/models/recommendation_models.dart';
import 'package:ceylongo/features/recommendations/services/recommendation_api_service.dart';
import 'package:ceylongo/features/vendor/screens/vendor_settings_screen.dart';
import 'package:ceylongo/features/categories/screens/homestay_detail_screen.dart';
import 'package:ceylongo/features/categories/screens/tour_guide_detail_screen.dart';
import 'package:ceylongo/features/categories/utils/homestay_booking_dates.dart';

import 'dart:async';
import 'dart:convert';

import 'package:ceylongo/core/constants/api_constants.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/features/categories/models/discovery_models.dart';
import 'package:ceylongo/features/vendor/models/provider_profile_model.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/widgets/ceylongo_network_image.dart';
import 'package:ceylongo/features/ai_planner/screens/ai_planner_screen.dart';
import 'package:ceylongo/features/ai_planner/services/ai_planner_service.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/bookings/services/booking_payment_service.dart';
import 'package:ceylongo/features/bookings/screens/my_bookings_screen.dart';
import 'package:ceylongo/features/bookings/models/booking_models.dart';
import 'package:ceylongo/features/bookings/widgets/booking_payment_sheet.dart';
import 'package:ceylongo/features/categories/screens/activities_category_screen.dart';
import 'package:ceylongo/features/categories/screens/activity_detail_screen.dart';
import 'package:ceylongo/features/categories/screens/local_guides_category_screen.dart';
import 'package:ceylongo/features/categories/screens/rental_detail_screen.dart';
import 'package:ceylongo/features/categories/services/discovery_service.dart';
import 'package:ceylongo/features/community/services/community_api_service.dart';
import 'package:ceylongo/features/homestays/services/homestay_api_service.dart';
import 'package:ceylongo/features/provider/services/provider_service.dart';
import 'package:ceylongo/features/tour_guides/services/tour_guide_api_service.dart';
import 'package:ceylongo/features/vehicle_rentals/services/rental_vehicle_api_service.dart';
import 'package:ceylongo/features/vendor/services/provider_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response jsonResponse(Object value, [int status = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(value)),
      status,
      headers: {'content-type': 'application/json'},
    );

class SignedInStorage extends SecureStorageService {
  String? token = 'test-traveler-token';

  @override
  Future<String?> getToken() async => token;

  @override
  Future<bool> hasToken() async => token != null;

  @override
  Future<void> clear() async => token = null;
}

void main() {
  test(
    'Homestay calendar normalization handles offset and year boundaries',
    () {
      final instant = DateTime.utc(2027, 1, 1, 2, 30);
      final offsetCases = <(int, DateTime)>[
        (330, DateTime.utc(2027, 1, 1)), // Asia/Colombo, +05:30.
        (-300, DateTime.utc(2026, 12, 31)), // UTC-05:00.
      ];
      for (final (offsetMinutes, expected) in offsetCases) {
        final displayed = instant.add(Duration(minutes: offsetMinutes));
        final simulatedPickerDate = DateTime(
          displayed.year,
          displayed.month,
          displayed.day,
        );
        final stored = homestayUtcCalendarDay(simulatedPickerDate);
        expect(stored, expected);
        expect(
          homestayCalendarDayIsAfter(stored, simulatedPickerDate),
          isFalse,
          reason: 'Same displayed date must never become an overnight stay.',
        );
      }

      expect(
        nextHomestayUtcCalendarDay(DateTime.utc(2026, 12, 31)),
        DateTime.utc(2027, 1, 1),
      );
      expect(
        nextHomestayUtcCalendarDay(DateTime.utc(2026, 1, 31)),
        DateTime.utc(2026, 2, 1),
      );
      expect(
        homestayPickerCalendarDay(DateTime.utc(2027, 1, 1)),
        DateTime(2027, 1, 1),
      );
    },
  );

  testWidgets('All 25 exact district searches select and reveal their chip', (
    tester,
  ) async {
    final queries = <Map<String, String>>[];
    final service = HomestayApiService(
      client: MockClient((request) async {
        queries.add(request.url.queryParameters);
        return jsonResponse({'items': []});
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: HomestaysCategoryScreen(homestayService: service)),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('homestays_search_field'));
    final row = find.byType(CategoryChipFilterRow);
    final viewport = find.descendant(
      of: row,
      matching: find.byType(SingleChildScrollView),
    );
    const districts = [
      'Ampara',
      'Anuradhapura',
      'Badulla',
      'Batticaloa',
      'Colombo',
      'Galle',
      'Gampaha',
      'Hambantota',
      'Jaffna',
      'Kalutara',
      'Kandy',
      'Kegalle',
      'Kilinochchi',
      'Kurunegala',
      'Mannar',
      'Matale',
      'Matara',
      'Monaragala',
      'Mullaitivu',
      'Nuwara Eliya',
      'Polonnaruwa',
      'Puttalam',
      'Ratnapura',
      'Trincomalee',
      'Vavuniya',
    ];
    Future<void> search(String value) async {
      await tester.enterText(field, value);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    for (final district in districts) {
      await search('  ${district.toUpperCase()}  ');
      expect(tester.widget<CategoryChipFilterRow>(row).selected, district);
      expect(queries.last['district'], district);
      expect(
        tester
            .getRect(viewport)
            .contains(tester.getCenter(find.text(district))),
        isTrue,
      );
    }
    await search('Batticaloa');
    await search('Jaffna');
    expect(queries.last['district'], 'Jaffna');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(tester.widget<CategoryChipFilterRow>(row).selected, 'All');

    await tester.tap(find.text('Ampara'));
    await tester.pumpAndSettle();
    await search('Pottuvil');
    expect(queries.last, containsPair('district', 'Ampara'));
    expect(queries.last, containsPair('destination', 'Pottuvil'));
    await search('Courtyard');
    expect(queries.last, containsPair('destination', 'Courtyard'));
    expect(tester.widget<CategoryChipFilterRow>(row).selected, 'Ampara');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(queries.last, containsPair('district', 'Ampara'));
    await search('Jaff');
    expect(tester.widget<CategoryChipFilterRow>(row).selected, 'Ampara');
    await search('Jaffna');
    expect(queries.last['district'], 'Jaffna');
    await tester.tap(find.text('Clear Filters').last);
    await tester.pumpAndSettle();
    expect(queries.last.keys, unorderedEquals(['limit']));
    expect(tester.widget<CategoryChipFilterRow>(row).selected, 'All');
  });

  testWidgets('All, District, and Search open the same Homestay and quote', (
    tester,
  ) async {
    final storage = SignedInStorage()..token = null;
    final requests = <Uri>[];
    final listing = {
      'id': 26,
      'title': 'Batticaloa Garden Stay',
      'district': 'Batticaloa',
      'price': '4800',
      'units': [
        {'id': 10, 'label': 'Double Room', 'capacity': 2},
      ],
    };
    final service = HomestayApiService(
      storageService: storage,
      client: MockClient((request) async {
        requests.add(request.url);
        if (request.url.path.endsWith('/availability')) {
          final q = request.url.queryParameters;
          return jsonResponse({
            'listing_id': 26,
            'check_in': q['check_in'],
            'check_out': q['check_out'],
            'guests': int.parse(q['guests']!),
            'nights': 1,
            'nightly_rate': '4800',
            'available_rooms': [
              {
                'id': 10,
                'label': 'Double Room',
                'capacity': 2,
                'nightly_price': '4800',
              },
            ],
          });
        }
        if (request.url.path.endsWith('/26')) return jsonResponse(listing);
        return jsonResponse({
          'items': [listing],
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomestaysCategoryScreen(
          homestayService: service,
          storageService: storage,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final origin in ['All', 'District', 'Search']) {
      if (origin == 'District') {
        final chip = find.text('Batticaloa');
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
      } else if (origin == 'Search') {
        await tester.enterText(
          find.byKey(const Key('homestays_search_field')),
          'Garden',
        );
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
      }
      for (final book in [false, true]) {
        final action = find.byKey(
          Key(book ? 'homestay_book_btn_26' : 'homestay_details_btn_26'),
        );
        await tester.ensureVisible(action);
        await tester.tap(action);
        await tester.pumpAndSettle();
        final screen = tester.widget<HomestayDetailScreen>(
          find.byType(HomestayDetailScreen),
        );
        expect(screen.listingId, 26);
        expect(screen.openBooking, book);
        final dates = find.byKey(const Key('homestay_check_in_btn'));
        if (book) {
          expect(
            tester
                .getRect(find.byType(SingleChildScrollView))
                .contains(tester.getCenter(dates)),
            isTrue,
          );
        }
        final summary = find.byKey(const Key('homestay_booking_summary'));
        expect(
          find.descendant(of: summary, matching: find.text('LKR 4,800')),
          findsNWidgets(2),
        );
        expect(
          tester
              .widget<ElevatedButton>(
                find.byKey(const Key('homestay_book_btn')),
              )
              .onPressed,
          isNotNull,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    }
    final quotes = requests
        .where((uri) => uri.path.endsWith('/availability'))
        .toList();
    expect(quotes, hasLength(6));
    expect(quotes.toSet(), hasLength(1));
    expect(
      requests.where((uri) => uri.path.endsWith('/homestays/26')),
      hasLength(6),
    );
  });

  test('Only the known QA photo becomes a Homestay placeholder', () {
    expect(homestayImageForDisplay('/api/v1/listings/229/photos/227'), isEmpty);
    const newPhoto = '/api/v1/listings/229/photos/228';
    expect(homestayImageForDisplay(newPhoto), newPhoto);
    const otherStay = '/api/v1/listings/26/photos/25';
    expect(homestayImageForDisplay(otherStay), otherStay);
  });

  testWidgets(
    'Homestay without active rooms opens the unavailable booking panel',
    (tester) async {
      final storage = SignedInStorage()..token = null;
      final service = HomestayApiService(
        storageService: storage,
        client: MockClient((request) async {
          final listing = {
            'id': 1,
            'title': 'No-room Homestay',
            'price': '8500',
            'units': [],
          };
          if (request.url.path == '/api/v1/homestays') {
            return jsonResponse({
              'items': [listing],
              'next_before_id': null,
            });
          }
          expect(request.url.path, '/api/v1/homestays/1');
          expect(request.method, 'GET');
          return jsonResponse(listing);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: HomestaysCategoryScreen(
            homestayService: service,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final details = find.byKey(const Key('homestay_details_btn_1'));
      await tester.ensureVisible(details);
      await tester.tap(details);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<HomestayDetailScreen>(find.byType(HomestayDetailScreen))
            .openBooking,
        isFalse,
      );
      expect(find.text('No image available'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final booking = find.byKey(const Key('homestay_book_btn_1'));
      await tester.ensureVisible(booking);
      await tester.tap(booking);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<HomestayDetailScreen>(find.byType(HomestayDetailScreen))
            .openBooking,
        isTrue,
      );
      expect(
        find.text('Booking unavailable. This homestay has no active rooms.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('homestay_book_btn')), findsNothing);
    },
  );

  group('Discovery guide identifiers', () {
    const guide = {
      'listing': {'id': 27, 'title': 'Kandy Heritage Guide'},
      'provider_name': 'Kandy Guides',
      'profile': null,
      'packages': [],
    };

    for (final wishlist in [false, true]) {
      final route = wishlist
          ? '/api/v1/tour-guides/wishlist'
          : '/api/v1/tour-guides';

      test('$route accepts nested and legacy rows and empty lists', () async {
        var items = <Object>[
          guide,
          {'id': '28', 'title': 'Legacy Guide'},
        ];
        final service = DiscoveryService(
          apiClient: ApiClient(
            storageService: SignedInStorage(),
            client: MockClient((request) async {
              expect(request.url.path, route);
              return jsonResponse({'items': items, 'next_offset': null});
            }),
          ),
        );
        final load = wishlist
            ? service.getTourGuideWishlist
            : () => service.searchTourGuides();
        final guides = await load();
        expect(guides.map((item) => item.id), [27, 28]);
        expect(guides.map((item) => item.title), [
          'Kandy Heritage Guide',
          'Legacy Guide',
        ]);
        items = [];
        expect(await load(), isEmpty);
      });

      test('$route rejects malformed rows and invalid nested IDs', () async {
        Object? row;
        final service = DiscoveryService(
          apiClient: ApiClient(
            storageService: SignedInStorage(),
            client: MockClient(
              (_) async => jsonResponse({
                'items': [row],
              }),
            ),
          ),
        );
        final load = wishlist
            ? service.getTourGuideWishlist
            : () => service.searchTourGuides();
        for (final invalid in [
          null,
          false,
          {},
          {'listing': {}},
          for (final id in [null, 0, -1, 1.5, 'invalid'])
            {
              'id': 27,
              'listing': {'id': id},
            },
          {'id': 27, 'listing': []},
        ]) {
          row = invalid;
          await expectLater(
            load(),
            throwsA(isA<ApiError>()),
            reason: 'Row: $row',
          );
        }
      });
    }

    test('other discovery rows still require a top-level identifier', () async {
      final service = DiscoveryService(
        apiClient: ApiClient(
          client: MockClient(
            (_) async => jsonResponse({
              'items': [guide],
            }),
          ),
        ),
      );
      await expectLater(service.searchHomestays(), throwsA(isA<ApiError>()));
    });

    testWidgets('guide detail hydrates saved state from the nested wishlist', (
      tester,
    ) async {
      final storage = SignedInStorage();
      var wishlistReads = 0;
      final service = DiscoveryService(
        apiClient: ApiClient(
          storageService: storage,
          client: MockClient((request) async {
            expect(request.method, 'GET');
            if (request.url.path.endsWith('/wishlist')) {
              wishlistReads++;
              expect(
                request.headers['Authorization'],
                'Bearer test-traveler-token',
              );
              return jsonResponse({
                'items': [guide],
                'next_offset': null,
              });
            }
            expect(request.url.path, '/api/v1/tour-guides/27');
            return jsonResponse(guide);
          }),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TourGuideDetailScreen(
            listingId: 27,
            storageService: storage,
            discoveryService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(wishlistReads, 1);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border), findsNothing);
    });
  });

  for (final homestay in [true, false]) {
    final label = homestay ? 'Homestay' : 'Rental';
    testWidgets(
      '$label date picker keeps a valid range on reopen and disposal',
      (tester) async {
        final storage = SignedInStorage()..token = null;
        final homestayWindows = <Map<String, String>>[];
        final api = ApiClient(
          storageService: storage,
          client: MockClient((request) async {
            if (request.url.path.endsWith('/availability')) {
              homestayWindows.add(request.url.queryParameters);
              return jsonResponse({'available_rooms': []});
            }
            if (request.url.path.endsWith('/calculate-quote')) {
              return jsonResponse({'is_available': false});
            }
            return jsonResponse({
              'id': 7,
              'title': 'Listing',
              'vehicle_name': 'Bicycle',
              'vehicle_type': 'bicycle',
              if (homestay)
                'units': [
                  {'id': 11, 'label': 'Double', 'capacity': 2},
                ],
            });
          }),
        );
        final service = DiscoveryService(apiClient: api);
        final navigator = GlobalKey<NavigatorState>();
        final show = ValueNotifier(true);
        addTearDown(show.dispose);
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            home: ValueListenableBuilder(
              valueListenable: show,
              builder: (_, visible, _) => !visible
                  ? const SizedBox()
                  : homestay
                  ? HomestayDetailScreen(
                      listingId: 7,
                      storageService: storage,
                      discoveryService: service,
                    )
                  : RentalDetailScreen(
                      vehicleId: 7,
                      storageService: storage,
                      discoveryService: service,
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (!homestay) {
          final button = find.byKey(const Key('rental_pickup_date'));
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          final picker = tester.widget<DatePickerDialog>(
            find.byType(DatePickerDialog),
          );
          navigator.currentState!.pop(picker.lastDate);
          await tester.pumpAndSettle();
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          final reopened = tester.widget<DatePickerDialog>(
            find.byType(DatePickerDialog),
          );
          expect(reopened.initialDate, reopened.lastDate);
          show.value = false;
          await tester.pump();
          navigator.currentState!.pop(reopened.initialDate);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          return;
        }
        final button = find.byKey(const Key('homestay_check_in_btn'));
        final checkout = find.byKey(const Key('homestay_check_out_btn'));
        expect(find.byType(DateRangePickerDialog), findsNothing);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        final picker = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(picker.firstDate.isAtSameMomentAs(picker.currentDate), isTrue);
        final original = picker.initialDate!;
        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsNothing);
        await tester.ensureVisible(checkout);
        await tester.tap(checkout);
        await tester.pumpAndSettle();
        final checkoutPicker = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(
          checkoutPicker.firstDate,
          DateTime(original.year, original.month, original.day + 1),
        );
        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        final reopened = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(reopened.initialDate, original);
        final beforeConfirm = homestayWindows.length;
        navigator.currentState!.pop(
          DateTime(original.year, original.month, original.day + 1),
        );
        await tester.pumpAndSettle();
        expect(homestayWindows, hasLength(beforeConfirm + 1));
        expect(
          homestayWindows.last['check_in'],
          DateTime(
            original.year,
            original.month,
            original.day + 1,
          ).toIso8601String().substring(0, 10),
        );
        expect(
          homestayWindows.last['check_out'],
          DateTime(
            original.year,
            original.month,
            original.day + 2,
          ).toIso8601String().substring(0, 10),
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        final updated = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(
          updated.initialDate,
          DateTime(original.year, original.month, original.day + 1),
        );
        navigator.currentState!.pop(updated.initialDate);
        await tester.pumpAndSettle();
        await tester.ensureVisible(checkout);
        await tester.tap(checkout);
        await tester.pumpAndSettle();
        final maxCheckoutPicker = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        final maxCheckout = maxCheckoutPicker.lastDate;
        final beforeMaxCheckout = homestayWindows.length;
        navigator.currentState!.pop(maxCheckout);
        await tester.pumpAndSettle();
        expect(homestayWindows, hasLength(beforeMaxCheckout + 1));
        expect(
          homestayWindows.last['check_out'],
          DateTime(
            maxCheckout.year,
            maxCheckout.month,
            maxCheckout.day,
          ).toIso8601String().substring(0, 10),
        );
        await tester.ensureVisible(checkout);
        await tester.tap(checkout);
        await tester.pumpAndSettle();
        final reopenedMaxCheckout = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(reopenedMaxCheckout.initialDate, maxCheckout);
        show.value = false;
        await tester.pump();
        navigator.currentState!.pop(reopenedMaxCheckout.initialDate);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'discovery cards suppress unavailable capacity and specifications',
    (tester) async {
      final storage = SignedInStorage()..token = null;
      final client = MockClient((request) async {
        return jsonResponse({
          'items': [
            {
              'id': 7,
              'title': 'A stay',
              'vehicle_name': 'City bicycle',
              'vehicle_type': 'bicycle',
              'district': 'Kandy',
              'max_guests': 0,
            },
          ],
        });
      });
      await tester.pumpWidget(
        MaterialApp(
          home: HomestaysCategoryScreen(
            storageService: storage,
            homestayService: HomestayApiService(client: client),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Max 0 guests'), findsNothing);
      expect(find.text('Kandy'), findsWidgets);
      await tester.pumpWidget(
        MaterialApp(
          home: RentalsCategoryScreen(
            storageService: storage,
            rentalService: RentalVehicleApiService(client: client),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bicycle • Kandy'), findsOneWidget);
      expect(find.text('Bicycle • Kandy • '), findsNothing);
    },
  );

  testWidgets('rental detail omits an empty specifications chip', (
    tester,
  ) async {
    final storage = SignedInStorage()..token = null;
    final service = RentalVehicleApiService(
      client: MockClient((request) async {
        if (!request.url.path.endsWith('/7')) return jsonResponse({}, 404);
        return jsonResponse({
          'id': 7,
          'vehicle_name': 'City bicycle',
          'vehicle_type': 'bicycle',
          'seating_capacity': 0,
          'transmission': '',
          'price_per_day': 1200,
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RentalVehicleDetailScreen(
          vehicleId: 7,
          rentalService: service,
          storageService: storage,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('City bicycle'), findsWidgets);
    expect(find.textContaining('0 seats'), findsNothing);
    expect(find.widgetWithText(Chip, ''), findsNothing);
  });

  testWidgets(
    'booking cancellation ignores a dialog result after screen disposal',
    (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      final service = BookingPaymentService(
        apiClient: ApiClient(
          storageService: SignedInStorage(),
          client: MockClient((request) async {
            expect(request.method, 'GET');
            final booking = {
              'id': 7,
              'status': 'confirmed',
              'listing_id': 4,
              'total_amount': '500.00',
            };
            return jsonResponse(
              request.url.path.endsWith('/my') ? [booking] : booking,
            );
          }),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: ValueListenableBuilder(
            valueListenable: visible,
            builder: (_, show, _) =>
                show ? MyBookingsScreen(service: service) : const SizedBox(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View booking details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel Booking'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      visible.value = false;
      await tester.pump();
      navigator.currentState!.pop(true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  for (final bytes in <List<int>>[
    [0xff],
    utf8.encode('{'),
  ]) {
    test(
      'network adapters turn invalid response bytes $bytes into typed errors',
      () async {
        final client = MockClient((_) async => http.Response.bytes(bytes, 200));
        final requests = <Future<Object?> Function()>[
          () => MapApiService(client: client).getLocations(),
          () => WeatherApiService(client: client).searchLocations('Kandy'),
          () => ProviderIdentityService(client: client).getDraft('token'),
          () => RealEarningsApiService(client: client).getWallet('token'),
          () => ProviderService(client: client).getRegistrationDraft('token'),
          () => ProviderApiService(client: client).getListingPhotos('token', 1),
          () =>
              ProviderApiService(client: client)
                  .getListingAvailability('token', 1),
        ];
        for (final request in requests) {
          await expectLater(request(), throwsA(isA<ApiError>()));
        }
      },
    );
  }

  test(
    'invalid identity document produces a typed error before HTTP',
    () async {
      final service = ProviderIdentityService(
        client: MockClient(
          (_) async => fail('Validation must happen before upload'),
        ),
      );
      await expectLater(
        service.uploadIdentityDocuments(
          registrationAuthToken: 'token',
          selfie: IdentityDocumentFile(
            kind: IdentityDocKind.selfie,
            safeFilename: 'selfie.jpg',
            mimeType: 'image/jpeg',
            bytes: Uint8List(0),
          ),
        ),
        throwsA(
          isA<ApiError>().having((e) => e.code, 'code', 'VALIDATION_ERROR'),
        ),
      );
    },
  );

  test('wallet surfaces FastAPI validation fields and message', () async {
    final service = RealEarningsApiService(
      client: MockClient(
        (_) async => jsonResponse({
          'detail': [
            {
              'loc': ['query', 'page'],
              'msg': 'Page must be positive',
            },
          ],
        }, 422),
      ),
    );
    await expectLater(
      service.getTransactions('token'),
      throwsA(
        isA<ApiError>()
            .having((e) => e.message, 'message', 'Page must be positive')
            .having((e) => e.fields, 'fields', {
              'page': 'Page must be positive',
            }),
      ),
    );
  });

  test(
    'provider availability handles timeout and network failure, then retries',
    () async {
      var calls = 0;
      final service = ProviderApiService(
        timeoutDuration: const Duration(milliseconds: 30),
        client: MockClient((_) {
          switch (++calls) {
            case 1:
              return Completer<http.Response>().future;
            case 2:
              throw http.ClientException('Lost connection');
            default:
              return Future.value(jsonResponse([]));
          }
        }),
      );
      await expectLater(
        service.getListingAvailability('token', 1),
        throwsA(
          isA<ApiError>().having(
            (e) => e.code,
            'code',
            ApiError.timeout().code,
          ),
        ),
      );
      await expectLater(
        service.getListingAvailability('token', 1),
        throwsA(
          isA<ApiError>().having(
            (e) => e.code,
            'code',
            ApiError.network().code,
          ),
        ),
      );
      expect(await service.getListingAvailability('token', 1), isEmpty);
    },
  );

  test(
    'Discovery rejects invalid envelopes and rows but accepts empty lists',
    () async {
      Object payload = {};
      final service = DiscoveryService(
        apiClient: ApiClient(
          client: MockClient((_) async => jsonResponse(payload)),
        ),
      );
      await expectLater(service.searchHomestays(), throwsA(isA<ApiError>()));
      await expectLater(
        service.getTourGuideAvailability(listingId: 1, packageId: 2),
        throwsA(isA<ApiError>()),
      );
      payload = {
        'items': [false],
      };
      await expectLater(service.searchHomestays(), throwsA(isA<ApiError>()));
      payload = {
        'items': [{}],
      };
      await expectLater(service.searchHomestays(), throwsA(isA<ApiError>()));
      payload = {'items': []};
      expect(await service.searchHomestays(), isEmpty);
      payload = [];
      expect(
        await service.getTourGuideAvailability(listingId: 1, packageId: 2),
        isEmpty,
      );
    },
  );

  test('Community trims bearer tokens for update, delete and report', () async {
    final methods = <String>[];
    final service = CommunityApiService(
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token');
        methods.add(request.method);
        return jsonResponse({}, request.method == 'POST' ? 201 : 200);
      }),
    );
    await service.updatePost(' token ', 1, 'Updated');
    await service.deletePost(' token ', 1);
    await service.reportPost(' token ', 1, 'spam');
    expect(methods, ['PATCH', 'DELETE', 'POST']);
  });

  test(
    'direct activity booking sends the quoted total to the shared endpoint',
    () async {
      final service = ActivityApiService(
        storageService: SignedInStorage(),
        client: MockClient((request) async {
          if (request.url.path == '/api/v1/bookings') {
            expect(jsonDecode(request.body)['expected_total'], '2750.25');
            return jsonResponse({
              'id': 2,
              'listing_id': 4,
              'total_amount': '2750.25',
            }, 201);
          }
          return jsonResponse({'status': 'unpaid'});
        }),
      );
      await service.createBooking(
        const ActivityBookingCreatePayload(
          activitySlotId: 6,
          listingId: 4,
          startsAt: '2027-01-02T00:00:00Z',
          endsAt: '2027-01-02T02:00:00Z',
          participants: 2,
          expectedTotal: '2750.25',
        ),
      );
    },
  );

  test(
    'Recommendations keeps known nature listings when one detail request fails',
    () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/markers')) {
          expect(request.url.queryParameters['category'], 'adventure');
          return jsonResponse([
            for (final id in [4, 5])
              {
                'listing_id': id,
                'category': 'adventure',
                'title': 'Activity $id',
                'latitude': 7.29,
                'longitude': 80.63,
                'district': 'Kandy',
              },
          ]);
        }
        if (request.url.path.endsWith('/4')) {
          return jsonResponse({
            'id': 4,
            'activity': {'category': 'nature-eco'},
          });
        }
        expect(request.url.path, endsWith('/5'));
        return jsonResponse({'detail': 'Unavailable'}, 503);
      });
      final service = RecommendationApiService(
        mapApiService: MapApiService(client: client),
        discoveryService: DiscoveryService(
          apiClient: ApiClient(client: client),
        ),
      );
      final result = await service.fetchRecommendations(
        preferences: const TravelerPreferences(
          selectedInterests: {TravelerInterest.natureEco},
        ),
      );
      expect(result.recommendations.single.item.listingId, 4);
      expect(result.unavailableActivityDetails, 1);
    },
  );

  for (final sheet in ['Chat History', 'Saved Plans']) {
    testWidgets('Planner $sheet handles a 401 after startup', (tester) async {
      final storage = SignedInStorage();
      var loaded = false;
      final api = ApiClient(
        storageService: storage,
        client: MockClient((request) async {
          if (!loaded) return jsonResponse([]);
          expect(
            request.headers['Authorization'],
            'Bearer test-traveler-token',
          );
          return jsonResponse({'detail': 'Expired'}, 401);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: AiPlannerScreen(
            storageService: storage,
            plannerService: AiPlannerService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      loaded = true;
      await tester.tap(find.byTooltip(sheet));
      await tester.pumpAndSettle();
      expect(storage.token, isNull);
      expect(find.text('Your session expired. Sign in again.'), findsOneWidget);
    });
  }

  for (final category in ['adventure', 'guide']) {
    testWidgets(
      'Planner $category quote uses the configured scheduling identifiers',
      (tester) async {
        final storage = SignedInStorage();
        Map<String, dynamic>? quote;
        final api = ApiClient(
          storageService: storage,
          client: MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/messages')) {
              return jsonResponse([
                {
                  'id': 1,
                  'user_message': 'Find a trip',
                  'assistant_message': 'Here it is',
                  'listings': [
                    {
                      'listing_id': 7,
                      'category': category,
                      'title': 'Kandy experience',
                      'details': {
                        'options': [
                          if (category == 'guide') {'id': 23},
                        ],
                      },
                    },
                  ],
                },
              ]);
            }
            if (path.endsWith('/conversations')) {
              return jsonResponse([
                {'id': 1},
              ]);
            }
            if (path.endsWith('/availability')) {
              return jsonResponse([
                {
                  'id': 42,
                  'available': true,
                  'starts_at': '2027-01-02T00:00:00Z',
                  'ends_at': '2027-01-02T01:00:00Z',
                  'total_amount': '2500.00',
                },
              ]);
            }
            if (request.method == 'POST') {
              quote = jsonDecode(request.body) as Map<String, dynamic>;
              return jsonResponse({'detail': 'Service unavailable'}, 503);
            }
            return jsonResponse([]);
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: AiPlannerScreen(
              storageService: storage,
              plannerService: AiPlannerService(apiClient: api),
              discoveryService: DiscoveryService(apiClient: api),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final chip = find.text('Quote: Kandy experience');
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(quote?['slot_id'], category == 'adventure' ? 42 : null);
        expect(quote?['package_id'], category == 'guide' ? 23 : null);
        expect(quote?['starts_at'], isNull);
        if (category == 'guide') expect(quote?['day'], isNotEmpty);
        expect(find.text('Service unavailable'), findsOneWidget);
      },
    );
  }

  for (final newerLogin in [false, true]) {
    testWidgets(
      'Vendor Settings handles password expiry (newer login: $newerLogin)',
      (tester) async {
        final storage = SignedInStorage();
        final delayed = Completer<http.Response>();
        var requests = 0;
        final service = ProviderApiService(
          client: MockClient((request) {
            requests++;
            expect(request.url.path, endsWith('/providers/change-password'));
            expect(
              request.headers['Authorization'],
              'Bearer test-traveler-token',
            );
            return delayed.future;
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            routes: {'/role-selection': (_) => const Text('Signed out')},
            home: VendorSettingsScreen(
              storageService: storage,
              providerService: service,
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final (key, value) in [
          ('current', 'OldPass@1234'),
          ('new', 'NewStrong@5678'),
          ('confirm', 'NewStrong@5678'),
        ]) {
          await tester.enterText(
            find.byKey(Key('settings_${key}_password_field')),
            value,
          );
        }
        final button = find.byKey(const Key('settings_change_password_btn'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();
        expect(requests, 1);
        if (newerLogin) {
          storage.token = 'new-provider-token';
        }
        delayed.complete(jsonResponse({'detail': 'Old session expired'}, 401));
        await tester.pumpAndSettle();
        expect(storage.token, newerLogin ? 'new-provider-token' : null);
        expect(requests, 1);
        expect(
          find.text('Signed out'),
          newerLogin ? findsNothing : findsOneWidget,
        );
        if (newerLogin) {
          expect(find.text('Old session expired'), findsOneWidget);
        }
      },
    );
  }

  for (final homestay in [true, false]) {
    final label = homestay ? 'homestay' : 'guide';
    testWidgets('$label ignores older availability and locks booking input', (
      tester,
    ) async {
      final storage = SignedInStorage();
      final availability = <Completer<http.Response>>[];
      final quoteParams = <Map<String, String>>[];
      final booking = Completer<http.Response>();
      Map<String, dynamic>? payload;
      final discovery = DiscoveryService(
        apiClient: ApiClient(
          storageService: storage,
          client: MockClient((request) async {
            if (request.url.path.endsWith('/availability')) {
              final reply = Completer<http.Response>();
              availability.add(reply);
              quoteParams.add(request.url.queryParameters);
              return reply.future;
            }
            if (request.url.path.endsWith('/wishlist')) return jsonResponse([]);
            return jsonResponse({
              'id': 13,
              'title': 'A listing',
              'price': '100.00',
              if (homestay)
                'units': [
                  {'id': 42, 'label': 'Room 42', 'capacity': 4},
                ],
              if (!homestay)
                'packages': [
                  {
                    'id': 51,
                    'title': 'Walking tour',
                    'price': '100.00',
                    'max_people': 10,
                    'pricing_type': 'per_group',
                  },
                ],
            });
          }),
        ),
      );
      final bookingService = BookingPaymentService(
        apiClient: ApiClient(
          storageService: storage,
          client: MockClient((request) async {
            expect(request.method, 'POST');
            payload = jsonDecode(request.body) as Map<String, dynamic>;
            return booking.future;
          }),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: homestay
              ? HomestayDetailScreen(
                  listingId: 13,
                  discoveryService: discovery,
                  bookingService: bookingService,
                  storageService: storage,
                )
              : TourGuideDetailScreen(
                  listingId: 13,
                  now: () => DateTime.utc(2026, 12, 20),
                  discoveryService: discovery,
                  bookingService: bookingService,
                  storageService: storage,
                ),
        ),
      );
      await tester.pump();
      expect(availability, hasLength(1));
      final increase = find.widgetWithIcon(
        IconButton,
        Icons.add_circle_outline,
      );
      await tester.ensureVisible(increase);
      await tester.tap(increase);
      await tester.pump();
      expect(availability, hasLength(2));
      http.Response response(int id, String total, int index) => jsonResponse(
        homestay
            ? {
                'listing_id': 13,
                'nights': 1,
                'nightly_rate': total,
                'check_in': quoteParams[index]['check_in'],
                'check_out': quoteParams[index]['check_out'],
                'guests': int.parse(quoteParams[index]['guests']!),
                'available_rooms': [
                  {
                    'id': id,
                    'label': 'Room $id',
                    'capacity': 4,
                    'nightly_price': total,
                  },
                ],
              }
            : [
                {
                  'id': id,
                  'package_id': 51,
                  'available': true,
                  'starts_at': '2026-12-20T08:00:00Z',
                  'ends_at': '2026-12-20T10:00:00Z',
                  'capacity': 10,
                  'total_amount': total,
                },
              ],
      );
      availability.last.complete(response(42, '125.25', 1));
      await tester.pump();
      availability.first.complete(response(41, '75.00', 0));
      await tester.pumpAndSettle();
      if (homestay) {
        final summary = find.byKey(const Key('homestay_booking_summary'));
        for (final value in [
          '1 night',
          '2 guests',
          'Room 42',
          'Price per night',
          'Total amount',
        ]) {
          expect(
            find.descendant(of: summary, matching: find.text(value)),
            findsOneWidget,
          );
        }
        expect(
          find.descendant(of: summary, matching: find.text('LKR 125.25')),
          findsNWidgets(2),
        );
      }
      final submit = find.byKey(Key('${label}_book_btn'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(payload?['expected_total'], '125.25');
      expect(payload?[homestay ? 'room_id' : 'slot_id'], 42);
      expect(tester.widget<IconButton>(increase).onPressed, isNull);
      expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
      booking.complete(jsonResponse({'detail': 'Try again'}, 503));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(increase).onPressed, isNotNull);
    });
  }

  test(
    'LKR formatting rounds display values and preserves exact booking cents',
    () {
      expect(formatLkrAmount(1.5e-7), 'LKR 0');
      expect(formatLkrAmount(300.29999999999995), 'LKR 300.30');
      expect(homestayTotal('100.10', 3), '300.30');
      expect(homestayTotal('100.101', 3), isNull);
    },
  );

  test('shared API rejects malformed JSON, UTF-8 and object shapes', () async {
    for (final bytes in [
      utf8.encode('{'),
      [0xff],
    ]) {
      final api = ApiClient(
        client: MockClient((_) async => http.Response.bytes(bytes, 200)),
      );
      await expectLater(
        api.get('/invalid', auth: false),
        throwsA(isA<ApiError>()),
      );
    }
    expect(() => ApiClient.requireObject([]), throwsA(isA<ApiError>()));
  });

  test('availability groups naive UTC slots by Sri Lanka calendar date', () {
    final slot = ProviderRealAvailabilityItemModel.fromMvpSlot({
      'id': 3,
      'starts_at': '2026-12-06T18:30:00',
      'ends_at': '2026-12-07T18:30:00Z',
      'is_open': true,
    });
    expect(slot.date, DateTime(2026, 12, 7));
    expect(slot.endDate, DateTime(2026, 12, 7));
  });

  test(
    'guide availability uses package duration and the selected unit capacity',
    () async {
      final provider = ProviderService(
        apiClient: ApiClient(
          storageService: SignedInStorage(),
          client: MockClient((request) async {
            if (request.method == 'GET') {
              expect(request.url.path, '/api/v1/provider/listings/2/packages');
              return jsonResponse([
                {'id': 7, 'duration_hours': '1.25'},
              ]);
            }
            expect(
              request.url.path,
              '/api/v1/provider/listings/2/availability',
            );
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['unit_id'], 7);
            expect(body['capacity'], 2);
            expect(body['starts_at'], '2026-12-12T03:30:00.000Z');
            expect(body['ends_at'], '2026-12-12T04:45:00.000Z');
            return jsonResponse({'id': 91, ...body}, 201);
          }),
        ),
      );
      final starts = DateTime.utc(2026, 12, 12, 3, 30);
      final duration = await provider.guidePackageDuration(2, 7);
      expect(duration, const Duration(minutes: 75));
      final slot = await provider.createAvailabilitySlot(
        2,
        unitId: 7,
        startsAt: starts,
        endsAt: starts.add(duration),
        capacity: 2,
      );
      expect(slot.capacity, 2);
    },
  );

  test('provider inventory selects rooms, packages and rental units', () async {
    final paths = <String>[];
    final provider = ProviderService(
      apiClient: ApiClient(
        storageService: SignedInStorage(),
        client: MockClient((request) async {
          expect(request.method, 'POST');
          paths.add(request.url.path);
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({'id': 7, ...payload}, 201);
        }),
      ),
    );
    await provider.addRoom(1, label: 'Room');
    await provider.addGuidePackage(
      2,
      title: 'Walk',
      description: 'A city walk',
      durationHours: '2',
      meetingPoint: 'Town Hall',
      price: '5000.00',
    );
    await provider.addInventoryUnit(3, label: 'Motorbike');
    expect(paths, [
      '/api/v1/provider/listings/1/rooms',
      '/api/v1/provider/listings/2/packages',
      '/api/v1/provider/listings/3/units',
    ]);
  });

  testWidgets(
    'booking summaries avoid guessing payment state and retry detail errors',
    (tester) async {
      var detailReads = 0;
      final service = BookingPaymentService(
        apiClient: ApiClient(
          storageService: SignedInStorage(),
          client: MockClient((request) async {
            const booking = {
              'id': 801,
              'listing_id': 13,
              'status': 'confirmed',
              'total_amount': '5000.00',
            };
            if (request.url.path.endsWith('/my')) {
              return jsonResponse([booking]);
            }
            if (request.url.path == '/api/v1/listings/13') {
              return jsonResponse({'id': 13, 'title': 'Public listing'});
            }
            if (++detailReads == 1) {
              return jsonResponse({'detail': 'Try again'}, 503);
            }
            return jsonResponse({...booking, 'payments': []});
          }),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: MyBookingsScreen(service: service)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment pending'), findsNothing);
      await tester.tap(find.text('View booking details'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load booking details.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(detailReads, 2);
      expect(find.text('Select Payment Method'), findsNothing);
      expect(find.text('Retry Payment'), findsNothing);
    },
  );

  testWidgets(
    'guide catalog scan retries the failed offset without refetching the first page',
    (tester) async {
      final offsets = <String?>[];
      final service = TourGuideApiService(
        client: MockClient((request) async {
          final offset = request.url.queryParameters['offset'];
          offsets.add(offset);
          if (offset == '1' && offsets.length == 2) {
            return jsonResponse({'detail': 'Try again'}, 503);
          }
          final first = offset == '0';
          return jsonResponse({
            'items': [
              {
                'listing': {
                  'id': first ? 1 : 2,
                  'title': first ? 'First guide' : 'Second guide',
                },
                'packages': [],
              },
            ],
            'next_offset': first ? 1 : null,
          });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: LocalGuidesCategoryScreen(guideService: service)),
      );
      await tester.pumpAndSettle();
      expect(find.text('First guide'), findsNothing);
      await tester.tap(find.byKey(const Key('guides_retry_btn')));
      await tester.pumpAndSettle();
      expect(offsets, ['0', '1', '1']);
      expect(find.text('First guide'), findsOneWidget);
      expect(find.text('Second guide'), findsOneWidget);
    },
  );

  testWidgets(
    'motorbike booking rejects a missing expiry and ignores an older quote',
    (tester) async {
      final replies = <int, Completer<http.Response>>{};
      final quotes = <int, Map<String, dynamic>>{};
      final storage = SignedInStorage();
      var bookingPosts = 0;
      final api = ApiClient(
        storageService: storage,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/calculate-quote')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final quantity = body['quantity'] as int;
            quotes[quantity] = {
              ...body,
              'vehicle_id': 11,
              'is_available': true,
              'available_quantity': 5,
              'duration_days': 1,
              'duration_hours': 24,
              'rate': '1000.00',
              'total_price': '${quantity * 1000}.00',
              'requires_driving_license': true,
            };
            if (quantity == 1) return jsonResponse(quotes[quantity]!);
            return (replies[quantity] = Completer<http.Response>()).future;
          }
          if (request.method == 'POST') {
            bookingPosts++;
            return jsonResponse({'detail': 'Unexpected booking'}, 500);
          }
          if (request.url.path.endsWith('/11')) {
            return jsonResponse({
              'id': 11,
              'vehicle_type': 'bike',
              'vehicle_name': 'Motorbike',
              'price_per_day': '1000.00',
            });
          }
          return jsonResponse({'items': []});
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: RentalDetailScreen(
            vehicleId: 11,
            storageService: storage,
            discoveryService: DiscoveryService(apiClient: api),
            bookingService: BookingPaymentService(apiClient: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final add = find.byIcon(Icons.add_circle_outline);
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
      await tester.tap(add);
      await tester.pump();
      replies[3]!.complete(jsonResponse(quotes[3]!));
      await tester.pumpAndSettle();
      replies[2]!.complete(jsonResponse(quotes[2]!));
      await tester.pumpAndSettle();
      expect(find.text('LKR 3,000'), findsOneWidget);
      expect(find.text('LKR 2,000'), findsNothing);
      expect(find.text('License expiry: Select'), findsOneWidget);
      final book = find.byKey(const Key('rental_book_btn'));
      await tester.ensureVisible(book);
      await tester.tap(book);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('require confirming a valid driving license'),
        findsOneWidget,
      );
      expect(bookingPosts, 0);
    },
  );

  test(
    'traveler and provider logout send the token to distinct revocation routes',
    () async {
      final calls = <String>[];
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.headers['Authorization'], 'Bearer revocable-token');
        calls.add(request.url.path);
        return jsonResponse({'message': 'Signed out'});
      });
      await AuthService(client: client).logout('revocable-token');
      await ProviderApiService(client: client).logout('revocable-token');
      expect(calls, ['/api/v1/auth/logout', '/api/v1/providers/logout']);
    },
  );

  testWidgets('payment conflict refreshes details before another submission', (
    tester,
  ) async {
    final storage = SignedInStorage();
    var detailReads = 0;
    var attempts = 0;
    final booking = {
      'id': 801,
      'listing_id': 13,
      'status': 'pending',
      'total_amount': '5000.00',
    };
    final api = ApiClient(
      storageService: storage,
      client: MockClient((request) async {
        if (request.method == 'POST') {
          attempts++;
          return jsonResponse({
            'detail': 'Another attempt already completed',
          }, 409);
        }
        detailReads++;
        if (detailReads == 2) return jsonResponse({'detail': 'Offline'}, 503);
        return jsonResponse({
          ...booking,
          'status': detailReads > 2 ? 'confirmed' : 'pending',
          'payments': [],
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BookingPaymentScreen(
          booking: BookingRecord.fromJson(booking),
          serviceTitle: 'Activity',
          summarySubtitle: 'Guided walk',
          service: BookingPaymentService(apiClient: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pay = find.byKey(const Key('simulate_payment_success_btn'));
    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(attempts, 1);
    expect(detailReads, 2);
    expect(pay, findsNothing);
    final refresh = find.text('Refresh booking');
    await tester.ensureVisible(refresh);
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(detailReads, 3);
    expect(pay, findsNothing);
  });

  test(
    'a 401 clears only the session used by that authenticated request',
    () async {
      final storage = SignedInStorage();
      final api = ApiClient(
        storageService: storage,
        client: MockClient((_) async {
          return jsonResponse({'detail': 'Expired'}, 401);
        }),
      );
      await expectLater(
        api.get(ApiConstants.activitiesEndpoint),
        throwsException,
      );
      expect(storage.token, isNull);

      storage.token = 'older-token';
      final delayed = ApiClient(
        storageService: storage,
        client: MockClient((_) async {
          storage.token = 'newer-token';
          return jsonResponse({'detail': 'Expired'}, 401);
        }),
      );
      await expectLater(
        delayed.get(ApiConstants.activitiesEndpoint),
        throwsException,
      );
      expect(storage.token, 'newer-token');
    },
  );

  test(
    'MVP community writes body and decodes UTF-8 and viewer flags',
    () async {
      const localized = 'සිංහල தமிழ்';
      const author = {'id': 7, 'full_name': 'Traveler'};
      final service = CommunityApiService(
        client: MockClient((request) async {
          if (request.method == 'POST') {
            expect(request.url.path, '/api/v1/community/posts/101/comments');
            expect(jsonDecode(request.body), {'body': localized});
            return jsonResponse({
              'id': 9,
              'post_id': 101,
              'author_id': 7,
              'author': author,
              'body': localized,
              'created_at': '2026-12-06T01:00:00Z',
            }, 201);
          }
          return jsonResponse({
            'items': [
              {
                'id': 101,
                'author_id': 7,
                'author': author,
                'body': localized,
                'viewer_has_liked': true,
                'viewer_has_saved': true,
                'created_at': '2026-12-06T01:00:00Z',
                'media': [],
              },
            ],
            'total': 1,
            'page': 1,
            'page_size': 20,
          });
        }),
      );
      final post = (await service.getFeed()).items.single;
      expect(post.content, localized);
      expect(post.isLiked, isTrue);
      expect(post.isSaved, isTrue);
      final comment = await service.createComment(
        authToken: 'mock-token',
        postId: 101,
        content: localized,
      );
      expect(comment.content, localized);
    },
  );

  test(
    'provider account maps canonical keys and emits only supported changes',
    () {
      final profile = ProviderProfile.fromJson({
        'id': 1,
        'business_category': 'homestay',
        'business_name': 'Inn',
        'business_phone': '0771234567',
        'business_district': 'Kandy',
        'business_description': 'Original',
      });
      expect(profile.providerType, 'homestay');
      expect(profile.phone, '0771234567');
      final patch = ProviderProfilePatch(
        businessName: 'Inn',
        phone: '0771234568',
        secondaryPhone: 'ignored',
        district: 'Galle',
        description: 'New',
        businessProvince: 'ignored',
        businessDistrict: 'Kandy',
        businessCity: 'ignored',
        businessLandmark: 'ignored',
        businessPostalCode: 'ignored',
      );
      expect(patch.diffAgainst(profile), {
        'business_phone': '0771234568',
        'business_district': 'Galle',
        'business_description': 'New',
      });
    },
  );

  test('currency preserves fractions and rejects non-finite values', () {
    expect(formatLkrAmount('1500.50'), 'LKR 1,500.50');
    expect(formatLkrAmount(-1000.25), 'LKR -1,000.25');
    expect(formatLkrAmount('NaN'), 'Price unavailable');
    expect(formatLkrAmount(double.infinity), 'Price unavailable');
  });
  test(
    'homestays use a cursor, preserve media, and accept decimal strings',
    () async {
      final service = HomestayApiService(
        client: MockClient((request) async {
          final query = request.url.queryParameters;
          expect(query['name'], 'Ella');
          expect(query['limit'], '1');
          expect(query.containsKey('page'), isFalse);
          final first = query['before_id'] == null;
          if (!first) expect(query['before_id'], '10');
          return jsonResponse({
            'items': [
              {
                'id': first ? 10 : 9,
                'title': 'தமிழ் නිවස',
                'locality': 'Ella',
                'price': first ? '8500.00' : 7500,
                'property_type': null,
                'media': [
                  {'id': 6, 'image_url': '/api/v1/listings/10/photos/6'},
                ],
              },
            ],
            'next_before_id': first ? 10 : null,
          });
        }),
      );
      final first = await service.listHomestays(pageSize: 1, name: 'Ella');
      final second = await service.listHomestays(
        pageSize: 1,
        name: 'Ella',
        beforeId: first.nextBeforeId,
      );
      expect([...first.items, ...second.items].map((item) => item.id), [10, 9]);
      expect(first.items.single.name, 'தமிழ் නිවස');
      expect(first.items.single.pricePerNight, 8500);
      expect(second.items.single.pricePerNight, 7500);
      expect(first.items.single.images, hasLength(1));
      expect(second.nextBeforeId, isNull);
    },
  );

  test('guide discovery consumes offsets and nullable profiles', () async {
    final service = TourGuideApiService(
      client: MockClient((request) async {
        final query = request.url.queryParameters;
        expect(query['destination'], 'Matale');
        expect(query['limit'], '1');
        expect(query.containsKey('sort_by'), isFalse);
        final first = query['offset'] == '0';
        if (!first) expect(query['offset'], '1');
        return jsonResponse({
          'items': [
            {
              'listing': {
                'id': first ? 14 : 15,
                'title': 'Guide',
                'price': '5000.00',
              },
              'provider_name': 'Sigiriya guides',
              'profile': null,
              'packages': [],
            },
          ],
          'next_offset': first ? 1 : null,
        });
      }),
    );
    final first = await service.listTourGuides(pageSize: 1, q: 'Matale');
    final second = await service.listTourGuides(
      pageSize: 1,
      q: 'Matale',
      offset: first.nextOffset,
    );
    expect([...first.items, ...second.items].map((item) => item.id), [14, 15]);
    expect(first.items.single.dailyRate, 5000);
    expect(first.items.single.isAvailable, isFalse);
    expect(second.hasMore, isFalse);
  });

  test(
    'rental categories and community search use their published routes',
    () async {
      final rentals = RentalVehicleApiService(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/rental-vehicles/categories');
          return jsonResponse([
            {'category': 'bike'},
            {'category': 'bicycle'},
          ]);
        }),
      );
      expect(await rentals.listVehicleCategories(), {'bike', 'bicycle'});
      final community = CommunityApiService(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/community/feed');
          expect(request.url.queryParameters['search'], 'Ella');
          return jsonResponse({
            'items': [],
            'total': 0,
            'page': 1,
            'page_size': 20,
            'total_pages': 0,
          });
        }),
      );
      await community.getFeed(search: ' Ella ');
    },
  );

  test('media follows the USB reverse host and preserves external URLs', () {
    final previous = ApiConstants.customBaseUrl;
    ApiConstants.customBaseUrl = 'http://127.0.0.1:8000';
    addTearDown(() => ApiConstants.customBaseUrl = previous);
    expect(
      ApiConstants.resolveMediaUrl('/media/a.jpg'),
      'http://127.0.0.1:8000/media/a.jpg',
    );
    expect(
      ApiConstants.resolveMediaUrl('http://localhost:8000/media/a.jpg?v=2'),
      'http://127.0.0.1:8000/media/a.jpg?v=2',
    );
    expect(
      ApiConstants.resolveMediaUrl('https://example.com/a.jpg'),
      'https://example.com/a.jpg',
    );
    expect(ApiConstants.resolveMediaUrl(null), isEmpty);
  });

  testWidgets('activity cards render UTF-8 and open details', (tester) async {
    const title = 'தமிழ் සිංහල';
    final listing = {
      'id': 13,
      'title': title,
      'description': 'Guided walk',
      'district': 'Kegalle',
      'price_per_participant': '6000.00',
      'activity': null,
      'photos': [],
    };
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/13')) return jsonResponse(listing);
        expect(request.url.queryParameters['offset'], '0');
        return jsonResponse({
          'items': [listing],
          'next_offset': null,
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: ActivitiesCategoryScreen(apiClient: api)),
    );
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
    expect(find.byType(CeylonGoNetworkImage), findsOneWidget);
    expect(find.byIcon(Icons.hiking), findsOneWidget);
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityDetailScreen), findsOneWidget);
  });

  testWidgets(
    'activity retries reuse the request key and the participant quote',
    (tester) async {
      final storage = SignedInStorage();
      final bookingKeys = <String>[];
      final firstReply = Completer<http.Response>();
      final client = ApiClient(
        storageService: storage,
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/availability')) {
            expect(request.url.queryParameters['participants'], '2');
            return jsonResponse([
              {
                'id': 41,
                'date': '2026-12-20',
                'starts_at': '2026-12-20T08:00:00Z',
                'ends_at': '2026-12-20T11:00:00Z',
                'remaining_capacity': 2,
                'available': true,
                'total_amount': '5000.00',
              },
            ]);
          }
          if (path.endsWith('/bookings') && request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['slot_id'], 41);
            expect(body['quantity'], 2);
            expect(body['expected_total'], '5000.00');
            bookingKeys.add(body['request_key'] as String);
            if (bookingKeys.length == 1) {
              return firstReply.future;
            }
            return jsonResponse({
              ...body,
              'id': 801,
              'total_amount': '5000.00',
              'status': 'pending',
            }, 201);
          }
          if (path.endsWith('/wishlist')) return jsonResponse({'items': []});
          if (path.endsWith('/activities/13')) {
            return jsonResponse({
              'id': 13,
              'title': 'Guided walk',
              'price_per_participant': '2500.00',
              'activity': {'min_participants': 2, 'max_participants': 3},
              'photos': [],
            });
          }
          return jsonResponse({'detail': 'Unexpected request'}, 404);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ActivityDetailScreen(
            listingId: 13,
            now: () => DateTime.utc(2026, 12, 20),
            storageService: storage,
            discoveryService: DiscoveryService(apiClient: client),
            bookingService: BookingPaymentService(apiClient: client),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final book = find.byKey(const Key('activity_book_btn'));
      await tester.ensureVisible(book);
      await tester.tap(book);
      await tester.pump();
      expect(bookingKeys, hasLength(1));
      expect(tester.widget<ElevatedButton>(book).onPressed, isNull);
      final add = find.widgetWithIcon(IconButton, Icons.add_circle_outline);
      expect(tester.widget<IconButton>(add).onPressed, isNull);
      firstReply.complete(jsonResponse({'detail': 'Retry'}, 503));
      await tester.pumpAndSettle();
      await tester.ensureVisible(book);
      await tester.tap(book);
      await tester.pumpAndSettle();
      expect(bookingKeys, [bookingKeys.first, bookingKeys.first]);
      expect(find.byType(BookingPaymentScreen), findsOneWidget);
    },
  );

  testWidgets('planner startup expires the rejected session visibly', (
    tester,
  ) async {
    final storage = SignedInStorage();
    final api = ApiClient(
      storageService: storage,
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer test-traveler-token');
        return jsonResponse({'detail': 'Expired'}, 401);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AiPlannerScreen(
          storageService: storage,
          plannerService: AiPlannerService(apiClient: api),
          showBottomNav: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(storage.token, isNull);
    expect(find.text('Your session expired. Sign in again.'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('planner history failure offers a retry and can recover', (
    tester,
  ) async {
    final storage = SignedInStorage();
    var conversations = 0;
    final api = ApiClient(
      storageService: storage,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/conversations') &&
            ++conversations == 1) {
          return jsonResponse({'detail': 'Planner history unavailable'}, 503);
        }
        return jsonResponse([]);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AiPlannerScreen(
          showBottomNav: false,
          storageService: storage,
          plannerService: AiPlannerService(apiClient: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(conversations, 2);
  });
}
