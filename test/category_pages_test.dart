import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/features/eco_tourism/services/eco_tourism_api_service.dart';
import 'package:ceylongo/features/homestays/services/homestay_api_service.dart';
import 'package:ceylongo/features/tour_guides/services/tour_guide_api_service.dart';
import 'package:ceylongo/features/vehicle_rentals/services/rental_vehicle_api_service.dart';
import 'package:ceylongo/features/artisan/services/artisan_demo_service.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/categories/screens/activities_category_screen.dart';
import 'package:ceylongo/features/categories/screens/eco_tourism_category_screen.dart';
import 'package:ceylongo/features/categories/screens/homestays_category_screen.dart';
import 'package:ceylongo/features/categories/screens/local_guides_category_screen.dart';
import 'package:ceylongo/features/categories/screens/rentals_category_screen.dart';
import 'package:ceylongo/features/categories/widgets/category_page_scaffold.dart';
import 'package:ceylongo/features/home/screens/home_screen.dart';
import 'package:ceylongo/features/home/widgets/home_bottom_navigation_bar.dart';
import 'package:ceylongo/features/home/widgets/home_category_filters.dart';
import 'package:ceylongo/features/navigation/screens/main_navigation_shell.dart';

void main() {
  const testUser = UserModel(
    id: 'usr-cat-001',
    fullName: 'Kamal Perera',
    email: 'kamal@ceylongo.com',
    role: 'tourist',
  );

  setUp(() {
    ArtisanDemoService.isDemoMode = true;
    ArtisanDemoService.instance.resetToDefaults();
  });

  Widget createRoutedApp() {
    final mockHomestayService = HomestayApiService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({'items': [], 'total': 0, 'page': 1, 'page_size': 10}),
          200,
        );
      }),
    );
    final mockGuideService = TourGuideApiService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'items': [],
            'total': 0,
            'page': 1,
            'page_size': 10,
            'total_pages': 1,
            'has_more': false,
          }),
          200,
        );
      }),
    );
    final mockRentalService = RentalVehicleApiService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'total': 0,
            'page': 1,
            'limit': 10,
            'pages': 1,
            'items': [],
          }),
          200,
        );
      }),
    );
    final mockEcoService = EcoTourismApiService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'items': [],
            'total': 0,
            'page': 1,
            'page_size': 12,
            'total_pages': 1,
          }),
          200,
        );
      }),
    );
    return MaterialApp(
      theme: AppTheme.lightTheme,
      routes: {
        '/category/homestays': (_) => HomestaysCategoryScreen(
              homestayService: mockHomestayService,
            ),
        '/category/eco': (_) => EcoTourismCategoryScreen(
              ecoService: mockEcoService,
            ),
        '/category/activities': (_) => const ActivitiesCategoryScreen(),
        '/category/guides': (_) => LocalGuidesCategoryScreen(
              guideService: mockGuideService,
            ),
        '/category/rentals': (_) => RentalsCategoryScreen(
              rentalService: mockRentalService,
            ),
      },
      home: MainNavigationShell(
        initialIndex: 0,
        initialUser: testUser,
        artisanService: ArtisanDemoService.instance,
      ),
    );
  }

  group('Home Category Buttons & Back Navigation', () {
    testWidgets(
      'All 5 Home category buttons open their respective pages and Back returns to Home',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createRoutedApp());
        await tester.pump(const Duration(milliseconds: 750));

        final cases = [
          ('category_filter_homestays', 'Homestays'),
          ('category_filter_eco', 'Eco Tourism'),
          ('category_filter_activities', 'Activities'),
          ('category_filter_guides', 'Local Guides'),
          ('category_filter_rentals', 'Rentals'),
        ];

        for (final (keyName, pageTitle) in cases) {
          if (keyName == 'category_filter_guides' ||
              keyName == 'category_filter_rentals') {
            await tester.drag(
              find.byType(HomeCategoryFilters),
              const Offset(-200, 0),
            );
            await tester.pumpAndSettle();
          }
          final chip = find.byKey(Key(keyName));
          await tester.tap(chip);
          await tester.pumpAndSettle();

          if (keyName == 'category_filter_homestays') {
            expect(find.byType(HomestaysCategoryScreen), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(HomestaysCategoryScreen),
                matching: find.text(pageTitle),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byType(HomestaysCategoryScreen),
                matching: find.byType(HomeBottomNavigationBar),
              ),
              findsNothing,
            );
          } else if (keyName == 'category_filter_eco') {
            expect(find.byType(EcoTourismCategoryScreen), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(EcoTourismCategoryScreen),
                matching: find.text(pageTitle),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byType(EcoTourismCategoryScreen),
                matching: find.byType(HomeBottomNavigationBar),
              ),
              findsNothing,
            );
          } else if (keyName == 'category_filter_activities') {
            expect(find.byType(ActivitiesCategoryScreen), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(ActivitiesCategoryScreen),
                matching: find.text(pageTitle),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byType(ActivitiesCategoryScreen),
                matching: find.byType(HomeBottomNavigationBar),
              ),
              findsNothing,
            );
          } else if (keyName == 'category_filter_guides') {
            expect(find.byType(LocalGuidesCategoryScreen), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(LocalGuidesCategoryScreen),
                matching: find.text(pageTitle),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byType(LocalGuidesCategoryScreen),
                matching: find.byType(HomeBottomNavigationBar),
              ),
              findsNothing,
            );
          } else if (keyName == 'category_filter_rentals') {
            expect(find.byType(RentalsCategoryScreen), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(RentalsCategoryScreen),
                matching: find.text(pageTitle),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byType(RentalsCategoryScreen),
                matching: find.byType(HomeBottomNavigationBar),
              ),
              findsNothing,
            );
          } else {
            expect(find.byType(CategoryPageScaffold), findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(CategoryPageScaffold),
                matching: find.text(pageTitle),
              ),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byType(CategoryPageScaffold),
                matching: find.byType(HomeBottomNavigationBar),
              ),
              findsNothing,
            );
          }
          expect(tester.takeException(), isNull);

          // Press Back -> returns to HomeScreen inside MainNavigationShell
          await tester.tap(find.byKey(const Key('category_back_btn')));
          await tester.pumpAndSettle();
          expect(find.byType(HomeScreen), findsOneWidget);
          expect(find.byType(HomeBottomNavigationBar), findsOneWidget);
        }
      },
    );
  });

  group('Category Pages Search, Filter, Empty State & Overflow Checks', () {
    testWidgets('Homestays page supports search, filters, and empty state', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, String> filters = {};
      final mockService = HomestayApiService(
        client: MockClient((req) async {
          filters = req.url.queryParameters;
          final district = filters['district'];
          final destination = filters['destination']?.toLowerCase();
          final all = [
            {
              'id': 1,
              'name': 'Traditional Villa with garden',
              'location': 'Jaffna',
              'district': 'Jaffna',
              'price_per_night': 12500.0,
              'max_guests': 4,
              'is_active': true,
              'approval_status': 'approved',
              'verification_status': 'verified',
              'images': [],
              'amenities': [],
            },
            {
              'id': 2,
              'name': 'Ella Mountain Homestay',
              'location': 'Ella',
              'district': 'Badulla',
              'price_per_night': 18000.0,
              'max_guests': 2,
              'is_active': true,
              'approval_status': 'approved',
              'verification_status': 'verified',
              'images': [],
              'amenities': [],
            },
            {
              'id': 3,
              'name': 'Galle Fort Colonial Home',
              'location': 'Galle',
              'district': 'Galle',
              'price_per_night': 22000.0,
              'max_guests': 1,
              'is_active': true,
              'approval_status': 'approved',
              'verification_status': 'verified',
              'images': [],
              'amenities': [],
            },
          ];
          final filtered = all.where((item) {
            return (district == null || item['district'] == district) &&
                (destination == null ||
                    ['name', 'district', 'location'].any((key) =>
                        item[key].toString().toLowerCase().contains(destination)));
          }).toList();
          return http.Response(
            jsonEncode({
              'items': filtered,
              'total': filtered.length,
              'page': 1,
              'page_size': 10,
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomestaysCategoryScreen(homestayService: mockService),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Traditional Villa with garden'), findsOneWidget);
      expect(find.text('Ella Mountain Homestay'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('homestays_search_field')), 'bADULLA');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(filters, containsPair('destination', 'bADULLA'));
      expect(find.text('Ella Mountain Homestay'), findsOneWidget);
      expect(find.text('Traditional Villa with garden'), findsNothing);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Galle'));
      await tester.tap(find.text('Galle'));
      await tester.pumpAndSettle();
      expect(find.text('Galle Fort Colonial Home'), findsOneWidget);
      expect(find.text('Ella Mountain Homestay'), findsNothing);

      await tester.tap(find.byKey(const Key('homestays_sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Price: Low–High').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('homestays_search_field')),
        'zzzzzz',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('No homestays match your search.'), findsOneWidget);
      expect(filters, containsPair('district', 'Galle'));
      expect(filters, containsPair('destination', 'zzzzzz'));
      expect(filters, containsPair('sort_by', 'price_asc'));

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(filters, containsPair('district', 'Galle'));
      expect(filters, containsPair('sort_by', 'price_asc'));
      expect(filters.containsKey('destination'), isFalse);
      expect(filters.containsKey('before_id'), isFalse);
      expect(find.textContaining('Max 1 guest'), findsOneWidget);
      expect(find.textContaining('Max 1 guests'), findsNothing);

      await tester.enterText(find.byKey(const Key('homestays_search_field')), 'zzzzzz');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Traditional Villa with garden'), findsOneWidget);
      expect(find.textContaining('Max 2 guests'), findsOneWidget);
      expect(find.textContaining('Max 4 guests'), findsOneWidget);
      expect(filters.keys.toSet().intersection({'district', 'destination', 'sort_by', 'before_id'}), isEmpty);
    });

    testWidgets('Eco Tourism, Activities, Local Guides, and Rentals render cleanly on 360x800',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Eco Tourism (mocked EcoTourismApiService)
      final mockEcoService = EcoTourismApiService(
        client: MockClient((req) async {
          final district = req.url.queryParameters['district'];
          final all = [
            {
              'id': 1,
              'provider_profile_id': 5,
              'title': 'Knuckles Cloud Forest Eco Trek',
              'eco_category': 'nature_trek',
              'district': 'Matale',
              'city': 'Knuckles',
              'duration_hours': 5.0,
              'pricing_type': 'per_person',
              'base_price': 6500.0,
              'currency': 'LKR',
              'max_group_size': 8,
              'has_verified_eco_badge': true,
            },
            {
              'id': 2,
              'provider_profile_id': 6,
              'title': 'Sinharaja Rainforest Canopy Walk',
              'eco_category': 'wildlife_conservation',
              'district': 'Ratnapura',
              'city': 'Deniyaya',
              'duration_hours': 4.0,
              'pricing_type': 'per_person',
              'base_price': 5500.0,
              'currency': 'LKR',
              'max_group_size': 6,
              'has_verified_eco_badge': true,
            },
          ];
          final filtered = district == null
              ? all
              : all.where((e) => e['district'] == district).toList();
          return http.Response(
            jsonEncode({
              'items': filtered,
              'total': filtered.length,
              'page': 1,
              'page_size': 12,
              'total_pages': 1,
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: EcoTourismCategoryScreen(ecoService: mockEcoService),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Knuckles Cloud Forest Eco Trek'), findsOneWidget);
      await tester.ensureVisible(find.text('Ratnapura'));
      await tester.tap(find.text('Ratnapura'));
      await tester.pumpAndSettle();
      expect(find.text('Sinharaja Rainforest Canopy Walk'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Activities (honest backend-discovery-pending screen)
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ActivitiesCategoryScreen(apiClient: ApiClient(client: MockClient((_) async => http.Response(jsonEncode({'items': [], 'next_offset': null}), 200)))),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('No activities available.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Local Guides (mocked TourGuideApiService)
      final mockGuideService = TourGuideApiService(
        client: MockClient((req) async {
          final destination = req.url.queryParameters['destination'];
          final all = [
            {
              'id': 1,
              'business_name': 'Saman Heritage Tours',
              'display_name': 'Saman Perera',
              'bio': 'Experienced heritage guide in Kandy.',
              'years_of_experience': 8,
              'experience_is_verified': true,
              'experience_label': '8 years experience',
              'categories': ['cultural_heritage'],
              'daily_rate': 12000.0,
              'currency': 'LKR',
              'base_city': 'Kandy',
              'base_district': 'Kandy',
              'is_available': true,
              'is_verified': true,
              'verification_status': 'verified',
              'rating_average': 4.8,
              'review_count': 14,
              'max_group_size': 6,
              'languages': [
                {
                  'language_code': 'en',
                  'language_name': 'English',
                  'proficiency_level': 'fluent',
                  'is_primary': true,
                },
              ],
              'service_areas': [],
              'active_packages_count': 1,
            },
            {
              'id': 2,
              'business_name': 'Nirosha Jaffna Walks',
              'display_name': 'Nirosha Selvam',
              'bio': 'Tamil and English cultural guide.',
              'years_of_experience': 5,
              'experience_is_verified': false,
              'experience_label': '5 years experience',
              'categories': ['city_village'],
              'daily_rate': 9500.0,
              'currency': 'LKR',
              'base_city': 'Jaffna',
              'base_district': 'Jaffna',
              'is_available': true,
              'is_verified': false,
              'verification_status': 'unverified',
              'rating_average': 4.5,
              'review_count': 5,
              'max_group_size': 4,
              'languages': [
                {
                  'language_code': 'ta',
                  'language_name': 'Tamil',
                  'proficiency_level': 'native',
                  'is_primary': true,
                },
              ],
              'service_areas': [],
              'active_packages_count': 0,
            },
          ];
          final filtered = destination == null
              ? all
              : all
                  .where(
                    (g) => g['base_district'] == destination,

                  )
                  .toList();
          return http.Response(
            jsonEncode({
              'items': filtered,
              'total': filtered.length,
              'page': 1,
              'page_size': 10,
              'total_pages': 1,
              'has_more': false,
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LocalGuidesCategoryScreen(guideService: mockGuideService),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Saman Perera'), findsOneWidget);
      final tamilChip = find.text('Jaffna');
      await tester.ensureVisible(tamilChip);
      await tester.tap(tamilChip);
      await tester.pumpAndSettle();
      expect(find.text('Nirosha Selvam'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Rentals (mocked RentalVehicleApiService)
      final mockRentalService = RentalVehicleApiService(
        client: MockClient((req) async {
          final vType = req.url.queryParameters['vehicle_type'];
          final all = [
            {
              'id': 1,
              'provider_id': 7,
              'provider_business_name': 'Kandy Rides',
              'is_provider_verified': true,
              'vehicle_type': 'bike',
              'vehicle_name': 'Honda Dio 110cc Scooter',
              'price_per_day': 3500.0,
              'currency': 'LKR',
              'status': 'available',
              'seating_capacity': 2,
              'transmission': 'automatic',
              'fuel_type': 'petrol',
              'district': 'Kandy',
              'city': 'Kandy',
              'free_cancellation_hours': 24,
              'is_insured': true,
              'insurance_status': 'verified',
              'fuel_policy': 'same_to_same',
            },
            {
              'id': 2,
              'provider_id': 8,
              'provider_business_name': 'Galle Cycle Rentals',
              'is_provider_verified': true,
              'vehicle_type': 'bicycle',
              'vehicle_name': 'Galle City Bicycle',
              'price_per_day': 5500.0,
              'currency': 'LKR',
              'status': 'available',
              'seating_capacity': 4,
              'transmission': 'manual',
              'fuel_type': 'petrol',
              'district': 'Galle',
              'city': 'Galle',
              'free_cancellation_hours': 24,
              'is_insured': true,
              'insurance_status': 'verified',
              'fuel_policy': 'same_to_same',
            },
          ];
          final filtered = vType == null
              ? all
              : all.where((v) => v['vehicle_type'] == vType).toList();
          return http.Response(
            jsonEncode({
              'total': filtered.length,
              'page': 1,
              'limit': 10,
              'pages': 1,
              'items': filtered,
            }),
            200,
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: RentalsCategoryScreen(rentalService: mockRentalService),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Honda Dio 110cc Scooter'), findsOneWidget);
      await tester.drag(
        find.text('Bikes & Scooters'),
        const Offset(-180, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tuk-Tuks'), findsNothing); await tester.tap(find.text('Bicycles'));
      await tester.pumpAndSettle();
      expect(find.text('Galle City Bicycle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
