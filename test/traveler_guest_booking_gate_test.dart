import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/artisan/models/artisan_reservation_model.dart';
import 'package:ceylongo/features/artisan/models/showcase_item_model.dart';
import 'package:ceylongo/features/artisan/screens/artisan_reservation_form_screen.dart';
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

ShowcaseItemResponse _sampleShowcaseItem() {
  return ShowcaseItemResponse(
    id: 77,
    artisanListingId: 12,
    title: 'Handcrafted Kolam Mask',
    price: 6500,
    stockQuantity: 4,
    isAvailable: true,
    isActive: true,
    createdAt: DateTime(2026, 1, 1),
  );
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
    });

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
    });

    testWidgets(
        'Guest booking shows Login Required dialog, Cancel keeps browsing & preserves form without API call',
        (WidgetTester tester) async {
      int reservationPostCalls = 0;
      final storage = _GuestTestStorage();
      final artisanService = ArtisanService(
        storageService: storage,
        client: MockClient((req) async {
          if (req.url.path.endsWith('/artisan-reservations')) {
            reservationPostCalls++;
          }
          return http.Response('{}', 401);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ArtisanReservationFormScreen(
            product: _sampleShowcaseItem(),
            artisanService: artisanService,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('reservation_notes_field')),
        'Gift wrap please',
      );
      await tester.ensureVisible(
        find.byKey(const Key('submit_reservation_btn')),
      );
      await tester.tap(find.byKey(const Key('submit_reservation_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsOneWidget);
      expect(find.byKey(const Key('auth_gate_login_btn')), findsOneWidget);
      expect(find.byKey(const Key('auth_gate_register_btn')), findsOneWidget);
      expect(find.byKey(const Key('auth_gate_cancel_btn')), findsOneWidget);

      // Cancel returns to form with notes preserved
      await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsNothing);
      expect(find.text('Gift wrap please'), findsOneWidget);
      expect(reservationPostCalls, 0);
    });

    testWidgets(
        'Guest booking -> Sign In -> returns to preserved booking form WITHOUT auto-submitting -> explicit confirm submits',
        (WidgetTester tester) async {
      int reservationPostCalls = 0;
      final storage = _GuestTestStorage();
      final authService = _StubTravelerAuthService();
      final artisanService = ArtisanService(
        storageService: storage,
        client: MockClient((req) async {
          if (req.method == 'POST' &&
              req.url.path.endsWith('/artisan-reservations')) {
            reservationPostCalls++;
            return http.Response(
              jsonEncode({
                'id': 501,
                'showcase_item_id': 77,
                'artisan_listing_id': 12,
                'traveler_id': 25,
                'quantity': 1,
                'total_price': 6500.0,
                'currency': 'LKR',
                'reservation_status': 'pending',
                'pickup_date': '2026-12-01',
                'created_at': '2026-11-28T10:00:00Z',
                'updated_at': '2026-11-28T10:00:00Z',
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
            '/login': (_) => LoginScreen(
                  authService: authService,
                  storageService: storage,
                ),
            '/register': (_) => RegisterScreen(authService: authService),
          },
          home: ArtisanReservationFormScreen(
            product: _sampleShowcaseItem(),
            artisanService: artisanService,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('reservation_notes_field')),
        'Pickup at 3 PM',
      );
      await tester.ensureVisible(
        find.byKey(const Key('submit_reservation_btn')),
      );
      await tester.tap(find.byKey(const Key('submit_reservation_btn')));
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
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pumpAndSettle();

      // Returned to preserved form; NOT auto-submitted!
      expect(find.byType(ArtisanReservationFormScreen), findsOneWidget);
      expect(find.text('Pickup at 3 PM'), findsOneWidget);
      expect(storage.token, 'real-traveler-jwt-25');
      expect(reservationPostCalls, 0);

      // Explicit second tap submits reservation
      ScaffoldMessenger.of(
        tester.element(find.byType(ArtisanReservationFormScreen)),
      ).hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('submit_reservation_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('submit_reservation_btn')));
      await tester.pumpAndSettle();

      expect(reservationPostCalls, 1);
      expect(find.textContaining('Reservation'), findsWidgets);
    });

    test('ArtisanService blocks createReservation when unauthenticated or demo token',
        () async {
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

      expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsOneWidget);
      expect(find.byType(CreateCommunityPostSheet), findsNothing);
    });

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
      expect(find.byKey(const Key('guest_profile_auth_card')), findsOneWidget);
      expect(find.byKey(const Key('profile_logout_btn')), findsNothing);

      await tester.tap(find.byKey(const Key('profile_edit_avatar_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsOneWidget);
    });
  });
}
