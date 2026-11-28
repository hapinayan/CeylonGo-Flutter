import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/vendor/screens/vendor_bookings_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_dashboard_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_listings_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_more_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_navigation_shell.dart';
import 'package:ceylongo/features/vendor/services/vendor_demo_service.dart';
import 'package:ceylongo/features/vendor/widgets/vendor_bottom_nav_bar.dart';

class _InMemoryVendorStorage extends SecureStorageService {
  String? token;
  UserModel? user;
  Map<String, dynamic>? vendorDemoSession;

  @override
  Future<void> saveToken(String token) async => this.token = token;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> saveUser(UserModel user) async => this.user = user;

  @override
  Future<UserModel?> getUser() async => user;

  @override
  Future<void> saveVendorDemoSession(Map<String, dynamic> demoData) async {
    vendorDemoSession = Map<String, dynamic>.from(demoData);
  }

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

void main() {
  setUp(() {
    VendorDemoService.instance.signInDemoVendor();
  });

  Widget buildShell({
    int initialIndex = 0,
    SecureStorageService? storage,
  }) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      routes: {
        '/role-selection': (_) =>
            const Scaffold(body: Text('Role Selection Screen')),
      },
      home: VendorNavigationShell(
        initialIndex: initialIndex,
        storageService: storage ?? _InMemoryVendorStorage(),
      ),
    );
  }

  group('VendorNavigationShell Horizontal Swipe & Bottom Nav Sync Tests', () {
    testWidgets(
        'Swiping LEFT and RIGHT navigates across Home -> My Listings -> Bookings -> More and back while syncing bottom nav and respecting boundaries on 360x800',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      int currentNavIndex() => tester
          .widget<VendorBottomNavigationBar>(
            find.byType(VendorBottomNavigationBar),
          )
          .currentIndex;

      final pageView = find.byKey(const Key('vendor_navigation_page_view'));

      // Initial: Home (0), only 1 bottom nav bar
      expect(find.byType(VendorDashboardScreen), findsOneWidget);
      expect(find.byType(VendorBottomNavigationBar), findsOneWidget);
      expect(currentNavIndex(), 0);

      // Boundary swipe RIGHT on Home stays on Home
      await tester.drag(pageView, const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorDashboardScreen), findsOneWidget);
      expect(currentNavIndex(), 0);

      // Swipe LEFT: Home (0) -> My Listings (1)
      await tester.drag(pageView, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorListingsScreen), findsOneWidget);
      expect(find.byType(VendorBottomNavigationBar), findsOneWidget);
      expect(currentNavIndex(), 1);

      // Swipe LEFT: My Listings (1) -> Bookings (2)
      await tester.drag(pageView, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorBookingsScreen), findsOneWidget);
      expect(find.byType(VendorBottomNavigationBar), findsOneWidget);
      expect(currentNavIndex(), 2);

      // Swipe LEFT: Bookings (2) -> More (3)
      await tester.drag(pageView, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorMoreScreen), findsOneWidget);
      expect(find.byType(VendorBottomNavigationBar), findsOneWidget);
      expect(currentNavIndex(), 3);

      // Boundary swipe LEFT on More stays on More
      await tester.drag(pageView, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorMoreScreen), findsOneWidget);
      expect(currentNavIndex(), 3);

      // Swipe RIGHT: More (3) -> Bookings (2)
      await tester.drag(pageView, const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorBookingsScreen), findsOneWidget);
      expect(currentNavIndex(), 2);

      // Swipe RIGHT: Bookings (2) -> My Listings (1)
      await tester.drag(pageView, const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorListingsScreen), findsOneWidget);
      expect(currentNavIndex(), 1);

      // Swipe RIGHT: My Listings (1) -> Home (0)
      await tester.drag(pageView, const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorDashboardScreen), findsOneWidget);
      expect(currentNavIndex(), 0);

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Bottom nav taps sync with PageController and preserve My Listings state across swipes',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();

      // Tap My Listings tab
      await tester.tap(find.byKey(const Key('vendor_nav_listings')));
      await tester.pumpAndSettle();
      expect(find.byType(VendorListingsScreen), findsOneWidget);

      // Enter search text & test vertical scrolling inside My Listings
      await tester.enterText(
        find.byKey(const Key('vendor_listings_search')),
        'Ella',
      );
      await tester.pumpAndSettle();

      // Swipe LEFT to Bookings and scroll vertically
      final pageView = find.byKey(const Key('vendor_navigation_page_view'));
      await tester.drag(pageView, const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorBookingsScreen), findsOneWidget);

      final bookingsList = find.descendant(
        of: find.byType(VendorBookingsScreen),
        matching: find.byType(ListView),
      );
      await tester.drag(bookingsList.first, const Offset(0, -180));
      await tester.pumpAndSettle();

      // Swipe RIGHT back to My Listings -> search text preserved!
      await tester.drag(pageView, const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.byType(VendorListingsScreen), findsOneWidget);
      expect(find.text('Ella'), findsOneWidget);

      // Tap More -> Tap Home
      await tester.tap(find.byKey(const Key('vendor_nav_more')));
      await tester.pumpAndSettle();
      expect(find.byType(VendorMoreScreen), findsOneWidget);

      await tester.tap(find.byKey(const Key('vendor_nav_home')));
      await tester.pumpAndSettle();
      expect(find.byType(VendorDashboardScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('System Back on non-Home tab returns to Home tab cleanly',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildShell(initialIndex: 2));
      await tester.pumpAndSettle();
      expect(find.byType(VendorBookingsScreen), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(VendorDashboardScreen), findsOneWidget);
      expect(
        tester
            .widget<VendorBottomNavigationBar>(
              find.byType(VendorBottomNavigationBar),
            )
            .currentIndex,
        0,
      );
    });
  });
}
