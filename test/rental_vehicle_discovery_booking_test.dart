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
import 'package:ceylongo/features/categories/screens/rentals_category_screen.dart';
import 'package:ceylongo/features/categories/screens/rental_detail_screen.dart';
import 'package:ceylongo/features/profile/screens/profile_screen.dart';
import 'package:ceylongo/features/vehicle_rentals/models/rental_vehicle_models.dart';
import 'package:ceylongo/features/vehicle_rentals/screens/rental_vehicle_booking_history_screen.dart';
import 'package:ceylongo/features/vehicle_rentals/screens/rental_vehicle_booking_screen.dart';
import 'package:ceylongo/features/vehicle_rentals/services/rental_vehicle_api_service.dart';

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

Map<String, dynamic> _vehicleSummaryJson({
  int id = 31,
  String name = 'Bajaj RE Tuk-Tuk',
  String vehicleType = 'tuk_tuk',
  String district = 'Kandy',
}) {
  return {
    'id': id,
    'provider_id': 7,
    'provider_business_name': 'Kandy Tuk Rentals',
    'is_provider_verified': true,
    'vehicle_type': vehicleType,
    'vehicle_name': name,
    'description': 'Well-maintained self-drive tuk-tuk.',
    'price_per_day': 5500.0,
    'currency': 'LKR',
    'status': 'available',
    'model_year': 2023,
    'seating_capacity': 4,
    'transmission': 'manual',
    'fuel_type': 'petrol',
    'district': district,
    'city': district,
    'location_id': 4,
    'location_name': '$district City Hub',
    'primary_image_url': null,
    'cancellation_policy': 'Free cancellation 24h prior.',
    'free_cancellation_hours': 24,
    'security_deposit': 10000.0,
    'is_insured': true,
    'insurance_status': 'verified',
    'fuel_policy': 'same_to_same',
  };
}

Map<String, dynamic> _vehicleDetailJson({int id = 31}) {
  return {
    ..._vehicleSummaryJson(id: id),
    'location': {
      'id': 4,
      'provider_id': 7,
      'location_name': 'Kandy City Hub',
      'city': 'Kandy',
      'district': 'Kandy',
    },
    'security_deposit_terms': 'Refundable deposit at pickup.',
    'insurance': {
      'is_insured': true,
      'insurance_status': 'verified',
      'policy_number_masked': 'CE****1234',
    },
    'helmets': {
      'helmet_provided': false,
      'requires_helmet': false,
    },
    'images': [],
    'rate_plans': [
      {
        'id': 1,
        'vehicle_id': id,
        'plan_name': 'Standard Daily',
        'duration_type': 'daily',
        'rate': 5500.0,
        'currency': 'LKR',
        'included_km_per_day': 100,
        'is_active': true,
      },
    ],
    'approval_status': 'approved',
  };
}

