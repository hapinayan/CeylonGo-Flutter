import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/categories/screens/rentals_category_screen.dart';
import 'package:ceylongo/features/vehicle_rentals/models/rental_vehicle_models.dart';
import 'package:ceylongo/features/vehicle_rentals/screens/rental_license_verification_screen.dart';
import 'package:ceylongo/features/vehicle_rentals/screens/rental_vehicle_booking_screen.dart';
import 'package:ceylongo/features/vehicle_rentals/services/rental_vehicle_api_service.dart';

class _TestMemoryStorage extends SecureStorageService {
  String? token;
  UserModel? user;

  _TestMemoryStorage({this.token, this.user});

  @override
  Future<String?> getToken() async => token;

  @override
  Future<UserModel?> getUser() async => user;
}

UserModel _travelerUser() => UserModel(
      id: '42',
      email: 'traveler@ceylongo.lk',
      fullName: 'Kasun Perera',
      role: 'traveler',
    );

Map<String, dynamic> _eligibilityJson({
  int id = 1,
  String status = 'unregistered',
  String licenseMasked = 'Unregistered',
  String country = 'Sri Lanka',
  String expiryDate = '2028-12-31',
  String? dobMasked,
  bool hasIdp = false,
  bool eligibleBikes = false,
  bool eligibleTuktuks = false,
  String? rejectionReason,
}) {
  return {
    'id': id,
    'user_id': 42,
    'driver_license_number_masked': licenseMasked,
    'license_country': country,
    'license_expiry_date': expiryDate,
    'date_of_birth_masked': dobMasked,
    'has_idp': hasIdp,
    'idp_number_masked': hasIdp ? 'ID****99' : null,
    'has_recognition_permit': false,
    'recognition_permit_number_masked': null,
    'verification_status': status,
    'reviewed_at': status == 'approved' ? '2026-11-28T10:00:00Z' : null,
    'rejection_reason': rejectionReason,
    'is_eligible_for_motorcycles': eligibleBikes,
    'is_eligible_for_tuktuks': eligibleTuktuks,
    'is_eligible_for_bicycles': true,
    'created_at': '2026-11-28T09:00:00Z',
  };
}

RentalVehicleDetailModel _sampleTukTukDetail() {
  return RentalVehicleDetailModel.fromJson({
    'id': 31,
    'provider_id': 7,
    'provider_business_name': 'Kandy Tuk Rentals',
    'is_provider_verified': true,
    'vehicle_type': 'tuk_tuk',
    'vehicle_name': 'Bajaj RE Tuk-Tuk',
    'description': 'Self-drive tuk-tuk.',
    'price_per_day': 5500.0,
    'currency': 'LKR',
    'status': 'available',
    'model_year': 2023,
    'seating_capacity': 4,
    'transmission': 'manual',
    'fuel_type': 'petrol',
    'district': 'Kandy',
    'city': 'Kandy',
    'location_id': 4,
    'location_name': 'Kandy City Hub',
    'requires_license': true,
    'security_deposit': 10000.0,
    'images': [],
    'rate_plans': [],
  });
}

