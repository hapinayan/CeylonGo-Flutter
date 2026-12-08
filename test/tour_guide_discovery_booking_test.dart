import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/categories/screens/local_guides_category_screen.dart';
import 'package:ceylongo/features/categories/screens/tour_guide_detail_screen.dart' as mvp;
import 'package:ceylongo/features/profile/screens/profile_screen.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/tour_guides/models/tour_guide_models.dart';
import 'package:ceylongo/features/tour_guides/screens/tour_guide_booking_history_screen.dart';
import 'package:ceylongo/features/tour_guides/screens/tour_guide_booking_screen.dart';
import 'package:ceylongo/features/tour_guides/services/tour_guide_api_service.dart';

class _MemoryStorage extends SecureStorageService {
  String? token;
  UserModel? user;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<UserModel?> getUser() async => user;

  @override
  Future<void> saveToken(String token) async {
    this.token = token;
  }

  @override
  Future<void> saveUser(UserModel user) async {
    this.user = user;
  }

  Future<void> clearAll() async {
    token = null;
    user = null;
  }
}

class _StubAuthService extends AuthService {
  @override
  Future<UserModel> getMe(String token) async {
    expect(token, 'real-traveler-jwt-33');
    return const UserModel(id: '33', fullName: 'Kasun Perera',
      email: 'kasun@ceylongo.com', role: 'traveler');
  }
}

Map<String, dynamic> _guideSummaryJson({
  int id = 21,
  String displayName = 'Ruwan Bandara',
  String district = 'Kandy',
  bool isAvailable = true,
}) {
  return {
    'id': id,
    'business_name': '$displayName Tours',
    'display_name': displayName,
    'bio': 'Licensed cultural and hill-country guide in $district.',
    'years_of_experience': 7,
    'verified_years_of_experience': 7,
    'experience_is_verified': true,
    'experience_label': '7 years verified experience',
    'specialties': 'Cultural & Heritage',
    'categories': ['cultural_heritage'],
    'hourly_rate': 2500.0,
    'daily_rate': 14000.0,
    'currency': 'LKR',
    'base_city': district,
    'base_district': district,
    'is_available': isAvailable,
    'is_verified': true,
    'verification_status': 'verified',
    'rating_average': 4.9,
    'review_count': 18,
    'max_group_size': 6,
    'primary_image_url': null,
    'languages': [
      {
        'language_code': 'en',
        'language_name': 'English',
        'proficiency_level': 'fluent',
        'is_primary': true,
      },
    ],
    'service_areas': [
      {
        'province': 'Central',
        'district': district,
        'city': district,
        'is_primary': true,
      },
    ],
    'active_packages_count': 1,
    'min_package_price': 8500.0,
  };
}

Map<String, dynamic> _guideDetailJson({int id = 21}) {
  return {
    ..._guideSummaryJson(id: id),
    'license_type': 'national',
    'cancellation_policy': 'Free cancellation 24h prior.',
    'free_cancellation_hours': 24,
    'images': [],
    'verified_credentials': [
      {
        'id': 1,
        'credential_type': 'sltda_license',
        'title': 'SLTDA National Tourist Guide',
        'issuing_authority': 'SLTDA',
        'verified': true,
      },
    ],
    'packages': [
      {
        'id': 101,
        'tour_guide_id': id,
        'title': 'Kandy Temple & Heritage Walk',
        'description': 'Half-day guided heritage tour.',
        'duration_hours': 4.0,
        'pricing_type': 'per_group',
        'price': 8500.0,
        'currency': 'LKR',
        'max_people': 6,
        'meeting_point': 'Kandy Clock Tower',
        'duration_category': 'half_day',
      },
    ],
  };
}

Map<String, dynamic> _bookingJson({
  int id = 501,
  String status = 'pending',
  String? reason,
}) {
  return {
    'id': id,
    'booking_reference': 'BK-TG-$id-TEST',
    'tour_guide_id': 21,
    'guide_business_name': 'Ruwan Bandara Tours',
    'guide_display_name': 'Ruwan Bandara',
    'guide_base_city': 'Kandy',
    'guide_base_district': 'Kandy',
    'traveler_id': 33,
    'traveler_name': 'Kasun Perera',
    'package_id': 101,
    'package_title': 'Kandy Temple & Heritage Walk',
    'booking_date': '2026-12-15',
    'start_datetime': '2026-12-15T09:00:00',
    'end_datetime': '2026-12-15T13:00:00',
    'number_of_people': 2,
    'pickup_location': 'Kandy Clock Tower',
    'special_requests': null,
    'total_price': 8500.0,
    'currency': 'LKR',
    'booking_status': status,
    'payment_method': 'pay_at_location',
    'payment_status': 'unpaid',
    'free_cancellation_hours_snapshot': 24,
    'cancellation_reason': reason,
  };
}

