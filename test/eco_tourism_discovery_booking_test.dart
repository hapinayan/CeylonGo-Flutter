import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/categories/screens/eco_tourism_category_screen.dart';
import 'package:ceylongo/features/eco_tourism/models/eco_experience_models.dart';
import 'package:ceylongo/features/eco_tourism/screens/eco_booking_history_screen.dart';
import 'package:ceylongo/features/eco_tourism/screens/eco_booking_screen.dart';
import 'package:ceylongo/features/eco_tourism/screens/eco_experience_detail_screen.dart';
import 'package:ceylongo/features/eco_tourism/services/eco_tourism_api_service.dart';
import 'package:ceylongo/features/profile/screens/profile_screen.dart';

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
}

class _StubAuthService extends AuthService {
  @override
  Future<UserModel> getMe(String token) async {
    throw const ApiError(statusCode: 401, code: 'UNAUTHORIZED', message: 'No');
  }
}

Map<String, dynamic> _ecoSummaryJson({
  int id = 51,
  String title = 'Knuckles Cloud Forest Eco Trek',
  String district = 'Matale',
}) {
  return {
    'id': id,
    'provider_profile_id': 9,
    'title': title,
    'eco_category': 'nature_trek',
    'district': district,
    'city': 'Knuckles',
    'duration_hours': 5.0,
    'pricing_type': 'per_person',
    'base_price': 6500.0,
    'currency': 'LKR',
    'max_group_size': 8,
    'has_verified_eco_badge': true,
    'provider_business_name': 'Knuckles Eco Collective',
  };
}

Map<String, dynamic> _ecoDetailJson({int id = 51}) {
  return {
    ..._ecoSummaryJson(id: id),
    'description': 'Guided cloud forest trek with zero-plastic policy.',
    'meeting_point': 'Riverston Gate',
    'min_participants': 1,
    'min_age': 12,
    'environmental_guidelines': 'Carry out all waste and stay on marked trails.',
    'wildlife_safety_summary': 'Keep safe distance from wildlife.',
    'conservation_factual_contribution': '10% supports local reforestation.',
    'protected_area_permit_required': true,
    'certified_guide_required': true,
    'cancellation_policy': 'Free cancellation 24h prior.',
    'free_cancellation_hours': 24,
    'provider_phone': '+94771234567',
    'images': [],
    'safety_rules': [
      {
        'id': 1,
        'rule_type': 'environmental_conduct',
        'title': 'Leave No Trace',
        'description': 'No littering or feeding wildlife.',
        'is_mandatory': true,
      },
    ],
  };
}

Map<String, dynamic> _ecoReservationJson({
  int id = 901,
  String status = 'requested',
}) {
  return {
    'id': id,
    'module': 'eco_experience',
    'reference': 'BK-EC-$id-TEST',
    'experience_id': 51,
    'slot_id': 61,
    'participants': 2,
    'status': status,
    'payment_status': 'unpaid',
    'payment_method': 'pay_at_location',
    'total': 13000.0,
    'currency': 'LKR',
    'starts_at': '2026-12-22T07:00:00Z',
    'ends_at': '2026-12-22T12:00:00Z',
  };
}

