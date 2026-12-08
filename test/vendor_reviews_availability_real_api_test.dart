import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/vendor/screens/vendor_availability_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_reviews_screen.dart';
import 'package:ceylongo/features/vendor/services/provider_api_service.dart';
import 'package:ceylongo/features/vendor/services/vendor_demo_service.dart';

class _MemoryStorage extends SecureStorageService {
  String? token;
  _MemoryStorage({this.token});

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> clear() async => token = null;
}

void main() {
  setUp(() {
    VendorDemoService.instance.resetToDefaults();
  });

  group('ProviderApiService Reviews & Availability Unit Tests', () {
    test('getProviderReviewSummary & getProviderReviews parse response and query params', () async {
      final calls = <String>[];
      final service = ProviderApiService(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}?${req.url.query}');
          if (req.url.path == '/api/v1/providers/me/reviews/summary') {
            return http.Response(
              jsonEncode({
                'average_rating': 4.75,
                'total_reviews': 4,
                'distribution': {
                  'stars_5': 3,
                  'stars_4': 1,
                  'stars_3': 0,
                  'stars_2': 0,
                  'stars_1': 0,
                },
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/providers/me/reviews') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 1,
                    'rating': 5.0,
                    'title': 'Amazing tour',
                    'comment': 'Very punctual and knowledgeable.',
                    'reviewer_name': 'Kasun Jayawardena',
                    'is_verified_booking': true,
                    'created_at': '2026-11-20T10:00:00Z',
                    'listing_title': 'Ella Rock Hike',
                    'module_type': 'tour_guide',
                  },
                ],
                'total': 1,
                'page': 1,
                'page_size': 20,
                'total_pages': 1,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final summary = await service.getProviderReviewSummary('jwt');
      expect(summary.averageRating, 4.75);
      expect(summary.totalReviews, 4);
      expect(summary.distribution[5], 3);

      final list = await service.getProviderReviews('jwt', minRating: 5);
      expect(list.items, hasLength(1));
      expect(list.items.first.reviewerName, 'Kasun Jayawardena');
      expect(calls[1], contains('min_rating=5'));
    });

    test('Tour Guide availability & Rental vehicle block CRUD', () async {
      final calls = <String>[];
      final service = ProviderApiService(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/provider/tour-guides/availability') {
            return http.Response(
              jsonEncode([
                {
                  'id': 10,
                  'available_date': '2026-12-15',
                  'is_available': false,
                  'notes': 'Off',
                },
              ]),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/tour-guides/availability') {
            return http.Response(
              jsonEncode({
                'id': 11,
                'available_date': '2026-12-16',
                'is_available': false,
              }),
              201,
            );
          }
          if (req.method == 'DELETE' &&
              req.url.path == '/api/v1/provider/tour-guides/availability/11') {
            return http.Response('', 204);
          }
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/provider/rentals/vehicles/5/blocks') {
            return http.Response(
              jsonEncode([
                {
                  'id': 20,
                  'start_datetime': '2026-12-18T00:00:00Z',
                  'end_datetime': '2026-12-18T23:59:59Z',
                  'block_type': 'manual_block',
                  'is_active': true,
                },
              ]),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/provider/rentals/vehicles/5/blocks') {
            return http.Response(
              jsonEncode({
                'id': 21,
                'start_datetime': '2026-12-19T00:00:00Z',
                'end_datetime': '2026-12-19T23:59:59Z',
                'is_active': true,
              }),
              201,
            );
          }
          if (req.method == 'DELETE' &&
              req.url.path == '/api/v1/provider/rentals/vehicles/5/blocks/21') {
            return http.Response('{}', 200);
          }
          return http.Response('{}', 404);
        }),
      );

      final tgSlots = await service.getTourGuideAvailability('jwt');
      expect(tgSlots, hasLength(1));
      final createdTg = await service.createTourGuideAvailability(
        'jwt',
        availableDate: '2026-12-16',
        isAvailable: false,
      );
      expect(createdTg.id, 11);
      await service.deleteTourGuideAvailability('jwt', 11);

      final blocks = await service.getRentalVehicleBlocks('jwt', 5);
      expect(blocks, hasLength(1));
      final createdBlk = await service.createRentalVehicleBlock(
        'jwt',
        5,
        startDatetime: '2026-12-19T00:00:00Z',
        endDatetime: '2026-12-19T23:59:59Z',
      );
      expect(createdBlk.id, 21);
      await service.deleteRentalVehicleBlock('jwt', 5, 21);

      expect(calls, [
        'GET /api/v1/provider/tour-guides/availability',
        'POST /api/v1/provider/tour-guides/availability',
        'DELETE /api/v1/provider/tour-guides/availability/11',
        'GET /api/v1/provider/rentals/vehicles/5/blocks',
        'POST /api/v1/provider/rentals/vehicles/5/blocks',
        'DELETE /api/v1/provider/rentals/vehicles/5/blocks/21',
      ]);
    });
  });

  group('VendorReviewsScreen Real API & Demo Mode Widget Tests', () {
    testWidgets(
      'Real API Mode loads summary + reviews, retries on 500, filters, and handles 401',
      (tester) async {
        var calls = 0;
        var force401 = false;
        final storage = _MemoryStorage(token: 'real-jwt');
        final service = ProviderApiService(
          client: MockClient((req) async {
            if (force401) {
              return http.Response('{"detail":"Expired"}', 401);
            }
            calls++;
            if (calls <= 2) {
              return http.Response('{"detail":"Server error"}', 500);
            }
            if (req.url.path == '/api/v1/providers/me/reviews/summary') {
              return http.Response(
                jsonEncode({
                  'average_rating': 4.5,
                  'total_reviews': 1,
                  'distribution': {
                    'stars_5': 1,
                    'stars_4': 0,
                    'stars_3': 0,
                    'stars_2': 0,
                    'stars_1': 0,
                  },
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/providers/me/reviews') {
              final minRating = req.url.queryParameters['min_rating'];
              return http.Response(
                jsonEncode({
                  'items': minRating == '1'
                      ? []
                      : [
                          {
                            'id': 77,
                            'rating': 5.0,
                            'comment': 'Great experience!',
                            'reviewer_name': 'Dilshan Perera',
                            'is_verified_booking': true,
                            'created_at': '2026-11-22T08:00:00Z',
                            'listing_title': 'Sigiriya Walk',
                          },
                        ],
                  'total': minRating == '1' ? 0 : 1,
                  'page': 1,
                  'page_size': 20,
                  'total_pages': 1,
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
            routes: {
              '/vendor/login': (_) =>
                  const Scaffold(body: Text('Vendor Login Mock')),
            },
            home: VendorReviewsScreen(
              providerService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('vendor_reviews_retry_btn')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('vendor_reviews_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Dilshan Perera'), findsOneWidget);
        expect(find.text('Great experience!'), findsOneWidget);

        await tester.tap(find.byKey(const Key('reviews_filter_1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reviews_empty_state')), findsOneWidget);

        force401 = true;
        await tester.tap(find.byKey(const Key('reviews_filter_all')));
        await tester.pumpAndSettle();
        expect(storage.token, isNull);
        expect(find.text('Vendor Login Mock'), findsOneWidget);
      },
    );
  });

  group('VendorAvailabilityScreen Real API & Demo Mode Widget Tests', () {
    for (final multipleSlots in [false, true]) {
    testWidgets('Guide slot controls recover and toggle with multiple=$multipleSlots', (
      tester,
    ) async {
      final today = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
      final isoToday =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      final slot = <String, dynamic>{
        'id': 91,
        'listing_id': 7,
        'unit_id': 2,
        'capacity': 4,
        'starts_at': '${isoToday}T09:00:00',
        'ends_at': '${isoToday}T11:00:00',
        'is_open': true,
      };

      final second = {...slot, 'id': 92, 'starts_at': '${isoToday}T12:00:00'};
      var writes = 0;
      final service = ProviderApiService(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/providers/me') {
            return http.Response(
              jsonEncode({
                'id': 5,
                'business_name': 'Ruwan Guides',
                'email': 'ruwan@ceylongo.lk',
                'phone': '0771234567',
                'provider_type': 'tour_guide',
                'district': 'Galle',
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/provider/listings') {
            return http.Response(
              jsonEncode([
                {
                  'listing': {'id': 7, 'category': 'guide', 'title': 'Guide'},
                  'verification_status': 'approved',
                },
              ]),
              200,
            );
          }
          if (req.url.path == '/api/v1/provider/listings/7/availability') {
            return http.Response(jsonEncode([slot, if (multipleSlots) second]), 200);
          }
          if (req.method == 'PUT' &&
              req.url.path == '/api/v1/provider/listings/7/availability/91') {
            writes++;
            if (multipleSlots && writes == 1) {
              throw http.ClientException('Unavailable');
            }
            slot['is_open'] = jsonDecode(req.body)['is_open'];
            return http.Response(jsonEncode(slot), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: VendorAvailabilityScreen(
            providerService: service,
            storageService: _MemoryStorage(token: 'real-jwt'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selected: $isoToday (Available)'), findsOneWidget);

      final blockBtn = find.byKey(const Key('real_mark_unavailable_btn'));
      await tester.ensureVisible(blockBtn);
      await tester.tap(blockBtn);
      await tester.pumpAndSettle();

      if (multipleSlots) {
        expect(find.text('Select an availability slot'), findsOneWidget);
        await tester.tap(find.byType(SimpleDialogOption).first);
        await tester.pumpAndSettle();
        expect(writes, 1);
        expect(find.text('Selected: $isoToday (Available)'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.ensureVisible(blockBtn);
        await tester.tap(blockBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(SimpleDialogOption).first);
        await tester.pumpAndSettle();
        expect(writes, 2);
      }
      expect(
        find.text('Selected: $isoToday (${multipleSlots ? 'Mixed' : 'Blocked'})'),
        findsOneWidget,
      );

      final availBtn = find.byKey(const Key('real_mark_available_btn'));
      await tester.ensureVisible(availBtn);
      await tester.tap(availBtn);
      await tester.pumpAndSettle();

      expect(find.text('Selected: $isoToday (Available)'), findsOneWidget);
    });
    }

    testWidgets(
      'Homestay availability supports an empty live listing catalog',
      (tester) async {
        final service = ProviderApiService(
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/providers/me') {
              return http.Response(
                jsonEncode({
                  'id': 5,
                  'business_name': 'Kandy Villa',
                  'email': 'villa@ceylongo.lk',
                  'phone': '0771234567',
                  'provider_type': 'homestay',
                  'district': 'Kandy',
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/provider/listings') {
              return http.Response('[]', 200);
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: VendorAvailabilityScreen(
              providerService: service,
              storageService: _MemoryStorage(token: 'real-jwt'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('vendor_availability_unsupported_banner')),
          findsNothing,
        );
        expect(find.text('Add a listing first to manage its availability.'), findsOneWidget);
        expect(find.textContaining('Demo Mode'), findsNothing);
      },
    );
  });
}