void main() {
  group('Tour Guide Discovery & Detail Tests', () {
    testWidgets(
      'Public guide discovery loads without JWT, supports retry, empty state, detail navigation, and 360x800 layout',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int listCalls = 0;
        final storage = _MemoryStorage();
        final service = TourGuideApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/tour-guides') {
              expect(req.headers.containsKey('Authorization'), isFalse);
              listCalls++;
              if (listCalls == 1) {
                return http.Response(
                  jsonEncode({'detail': 'Temporary outage'}),
                  500,
                );
              }
              final district = req.url.queryParameters['destination'];
              final items = district == 'Galle'
                  ? <Map<String, dynamic>>[]
                  : [_guideSummaryJson()];
              return http.Response(
                jsonEncode({
                  'items': items,
                  'total': items.length,
                  'page': 1,
                  'page_size': 10,
                  'total_pages': 1,
                  'has_more': false,
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/tour-guides/21') {
              return http.Response(jsonEncode({
                'listing': {'id': 21, 'title': 'Ruwan Bandara', 'price': '14000.00'},
                'provider_name': 'Ruwan Bandara Tours', 'profile': null,
                'packages': _guideDetailJson()['packages'],
              }), 200);
            }
            if (req.url.path == '/api/v1/tour-guides/21/contact') {
              return http.Response(
                jsonEncode({
                  'tour_guide_id': 21,
                  'business_name': 'Ruwan Bandara Tours',
                  'display_name': 'Ruwan Bandara',
                  'is_authenticated_view': false,
                  'requires_authentication_for_direct_contact': true,
                  'phone': '+9477***4567',
                  'available_channels': ['platform_booking'],
                  'privacy_note': 'Sign in to view full contact.',
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/tour-guides/21/availability') {
              return http.Response(
                jsonEncode({
                  'tour_guide_id': 21,
                  'date_from': '2026-12-01',
                  'date_to': '2026-12-30',
                  'guide_is_available': true,
                  'days': [
                    {
                      'date': '2026-12-15',
                      'status': 'available',
                      'is_bookable': true,
                    },
                  ],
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
            home: LocalGuidesCategoryScreen(
              guideService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Retry after 500 error
        expect(find.byKey(const Key('guides_retry_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('guides_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Ruwan Bandara'), findsOneWidget);
        expect(find.text('Package price unavailable'), findsOneWidget);

        // Empty state filter
        await tester.ensureVisible(find.text('Galle'));
        await tester.tap(find.text('Galle'));
        await tester.pumpAndSettle();
        expect(
          find.text('No tour guides found matching your filters.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();
        expect(find.text('Ruwan Bandara'), findsOneWidget);

        // Detail navigation
        await tester.tap(find.byKey(const Key('guide_details_btn_21')));
        await tester.pumpAndSettle();
        expect(find.byType(mvp.TourGuideDetailScreen), findsOneWidget);
        expect(find.text('Kandy Temple & Heritage Walk'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Tour Guide Booking, Auth Gate & History Tests', () {
    testWidgets(
      'Guest booking checks price preview, gates at confirm without auto-submit, and submits on explicit confirm',
      (WidgetTester tester) async {
        int bookingPostCalls = 0;
        Map<String, dynamic>? capturedPayload;
        final storage = _MemoryStorage();
        final service = TourGuideApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/tour-guides/21/price-preview') {
              return http.Response(
                jsonEncode({
                  'tour_guide_id': 21,
                  'package_id': 101,
                  'package_title': 'Kandy Temple & Heritage Walk',
                  'rate_type': 'package',
                  'pricing_type': 'per_group',
                  'unit_price': 8500.0,
                  'quantity_description': '1 group package',
                  'number_of_people': 2,
                  'max_group_size': 6,
                  'duration_hours': 4.0,
                  'duration_category': 'half_day',
                  'subtotal': 8500.0,
                  'total_price': 8500.0,
                  'currency': 'LKR',
                  'is_available_for_requested_window': true,
                  'availability_note': 'Guide appears available for this date.',
                  'free_cancellation_hours': 24,
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/tour-guides/21/bookings' &&
                req.method == 'POST') {
              bookingPostCalls++;
              expect(
                req.headers['Authorization'],
                'Bearer real-traveler-jwt-33',
              );
              capturedPayload =
                  jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(jsonEncode(_bookingJson()), 201);
            }
            return http.Response('{}', 404);
          }),
        );

        final detail = TourGuideDetailModel.fromJson(_guideDetailJson());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/login': (_) => Builder(
                    builder: (ctx) => Scaffold(
                      body: Center(
                        child: ElevatedButton(
                          key: const Key('mock_login_complete_btn'),
                          onPressed: () async {
                            await storage.saveToken(
                              'real-traveler-jwt-33',
                            );
                            await storage.saveUser(
                              const UserModel(
                                id: '33',
                                fullName: 'Kasun Perera',
                                email: 'kasun@ceylongo.com',
                                role: 'traveler',
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          },
                          child: const Text('Complete Mock Login'),
                        ),
                      ),
                    ),
                  ),
            },
            home: TourGuideBookingScreen(
              guideId: 21,
              initialDetail: detail,
              guideService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enter pickup & check price preview
        await tester.enterText(
          find.byKey(const Key('guide_pickup_field')),
          'Queen Hotel Kandy',
        );
        await tester.ensureVisible(
          find.byKey(const Key('guide_check_price_btn')),
        );
        await tester.tap(find.byKey(const Key('guide_check_price_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('guide_price_preview_box')), findsOneWidget);
        expect(find.text('Total: LKR 8500.00'), findsOneWidget);

        // Guest taps Confirm -> TravelerAuthGate appears
        await tester.ensureVisible(
          find.byKey(const Key('guide_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('guide_confirm_booking_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsOneWidget);

        // Cancel preserves form
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();
        expect(bookingPostCalls, 0);
        expect(find.text('Queen Hotel Kandy'), findsOneWidget);

        // Tap Confirm again -> Sign In -> returns without auto-submit
        await tester.ensureVisible(
          find.byKey(const Key('guide_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('guide_confirm_booking_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('auth_gate_login_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mock_login_complete_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 0);
        expect(find.text('Queen Hotel Kandy'), findsOneWidget);

        // Explicit confirm submits booking
        await tester.ensureVisible(
          find.byKey(const Key('guide_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('guide_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 1);
        expect(capturedPayload?['rate_type'], 'package');
        expect(capturedPayload?['package_id'], 101);
        expect(capturedPayload?['pickup_location'], 'Queen Hotel Kandy');
        expect(find.text('Tour Guide Request Submitted'), findsOneWidget);
      },
    );

    test('TourGuideApiService rejects missing and Provider tokens before HTTP call',
        () async {
      int httpCalls = 0;
      final storage = _MemoryStorage();
      final service = TourGuideApiService(
        storageService: storage,
        client: MockClient((_) async {
          httpCalls++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        service.getMyBookings(),
        throwsA(
          isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      storage.token = 'provider-jwt-99';
      storage.user = const UserModel(
        id: '99',
        fullName: 'Vendor User',
        email: 'vendor@ceylongo.com',
        role: 'provider',
      );
      await expectLater(
        service.createBooking(
          21,
          const TourGuideBookingCreatePayload(
            rateType: 'daily',
            bookingDate: '2026-12-20',
            durationDays: 1,
            numberOfPeople: 2,
          ),
        ),
        throwsA(
          isA<ApiError>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
      expect(httpCalls, 0);
    });

    testWidgets(
      'TourGuideBookingHistoryScreen loads GET /me and cancels with min 5-char reason',
      (WidgetTester tester) async {
        String currentStatus = 'pending';
        String? capturedReason;
        final storage = _MemoryStorage()
          ..token = 'real-traveler-jwt-33'
          ..user = const UserModel(
            id: '33',
            fullName: 'Kasun Perera',
            email: 'kasun@ceylongo.com',
            role: 'traveler',
          );

        final service = TourGuideApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/tour-guide-bookings/me') {
              return http.Response(
                jsonEncode({
                  'items': [
                    _bookingJson(id: 501, status: currentStatus),
                  ],
                  'total': 1,
                  'page': 1,
                  'page_size': 20,
                  'total_pages': 1,
                  'has_more': false,
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/tour-guide-bookings/501/cancel' &&
                req.method == 'POST') {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              capturedReason = body['reason']?.toString();
              currentStatus = 'cancelled';
              return http.Response(
                jsonEncode({
                  'booking': _bookingJson(
                    id: 501,
                    status: 'cancelled',
                    reason: capturedReason,
                  ),
                  'refund_eligibility': {
                    'is_free_cancellation': true,
                    'free_cancellation_hours': 24,
                    'hours_until_start': 48.0,
                    'eligible_refund_percent': 100,
                    'eligible_refund_amount': 0.0,
                    'currency': 'LKR',
                    'policy_note': 'Cancelled before confirmation.',
                  },
                  'availability_released': true,
                  'message': 'Cancelled',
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
            home: TourGuideBookingHistoryScreen(
              guideService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('guide_booking_card_501')), findsOneWidget);
        await tester.tap(find.byKey(const Key('cancel_guide_booking_btn_501')));
        await tester.pumpAndSettle();

        // Short reason (< 5 chars) blocked by dialog validation
        await tester.enterText(
          find.byKey(const Key('cancel_guide_reason_field')),
          'abc',
        );
        await tester.tap(
          find.byKey(const Key('confirm_cancel_guide_booking_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Please enter at least 5 characters.'),
          findsOneWidget,
        );

        // Valid reason (>= 5 chars)
        await tester.enterText(
          find.byKey(const Key('cancel_guide_reason_field')),
          'Change of travel dates',
        );
        await tester.tap(
          find.byKey(const Key('confirm_cancel_guide_booking_btn')),
        );
        await tester.pumpAndSettle();

        expect(capturedReason, 'Change of travel dates');
        expect(find.text('CANCELLED'), findsOneWidget);
      },
    );

    testWidgets('Authenticated Profile opens My Tour Guide Bookings',
        (WidgetTester tester) async {
      final storage = _MemoryStorage()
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
            '/tour-guide/bookings': (_) =>
                const Scaffold(body: Text('Tour Guide Bookings Screen')),
          },
          home: ProfileScreen(
            authService: _StubAuthService(),
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tile = find.byKey(const Key('menu_guide_bookings'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Tour Guide Bookings Screen'), findsOneWidget);
    });
  });
}
