import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/artisan/models/artisan_reservation_model.dart';
import 'package:ceylongo/features/artisan/services/artisan_service.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/auth_response.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/auth/screens/login_screen.dart';
import 'package:ceylongo/features/auth/screens/register_screen.dart';
import 'package:ceylongo/features/auth/screens/role_selection_screen.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/community/screens/community_feed_screen.dart';
import 'package:ceylongo/features/community/widgets/create_community_post_sheet.dart';
import 'package:ceylongo/features/home/widgets/home_bottom_navigation_bar.dart';
import 'package:ceylongo/features/homestays/models/homestay_models.dart';
import 'package:ceylongo/features/homestays/screens/homestay_booking_screen.dart';
import 'package:ceylongo/features/homestays/services/homestay_api_service.dart';
import 'package:ceylongo/features/navigation/screens/main_navigation_shell.dart';
import 'package:ceylongo/features/profile/screens/profile_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_login_screen.dart';
import 'package:ceylongo/features/vendor/services/vendor_demo_service.dart';
import 'package:ceylongo/main.dart';

class _GuestTestStorage extends SecureStorageService {
  String? token;
  UserModel? user;
  Map<String, dynamic>? vendorDemoSession;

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
  Future<void> saveVendorDemoSession(Map<String, dynamic> session) async =>
      vendorDemoSession = Map<String, dynamic>.from(session);

  @override
  Future<Map<String, dynamic>?> getVendorDemoSession() async =>
      vendorDemoSession;

  @override
  Future<void> clearVendorDemoSession() async => vendorDemoSession = null;

  @override
  Future<void> clear() async {
    token = null;
    user = null;
    vendorDemoSession = null;
  }
}

class _StubTravelerAuthService extends AuthService {
  LoginResponse? loginResponse;

  @override
  Future<UserModel> getMe(String accessToken) async {
    return const UserModel(
      id: '25',
      fullName: 'Amaya Silva',
      email: 'amaya@ceylongo.com',
      role: 'traveler',
    );
  }

  @override
  Future<LoginResponse> login({
    required String email,
    required String password,
  }) async {
    if (loginResponse != null) return loginResponse!;
    return LoginResponse(
      accessToken: 'real-traveler-jwt-25',
      tokenType: 'bearer',
      expiresIn: 3600,
      user: const UserModel(
        id: '25',
        fullName: 'Amaya Silva',
        email: 'amaya@ceylongo.com',
        role: 'traveler',
      ),
    );
  }
}

HomestayModel _sampleHomestay() {
  return HomestayModel.fromJson({
    'id': 11,
    'name': 'Kandy Lakeview Villa',
    'description': 'A peaceful guest stay in Kandy.',
    'location': 'Kandy',
    'district': 'Kandy',
    'city': 'Kandy',
    'price_per_night': 14500,
    'max_guests': 4,
    'is_active': true,
    'approval_status': 'approved',
    'verification_status': 'verified',
    'images': <dynamic>[],
    'amenities': <dynamic>[],
  });
}

