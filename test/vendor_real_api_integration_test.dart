import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/vendor/screens/vendor_dashboard_screen.dart';
import 'package:ceylongo/features/vendor/screens/vendor_notifications_screen.dart';
import 'package:ceylongo/features/vendor/services/provider_api_service.dart';
import 'package:ceylongo/features/vendor/services/vendor_demo_service.dart';

class _VendorMemoryStorage extends SecureStorageService {
  String? token;

  _VendorMemoryStorage({this.token});

  @override
  Future<String?> getToken() async => token;
}

void main() {
  setUp(() {
    VendorDemoService.instance.resetToDefaults();
  });

  group('ProviderApiService Dashboard & Notifications Unit Tests', () {
    test('getDashboard, getNotifications, markNotificationRead & markAllNotificationsRead', () async {
      final calls = <String>[];
      final service = ProviderApiService(
        client: MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer provider-jwt');
          calls.add('${req.method} ${req.url.path}');
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/provider/dashboard') {
            return http.Response(
              jsonEncode({
                'provider': {
                  'id': 5,
                  'business_name': 'Kandy Hill Villa',
                  'provider_type': 'homestay',
                  'district': 'Kandy',
                },
                'listings': {'total': 12, 'active': 9, 'pending': 3},
                'bookings': {
                  'total': 24,
                  'pending': 3,
                  'confirmed': 15,
                  'completed': 5,
                  'cancelled': 1,
                },
                'recent_bookings': [
                  {
                    'id': 401,
                    'booking_date': '2026-12-05',
                    'customer_name': 'Amaya Perera',
                    'status': 'pending',
                    'total_price': 18500.0,
                    'currency': 'LKR',
                  },
                ],
              }),
              200,
            );
          }
          if (req.method == 'GET' &&
              req.url.path == '/api/v1/providers/me/notifications') {
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 88,
                    'user_id': 5,
                    'title': 'New Booking Request',
                    'message': 'Amaya Perera requested Dec 5 - Dec 7',
                    'notification_type': 'booking',
                    'is_read': false,
                    'created_at': '2026-11-29T08:00:00Z',
                  },
                ],
                'unread_count': 1,
                'total': 1,
                'page': 1,
                'page_size': 20,
                'total_pages': 1,
              }),
              200,
            );
          }
          if (req.method == 'PATCH' &&
              req.url.path == '/api/v1/providers/me/notifications/88/read') {
            return http.Response(
              jsonEncode({
                'id': 88,
                'user_id': 5,
                'title': 'New Booking Request',
                'message': 'Amaya Perera requested Dec 5 - Dec 7',
                'notification_type': 'booking',
                'is_read': true,
                'created_at': '2026-11-29T08:00:00Z',
              }),
              200,
            );
          }
          if (req.method == 'POST' &&
              req.url.path == '/api/v1/providers/me/notifications/read-all') {
            return http.Response(
              jsonEncode({
                'message': 'All notifications marked as read',
                'updated_count': 1,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final dash = await service.getDashboard('provider-jwt');
      expect(dash.businessName, 'Kandy Hill Villa');
      expect(dash.listings.total, 12);
      expect(dash.listings.active, 9);
      expect(dash.bookings.total, 24);
      expect(dash.bookings.pending, 3);
      expect(dash.recentBookings.first.customerName, 'Amaya Perera');

      final notifs = await service.getNotifications('provider-jwt');
      expect(notifs.unreadCount, 1);
      expect(notifs.items.first.isRead, isFalse);

      final readOne = await service.markNotificationRead('provider-jwt', 88);
      expect(readOne.isRead, isTrue);

      await service.markAllNotificationsRead('provider-jwt');
      expect(calls, [
        'GET /api/v1/provider/dashboard',
        'GET /api/v1/providers/me/notifications',
        'PATCH /api/v1/providers/me/notifications/88/read',
        'POST /api/v1/providers/me/notifications/read-all',
      ]);
    });

    test('rejects empty access token with 401 ApiError', () async {
      final service = ProviderApiService(
        client: MockClient(
          (_) async => throw StateError('No network expected'),
        ),
      );
      await expectLater(
        () => service.getDashboard('   '),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );
    });
  });

  group(
    'VendorDashboardScreen & VendorNotificationsScreen Real API Widget Tests',
    () {
      testWidgets(
        'VendorDashboardScreen loads real /dashboard with Retry on 500',
        (WidgetTester tester) async {
          final storage = _VendorMemoryStorage(token: 'real-provider-jwt');
          int calls = 0;
          final service = ProviderApiService(
            client: MockClient((req) async {
              if (req.url.path == '/api/v1/provider/dashboard') {
                calls++;
                if (calls == 1) {
                  return http.Response(
                    jsonEncode({'detail': 'Temporary error'}),
                    500,
                  );
                }
                return http.Response(
                  jsonEncode({
                    'provider': {
                      'id': 5,
                      'business_name': 'Kandy Hill Villa',
                      'provider_type': 'homestay',
                      'district': 'Kandy',
                    },
                    'listings': {'total': 12, 'active': 9, 'pending': 3},
                    'bookings': {'total': 24, 'pending': 3, 'confirmed': 15},
                    'recent_bookings': [
                      {
                        'id': 401,
                        'booking_date': '2026-12-05',
                        'customer_name': 'Amaya Perera',
                        'status': 'pending',
                        'total_price': 18500.0,
                        'currency': 'LKR',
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
              home: VendorDashboardScreen(
                showBottomNav: false,
                providerService: service,
                storageService: storage,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('vendor_dashboard_retry_btn')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('vendor_dashboard_retry_btn')));
          await tester.pumpAndSettle();

          expect(find.text('Welcome, Kandy Hill Villa'), findsOneWidget);
          expect(find.text('12'), findsOneWidget);
          expect(find.text('9'), findsOneWidget);
          expect(find.text('24'), findsOneWidget);
          expect(find.text('3'), findsOneWidget);
          expect(find.text('Amaya Perera'), findsOneWidget);
        },
      );

      testWidgets(
        'VendorNotificationsScreen loads real notifications and marks read',
        (WidgetTester tester) async {
          final storage = _VendorMemoryStorage(token: 'real-provider-jwt');
          int calls = 0;
          final service = ProviderApiService(
            client: MockClient((req) async {
              if (req.method == 'GET' &&
                  req.url.path == '/api/v1/providers/me/notifications') {
                calls++;
                if (calls == 1) {
                  return http.Response(jsonEncode({'detail': 'Outage'}), 500);
                }
                return http.Response(
                  jsonEncode({
                    'items': [
                      {
                        'id': 88,
                        'user_id': 5,
                        'title': 'New Booking Request',
                        'message': 'Amaya Perera requested Dec 5',
                        'notification_type': 'booking',
                        'is_read': false,
                        'created_at': '2026-11-29T08:00:00Z',
                      },
                    ],
                    'unread_count': 1,
                    'total': 1,
                    'page': 1,
                    'page_size': 20,
                    'total_pages': 1,
                  }),
                  200,
                );
              }
              if (req.method == 'PATCH' &&
                  req.url.path ==
                      '/api/v1/providers/me/notifications/88/read') {
                return http.Response(
                  jsonEncode({
                    'id': 88,
                    'user_id': 5,
                    'title': 'New Booking Request',
                    'message': 'Amaya Perera requested Dec 5',
                    'notification_type': 'booking',
                    'is_read': true,
                    'created_at': '2026-11-29T08:00:00Z',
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
              home: VendorNotificationsScreen(
                providerService: service,
                storageService: storage,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('vendor_notif_retry_btn')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('vendor_notif_retry_btn')));
          await tester.pumpAndSettle();

          expect(find.text('New Booking Request'), findsOneWidget);
          expect(find.text('Unread (1)'), findsOneWidget);

          await tester.tap(find.byKey(const Key('mark_read_88')));
          await tester.pumpAndSettle();
          expect(find.text('Unread (0)'), findsOneWidget);
        },
      );
    },
  );
}
