import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/features/artisan/screens/artisan_discovery_screen.dart';
import 'package:ceylongo/features/artisan/services/artisan_location_service.dart';
import 'package:ceylongo/features/artisan/services/artisan_service.dart';
import 'package:ceylongo/features/home/widgets/home_bottom_navigation_bar.dart';

class MockArtisanLocationService extends ArtisanLocationService {
  final ArtisanLocationResult resultToReturn;

  MockArtisanLocationService({
    this.resultToReturn = const ArtisanLocationResult(
      latitude: 7.2906,
      longitude: 80.6337,
      status: LocationPermissionStatus.granted,
    ),
  });

  @override
  Future<ArtisanLocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return resultToReturn;
  }
}

void main() {
  group('ArtisanDiscoveryScreen Widget Tests', () {
    late http.Client mockClient;
    late ArtisanService artisanService;
    final requestUris = <Uri>[];
    int? showcaseTotalResponse;
    var failListingRequests = false;

    setUp(() {
      requestUris.clear();
      showcaseTotalResponse = null;
      failListingRequests = false;
      mockClient = MockClient((request) async {
        requestUris.add(request.url);
        final path = request.url.path;

        if (path == '/api/v1/showcase-items') {
          if (showcaseTotalResponse == null) return http.Response('{}', 503);
          return http.Response(
            jsonEncode({
              'items': [],
              'total': showcaseTotalResponse,
              'page': 1,
              'page_size': 1,
              'total_pages': showcaseTotalResponse == 0 ? 0 : 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/categories') {
          return http.Response(
            jsonEncode(['Woodcarving & Masks', 'Pottery & Ceramics']),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/districts') {
          return http.Response(
            jsonEncode(['Galle', 'Kandy']),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings' &&
            request.url.queryParameters['is_featured'] == 'true') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 1,
                  'provider_profile_id': 1,
                  'title': 'Ambalangoda Mask Studio',
                  'craft_category': 'Woodcarving & Masks',
                  'district': 'Galle',
                  'city': 'Ambalangoda',
                  'is_featured': true,
                  'is_active': true,
                  'is_verified': true,
                },
              ],
              'total': 1,
              'page': 1,
              'page_size': 6,
              'total_pages': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings') {
          if (failListingRequests) return http.Response('{}', 503);
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 1,
                  'provider_profile_id': 1,
                  'title': 'Ambalangoda Mask Studio',
                  'craft_category': 'Woodcarving & Masks',
                  'district': 'Galle',
                  'city': 'Ambalangoda',
                  'is_featured': true,
                  'is_active': true,
                  'is_verified': true,
                },
                {
                  'id': 2,
                  'provider_profile_id': 2,
                  'title': 'Kelani Pottery Works',
                  'craft_category': 'Pottery & Ceramics',
                  'district': 'Gampaha',
                  'city': 'Kelaniya',
                  'is_featured': false,
                  'is_active': true,
                  'is_verified': false,
                },
              ],
              'total': 2,
              'page': 1,
              'page_size': 12,
              'total_pages': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        return http.Response('{}', 404);
      });

      artisanService = ArtisanService(client: mockClient);
    });

    testWidgets('renders search bar, category chips, and listing cards', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanDiscoveryScreen(artisanService: artisanService),
        ),
      );

      // Initial loading state
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();

      // Verify header and search input
      expect(find.text('Artisan Discovery'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Verify category chips
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Woodcarving & Masks'), findsWidgets);
      expect(find.text('Pottery & Ceramics'), findsWidgets);

      // Verify listing cards
      expect(find.text('Ambalangoda Mask Studio'), findsWidgets);
      expect(find.text('Kelani Pottery Works'), findsOneWidget);
    });

    testWidgets(
      'hides Browse All Products only when API confirms zero products',
      (tester) async {
        showcaseTotalResponse = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nav_products_btn')), findsNothing);
      },
    );

    testWidgets(
      'shows Browse All Products when products exist or count fails',
      (tester) async {
        showcaseTotalResponse = 3;
        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nav_products_btn')), findsOneWidget);

        showcaseTotalResponse = null;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('nav_products_btn')), findsOneWidget);
      },
    );

    testWidgets('sorting reloads discovery from page one', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: ArtisanDiscoveryScreen(artisanService: artisanService)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('artisan_sort_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name (A–Z)'));
      await tester.pumpAndSettle();

      final sortedRequest = requestUris.lastWhere(
        (uri) => uri.path == '/api/v1/artisan-listings',
      );
      expect(sortedRequest.queryParameters['sort_by'], 'title');
      expect(sortedRequest.queryParameters['page'], '1');
    });

    testWidgets('shows an error and reloads listings on retry', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      failListingRequests = true;
      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanDiscoveryScreen(artisanService: artisanService),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unable to Load Artisans'), findsOneWidget);
      expect(find.text('No Artisan Workshops Found'), findsNothing);

      failListingRequests = false;
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();

      expect(find.text('Unable to Load Artisans'), findsNothing);
      expect(find.text('Kelani Pottery Works'), findsOneWidget);
    });

    testWidgets('shows empty state when no listings match search', (
      tester,
    ) async {
      final emptyClient = MockClient((request) async {
        if (request.url.path == '/api/v1/artisan-listings/categories' ||
            request.url.path == '/api/v1/artisan-listings/districts') {
          return http.Response(
            '[]',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'items': [],
            'total': 0,
            'page': 1,
            'page_size': 12,
            'total_pages': 0,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final emptyService = ArtisanService(client: emptyClient);

      await tester.pumpWidget(
        MaterialApp(home: ArtisanDiscoveryScreen(artisanService: emptyService)),
      );

      await tester.pumpAndSettle();

      expect(find.text('No Artisan Workshops Found'), findsOneWidget);
      expect(find.text('Clear Filters'), findsOneWidget);
      expect(find.byKey(const Key('featured_filter_chip')), findsNothing);
    });

    testWidgets(
      'district sheet contains All and all 25 districts and closes on selection',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(
              artisanService: artisanService,
              showBottomNav: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DropdownButton<String>), findsNothing);
        await tester.tap(find.byKey(const Key('district_selector_button')));
        await tester.pumpAndSettle();

        final grid = tester.widget<GridView>(
          find.byKey(const Key('district_grid')),
        );
        expect(grid.childrenDelegate.estimatedChildCount, 26);
        expect(find.text('Choose a district'), findsOneWidget);

        final jaffna = find.byKey(const Key('district_option_jaffna'));
        await tester.scrollUntilVisible(
          jaffna,
          240,
          scrollable: find.descendant(
            of: find.byKey(const Key('district_grid')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(jaffna);
        await tester.pumpAndSettle();

        expect(find.text('Choose a district'), findsNothing);
        expect(find.text('Jaffna'), findsOneWidget);
        expect(
          requestUris
              .lastWhere((uri) => uri.path == '/api/v1/artisan-listings')
              .queryParameters['district'],
          'Jaffna',
        );
      },
    );

    testWidgets(
      'exact district search selects district and clearing restores All',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(
              artisanService: artisanService,
              showBottomNav: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '  jAffNa  ');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(find.text('Jaffna'), findsOneWidget);
        final districtSearch = requestUris.lastWhere(
          (uri) => uri.path == '/api/v1/artisan-listings',
        );
        expect(districtSearch.queryParameters['district'], 'Jaffna');
        expect(districtSearch.queryParameters.containsKey('search'), isFalse);

        await tester.tap(find.byIcon(Icons.clear));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(find.text('All Districts'), findsOneWidget);
        final clearedSearch = requestUris.lastWhere(
          (uri) => uri.path == '/api/v1/artisan-listings',
        );
        expect(clearedSearch.queryParameters.containsKey('district'), isFalse);
        expect(clearedSearch.queryParameters.containsKey('search'), isFalse);
      },
    );

    testWidgets('uses API total and deduplicates the next page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic> listing(int id, String title) => {
        'id': id,
        'provider_profile_id': id,
        'title': title,
        'craft_category': 'Handloom',
        'district': 'Galle',
        'city': 'Galle',
        'is_active': true,
        'is_verified': true,
      };

      final requestedPages = <int>[];
      final pageClient = MockClient((request) async {
        if (request.url.path.endsWith('/categories')) {
          return http.Response('[]', 200);
        }
        if (request.url.queryParameters['is_featured'] == 'true') {
          return http.Response(
            jsonEncode({
              'items': [],
              'total': 0,
              'page': 1,
              'page_size': 6,
              'total_pages': 0,
            }),
            200,
          );
        }
        final page = int.parse(request.url.queryParameters['page'] ?? '1');
        requestedPages.add(page);
        final items = page == 1
            ? List.generate(
                12,
                (index) => listing(index + 1, 'Workshop ${index + 1}'),
              )
            : [
                listing(12, 'Duplicate Workshop 12'),
                listing(13, 'Workshop 13'),
              ];
        return http.Response(
          jsonEncode({
            'items': items,
            'total': 49,
            'page': page,
            'page_size': 12,
            'total_pages': 5,
          }),
          200,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanDiscoveryScreen(
            artisanService: ArtisanService(client: pageClient),
            showBottomNav: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All Artisan Workshops (49)'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -6000));
      await tester.pumpAndSettle();
      expect(requestedPages, contains(2));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
      await tester.pumpAndSettle();

      expect(find.text('Workshop 13'), findsOneWidget);
      expect(find.text('Duplicate Workshop 12'), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 6000));
      await tester.pumpAndSettle();
      expect(find.text('All Artisan Workshops (49)'), findsOneWidget);
    });

    testWidgets(
      'tapping Nearby chip triggers location consent dialog and allows discovery with GPS',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final mockLocation = MockArtisanLocationService(
          resultToReturn: const ArtisanLocationResult(
            latitude: 7.2906,
            longitude: 80.6337,
            status: LocationPermissionStatus.granted,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(
              artisanService: artisanService,
              locationService: mockLocation,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final nearbyChip = find.byKey(const Key('nearby_filter_chip'));
        expect(nearbyChip, findsOneWidget);

        // Tap Nearby chip to open location consent dialog
        await tester.tap(nearbyChip);
        await tester.pumpAndSettle();

        // Verify consent dialog appeared
        expect(find.text('Find Nearby Artisans'), findsOneWidget);
        expect(find.text('Allow Location'), findsOneWidget);
        expect(find.text('Deny'), findsOneWidget);

        // Tap Allow Location
        await tester.tap(find.text('Allow Location'));
        await tester.pumpAndSettle();

        // Consent dialog dismissed
        expect(find.text('Find Nearby Artisans'), findsNothing);
      },
    );

    testWidgets(
      'shows snackbar and falls back gracefully when location service is disabled',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final disabledLocation = MockArtisanLocationService(
          resultToReturn: ArtisanLocationResult.fromStatus(
            LocationPermissionStatus.serviceDisabled,
            'Location services are disabled on your device. Please enable GPS in device settings.',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(
              artisanService: artisanService,
              locationService: disabledLocation,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final nearbyChip = find.byKey(const Key('nearby_filter_chip'));
        expect(nearbyChip, findsOneWidget);

        // Tap Nearby chip to open location consent dialog
        await tester.tap(nearbyChip);
        await tester.pumpAndSettle();

        // Tap Allow Location
        await tester.tap(find.text('Allow Location'));
        await tester.pumpAndSettle();

        // Verify fallback snackbar message is displayed
        expect(
          find.text(
            'Location services are disabled on your device. Please enable GPS in device settings.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Header, Search Bar, Category, and Secondary Filters stay fixed while content scrolls vertically',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();

        // Verify HomeBottomNavigationBar exists with currentIndex 1 (Explore)
        final bottomNavFinder = find.byType(HomeBottomNavigationBar);
        expect(bottomNavFinder, findsOneWidget);
        final bottomNav = tester.widget<HomeBottomNavigationBar>(
          bottomNavFinder,
        );
        expect(bottomNav.currentIndex, 1);

        // Verify Fixed top section widgets exist outside CustomScrollView
        final searchFinder = find.byType(TextField);
        expect(searchFinder, findsOneWidget);
        final featuredChipFinder = find.byKey(
          const Key('featured_filter_chip'),
        );
        expect(featuredChipFinder, findsOneWidget);
        final nearbyChipFinder = find.byKey(const Key('nearby_filter_chip'));
        expect(nearbyChipFinder, findsOneWidget);

        final searchPosBefore = tester.getTopLeft(searchFinder);
        final featuredChipPosBefore = tester.getTopLeft(featuredChipFinder);
        final bottomNavPosBefore = tester.getTopLeft(bottomNavFinder);

        // Verify search and filters are NOT descendants of CustomScrollView
        expect(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: searchFinder,
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: featuredChipFinder,
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: nearbyChipFinder,
          ),
          findsNothing,
        );

        // Drag CustomScrollView vertically
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
        await tester.pumpAndSettle();

        // Top search, filters, and bottom nav must remain in exact same fixed position
        expect(tester.getTopLeft(searchFinder), searchPosBefore);
        expect(tester.getTopLeft(featuredChipFinder), featuredChipPosBefore);
        expect(tester.getTopLeft(bottomNavFinder), bottomNavPosBefore);
      },
    );

    testWidgets(
      'Bottom navigation tabs function properly from Artisan Discovery',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final routes = <String, WidgetBuilder>{
          '/home': (_) => const Scaffold(body: Text('Mock Home Screen')),
          '/ai-planner': (_) =>
              const Scaffold(body: Text('Mock AI Planner Screen')),
          '/community': (_) =>
              const Scaffold(body: Text('Mock Community Screen')),
          '/profile': (_) => const Scaffold(body: Text('Mock Profile Screen')),
        };

        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            routes: routes,
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();

        // Tap AI Planner (index 2) -> replaces with /ai-planner
        await tester.tap(find.byIcon(Icons.auto_awesome));
        await tester.pumpAndSettle();
        expect(find.text('Mock AI Planner Screen'), findsOneWidget);

        // Re-mount Artisan Discovery to verify Community (index 3) -> /community
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            routes: routes,
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Community'));
        await tester.pumpAndSettle();
        expect(find.text('Mock Community Screen'), findsOneWidget);

        // Re-mount Artisan Discovery to verify Profile (index 4) -> /profile
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            routes: routes,
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Mock Profile Screen'), findsOneWidget);
      },
    );

    testWidgets(
      'Renders with zero RenderFlex overflow on Samsung Galaxy A22 (360x800)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Artisan Discovery'), findsOneWidget);
        expect(find.byType(HomeBottomNavigationBar), findsOneWidget);
      },
    );

    testWidgets(
      'Header, Search Bar, Category, and Secondary Filters stay fixed while content scrolls vertically',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();

        // Verify HomeBottomNavigationBar exists with currentIndex 1 (Explore)
        final bottomNavFinder = find.byType(HomeBottomNavigationBar);
        expect(bottomNavFinder, findsOneWidget);
        final bottomNav = tester.widget<HomeBottomNavigationBar>(
          bottomNavFinder,
        );
        expect(bottomNav.currentIndex, 1);

        // Verify Fixed top section widgets exist outside CustomScrollView
        final searchFinder = find.byType(TextField);
        expect(searchFinder, findsOneWidget);
        final featuredChipFinder = find.byKey(
          const Key('featured_filter_chip'),
        );
        expect(featuredChipFinder, findsOneWidget);
        final nearbyChipFinder = find.byKey(const Key('nearby_filter_chip'));
        expect(nearbyChipFinder, findsOneWidget);

        final searchPosBefore = tester.getTopLeft(searchFinder);
        final featuredChipPosBefore = tester.getTopLeft(featuredChipFinder);
        final bottomNavPosBefore = tester.getTopLeft(bottomNavFinder);

        // Verify search and filters are NOT descendants of CustomScrollView
        expect(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: searchFinder,
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: featuredChipFinder,
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: nearbyChipFinder,
          ),
          findsNothing,
        );

        // Drag CustomScrollView vertically
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
        await tester.pumpAndSettle();

        // Top search, filters, and bottom nav must remain in exact same fixed position
        expect(tester.getTopLeft(searchFinder), searchPosBefore);
        expect(tester.getTopLeft(featuredChipFinder), featuredChipPosBefore);
        expect(tester.getTopLeft(bottomNavFinder), bottomNavPosBefore);
      },
    );

    testWidgets(
      'Bottom navigation tabs function properly from Artisan Discovery',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final routes = <String, WidgetBuilder>{
          '/home': (_) => const Scaffold(body: Text('Mock Home Screen')),
          '/ai-planner': (_) =>
              const Scaffold(body: Text('Mock AI Planner Screen')),
          '/community': (_) =>
              const Scaffold(body: Text('Mock Community Screen')),
          '/profile': (_) => const Scaffold(body: Text('Mock Profile Screen')),
        };

        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            routes: routes,
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();

        // Tap AI Planner (index 2) -> replaces with /ai-planner
        await tester.tap(find.byIcon(Icons.auto_awesome));
        await tester.pumpAndSettle();
        expect(find.text('Mock AI Planner Screen'), findsOneWidget);

        // Re-mount Artisan Discovery to verify Community (index 3) -> /community
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            routes: routes,
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Community'));
        await tester.pumpAndSettle();
        expect(find.text('Mock Community Screen'), findsOneWidget);

        // Re-mount Artisan Discovery to verify Profile (index 4) -> /profile
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            routes: routes,
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Mock Profile Screen'), findsOneWidget);
      },
    );

    testWidgets(
      'Renders with zero RenderFlex overflow on Samsung Galaxy A22 (360x800)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanDiscoveryScreen(artisanService: artisanService),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Artisan Discovery'), findsOneWidget);
        expect(find.byType(HomeBottomNavigationBar), findsOneWidget);
      },
    );
  });
}
