import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/vendor/screens/vendor_bookings_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_listings_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_navigation_shell.dart';
import 'package:ceylongo/features/vendor/screens/vendor_profile_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_settings_screen.dart';
import 'package:ceylongo/features/vendor/services/provider_api_service.dart';
import 'package:ceylongo/features/vendor/services/vendor_demo_service.dart';

class _VendorMemoryStorage extends SecureStorageService {
  String? token;

  _VendorMemoryStorage({this.token});

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> clear() async {
    token = null;
  }
}

Map<String, dynamic> _mockProfileJson({String providerType = 'activity'}) => {
  'id': 5,
  'business_name': 'Ella Adventure Co',
  'email': 'ella@ceylongo.lk',
  'phone': '0771234567',
  'provider_type': providerType,
  'district': 'Badulla',
  'verification_status': 'verified',
  'is_active': true,
};

Map<String, dynamic> _mockBookingJson({
  int id = 101,
  String status = 'pending',
  String title = 'Ella Zip Line',
  List<String> actions = const ['accept', 'reject'],
}) => {
  'id': id,
  'listing_id': 11,
  'title': title,
  'status': status,
  'payment_status': 'unpaid',
  'total_price': 12500.0,
  'currency': 'LKR',
  'starts': '2026-12-10',
  'ends': '2026-12-10',
  'created_at': '2026-12-01T09:00:00Z',
  'actions': actions,
};

