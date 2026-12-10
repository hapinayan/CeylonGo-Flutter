import 'dart:convert';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/artisan/models/artisan_listing_model.dart';
import 'package:ceylongo/features/artisan/services/artisan_service.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/bookings/models/booking_models.dart';
import 'package:ceylongo/features/bookings/screens/my_bookings_entry.dart';
import 'package:ceylongo/features/bookings/services/booking_payment_service.dart';
import 'package:ceylongo/features/destinations/destination.dart';
import 'package:ceylongo/features/destinations/destination_catalog.dart';
import 'package:ceylongo/features/destinations/destination_cover.dart';
import 'package:ceylongo/features/destinations/destination_services_screen.dart';
import 'package:ceylongo/features/home/widgets/home_popular_destinations.dart';
import 'package:ceylongo/features/profile/screens/profile_screen.dart';
import 'package:ceylongo/features/profile/services/traveler_profile_photo_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _user = UserModel(
  id: '7',
  fullName: 'Traveler',
  email: 'traveler@example.test',
  role: 'traveler',
);

class _Storage extends SecureStorageService {
  _Storage(this.signedIn);
  bool signedIn;
  @override
  Future<String?> getToken() async => signedIn ? 'test-session' : null;
  @override
  Future<UserModel?> getUser() async => signedIn ? _user : null;
  @override
  Future<bool> hasToken() async => signedIn;
}

class _Auth extends AuthService {
  @override
  Future<UserModel> getMe(String accessToken) async => _user;
}

class _Bookings extends BookingPaymentService {
  int reads = 0;
  @override
  Future<List<BookingRecord>> getMyBookings({
    int limit = 50,
    int? beforeId,
    String? category,
  }) async {
    reads++;
    return [];
  }
}

class _Artisans extends ArtisanService {
  @override
  Future<ArtisanListingPagination> getListings({
    String? search,
    String? district,
    String? category,
    String sortBy = 'newest',
    bool? isFeatured,
    int page = 1,
    int pageSize = 12,
  }) async {
    expect(search, 'Ella');
    expect(district, 'Badulla');
    return const ArtisanListingPagination(
      items: [],
      total: 0,
      page: 1,
      pageSize: 12,
      totalPages: 1,
    );
  }
}

DestinationListing _listing(int id, String title) =>
    (id: id, title: title, district: 'Badulla', locality: 'Ella', image: '');

class _Catalog extends DestinationCatalog {
  bool failActivities = true;

  @override
  Future<DestinationPage> load(
    Destination destination,
    DestinationCategory category,
    int cursor,
  ) async {
    expect(destination.locality, 'Ella');
    if (category == DestinationCategory.activities && failActivities) {
      failActivities = false;
      throw StateError('temporary failure');
    }
    if (category == DestinationCategory.homestays) {
      return cursor == 0
          ? (items: [_listing(8, 'Ella stay')], next: 7)
          : (
              items: [_listing(8, 'Ella stay'), _listing(9, 'Second stay')],
              next: null,
            );
    }
    return (items: <DestinationListing>[], next: null);
  }
}

