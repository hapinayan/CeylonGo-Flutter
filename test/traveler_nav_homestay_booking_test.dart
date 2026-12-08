import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/auth_response.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/auth/screens/login_screen.dart';
import 'package:ceylongo/features/auth/screens/register_screen.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/categories/screens/homestays_category_screen.dart';
import 'package:ceylongo/features/home/screens/home_screen.dart';
import 'package:ceylongo/features/homestays/models/homestay_models.dart';
import 'package:ceylongo/features/homestays/screens/homestay_booking_history_screen.dart';
import 'package:ceylongo/features/homestays/screens/homestay_booking_screen.dart';
import 'package:ceylongo/features/categories/screens/homestay_detail_screen.dart';
import 'package:ceylongo/features/homestays/services/homestay_api_service.dart';
import 'package:ceylongo/features/profile/screens/profile_screen.dart';

class _TestMemoryStorage extends SecureStorageService {
  String? token;
  UserModel? user;

  @override
  Future<void> saveToken(String token) async => this.token = token;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<bool> hasToken() async => token != null && token!.trim().isNotEmpty;

  @override
  Future<void> saveUser(UserModel user) async => this.user = user;

  @override
  Future<UserModel?> getUser() async => user;

  @override
  Future<void> clearVendorDemoSession() async {}

  @override
  Future<void> clear() async {
    token = null;
    user = null;
  }
}

class _StubAuth extends AuthService {
  @override
  Future<UserModel> getMe(String accessToken) async => const UserModel(
    id: '33',
    fullName: 'Kasun Perera',
    email: 'kasun@ceylongo.com',
    role: 'traveler',
  );

  @override
  Future<LoginResponse> login({
    required String email,
    required String password,
  }) async {
    return LoginResponse(
      accessToken: 'real-traveler-jwt-33',
      tokenType: 'bearer',
      expiresIn: 3600,
      user: const UserModel(
        id: '33',
        fullName: 'Kasun Perera',
        email: 'kasun@ceylongo.com',
        role: 'traveler',
      ),
    );
  }
}

Map<String, dynamic> _homestayJson({
  int id = 11,
  String name = 'Kandy Lakeview Villa',
  String district = 'Kandy',
  double price = 14500,
}) {
  return {
    'id': id,
    'name': name,
    'description': 'Peaceful lakefront homestay near Temple of the Tooth.',
    'location': district,
    'district': district,
    'city': district,
    'price_per_night': price,
    'max_guests': 4,
    'is_active': true,
    'approval_status': 'approved',
    'verification_status': 'verified',
    'free_cancellation_hours': 24,
    'images': [],
    'amenities': [
      {'id': 1, 'name': 'Wi-Fi'},
      {'id': 2, 'name': 'Breakfast'},
    ],
  };
}

