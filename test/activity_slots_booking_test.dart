import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/api_client.dart';
import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/activities/models/activity_models.dart';
import 'package:ceylongo/features/activities/screens/activity_booking_history_screen.dart';
import 'package:ceylongo/features/activities/screens/activity_booking_screen.dart';
import 'package:ceylongo/features/activities/services/activity_api_service.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/categories/screens/activities_category_screen.dart';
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
    expect(token, 'real-traveler-jwt-33');
    return const UserModel(id: '33', fullName: 'Kasun Perera',
      email: 'kasun@ceylongo.com', role: 'traveler');
  }
}

Map<String, dynamic> _bookingJson({
  int id = 801,
  String status = 'confirmed',
  String? reason,
}) {
  return {
    'id': id,
    'activity_slot_id': 41,
    'user_id': 33,
    'participants': 2,
    'total_price': 6000.0,
    'currency': 'LKR',
    'payment_method': 'pay_at_location',
    'payment_status': 'unpaid',
    'booking_status': status,
    'cancellation_reason': reason,
    'cancelled_at': reason != null ? '2026-11-28T10:00:00Z' : null,
    'created_at': '2026-11-28T09:00:00Z',
    'updated_at': '2026-11-28T09:00:00Z',
  };
}

void main() {
  group('Activity Category Blocker & Slots Tests', () {
    testWidgets(
      'ActivitiesCategoryScreen loads live activity discovery and gates My Activity Bookings for guests',
      (WidgetTester tester) async {
        final storage = _MemoryStorage();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ActivitiesCategoryScreen(
              apiClient: ApiClient(
                client: MockClient((request) async {
                  expect(request.url.path, '/api/v1/activities');
                  return http.Response(
                    '{"items":[{"id":15,"title":"Ella Zip Line"}]}',
                    200,
                  );
                }),
              ),
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ella Zip Line'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('activities_open_my_bookings_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ActivityBookingScreen loads public slots without JWT, retries on error, gates guests without auto-submit, and submits on explicit confirm',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int slotCalls = 0;
        int bookingPostCalls = 0;
        Map<String, dynamic>? capturedPayload;
        final storage = _MemoryStorage();

        final service = ActivityApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/activities/15/availability') {
              expect(req.headers.containsKey('Authorization'), isFalse);
              slotCalls++;
              if (slotCalls == 1) {
                return http.Response(
                  jsonEncode({'detail': 'Temporary outage'}),
                  500,
                );
              }
              return http.Response(
                jsonEncode([
                  {
                    'id': 41,
                    'activity_id': 15,
                    'starts_at': '2026-12-20T08:00:00Z',
                    'ends_at': '2026-12-20T11:00:00Z',
                    'capacity': 10,
                    'reserved_count': 4,
                    'available_places': 6,
                    'is_available': true,
                  },
                  {
                    'id': 42,
                    'activity_id': 15,
                    'starts_at': '2026-12-21T08:00:00Z',
                    'ends_at': '2026-12-21T11:00:00Z',
                    'capacity': 8,
                    'reserved_count': 8,
                    'available_places': 0,
                    'is_available': false,
                  },
                ]),
                200,
              );
            }
            if (req.url.path == '/api/v1/bookings' && req.method == 'POST') {
              bookingPostCalls++;
              expect(
                req.headers['Authorization'],
                'Bearer real-traveler-jwt-33',
              );
              capturedPayload = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(jsonEncode(_bookingJson()), 201);
            }
            if (req.url.path == '/api/v1/payments/at-location') {
              return http.Response(
                jsonEncode({'status': 'unpaid', 'method': 'at_location'}),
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
            home: ActivityBookingScreen(
              activityId: 15,
              activityTitle: 'Ella Rock Hike',
              activityService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Retry after 500
        expect(
          find.byKey(const Key('activity_slots_retry_btn')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('activity_slots_retry_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('activity_slot_card_41')), findsOneWidget);
        expect(find.text('6 of 10 spots left'), findsOneWidget);
        expect(find.text('Full / Unavailable'), findsOneWidget);

        // Increase participants to 2
        await tester.tap(find.byKey(const Key('activity_part_inc_btn')));
        await tester.pumpAndSettle();
        expect(find.text('2'), findsOneWidget);

        // Guest taps Confirm -> TravelerAuthGate
        await tester.ensureVisible(
          find.byKey(const Key('activity_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('activity_confirm_booking_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );

        // Cancel preserves state
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();
        expect(bookingPostCalls, 0);
        expect(find.text('2'), findsOneWidget);

        // Sign In -> returns without auto-submit
        await tester.tap(find.byKey(const Key('activity_confirm_booking_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('auth_gate_login_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mock_login_complete_btn')));
        await tester.pumpAndSettle();
        expect(bookingPostCalls, 0);

        // Explicit confirm submits booking
        await tester.ensureVisible(
          find.byKey(const Key('activity_confirm_booking_btn')),
        );
        await tester.tap(find.byKey(const Key('activity_confirm_booking_btn')));
        await tester.pumpAndSettle();

        expect(bookingPostCalls, 1);
        expect(capturedPayload?['slot_id'], 41);
        expect(capturedPayload?['quantity'], 2);
        expect(find.text('Activity Booking Confirmed'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ActivityApiService Auth, History & Cancellation Tests', () {
    test('ActivityApiService rejects missing, demo, and Provider tokens before HTTP call', () async {
      int httpCalls = 0;
      final storage = _MemoryStorage();
      final service = ActivityApiService(
        storageService: storage,
        client: MockClient((_) async {
          httpCalls++;
          return http.Response('[]', 200);
        }),
      );

      await expectLater(
        service.getMyBookings(),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      storage.token = 'demo-traveler-token';
      await expectLater(
        service.getMyBookings(),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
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
          const ActivityBookingCreatePayload(
            activitySlotId: 41,
            participants: 1,
          ),
        ),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 403)),
      );
      expect(httpCalls, 0);
    });

    testWidgets(
      'ActivityBookingHistoryScreen loads GET /me and cancels with min 5-char reason',
      (WidgetTester tester) async {
        String currentStatus = 'confirmed';
        String? capturedReason;
        final storage = _MemoryStorage()
          ..token = 'real-traveler-jwt-33'
          ..user = const UserModel(
            id: '33',
            fullName: 'Kasun Perera',
            email: 'kasun@ceylongo.com',
            role: 'traveler',
          );

        final service = ActivityApiService(
          storageService: storage,
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/bookings/my') {
              return http.Response(
                jsonEncode([_bookingJson(id: 801, status: currentStatus)]),
                200,
              );
            }
            if (req.url.path == '/api/v1/bookings/801/status' &&
                req.method == 'PATCH') {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              capturedReason = body['reason']?.toString();
              currentStatus = 'cancelled';
              return http.Response(
                jsonEncode(
                  _bookingJson(
                    id: 801,
                    status: 'cancelled',
                    reason: capturedReason,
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
            home: ActivityBookingHistoryScreen(
              activityService: service,
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('activity_booking_card_801')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('cancel_activity_booking_btn_801')),
        );
        await tester.pumpAndSettle();

        // Short reason rejected
        await tester.enterText(
          find.byKey(const Key('cancel_activity_reason_field')),
          'no',
        );
        await tester.tap(
          find.byKey(const Key('confirm_cancel_activity_booking_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Please enter at least 5 characters.'),
          findsOneWidget,
        );

        // Valid reason (>= 5 chars)
        await tester.enterText(
          find.byKey(const Key('cancel_activity_reason_field')),
          'Schedule changed',
        );
        await tester.tap(
          find.byKey(const Key('confirm_cancel_activity_booking_btn')),
        );
        await tester.pumpAndSettle();

        expect(capturedReason, 'Schedule changed');
        expect(find.text('CANCELLED'), findsOneWidget);
      },
    );

    testWidgets('Authenticated Profile opens My Activity Bookings', (
      WidgetTester tester,
    ) async {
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
            '/activity/bookings': (_) =>
                const Scaffold(body: Text('Activity Bookings Screen')),
          },
          home: ProfileScreen(
            authService: _StubAuthService(),
            storageService: storage,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tile = find.byKey(const Key('menu_activity_bookings'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Activity Bookings Screen'), findsOneWidget);
    });
  });
}