void main() {
  group('RentalVehicleApiService Eligibility Unit Tests', () {
    test('getMyEligibility and submitDrivingLicense parse server payloads', () async {
      final storage = _TestMemoryStorage(
        token: 'real-traveler-jwt',
        user: _travelerUser(),
      );
      final service = RentalVehicleApiService(
        storageService: storage,
        client: MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer real-traveler-jwt');
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/rental-eligibility/me') {
            return http.Response(
              jsonEncode(
                _eligibilityJson(
                  id: 12,
                  status: 'approved',
                  licenseMasked: 'B1****89',
                  dobMasked: '1997-**-**',
                  eligibleBikes: true,
                  eligibleTuktuks: true,
                ),
              ),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/rental-eligibility/license') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['driver_license_number'], 'B1234589');
            expect(body['license_country'], 'United Kingdom');
            expect(body['license_expiry_date'], '2029-05-01');
            expect(body['date_of_birth'], '1997-04-12');
            expect(body['idp_number'], 'IDP-UK-99');
            return http.Response(
              jsonEncode(
                _eligibilityJson(
                  id: 12,
                  status: 'pending',
                  licenseMasked: 'B1****89',
                  country: 'United Kingdom',
                  expiryDate: '2029-05-01',
                  dobMasked: '1997-**-**',
                  hasIdp: true,
                ),
              ),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final me = await service.getMyEligibility();
      expect(me.isApproved, isTrue);
      expect(me.isEligibleForMotorcycles, isTrue);
      expect(me.isEligibleForTuktuks, isTrue);
      expect(me.driverLicenseNumberMasked, 'B1****89');

      final submitted = await service.submitDrivingLicense(
        RentalEligibilitySubmitPayload(
          driverLicenseNumber: 'B1234589',
          licenseCountry: 'United Kingdom',
          licenseExpiryDate: DateTime(2029, 5, 1),
          dateOfBirth: DateTime(1997, 4, 12),
          idpNumber: 'IDP-UK-99',
        ),
      );
      expect(submitted.isPending, isTrue);
      expect(submitted.isApproved, isFalse);
      expect(submitted.hasIdp, isTrue);
    });

    test('rejects guest and demo tokens locally before HTTP call', () async {
      final storage = _TestMemoryStorage(token: 'demo-token', user: _travelerUser());
      final service = RentalVehicleApiService(
        storageService: storage,
        client: MockClient((_) async => throw StateError('No network expected')),
      );

      await expectLater(
        () => service.getMyEligibility(),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );
    });
  });

  group('RentalLicenseVerificationScreen Widget Tests', () {
    testWidgets('Guest sees Traveler login gate and does not call /me', (
      WidgetTester tester,
    ) async {
      final storage = _TestMemoryStorage();
      int meCalls = 0;
      final service = RentalVehicleApiService(
        storageService: storage,
        client: MockClient((req) async {
          meCalls++;
          return http.Response('{}', 401);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: RentalLicenseVerificationScreen(
            rentalService: service,
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(meCalls, 0);
      expect(find.byKey(const Key('license_guest_signin_btn')), findsOneWidget);
    });

    testWidgets(
      'Handles error/retry, required validation, foreign IDP toggle, and Pending submission',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage(
          token: 'real-traveler-jwt',
          user: _travelerUser(),
        );
        int meCalls = 0;
        final service = RentalVehicleApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.method == 'GET' &&
                req.url.path == '/api/v1/rental-eligibility/me') {
              meCalls++;
              if (meCalls == 1) {
                return http.Response(
                  jsonEncode({'detail': 'Temporary outage'}),
                  500,
                );
              }
              return http.Response(jsonEncode(_eligibilityJson()), 200);
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/rental-eligibility/license') {
              return http.Response(
                jsonEncode(
                  _eligibilityJson(
                    id: 5,
                    status: 'pending',
                    licenseMasked: 'DL****77',
                    country: 'France',
                    hasIdp: true,
                  ),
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
            home: RentalLicenseVerificationScreen(
              rentalService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Error state + Retry
        expect(find.byKey(const Key('license_retry_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('license_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Not Submitted'), findsOneWidget);

        // Empty validation
        await tester.ensureVisible(find.byKey(const Key('license_submit_btn')));
        await tester.tap(find.byKey(const Key('license_submit_btn')));
        await tester.pumpAndSettle();
        expect(find.text('License number is required.'), findsOneWidget);

        // Foreign country reveals IDP field
        await tester.enterText(
          find.byKey(const Key('license_country_field')),
          'France',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('license_idp_field')), findsOneWidget);

        // Missing expiry date validation
        await tester.enterText(
          find.byKey(const Key('license_number_field')),
          'DL998877',
        );
        await tester.ensureVisible(find.byKey(const Key('license_submit_btn')));
        await tester.tap(find.byKey(const Key('license_submit_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text('Please select your driving license expiry date.'),
          findsOneWidget,
        );

        // Pick expiry date via date picker
        await tester.ensureVisible(find.byKey(const Key('license_expiry_picker')));
        await tester.tap(find.byKey(const Key('license_expiry_picker')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Submit -> status updates to Pending Admin Review (never fake Approved)
        await tester.ensureVisible(find.byKey(const Key('license_submit_btn')));
        await tester.tap(find.byKey(const Key('license_submit_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Pending Admin Review'), findsOneWidget);
        expect(find.text('Approved'), findsNothing);
      },
    );
  });

  group('Rental Booking Eligibility Guard & Navigation Tests', () {
    testWidgets(
      'RentalsCategoryScreen License button navigates to RentalLicenseVerificationScreen',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage();
        final service = RentalVehicleApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/rental-vehicles') {
              return http.Response(
                jsonEncode({
                  'items': [],
                  'total': 0,
                  'page': 1,
                  'limit': 10,
                  'pages': 1,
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

        await tester.tap(
          find.byKey(const Key('rentals_license_verification_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Driving License Verification'), findsOneWidget);
      },
    );

    testWidgets(
      'RentalVehicleBookingScreen blocks pending/expired license and allows eligible booking',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage(
          token: 'real-traveler-jwt',
          user: _travelerUser(),
        );
        String currentStatus = 'pending';
        String expiry = '2028-12-31';
        bool eligibleTuktuks = false;
        int bookingPostCalls = 0;

        final service = RentalVehicleApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/rental-vehicles/31/locations') {
              return http.Response(jsonEncode([]), 200);
            }
            if (req.url.path == '/api/v1/rental-eligibility/me') {
              return http.Response(
                jsonEncode(
                  _eligibilityJson(
                    id: 1,
                    status: currentStatus,
                    licenseMasked: 'B1****89',
                    expiryDate: expiry,
                    eligibleBikes: currentStatus == 'approved',
                    eligibleTuktuks: eligibleTuktuks,
                  ),
                ),
                200,
              );
            }
            if (req.method == 'POST' &&
                req.url.path == '/api/v1/rental-bookings') {
              bookingPostCalls++;
              return http.Response(
                jsonEncode({
                  'id': 900,
                  'vehicle_id': 31,
                  'user_id': 42,
                  'pickup_at': '2026-12-01T09:00:00Z',
                  'return_at': '2026-12-03T09:00:00Z',
                  'total_price': 11000.0,
                  'currency': 'LKR',
                  'booking_status': 'pending',
                  'payment_method': 'pay_at_location',
                  'created_at': '2026-11-29T09:00:00Z',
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
            home: RentalVehicleBookingScreen(
              key: const ValueKey('approved-booking-screen'),
              vehicleId: 31,
              initialDetail: _sampleTukTukDetail(),
              rentalService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('rental_eligibility_banner')), findsOneWidget);
        expect(find.text('License Status: PENDING'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('rental_self_drive_checkbox')),
        );
        await tester.tap(find.byKey(const Key('rental_self_drive_checkbox')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('rental_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('rental_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 0);
        expect(
          find.textContaining('Pending Admin Review'),
          findsOneWidget,
        );

        // Now verify approved + eligible tuk-tuk allows booking
        currentStatus = 'approved';
        eligibleTuktuks = true;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: RentalVehicleBookingScreen(
              key: const ValueKey('approved-booking-screen'),
              vehicleId: 31,
              initialDetail: _sampleTukTukDetail(),
              rentalService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('License Verified (B1****89)'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('rental_self_drive_checkbox')),
        );
        await tester.tap(find.byKey(const Key('rental_self_drive_checkbox')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('rental_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('rental_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 1);
      },
    );
  });
}