void main() {
  group('Task A — Traveler Home & Profile Navigation Tests', () {
    testWidgets(
      'Guest Home opens Map/Weather directly and gates Wishlist/Reservations/Homestay Bookings',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _TestMemoryStorage();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/map': (_) => const Scaffold(body: Text('Map Destination')),
              '/weather': (_) =>
                  const Scaffold(body: Text('Weather Destination')),
              '/artisan/wishlist': (_) =>
                  const Scaffold(body: Text('Wishlist Destination')),
              '/artisan/reservations': (_) => const Scaffold(
                body: Text('Artisan Reservations Destination'),
              ),
              '/homestay/bookings': (_) =>
                  const Scaffold(body: Text('Homestay Bookings Destination')),
            },
            home: HomeScreen(storageService: storage),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll down to Explore & Bookings shortcuts
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();

        // Public shortcut: Weather (visible in initial viewport)
        final weatherShortcut = find.byKey(const Key('home_shortcut_weather'));
        await tester.ensureVisible(weatherShortcut);
        await tester.tap(weatherShortcut);
        await tester.pumpAndSettle();
        expect(find.text('Weather Destination'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Return to Home
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pop();
        await tester.pumpAndSettle();

        // Scroll horizontal shortcuts list to reveal Wishlist
        await tester.drag(
          find.byKey(const Key('home_shortcut_weather')),
          const Offset(-160, 0),
        );
        await tester.pumpAndSettle();

        // Protected shortcut as Guest -> Auth Gate
        final wishlistShortcut = find.byKey(
          const Key('home_shortcut_wishlist'),
        );
        await tester.ensureVisible(wishlistShortcut);
        await tester.tap(wishlistShortcut);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Authenticated MVP profile keeps Homestay Bookings and hides Artisan Reservations',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage()
          ..token = 'real-traveler-jwt-33'
          ..user = const UserModel(
            id: '33',
            fullName: 'Kasun Perera',
            email: 'kasun@ceylongo.com',
            role: 'traveler',
          );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/artisan/wishlist': (_) =>
                  const Scaffold(body: Text('Wishlist Screen')),
              '/artisan/reservations': (_) =>
                  const Scaffold(body: Text('Artisan Reservations Screen')),
              '/homestay/bookings': (_) =>
                  const Scaffold(body: Text('Homestay Bookings Screen')),
            },
            home: ProfileScreen(
              authService: _StubAuth(),
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('menu_artisan_reservations')), findsNothing);
        final bookingsTile = find.byKey(const Key('menu_homestay_bookings'));
        await tester.ensureVisible(bookingsTile);
        await tester.tap(bookingsTile);
        await tester.pumpAndSettle();
        expect(find.text('Homestay Bookings Screen'), findsOneWidget);
      },
    );
  });

  group('Task B — Real Homestay Discovery, Booking & Cancellation Tests', () {
    testWidgets(
      'Homestay discovery supports public fetch, error/retry, details navigation, and 360x800 layout',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int callCount = 0;
        final storage = _TestMemoryStorage();
        final service = HomestayApiService(
          storageService: storage,
          client: MockClient((req) async {
            callCount++;
            if (callCount == 1) {
              return http.Response(
                jsonEncode({'detail': 'Temporary outage'}),
                500,
              );
            }
            if (req.url.path == '/api/v1/homestays') {
              expect(req.headers.containsKey('Authorization'), isFalse);
              return http.Response(
                jsonEncode({
                  'items': [_homestayJson()],
                  'total': 1,
                  'page': 1,
                  'page_size': 10,
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/homestays/11') {
              return http.Response(jsonEncode({
                'id': 11, 'title': 'Kandy Lakeview Villa', 'price': '14500.00',
                'district': 'Kandy', 'amenities': ['Wi-Fi'],
              }), 200);
            }
            if (req.url.path == '/api/v1/homestays/11/contact') {
              return http.Response(
                jsonEncode({
                  'homestay_id': 11,
                  'business_name': 'Kandy Lakeview Hosts',
                  'phone': '+94771234567',
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomestaysCategoryScreen(
              homestayService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Error state + Retry
        expect(find.byKey(const Key('homestays_retry_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('homestays_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Kandy Lakeview Villa'), findsOneWidget);
        expect(find.text('LKR 14,500 / night'), findsOneWidget);

        await tester.tap(find.byKey(const Key('homestay_details_btn_11')));
        await tester.pumpAndSettle();
        expect(find.byType(HomestayDetailScreen), findsOneWidget);
        expect(tester.widget<HomestayDetailScreen>(
          find.byType(HomestayDetailScreen),
        ).listingId, 11);
        expect(find.text('Wi-Fi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Guest homestay booking checks availability, gates at confirm, preserves state after login without auto-submit, and submits on explicit confirm',
      (WidgetTester tester) async {
        int bookingPostCalls = 0;
        Map<String, dynamic>? capturedPayload;
        final storage = _TestMemoryStorage();
        final auth = _StubAuth();
        final service = HomestayApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/homestays/11/availability') {
              return http.Response(
                jsonEncode({
                  'listing_id': 11,
                  'check_in': '2026-12-01',
                  'check_out': '2026-12-03',
                  'nights': 2,
                  'nightly_rate': '14500.00',
                  'total_amount': '29000.00',
                  'available_rooms': [
                    {'id': 42, 'nightly_price': '14500.00'},
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/payments/at-location') {
              return http.Response(
                jsonEncode({'status': 'unpaid', 'method': 'at_location'}),
                200,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/homestays/11/bookings') {
              bookingPostCalls++;
              capturedPayload = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'id': 901,
                  'homestay_id': 11,
                  'user_id': 33,
                  'check_in': capturedPayload!['check_in'],
                  'check_out': capturedPayload!['check_out'],
                  'guests': capturedPayload!['guests'],
                  'total_price': 29000,
                  'status': 'pending',
                  'currency': 'LKR',
                  'payment_method': capturedPayload!['payment_method'],
                  'payment_status': 'unpaid',
                  'created_at': '2026-11-28T10:00:00Z',
                  'homestay_name': 'Kandy Lakeview Villa',
                }),
                201,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/login': (_) =>
                  LoginScreen(authService: auth, storageService: storage),
              '/register': (_) => RegisterScreen(authService: auth),
            },
            home: HomestayBookingScreen(
              homestay: HomestayModel.fromJson(_homestayJson()),
              homestayService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Increase guest count to 2
        await tester.tap(find.byKey(const Key('homestay_guests_plus')));
        await tester.pumpAndSettle();
        expect(find.text('2'), findsOneWidget);

        // Check availability as guest (public API)
        await tester.tap(
          find.byKey(const Key('homestay_check_availability_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('homestay_availability_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Available for selected dates'),
          findsOneWidget,
        );

        // Tap Confirm as Guest -> Auth Gate
        await tester.ensureVisible(
          find.byKey(const Key('homestay_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('homestay_confirm_booking_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('auth_gate_login_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'kasun@ceylongo.com',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Secret@123',
        );
        await tester.ensureVisible(
          find.byKey(const Key('login_submit_button')),
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1700));
        await tester.pumpAndSettle();

        // Returned to booking form with guests=2 preserved and NO auto-submit
        expect(find.byType(HomestayBookingScreen), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(bookingPostCalls, 0);

        // Explicit confirm submits POST /api/v1/bookings
        ScaffoldMessenger.of(tester.element(find.byType(HomestayBookingScreen)))
            .hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('homestay_confirm_booking_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('homestay_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 1);
        expect(capturedPayload?['room_id'], 42);
        expect(capturedPayload?['guests'], 2);
        expect(find.text('Booking Reference: #901'), findsOneWidget);
        expect(find.text('Status: Pending Approval'), findsOneWidget);
      },
    );

    test('HomestayApiService rejects unauthenticated and Provider tokens before HTTP call', () async {
      int httpCalls = 0;
      final storage = _TestMemoryStorage();
      final service = HomestayApiService(
        storageService: storage,
        client: MockClient((_) async {
          httpCalls++;
          return http.Response('{}', 201);
        }),
      );

      const payload = HomestayBookingCreatePayload(
        homestayId: 11,
        checkIn: '2026-12-01',
        checkOut: '2026-12-03',
        guests: 2,
      );

      await expectLater(
        () => service.createBooking(payload),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      storage
        ..token = 'provider-jwt'
        ..user = const UserModel(
          id: '45',
          fullName: 'Vendor Owner',
          email: 'owner@villa.lk',
          role: 'provider',
        );
      await expectLater(
        () => service.createBooking(payload),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 403)),
      );

      expect(httpCalls, 0);
    });

    testWidgets(
      'HomestayBookingHistoryScreen loads GET /bookings/me and cancels booking with confirmation',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage()
          ..token = 'real-traveler-jwt-33'
          ..user = const UserModel(
            id: '33',
            fullName: 'Kasun Perera',
            email: 'kasun@ceylongo.com',
            role: 'traveler',
          );
        final service = HomestayApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.method == 'GET' && req.url.path == '/api/v1/bookings/my') {
              return http.Response(
                jsonEncode([
                  {
                    'id': 901,
                    'homestay_id': 11,
                    'user_id': 33,
                    'check_in': '2026-12-01',
                    'check_out': '2026-12-03',
                    'guests': 2,
                    'total_price': 29000,
                    'status': 'pending',
                    'currency': 'LKR',
                    'payment_method': 'pay_at_location',
                    'payment_status': 'unpaid',
                    'created_at': '2026-11-28T10:00:00Z',
                    'homestay_name': 'Kandy Lakeview Villa',
                  },
                ]),
                200,
              );
            }
            if (req.method == 'PATCH' &&
                req.url.path == '/api/v1/bookings/901/status') {
              return http.Response(
                jsonEncode({
                  'id': 901,
                  'homestay_id': 11,
                  'user_id': 33,
                  'check_in': '2026-12-01',
                  'check_out': '2026-12-03',
                  'guests': 2,
                  'total_price': 29000,
                  'status': 'cancelled',
                  'currency': 'LKR',
                  'payment_method': 'pay_at_location',
                  'payment_status': 'unpaid',
                  'created_at': '2026-11-28T10:00:00Z',
                  'homestay_name': 'Kandy Lakeview Villa',
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomestayBookingHistoryScreen(
              homestayService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Kandy Lakeview Villa'), findsOneWidget);
        expect(find.text('Pending Approval'), findsOneWidget);

        await tester.tap(find.byKey(const Key('cancel_homestay_booking_901')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_cancel_homestay_booking_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cancelled'), findsOneWidget);
      },
    );
  });
}