void main() {
  testWidgets(
    'Profile opens the existing authenticated booking history with a back route',
    (tester) async {
      final storage = _Storage(true);
      final bookings = _Bookings();
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            initialUser: _user,
            storageService: storage,
            authService: _Auth(),
            photoStore: InMemoryTravelerProfilePhotoStore(),
            showBottomNav: false,
          ),
          routes: {
            '/bookings': (_) => MyBookingsEntry(
              storageService: storage,
              bookingService: bookings,
            ),
          },
        ),
      );
      await tester.pumpAndSettle();
      final tile = find.byKey(const Key('menu_my_bookings'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('No bookings yet'), findsOneWidget);
      expect(bookings.reads, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tile, findsOneWidget);
    },
  );

  testWidgets(
    'A guest signs in before reading bookings and returns to the origin on Back',
    (tester) async {
      final storage = _Storage(false);
      final bookings = _Bookings();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.pushNamed(context, '/bookings'),
                child: const Text('Open bookings'),
              ),
            ),
          ),
          routes: {
            '/bookings': (_) => MyBookingsEntry(
              storageService: storage,
              bookingService: bookings,
            ),
            '/login': (context) {
              expect(ModalRoute.of(context)!.settings.arguments, {
                'returnToCaller': true,
              });
              return Scaffold(
                body: TextButton(
                  onPressed: () {
                    storage.signedIn = true;
                    Navigator.pop(context, true);
                  },
                  child: const Text('Mock sign in'),
                ),
              );
            },
          },
        ),
      );
      await tester.tap(find.text('Open bookings'));
      await tester.pumpAndSettle();
      expect(bookings.reads, 0);
      await tester.tap(find.text('Mock sign in'));
      await tester.pumpAndSettle();
      expect(find.text('No bookings yet'), findsOneWidget);
      expect(bookings.reads, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Open bookings'), findsOneWidget);
    },
  );

  testWidgets(
    'Home View all, search, placeholder and direct cards use destination routes',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: HomePopularDestinations(animation: AlwaysStoppedAnimation(1)),
          ),
        ),
      );
      await tester.tap(find.text('View all'));
      await tester.pumpAndSettle();
      expect(find.text('Explore Destinations'), findsOneWidget);
      expect(destinations.where((d) => d.locality == null).length, 25);
      expect(sriLankanDistricts.toSet().length, 25);
      await tester.enterText(find.byType(TextField), 'Ella');
      await tester.pumpAndSettle();
      expect(find.text('Badulla District'), findsOneWidget);
      expect(find.byType(DestinationCover), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'unknown');
      await tester.pumpAndSettle();
      expect(find.text('No destinations match your search.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('destination_jaffna')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DestinationServicesScreen>(
              find.byType(DestinationServicesScreen),
            )
            .destination
            .district,
        'Jaffna',
      );
    },
  );

  testWidgets(
    'Ella category switching keeps location and handles retry, empties and duplicate pages',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DestinationServicesScreen(
            destination: popularDestinations[1],
            catalog: _Catalog(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Badulla District'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Activities'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load activities.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No listings in Ella.'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Homestays'));
      await tester.pumpAndSettle();
      final more = find.text('Load more homestays');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('Ella stay'), findsOneWidget);
      expect(find.text('Second stay'), findsOneWidget);
    },
  );

  test('Ella queries use Badulla and locality as supported and reject unrelated matches', () async {
    final requested = <String>[];
    final api = ApiClient(
      client: MockClient((request) async {
        final query = request.url.queryParameters;
        final route = request.url.pathSegments.last;
        requested.add(route);
        if (route == 'rental-vehicles') {
          expect(query['district'], 'Badulla');
          expect(query['city'], 'Ella');
          expect(query['vehicle_type'], isNull);
          return http.Response(
            jsonEncode({'items': [], 'page': 1, 'pages': 0}),
            200,
          );
        }
        expect(query['destination'], 'Ella');
        if (route == 'homestays') {
          expect(query['district'], 'Badulla');
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 7,
                  'title': 'Ella stay',
                  'district': 'Badulla',
                  'locality': 'Ella',
                },
                {
                  'id': 6,
                  'title': 'Ella in description',
                  'district': 'Badulla',
                  'locality': 'Haputale',
                },
                {
                  'id': 5,
                  'title': 'Wrong district',
                  'district': 'Kandy',
                  'locality': 'Ella',
                },
              ],
              'next_before_id': 5,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'items': [], 'next_offset': null}),
          200,
        );
      }),
    );
    final catalog = DestinationCatalog(api: api, artisans: _Artisans());
    for (final category in DestinationCategory.values) {
      final page = await catalog.load(popularDestinations[1], category, 0);
      if (category == DestinationCategory.homestays) {
        expect(page.items.map((row) => row.id), [7]);
        expect(page.next, 5);
      }
    }
    expect(requested, [
      'homestays',
      'activities',
      'tour-guides',
      'rental-vehicles',
    ]);
  });
}