void main() {
  group('Vehicle Rental Discovery & Detail Tests', () {
    testWidgets(
      'Public vehicle list loads without JWT, supports retry, empty state, detail navigation, and 360x800 layout',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int listCalls = 0;
        final storage = _MemoryStorage();
        final service = RentalVehicleApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/rental-vehicles') {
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
                  : [_vehicleSummaryJson()];
              return http.Response(
                jsonEncode({
                  'total': items.length,
                  'page': 1,
                  'limit': 10,
                  'pages': 1,
                  'items': items,
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/rental-vehicles/31') {
              return http.Response(jsonEncode({
                ..._vehicleDetailJson(),
                'vehicle_name': 'MVP Bike Details',
                'vehicle_type': 'bike',
                'provider_business_name': 'Kandy Bike Rentals',
              }), 200);
            }
            if (req.url.path == '/api/v1/rental-vehicles/31/provider-contact') {
              return http.Response(
                jsonEncode({
                  'provider_id': 7,
                  'business_name': 'Kandy Tuk Rentals',
                  'phone': '+94771234567',
                  'district': 'Kandy',
                  'is_verified': true,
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
            home: RentalsCategoryScreen(
              rentalService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Retry after 500
        expect(find.byKey(const Key('rentals_retry_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('rentals_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Bajaj RE Tuk-Tuk'), findsOneWidget);
        expect(find.text('LKR 5500 / day'), findsOneWidget);

        // Empty state
        await tester.ensureVisible(find.text('Galle'));
        await tester.tap(find.text('Galle'));
        await tester.pumpAndSettle();
        expect(
          find.text('No rental vehicles found matching your filters.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();
        expect(find.text('Bajaj RE Tuk-Tuk'), findsOneWidget);

        // Detail navigation
        await tester.tap(find.byKey(const Key('rental_details_btn_31')));
        await tester.pumpAndSettle();
        expect(find.byType(RentalDetailScreen), findsOneWidget);
        expect(find.text('MVP Bike Details'), findsWidgets);
        final conditions = find.text('Rental conditions');
        await tester.ensureVisible(conditions);
        await tester.tap(conditions);
        await tester.pumpAndSettle();
        expect(find.textContaining('Kandy Bike Rentals'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Vehicle Rental Booking, Auth Gate & History Tests', () {
    testWidgets(
      'Guest booking validates dates, quotes price, gates at confirm without auto-submit, and submits on explicit confirm',
      (WidgetTester tester) async {
        int bookingPostCalls = 0;
        Map<String, dynamic>? capturedPayload;
        final storage = _MemoryStorage();
        final service = RentalVehicleApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/rental-vehicles/31/locations') {
              return http.Response(
                jsonEncode([
                  {
                    'id': 4,
                    'provider_id': 7,
                    'location_name': 'Kandy City Hub',
                    'city': 'Kandy',
                    'district': 'Kandy',
                  },
                ]),
                200,
              );
            }
            if (req.url.path == '/api/v1/rental-bookings/validate-dates') {
              return http.Response(
                jsonEncode({
                  'vehicle_id': 31,
                  'is_valid': true,
                  'pickup_at': '2026-12-10T09:00:00Z',
                  'return_at': '2026-12-12T09:00:00Z',
                  'duration_hours': 48.0,
                  'duration_days': 2,
                  'collision_type': 'none',
                }),
                200,
              );
            }
            if (req.url.path ==
                '/api/v1/rental-vehicles/31/calculate-quote') {
              return http.Response(
                jsonEncode({
                  'vehicle_id': 31,
                  'pickup_at': '2026-12-10T09:00:00Z',
                  'return_at': '2026-12-12T09:00:00Z',
                  'duration_hours': 48.0,
                  'duration_days': 2,
                  'selected_plan_name': 'Standard Daily',
                  'duration_type': 'daily',
                  'rate': 5500.0,
                  'base_price': 11000.0,
                  'total_price': 11000.0,
                  'currency': 'LKR',
                  'included_km': 200,
                  'security_deposit': 10000.0,
                  'free_cancellation_hours': 24,
                  'is_insured': true,
                  'fuel_policy': 'same_to_same',
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/rental-bookings' &&
                req.method == 'POST') {
              bookingPostCalls++;
              expect(
                req.headers['Authorization'],
                'Bearer real-traveler-jwt-33',
              );
              capturedPayload =
                  jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'id': 701,
                  'booking_reference': 'BK-RN-701-TEST',
                  'vehicle_id': 31,
                  'user_id': 33,
                  'pickup_at': '2026-12-10T09:00:00Z',
                  'return_at': '2026-12-12T09:00:00Z',
                  'total_price': 11000.0,
                  'status': 'pending',
                  'currency': 'LKR',
                  'payment_method': 'pay_at_location',
                  'payment_status': 'unpaid',
                  'security_deposit': 10000.0,
                }),
                201,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final detail = RentalVehicleDetailModel.fromJson(_vehicleDetailJson());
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
            home: RentalVehicleBookingScreen(
              vehicleId: 31,
              initialDetail: detail,
              rentalService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Accept tuk-tuk self-drive agreement
        await tester.ensureVisible(
          find.byKey(const Key('rental_self_drive_checkbox')),
        );
        await tester.tap(find.byKey(const Key('rental_self_drive_checkbox')));
        await tester.pumpAndSettle();

        // Check availability & quote
        await tester.ensureVisible(
          find.byKey(const Key('rental_check_availability_btn')),
        );
        await tester.tap(
          find.byKey(const Key('rental_check_availability_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('rental_quote_box')), findsOneWidget);
        expect(find.text('Total: LKR 11000.00'), findsOneWidget);

        // Guest taps Confirm -> TravelerAuthGate appears
        await tester.ensureVisible(
          find.byKey(const Key('rental_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('rental_confirm_booking_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('traveler_auth_gate_dialog')), findsOneWidget);

        // Cancel preserves agreement state
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();
        expect(bookingPostCalls, 0);

        // Sign In -> returns without auto-submit
        await tester.ensureVisible(
          find.byKey(const Key('rental_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('rental_confirm_booking_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('auth_gate_login_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mock_login_complete_btn')));
        await tester.pumpAndSettle();
        expect(bookingPostCalls, 0);

        // Explicit confirm submits booking
        await tester.ensureVisible(
          find.byKey(const Key('rental_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('rental_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 1);
        expect(capturedPayload?['vehicle_id'], 31);
        expect(capturedPayload?['self_drive_agreement_accepted'], true);
        expect(capturedPayload?['passenger_count'], 1);
        expect(
          find.text('Vehicle Rental Request Submitted'),
          findsOneWidget,
        );
      },
    );

    test('RentalVehicleApiService rejects missing and Provider tokens before HTTP call',
        () async {
      int httpCalls = 0;
      final storage = _MemoryStorage();
      final service = RentalVehicleApiService(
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
          const RentalBookingCreatePayload(
            vehicleId: 31,
            pickupAtIso: '2026-12-10T09:00:00Z',
            returnAtIso: '2026-12-12T09:00:00Z',
          ),
        ),
        throwsA(
          isA<ApiError>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
      expect(httpCalls, 0);
    });

    testWidgets(
      'RentalVehicleBookingHistoryScreen loads GET /me and cancels via PATCH with confirmation',
      (WidgetTester tester) async {
        String currentStatus = 'pending';
        bool cancelPatched = false;
        final storage = _MemoryStorage()
          ..token = 'real-traveler-jwt-33'
          ..user = const UserModel(
            id: '33',
            fullName: 'Kasun Perera',
            email: 'kasun@ceylongo.com',
            role: 'traveler',
          );

        final service = RentalVehicleApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/rental-bookings/me') {
              return http.Response(
                jsonEncode({
                  'total': 1,
                  'page': 1,
                  'limit': 20,
                  'pages': 1,
                  'items': [
                    {
                      'id': 701,
                      'booking_reference': 'BK-RN-701-TEST',
                      'vehicle_id': 31,
                      'vehicle_name': 'Bajaj RE Tuk-Tuk',
                      'vehicle_type': 'tuk_tuk',
                      'pickup_at': '2026-12-10T09:00:00Z',
                      'return_at': '2026-12-12T09:00:00Z',
                      'total_price': 11000.0,
                      'currency': 'LKR',
                      'status': currentStatus,
                      'payment_method': 'pay_at_location',
                      'payment_status': 'unpaid',
                      'free_cancellation_hours': 24,
                    },
                  ],
                }),
                200,
              );
            }
            if (req.url.path == '/api/v1/rental-bookings/701/cancel' &&
                req.method == 'PATCH') {
              cancelPatched = true;
              currentStatus = 'cancelled';
              return http.Response(
                jsonEncode({
                  'id': 701,
                  'booking_reference': 'BK-RN-701-TEST',
                  'vehicle_id': 31,
                  'pickup_at': '2026-12-10T09:00:00Z',
                  'return_at': '2026-12-12T09:00:00Z',
                  'total_price': 11000.0,
                  'status': 'cancelled',
                  'currency': 'LKR',
                  'payment_method': 'pay_at_location',
                  'payment_status': 'unpaid',
                  'security_deposit': 10000.0,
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
            home: RentalVehicleBookingHistoryScreen(
              rentalService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('rental_booking_card_701')), findsOneWidget);
        await tester.tap(find.byKey(const Key('cancel_rental_booking_btn_701')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_cancel_rental_booking_btn')),
        );
        await tester.pumpAndSettle();

        expect(cancelPatched, isTrue);
        expect(find.text('CANCELLED'), findsOneWidget);
      },
    );

    testWidgets('Authenticated Profile opens My Vehicle Rental Bookings',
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
            '/rental/bookings': (_) =>
                const Scaffold(body: Text('Rental Bookings Screen')),
          },
          home: ProfileScreen(
            authService: _StubAuthService(),
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tile = find.byKey(const Key('menu_rental_bookings'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Rental Bookings Screen'), findsOneWidget);
    });
  });
}