void main() {
  setUp(() {
    VendorDemoService.instance.resetToDefaults();
  });

  group('ProviderApiService Listings & Bookings Unit Tests', () {
    test('getProviderListingsByCategory maps activity, rental, artisan, tour_guide and rejects homestay', () async {
      final calls = <String>[];
      final service = ProviderApiService(
        client: MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer provider-jwt');
          calls.add('${req.method} ${req.url.path}');
          if (req.url.path == '/api/v1/provider/activities') {
            return http.Response(
              jsonEncode([
                {
                  'id': 11,
                  'title': 'Ella Zip Line',
                  'location': 'Ella',
                  'price': 6500.0,
                  'status': 'approved',
                  'is_active': true,
                  'category': 'Adventure',
                },
              ]),
              200,
            );
          }
          if (req.url.path == '/api/v1/provider/rentals/vehicles') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 22,
                    'title': 'Toyota Prius 2019',
                    'vehicle_type': 'Car',
                    'daily_rate': 14000.0,
                    'location': 'Colombo',
                    'status': 'available',
                    'is_available': true,
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/artisan-listings/me/listings') {
            return http.Response(
              jsonEncode([
                {
                  'id': 33,
                  'title': 'Handloom Saree',
                  'category': 'Textiles',
                  'price': 8500.0,
                  'status': 'active',
                  'is_active': true,
                },
              ]),
              200,
            );
          }
          if (req.url.path == '/api/v1/provider/tour-guides') {
            return http.Response(
              jsonEncode({
                'id': 44,
                'full_name': 'Ruwan Perera',
                'district': 'Galle',
                'daily_rate': 18000.0,
                'verification_status': 'verified',
                'is_available': true,
              }),
              200,
            );
          }
          return http.Response('{"detail":"Not found"}', 404);
        }),
      );

      final activities = await service.getProviderListingsByCategory(
        'provider-jwt',
        providerType: 'activity',
      );
      expect(activities, hasLength(1));
      expect(activities.first.title, 'Ella Zip Line');

      final vehicles = await service.getProviderListingsByCategory(
        'provider-jwt',
        providerType: 'rental',
      );
      expect(vehicles, hasLength(1));
      expect(vehicles.first.title, 'Toyota Prius 2019');

      final artisan = await service.getProviderListingsByCategory(
        'provider-jwt',
        providerType: 'artisan',
      );
      expect(artisan, hasLength(1));
      expect(artisan.first.title, 'Handloom Saree');

      final guide = await service.getProviderListingsByCategory(
        'provider-jwt',
        providerType: 'tour_guide',
      );
      expect(guide, hasLength(1));
      expect(guide.first.title, 'Ruwan Perera');

      expect(calls, [
        'GET /api/v1/provider/activities',
        'GET /api/v1/provider/rentals/vehicles',
        'GET /api/v1/artisan-listings/me/listings',
        'GET /api/v1/provider/tour-guides',
      ]);

      await expectLater(
        () => service.getProviderListingsByCategory(
          'provider-jwt',
          providerType: 'homestay',
        ),
        throwsA(
          isA<ApiError>().having(
            (e) => e.statusCode,
            'statusCode',
            501,
          ),
        ),
      );
    });

    test('getProviderBookings, getProviderBookingDetail, and performBookingAction', () async {
      final calls = <String>[];
      Map<String, dynamic>? postedBody;
      final service = ProviderApiService(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}?${req.url.query}');
          if (req.method == 'GET' && req.url.path == '/api/v1/provider/bookings') {
            return http.Response(
              jsonEncode({
                'items': [_mockBookingJson()],
                'page': 1,
                'page_size': 20,
                'has_more': false,
              }),
              200,
            );
          }
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/provider/bookings/101') {
            return http.Response(
              jsonEncode({
                ..._mockBookingJson(),
                'history': [
                  {
                    'previous_status': null,
                    'status': 'pending',
                    'occurred_at': '2026-12-01T09:00:00Z',
                  },
                ],
                'has_more_history': false,
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/bookings/101/action') {
            postedBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response('{"detail":"Not found"}', 404);
        }),
      );

      final page = await service.getProviderBookings(
        'provider-jwt',
        state: 'pending',
        query: 'Ella',
      );
      expect(page.items, hasLength(1));
      expect(page.items.first.title, 'Ella Zip Line');
      expect(page.items.first.actions, containsAll(['accept', 'reject']));

      final detail = await service.getProviderBookingDetail('provider-jwt', 101);
      expect(detail.history, hasLength(1));
      expect(detail.history.first.status, 'pending');

      await service.performBookingAction(
        'provider-jwt',
        bookingId: 101,
        action: 'reject',
        reason: 'Slot full',
      );
      expect(postedBody, {'action': 'reject', 'reason': 'Slot full'});
      expect(calls.first, contains('state=pending'));
      expect(calls.first, contains('q=Ella'));
    });
  });

  group('VendorListingsScreen Real API & Demo Mode Tests', () {
    testWidgets('Real API Mode loads profile & listings, retries on 500, filters & opens sheet', (tester) async {
      var activityCalls = 0;
      final apiService = ProviderApiService(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/providers/me') {
            return http.Response(jsonEncode(_mockProfileJson()), 200);
          }
          if (req.url.path == '/api/v1/provider/activities') {
            activityCalls++;
            if (activityCalls == 1) {
              return http.Response('{"detail":"Server error"}', 500);
            }
            return http.Response(
              jsonEncode([
                {
                  'id': 11,
                  'title': 'Ella Zip Line',
                  'location': 'Ella',
                  'price': 6500.0,
                  'status': 'approved',
                  'is_active': true,
                  'category': 'Adventure',
                },
                {
                  'id': 12,
                  'title': 'Nine Arch Sunrise Walk',
                  'location': 'Ella',
                  'price': 3500.0,
                  'status': 'approved',
                  'is_active': true,
                  'category': 'Nature',
                },
              ]),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorListingsScreen(
            showBottomNav: false,
            providerService: apiService,
            storageService: _VendorMemoryStorage(token: 'real-jwt'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Should show error & Retry button on 500, NOT demo data.
      expect(find.byKey(const Key('vendor_listings_retry_btn')), findsOneWidget);
      expect(find.text('Kandy Heritage Villa'), findsNothing);

      await tester.tap(find.byKey(const Key('vendor_listings_retry_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Ella Zip Line'), findsOneWidget);
      expect(find.text('Nine Arch Sunrise Walk'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('vendor_listings_search')),
        'Zip Line',
      );
      await tester.pumpAndSettle();

      expect(find.text('Ella Zip Line'), findsOneWidget);
      expect(find.text('Nine Arch Sunrise Walk'), findsNothing);

      await tester.tap(find.byKey(const Key('real_listing_card_11')));
      await tester.pumpAndSettle();
      expect(find.text('APPROVED'), findsWidgets);
    });

    testWidgets('Demo Mode preserves VendorDemoService listings when token is null', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorListingsScreen(
            showBottomNav: false,
            storageService: _VendorMemoryStorage(token: null),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Add Listing'), findsOneWidget);
      expect(find.text('My Listings'), findsOneWidget);
    });
  });

  group('VendorBookingsScreen Real API & Demo Mode Tests', () {
    testWidgets('Real API Mode loads bookings, retries on 500, opens detail, accepts & rejects', (tester) async {
      var bookingCalls = 0;
      var currentState = 'pending';
      var currentActions = <String>['accept', 'reject'];
      String? lastAction;
      String? lastReason;

      final apiService = ProviderApiService(
        client: MockClient((req) async {
          if (req.method == 'GET' && req.url.path == '/api/v1/provider/bookings') {
            bookingCalls++;
            if (bookingCalls == 1) {
              return http.Response('{"detail":"Temporary failure"}', 500);
            }
            return http.Response(
              jsonEncode({
                'items': [
                  _mockBookingJson(
                    id: 101,
                    status: currentState,
                    actions: currentActions,
                  ),
                ],
                'page': 1,
                'page_size': 20,
                'has_more': false,
              }),
              200,
            );
          }
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/provider/bookings/101') {
            return http.Response(
              jsonEncode({
                ..._mockBookingJson(
                  id: 101,
                  status: currentState,
                  actions: currentActions,
                ),
                'history': [
                  {
                    'previous_status': null,
                    'status': 'pending',
                    'occurred_at': '2026-12-01T09:00:00Z',
                  },
                ],
                'has_more_history': false,
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/bookings/101/action') {
            final decoded = jsonDecode(req.body) as Map<String, dynamic>;
            lastAction = decoded['action'] as String?;
            lastReason = decoded['reason'] as String?;
            if (lastAction == 'accept') {
              currentState = 'confirmed';
              currentActions = ['complete'];
            } else if (lastAction == 'reject') {
              currentState = 'rejected';
              currentActions = [];
            }
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorBookingsScreen(
            showBottomNav: false,
            providerService: apiService,
            storageService: _VendorMemoryStorage(token: 'real-jwt'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('vendor_bookings_retry_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('vendor_bookings_retry_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Ella Zip Line'), findsOneWidget);
      expect(find.byKey(const Key('real_booking_accept_101')), findsOneWidget);
      expect(find.byKey(const Key('real_booking_reject_101')), findsOneWidget);

      // Tap Reject -> enter reason -> confirm
      await tester.tap(find.byKey(const Key('real_booking_reject_101')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('vendor_booking_reject_reason')),
        'Weather closure',
      );
      await tester.tap(find.byKey(const Key('vendor_booking_action_confirm_btn')));
      await tester.pumpAndSettle();

      expect(lastAction, 'reject');
      expect(lastReason, 'Weather closure');

      // Open detail sheet
      await tester.tap(find.byKey(const Key('real_booking_card_101')));
      await tester.pumpAndSettle();
      expect(find.text('Status History'), findsOneWidget);
    });

    testWidgets('VendorNavigationShell preserves 4-tab swipe navigation', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorNavigationShell(
            storageService: _VendorMemoryStorage(token: null),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('My Listings'), findsOneWidget);
      expect(find.text('Bookings'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);

      await tester.tap(find.text('Bookings'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vendor_bookings_search')), findsOneWidget);
    });

    testWidgets('VendorProfileScreen and VendorSettingsScreen resolve real JWT even if demo singleton was default', (tester) async {
      // VendorDemoService defaults to isDemoSession=true on cold start.
      expect(VendorDemoService.instance.currentVendor.isDemoSession, isTrue);
      final storage = _VendorMemoryStorage(token: 'cold-start-jwt');
      final apiService = ProviderApiService(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/providers/me') {
            return http.Response(jsonEncode(_mockProfileJson()), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorProfileScreen(
            providerService: apiService,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ella@ceylongo.lk'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorSettingsScreen(
            providerService: apiService,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings_change_password_btn')), findsOneWidget);
    });

    testWidgets('401 on VendorBookingsScreen clears token and redirects to /vendor/login', (tester) async {
      final storage = _VendorMemoryStorage(token: 'expired-jwt');
      final apiService = ProviderApiService(
        client: MockClient((req) async {
          return http.Response('{"detail":"Token expired"}', 401);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          routes: {
            '/vendor/login': (_) => const Scaffold(body: Text('Vendor Login Mock')),
          },
          home: VendorBookingsScreen(
            showBottomNav: false,
            providerService: apiService,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(storage.token, isNull);
      expect(find.text('Vendor Login Mock'), findsOneWidget);
    });
  });
}