void main() {
  setUp(() {
    VendorDemoService.instance.signOutVendor();
  });

  group('Traveler Guest Mode & Booking Auth Gate Tests', () {
    testWidgets(
      'No-session launch shows RoleSelection and Continue as Traveler opens Guest Home without token on 360x800',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = _GuestTestStorage();
        final authService = _StubTravelerAuthService();

        await tester.pumpWidget(
          CeylonGoApp(authService: authService, storageService: storage),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RoleSelectionScreen), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('role_continue_traveler_btn')),
        );
        await tester.tap(find.byKey(const Key('role_continue_traveler_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(MainNavigationShell), findsOneWidget);
        expect(find.byType(HomeBottomNavigationBar), findsOneWidget);
        expect(storage.token, isNull);
        expect(storage.user, isNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Continue as Vendor still opens VendorLoginScreen directly (mandatory Vendor auth)',
      (WidgetTester tester) async {
        final storage = _GuestTestStorage();
        final authService = _StubTravelerAuthService();

        await tester.pumpWidget(
          CeylonGoApp(authService: authService, storageService: storage),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('role_continue_vendor_btn')),
        );
        await tester.tap(find.byKey(const Key('role_continue_vendor_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(VendorLoginScreen), findsOneWidget);
        expect(storage.token, isNull);
      },
    );

    testWidgets(
      'Guest homestay booking shows Login Required, Cancel preserves selection without submitting',
      (WidgetTester tester) async {
        int bookingPostCalls = 0;
        final storage = _GuestTestStorage();
        final homestayService = HomestayApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/homestays/11/bookings') {
              bookingPostCalls++;
            }
            return http.Response('{}', 401);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HomestayBookingScreen(
              homestay: _sampleHomestay(),
              homestayService: homestayService,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('homestay_guests_plus')));
        await tester.pumpAndSettle();
        expect(find.text('2'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('homestay_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('homestay_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('auth_gate_login_btn')), findsOneWidget);
        expect(find.byKey(const Key('auth_gate_register_btn')), findsOneWidget);
        expect(find.byKey(const Key('auth_gate_cancel_btn')), findsOneWidget);

        // Cancel returns to the same supported booking form with guest count preserved.
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsNothing,
        );
        expect(find.byType(HomestayBookingScreen), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(bookingPostCalls, 0);
      },
    );

    testWidgets(
      'Guest homestay booking -> Sign In preserves selection without auto-submit -> explicit confirm submits',
      (WidgetTester tester) async {
        int bookingPostCalls = 0;
        Map<String, dynamic>? capturedBooking;
        final storage = _GuestTestStorage();
        final authService = _StubTravelerAuthService();
        final homestayService = HomestayApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/homestays/11/availability') {
              return http.Response(
                jsonEncode({
                  'listing_id': 11,
                  'check_in': req.url.queryParameters['check_in'],
                  'check_out': req.url.queryParameters['check_out'],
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
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/homestays/11/bookings') {
              bookingPostCalls++;
              capturedBooking = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'id': 501,
                  'homestay_id': 11,
                  'user_id': 25,
                  'check_in': capturedBooking!['check_in'],
                  'check_out': capturedBooking!['check_out'],
                  'guests': capturedBooking!['guests'],
                  'total_price': 29000,
                  'currency': 'LKR',
                  'status': 'pending',
                  'payment_method': 'at_location',
                  'payment_status': 'unpaid',
                  'created_at': '2026-11-28T10:00:00Z',
                  'updated_at': '2026-11-28T10:00:00Z',
                  'homestay_name': 'Kandy Lakeview Villa',
                }),
                201,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/payments/at-location') {
              return http.Response(
                jsonEncode({'status': 'unpaid', 'method': 'at_location'}),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/login': (_) => LoginScreen(
                authService: authService,
                storageService: storage,
              ),
              '/register': (_) => RegisterScreen(authService: authService),
            },
            home: HomestayBookingScreen(
              homestay: _sampleHomestay(),
              homestayService: homestayService,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('homestay_guests_plus')));
        await tester.pumpAndSettle();
        expect(find.text('2'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('homestay_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('homestay_confirm_booking_btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('auth_gate_login_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'amaya@ceylongo.com',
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

        // Returned to preserved live homestay form; NOT auto-submitted!
        expect(find.byType(HomestayBookingScreen), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(storage.token, 'real-traveler-jwt-25');
        expect(bookingPostCalls, 0);

        // Explicit second tap submits reservation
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
        expect(capturedBooking?['room_id'], 42);
        expect(capturedBooking?['guests'], 2);
        expect(find.text('Booking Reference: #501'), findsOneWidget);
      },
    );

    test('ArtisanService blocks createReservation when unauthenticated or demo token', () async {
      final storage = _GuestTestStorage();
      int networkCalls = 0;
      final service = ArtisanService(
        storageService: storage,
        client: MockClient((_) async {
          networkCalls++;
          return http.Response('{}', 201);
        }),
      );

      final payload = ArtisanReservationCreatePayload(
        showcaseItemId: 77,
        quantity: 1,
        pickupDate: '2026-12-01',
      );

      await expectLater(
        () => service.createReservation(payload),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      storage.token = 'demo-offline-jwt-token';
      await expectLater(
        () => service.createReservation(payload),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      expect(networkCalls, 0);
    });

    testWidgets(
      'Guest Community compose button requires login and does not open CreateCommunityPostSheet',
      (WidgetTester tester) async {
        final storage = _GuestTestStorage();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: CommunityFeedScreen(storageService: storage),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('community_create_post_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );
        expect(find.byType(CreateCommunityPostSheet), findsNothing);
      },
    );

    testWidgets(
      'Guest Profile shows Guest Mode without fake identity and gates avatar editing',
      (WidgetTester tester) async {
        final storage = _GuestTestStorage();
        final authService = _StubTravelerAuthService();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ProfileScreen(
              authService: authService,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Guest Traveler'), findsOneWidget);
        expect(find.text('Guest Mode'), findsOneWidget);
        expect(find.text('Kamal Perera'), findsNothing);
        expect(
          find.byKey(const Key('guest_profile_auth_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('profile_logout_btn')), findsNothing);

        await tester.tap(find.byKey(const Key('profile_edit_avatar_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );
      },
    );
  });
}
