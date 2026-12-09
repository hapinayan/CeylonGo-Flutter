import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/features/artisan/models/artisan_listing_model.dart';
import 'package:ceylongo/features/artisan/screens/artisan_business_detail_screen.dart';
import 'package:ceylongo/features/artisan/services/artisan_launcher_service.dart';
import 'package:ceylongo/features/artisan/services/artisan_service.dart';
import 'package:ceylongo/features/artisan/utils/artisan_opening_hours.dart';
import 'package:ceylongo/features/artisan/widgets/artisan_gallery_viewer.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';

class MockTestStorage extends SecureStorageService {
  @override
  Future<bool> hasToken() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Future<UserModel?> getUser() async => null;
}

void main() {
  group('ArtisanBusinessDetailScreen Widget Tests', () {
    late http.Client mockClient;
    late ArtisanService artisanService;
    late MockTestStorage mockStorage;
    var includeProducts = true;
    var includeContactDetails = true;
    String? websiteUrl;
    String? openingHoursText;
    List<Map<String, dynamic>>? publishedHours;
    List<Map<String, dynamic>> listingImages = [
      {
        'id': 1,
        'artisan_listing_id': 1,
        'image_url': 'https://example.com/mask1.jpg',
        'caption': 'Peacock Mask',
        'display_order': 0,
        'is_primary': true,
      },
    ];
    List<Map<String, dynamic>> businessHours = [
      {
        'id': 1,
        'artisan_listing_id': 1,
        'day_of_week': 0,
        'open_time': '09:00',
        'close_time': '17:00',
        'is_closed': false,
      },
    ];

    setUp(() {
      mockStorage = MockTestStorage();
      includeProducts = true;
      includeContactDetails = true;
      websiteUrl = null;
      openingHoursText = null;
      publishedHours = null;
      listingImages = [
        {
          'id': 1,
          'artisan_listing_id': 1,
          'image_url': 'https://example.com/mask1.jpg',
          'caption': 'Peacock Mask',
          'display_order': 0,
          'is_primary': true,
        },
      ];
      businessHours = [
        {
          'id': 1,
          'artisan_listing_id': 1,
          'day_of_week': 0,
          'open_time': '09:00',
          'close_time': '17:00',
          'is_closed': false,
        },
      ];
      mockClient = MockClient((request) async {
        final path = request.url.path;

        if (path == '/api/v1/artisan-listings/1') {
          return http.Response(
            jsonEncode({
              'id': 1,
              'provider_profile_id': 10,
              'title': 'Ambalangoda Mask Workshop',
              'craft_category': 'Woodcarving & Masks',
              'district': 'Galle',
              'city': 'Ambalangoda',
              'address': 'Main Street, Ambalangoda',
              'latitude': 6.2355,
              'longitude': 80.0543,
              'phone': includeContactDetails ? '+94912258000' : null,
              'whatsapp_number': includeContactDetails ? '+94771234567' : null,
              'email': includeContactDetails ? 'artisan@ambalangoda.lk' : null,
              'website_url': includeContactDetails ? websiteUrl : null,
              'opening_hours': openingHoursText,
              'description': 'Master traditional woodcarving using indigenous Kaduru wood.',
              'is_active': true,
              'is_verified': true,
              'is_featured': true,
              'provider_business_name': 'Ariyapala Heritage Crafts',
              'business_type': 'Artisan Workshop',
              'business_background': 'A multi-generation workshop.',
              'artisan_information': 'Learned the craft from local makers.',
              if (includeContactDetails)
                'social_links': {
                  'instagram': 'https://www.instagram.com/fixture/',
                  'invalid': 'javascript:void(0)',
                },
              'images': listingImages,
              'business_images': listingImages,
              'business_hours': businessHours,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/1/business-hours' &&
            publishedHours != null) {
          return http.Response(
            jsonEncode(publishedHours),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/1/showcase-items') {
          return http.Response(
            jsonEncode({
              'items': includeProducts
                  ? [
                      {
                        'id': 50,
                        'artisan_listing_id': 1,
                        'title': 'Carved Peacock Mask',
                        'item_type': 'product',
                        'price': 7500.0,
                        'currency': 'LKR',
                        'stock_quantity': 3,
                        'is_available': true,
                        'is_active': true,
                        'approval_status': 'approved',
                      },
                    ]
                  : [],
              'total': includeProducts ? 1 : 0,
              'page': 1,
              'page_size': 20,
              'total_pages': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/1/wishlist/check') {
          return http.Response(
            jsonEncode({
              'listing_id': 1,
              'is_saved': false,
              'wishlist_id': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/promotions') {
          return http.Response(
            jsonEncode({
              'items': [],
              'total': 0,
              'page': 1,
              'page_size': 10,
              'total_pages': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/1/reviews/summary') {
          return http.Response(
            jsonEncode({
              'listing_id': 1,
              'listing_title': 'Ambalangoda Mask Workshop',
              'average_rating': 0.0,
              'total_reviews': 0,
              'rating_breakdown': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0},
              'verified_reviews_count': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path == '/api/v1/artisan-listings/1/reviews') {
          return http.Response(
            jsonEncode({
              'items': [],
              'total': 0,
              'page': 1,
              'page_size': 10,
              'total_pages': 0,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        return http.Response('{}', 404);
      });

      artisanService = ArtisanService(
        client: mockClient,
        storageService: mockStorage,
      );
    });

    testWidgets('renders business profile, story, address, and hours', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanBusinessDetailScreen(
            listingId: 1,
            artisanService: artisanService,
            storageService: mockStorage,
          ),
        ),
      );

      // Wait for async load
      await tester.pumpAndSettle();

      expect(find.text('Ambalangoda Mask Workshop'), findsWidgets);
      expect(find.text('Woodcarving & Masks'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Artisan Workshop'), findsOneWidget);
      expect(find.text('A multi-generation workshop.'), findsOneWidget);
      expect(find.text('Learned the craft from local makers.'), findsOneWidget);
      expect(find.text('Featured Spotlight'), findsOneWidget);
      expect(find.textContaining('Kaduru wood'), findsOneWidget);
      expect(
        find.textContaining('Ambalangoda, Galle District'),
        findsOneWidget,
      );
      expect(find.text('Opening Hours'), findsOneWidget);
      expect(find.text('Monday'), findsOneWidget);
      expect(find.text('9:00 AM – 5:00 PM'), findsOneWidget);
      expect(find.text('Carved Peacock Mask'), findsOneWidget);
    });

    testWidgets('opens contact modal on Contact Seller button click', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanBusinessDetailScreen(
            listingId: 1,
            artisanService: artisanService,
            storageService: mockStorage,
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('Contact Seller'));
      await tester.pumpAndSettle();

      expect(find.text('Contact Ambalangoda Mask Workshop'), findsOneWidget);
      expect(find.text('+94912258000'), findsWidgets);
      expect(find.text('artisan@ambalangoda.lk'), findsWidgets);
    });

    testWidgets(
      'shows unavailable contact state when listing has no contact data',
      (tester) async {
        includeContactDetails = false;
        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Contact Seller'), findsNothing);
        expect(find.text('Contact details unavailable'), findsOneWidget);
      },
    );

    testWidgets('hides the products section when the listing has no products', (
      tester,
    ) async {
      includeProducts = false;
      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanBusinessDetailScreen(
            listingId: 1,
            artisanService: artisanService,
            storageService: mockStorage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Products & Experiences'), findsNothing);
      expect(find.textContaining('No showcase products'), findsNothing);
    });

    testWidgets(
      'displays grouped opening hours, Open Now/Closed status in Colombo time, and contact actions without overflow on 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        websiteUrl = 'https://ambalangoda.lk';
        businessHours = [
          for (var d = 0; d < 5; d++)
            {
              'id': d + 1,
              'artisan_listing_id': 1,
              'day_of_week': d,
              'open_time': '09:00:00',
              'close_time': '17:00:00',
              'is_closed': false,
            },
          {
            'id': 6,
            'artisan_listing_id': 1,
            'day_of_week': 5,
            'open_time': '09:00:00',
            'close_time': '13:00:00',
            'is_closed': false,
          },
          {
            'id': 7,
            'artisan_listing_id': 1,
            'day_of_week': 6,
            'is_closed': true,
          },
        ];

        // Monday 2026-12-07 04:30 UTC == 10:00 AM Asia/Colombo (Open Now).
        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
              now: () => DateTime.utc(2026, 12, 7, 4, 30),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Contact Information'), findsOneWidget);
        expect(find.byKey(const Key('artisan_call_action')), findsOneWidget);
        expect(
          find.byKey(const Key('artisan_whatsapp_action')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('artisan_email_action')), findsOneWidget);
        expect(find.byKey(const Key('artisan_website_action')), findsOneWidget);

        expect(find.text('Monday – Friday'), findsOneWidget);
        expect(find.text('9:00 AM – 5:00 PM'), findsOneWidget);
        expect(find.text('Saturday'), findsOneWidget);
        expect(find.text('9:00 AM – 1:00 PM'), findsOneWidget);
        expect(find.text('Sunday'), findsOneWidget);
        expect(find.text('Closed'), findsOneWidget);
        expect(find.text('Open Now'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('renders dedicated business hours and legacy hours together', (
      tester,
    ) async {
      openingHoursText = 'Visits by arrangement';
      publishedHours = [
        {
          'day_of_week': 1,
          'open_time': '10:00:00',
          'close_time': '16:00:00',
          'is_closed': false,
        },
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: ArtisanBusinessDetailScreen(
            listingId: 1,
            artisanService: artisanService,
            storageService: mockStorage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Visits by arrangement'), findsOneWidget);
      expect(find.text('Tuesday'), findsOneWidget);
      expect(find.text('10:00 AM – 4:00 PM'), findsOneWidget);
      expect(find.text('Monday'), findsNothing);
    });

    testWidgets(
      'shows Opening hours not provided when schedule is missing',
      (tester) async {
        businessHours = [];
        openingHoursText = null;

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Opening Hours'), findsOneWidget);
        expect(find.text('Opening hours not provided'), findsOneWidget);
        expect(find.byKey(const Key('artisan_open_status_badge')), findsNothing);
      },
    );

    testWidgets(
      'Get Directions button (48dp) and clickable address launch Google Maps, fall back to browser, then copy dialog',
      (tester) async {
        includeProducts = false;
        tester.view.physicalSize = const Size(360, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          ArtisanLauncherService.launchUrlOverride = null;
        });

        final calls = <(Uri, LaunchMode)>[];
        ArtisanLauncherService.launchUrlOverride = (uri, mode) async {
          calls.add((uri, mode));
          return true;
        };

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final dirBtn = find.byKey(const Key('artisan_directions_btn'));
        expect(dirBtn, findsOneWidget);
        expect(find.text('Get Directions'), findsOneWidget);
        expect(tester.getSize(dirBtn).height, greaterThanOrEqualTo(48.0));

        // 1. Tapping Get Directions launches Google Maps externally.
        await tester.ensureVisible(dirBtn);
        await tester.tap(dirBtn);
        await tester.pumpAndSettle();
        expect(calls, hasLength(1));
        expect(
          calls.last.$1.toString(),
          'https://www.google.com/maps/dir/?api=1&destination=6.2355,80.0543',
        );
        expect(calls.last.$2, LaunchMode.externalApplication);

        // 2. Tapping clickable workshop address area also launches Maps.
        calls.clear();
        await tester.tap(find.byKey(const Key('artisan_location_tap_area')));
        await tester.pumpAndSettle();
        expect(calls, hasLength(1));
        expect(calls.last.$2, LaunchMode.externalApplication);

        // 3. When external Google Maps is unavailable, falls back to inAppBrowserView.
        calls.clear();
        ArtisanLauncherService.launchUrlOverride = (uri, mode) async {
          calls.add((uri, mode));
          return mode == LaunchMode.inAppBrowserView;
        };
        await tester.tap(dirBtn);
        await tester.pumpAndSettle();
        expect(
          calls.map((c) => c.$2),
          containsAllInOrder([
            LaunchMode.externalApplication,
            LaunchMode.inAppBrowserView,
          ]),
        );

        // 4. When both external and browser launch fail, shows fallback dialog with copy actions.
        ArtisanLauncherService.launchUrlOverride = (uri, mode) async => false;
        await tester.tap(dirBtn);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Copy Address'), findsWidgets);
        expect(find.text('Copy Coordinates'), findsWidgets);
        expect(find.text('Copy Maps Link'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'clickable contact values and Call/WhatsApp/Email/Website actions invoke launcher with clipboard fallback',
      (tester) async {
        includeProducts = false;
        tester.view.physicalSize = const Size(360, 1400);
        tester.view.devicePixelRatio = 1.0;
        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copiedClipboard =
                    (call.arguments as Map<Object?, Object?>)['text']
                        as String?;
              }
              return null;
            });
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          ArtisanLauncherService.launchUrlOverride = null;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        websiteUrl = 'https://ambalangoda.lk';
        final launched = <String>[];
        ArtisanLauncherService.launchUrlOverride = (uri, mode) async {
          launched.add(uri.toString());
          return true;
        };

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('artisan_call_action')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('artisan_whatsapp_action')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('artisan_email_action')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('artisan_website_action')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('artisan_contact_phone_row')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('artisan_social_instagram')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('artisan_social_invalid')), findsNothing);

        expect(
          launched,
          containsAll([
            'tel:+94912258000',
            'https://wa.me/94771234567',
            'https://ambalangoda.lk',
            'https://www.instagram.com/fixture/',
          ]),
        );
        expect(
          launched.any((u) => u.startsWith('mailto:artisan@ambalangoda.lk')),
          isTrue,
        );

        // When external app launch fails, falls back gracefully to clipboard SnackBar.
        ArtisanLauncherService.launchUrlOverride = (uri, mode) async => false;
        await tester.tap(find.byKey(const Key('artisan_call_action')));
        await tester.pumpAndSettle();
        expect(copiedClipboard, '+94912258000');
        expect(find.text('Phone number copied to clipboard'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('validates WGS84 coordinates strictly before launching directions', () {
      expect(ArtisanLauncherService.hasValidCoordinates(6.2355, 80.0543), isTrue);
      expect(ArtisanLauncherService.hasValidCoordinates(null, 80.0543), isFalse);
      expect(ArtisanLauncherService.hasValidCoordinates(95.0, 80.0543), isFalse);
      expect(ArtisanLauncherService.hasValidCoordinates(6.2, 200.0), isFalse);
      expect(ArtisanLauncherService.hasValidCoordinates(double.nan, 80.0), isFalse);
    });

    testWidgets(
      'tapping Workshop Gallery opens full-screen viewer at selected index with swipe, double-tap zoom, counter, and close',
      (tester) async {
        includeProducts = false;
        listingImages = [
          {
            'id': 1,
            'artisan_listing_id': 1,
            'image_url': 'https://example.com/mask1.jpg',
            'caption': 'Peacock Mask',
            'display_order': 0,
            'is_primary': true,
          },
          {
            'id': 2,
            'artisan_listing_id': 1,
            'image_url': 'https://example.com/mask2.jpg',
            'caption': 'Carving Workshop',
            'display_order': 1,
            'is_primary': false,
          },
          {
            'id': 3,
            'artisan_listing_id': 1,
            'image_url': 'http://127.0.0.1:8001/api/listings/233/photos/231',
            'caption': 'QA Scoped Image',
            'display_order': 2,
            'is_primary': false,
          },
        ];

        tester.view.physicalSize = const Size(360, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap second gallery thumbnail (index 1) -> viewer opens at 2 / 3.
        final secondThumb = find.byKey(const Key('artisan_gallery_item_1'));
        await Scrollable.ensureVisible(
          tester.element(secondThumb),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(secondThumb);
        await tester.pumpAndSettle();

        expect(find.byType(ArtisanGalleryViewer), findsOneWidget);
        expect(find.text('2 / 3'), findsOneWidget);
        expect(find.text('Carving Workshop'), findsOneWidget);

        // Double-tap toggles zoom in and out.
        final interactiveFinder = find.byKey(
          const Key('gallery_viewer_interactive'),
        );
        final interactive = tester.widget<InteractiveViewer>(interactiveFinder);
        expect(interactive.minScale, 1.0);
        expect(interactive.maxScale, 4.0);
        final zoomTarget = find.byKey(const Key('gallery_viewer_zoom_gesture'));
        final center = tester.getCenter(zoomTarget);
        await tester.tapAt(center);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(center);
        await tester.pumpAndSettle();
        expect(
          interactive.transformationController!.value.getMaxScaleOnAxis(),
          greaterThan(1.5),
        );
        await tester.tapAt(center);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(center);
        await tester.pumpAndSettle();
        expect(
          interactive.transformationController!.value.getMaxScaleOnAxis(),
          closeTo(1.0, 0.05),
        );

        // Horizontal swipe moves to 3 / 3 (scoped QA fallback renders 'No image available').
        await tester.drag(
          find.byKey(const Key('gallery_viewer_page_view')),
          const Offset(-300, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('3 / 3'), findsOneWidget);
        expect(find.text('No image available'), findsOneWidget);

        // Close button returns to detail screen.
        final closeBtn = find.byKey(const Key('gallery_viewer_close_btn'));
        expect(tester.getSize(closeBtn).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(closeBtn).height, greaterThanOrEqualTo(48.0));
        await tester.tap(closeBtn);
        await tester.pumpAndSettle();
        expect(find.byType(ArtisanGalleryViewer), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tapping main workshop cover image opens full-screen viewer and hides counter for single image',
      (tester) async {
        includeProducts = false;
        await tester.pumpWidget(
          MaterialApp(
            home: ArtisanBusinessDetailScreen(
              listingId: 1,
              artisanService: artisanService,
              storageService: mockStorage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('artisan_cover_image_tap')));
        await tester.pumpAndSettle();

        expect(find.byType(ArtisanGalleryViewer), findsOneWidget);
        expect(find.byKey(const Key('gallery_viewer_counter')), findsNothing);
        await tester.tap(find.byKey(const Key('gallery_viewer_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(ArtisanGalleryViewer), findsNothing);
      },
    );
  });

  group('Artisan Opening Hours Grouping & Colombo Timezone Unit Tests', () {
    ArtisanBusinessHourModel day(
      int d, {
      String? open,
      String? close,
      bool closed = false,
    }) => ArtisanBusinessHourModel(
      id: d,
      artisanListingId: 1,
      dayOfWeek: d,
      openTime: open,
      closeTime: close,
      isClosed: closed,
    );

    test('groups consecutive closed weekend days and all-week identical days', () {
      final weekdayOnly = [
        for (var d = 0; d < 5; d++) day(d, open: '09:00', close: '17:00'),
        day(5, closed: true),
        day(6, closed: true),
      ];
      final groupedWeekend = groupArtisanOpeningHours(weekdayOnly);
      expect(groupedWeekend, hasLength(2));
      expect(groupedWeekend[0].dayLabel, 'Monday – Friday');
      expect(groupedWeekend[0].hoursLabel, '9:00 AM – 5:00 PM');
      expect(groupedWeekend[1].dayLabel, 'Saturday – Sunday');
      expect(groupedWeekend[1].hoursLabel, 'Closed');
      expect(groupedWeekend[1].isClosed, isTrue);

      final allWeek = [
        for (var d = 0; d < 7; d++) day(d, open: '09:00', close: '17:00'),
      ];
      final groupedAll = groupArtisanOpeningHours(allWeek);
      expect(groupedAll, hasLength(1));
      expect(groupedAll.single.dayLabel, 'Monday – Sunday');
      expect(groupedAll.single.hoursLabel, '9:00 AM – 5:00 PM');
    });

    test('supports multiple periods per day and overnight Colombo status', () {
      final splitAndOvernight = [
        day(0, open: '09:00', close: '12:30'),
        day(0, open: '14:00', close: '18:00'),
        day(4, open: '18:00', close: '02:00'), // Friday overnight into Saturday
        day(5, closed: true),
      ];
      final rows = groupArtisanOpeningHours(splitAndOvernight);
      expect(rows[0].dayLabel, 'Monday');
      expect(rows[0].hoursLabel, '9:00 AM – 12:30 PM, 2:00 PM – 6:00 PM');
      expect(rows[1].dayLabel, 'Friday');
      expect(rows[1].hoursLabel, '6:00 PM – 2:00 AM');

      // Saturday 2026-12-12 01:00 Asia/Colombo == Friday 2026-12-11 19:30 UTC
      final overnightOpen = evaluateArtisanOpenStatus(
        splitAndOvernight,
        DateTime.utc(2026, 12, 11, 19, 30),
      );
      expect(overnightOpen?.isOpen, isTrue);
      expect(overnightOpen?.label, 'Open Now');

      // Saturday 2026-12-12 03:00 Asia/Colombo == Friday 2026-12-11 21:30 UTC (after 2 AM)
      final overnightClosed = evaluateArtisanOpenStatus(
        splitAndOvernight,
        DateTime.utc(2026, 12, 11, 21, 30),
      );
      expect(overnightClosed?.isOpen, isFalse);
      expect(overnightClosed?.label, 'Closed');
    });
  });
}