void main() {
  group('Eco-Tourism Discovery & Detail Tests', () {
    testWidgets(
      'Public eco list loads without JWT, supports retry, empty state, detail navigation, and 360x800 layout',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int listCalls = 0;
        final storage = _MemoryStorage();
        final service = EcoTourismApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/eco-experiences') {
              expect(req.headers.containsKey('Authorization'), isFalse);
              listCalls++;
              if (listCalls == 1) {
                return http.Response(
                  jsonEncode({'detail': 'Temporary outage'}),
                  500,
                );
              }
              final district = req.url.queryParameters['district'];
              final items = district == 'Galle'
                  ? <Map<String, dynamic>>[]
                  : [_ecoSummaryJson()];
              return http.Response(
                jsonEncode({
                  'items': items,
                  'total': items.length,
                  'page': 1,
                  'page_size': 12,
                  'total_pages': 1,
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/eco-experiences/51') {
              return http.Response(jsonEncode(_ecoDetailJson()), 200);
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: EcoTourismCategoryScreen(
              ecoService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Retry after 500
        expect(find.byKey(const Key('eco_retry_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('eco_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Knuckles Cloud Forest Eco Trek'), findsOneWidget);
        expect(find.text('LKR 6500 (per person)'), findsOneWidget);

        // Empty state
        await tester.ensureVisible(find.text('Galle'));
        await tester.tap(find.text('Galle'));
        await tester.pumpAndSettle();
        expect(
          find.text('No eco experiences found matching your filters.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();
        expect(find.text('Knuckles Cloud Forest Eco Trek'), findsOneWidget);

        // Detail navigation
        await tester.tap(find.byKey(const Key('eco_details_btn_51')));
        await tester.pumpAndSettle();
        expect(find.byType(EcoExperienceDetailScreen), findsOneWidget);
        expect(find.text('Verified Eco Badge'), findsOneWidget);
        expect(find.text('Knuckles Eco Collective'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Eco-Tourism Slots, Reservation, Auth Gate & History Tests', () {
    testWidgets(
      'Guest reservation validates safety rules & ages, gates at confirm without auto-submit, and submits on explicit confirm',
      (WidgetTester tester) async {
        int postCalls = 0;
        Map<String, dynamic>? capturedPayload;
        final storage = _MemoryStorage();
        final service = EcoTourismApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/eco-experiences/51/availability') {
              expect(req.headers.containsKey('Authorization'), isFalse);
              return http.Response(
                jsonEncode([
                  {
                    'id': 61,
                    'experience_id': 51,
                    'starts_at': '2026-12-22T07:00:00Z',
                    'ends_at': '2026-12-22T12:00:00Z',
                    'capacity': 8,
                    'available_places': 5,
                    'is_open': true,
                  },
                  {
                    'id': 62,
                    'experience_id': 51,
                    'starts_at': '2026-12-23T07:00:00Z',
                    'ends_at': '2026-12-23T12:00:00Z',
                    'capacity': 8,
                    'available_places': 0,
                    'is_open': false,
                  },
                ]),
                200,
              );
            }
            if (req.url.path == '/api/v1/eco-reservations' &&
                req.method == 'POST') {
              postCalls++;
              expect(
                req.headers['Authorization'],
                'Bearer real-traveler-jwt-33',
              );
              capturedPayload =
                  jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(jsonEncode(_ecoReservationJson()), 201);
            }
            return http.Response('{}', 404);
          }),
        );

        final detail = EcoExperienceDetailModel.fromJson(_ecoDetailJson());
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
                            await storage.saveToken('real-traveler-jwt-33');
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
            home: EcoBookingScreen(
              experienceId: 51,
              initialDetail: detail,
              ecoService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('eco_slot_card_61')), findsOneWidget);
        expect(find.text('5 of 8 places open'), findsOneWidget);
        expect(find.text('Full / Closed'), findsOneWidget);

        // Increase participants to 2, enter ages, accept safety rules
        await tester.tap(find.byKey(const Key('eco_part_inc_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('eco_ages_field')),
          '24, 27',
        );
        await tester.ensureVisible(
          find.byKey(const Key('eco_safety_checkbox')),
        );
        await tester.tap(find.byKey(const Key('eco_safety_checkbox')));
        await tester.pumpAndSettle();

        // Guest taps Confirm -> TravelerAuthGate
        await tester.ensureVisible(
          find.byKey(const Key('eco_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('eco_confirm_booking_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsOneWidget);

        // Cancel preserves ages & state
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();
        expect(postCalls, 0);
        expect(find.text('24, 27'), findsOneWidget);

        // Sign In -> returns without auto-submit
        await tester.tap(find.byKey(const Key('eco_confirm_booking_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('auth_gate_login_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mock_login_complete_btn')));
        await tester.pumpAndSettle();
        expect(postCalls, 0);

        // Explicit confirm submits reservation
        await tester.ensureVisible(
          find.byKey(const Key('eco_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('eco_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(postCalls, 1);
        expect(capturedPayload?['slot_id'], 61);
        expect(capturedPayload?['participants'], 2);
        expect(capturedPayload?['accepts_safety_rules'], true);
        expect(capturedPayload?['participant_ages'], [24, 27]);
        expect(
          find.text('Eco-Tourism Reservation Requested'),
          findsOneWidget,
        );
      },
    );

    test('EcoTourismApiService rejects missing, demo, and Provider tokens before HTTP call',
        () async {
      int httpCalls = 0;
      final storage = _MemoryStorage();
      final service = EcoTourismApiService(
        storageService: storage,
        client: MockClient((_) async {
          httpCalls++;
          return http.Response('[]', 200);
        }),
      );

      await expectLater(
        service.getMyReservations(),
        throwsA(
          isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      storage.token = 'demo-traveler-token';
      await expectLater(
        service.getMyReservations(),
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
        service.createReservation(
          const EcoReservationCreatePayload(
            slotId: 61,
            participants: 1,
            acceptsSafetyRules: true,
          ),
        ),
        throwsA(
          isA<ApiError>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
      expect(httpCalls, 0);
    });

    testWidgets(
      'EcoBookingHistoryScreen loads GET /me and cancels via POST /cancel with confirmation',
      (WidgetTester tester) async {
        String currentStatus = 'requested';
        String? capturedReason;
        final storage = _MemoryStorage()
          ..token = 'real-traveler-jwt-33'
          ..user = const UserModel(
            id: '33',
            fullName: 'Kasun Perera',
            email: 'kasun@ceylongo.com',
            role: 'traveler',
          );

        final service = EcoTourismApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/eco-reservations/me') {
              return http.Response(
                jsonEncode([
                  _ecoReservationJson(id: 901, status: currentStatus),
                ]),
                200,
              );
            }
            if (req.url.path == '/api/v1/eco-reservations/901/cancel' &&
                req.method == 'POST') {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              capturedReason = body['reason']?.toString();
              currentStatus = 'cancelled';
              return http.Response(
                jsonEncode(
                  _ecoReservationJson(id: 901, status: 'cancelled'),
                ),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: EcoBookingHistoryScreen(
              ecoService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('eco_booking_card_901')), findsOneWidget);
        await tester.tap(find.byKey(const Key('cancel_eco_booking_btn_901')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('cancel_eco_reason_field')),
          'Weather concern',
        );
        await tester.tap(
          find.byKey(const Key('confirm_cancel_eco_booking_btn')),
        );
        await tester.pumpAndSettle();

        expect(capturedReason, 'Weather concern');
        expect(find.text('CANCELLED'), findsOneWidget);
      },
    );

    testWidgets('Authenticated Profile opens My Eco Bookings',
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
            '/eco/bookings': (_) =>
                const Scaffold(body: Text('Eco Bookings Screen')),
          },
          home: ProfileScreen(
            authService: _StubAuthService(),
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tile = find.byKey(const Key('menu_eco_bookings'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Eco Bookings Screen'), findsOneWidget);
    });
  });
}
