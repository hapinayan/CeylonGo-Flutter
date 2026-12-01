import 'dart:convert';

import 'package:ceylongo/features/vendor/services/provider_api_service.dart';
import 'package:ceylongo/features/vendor/services/real_earnings_api_service.dart';
import 'package:ceylongo/core/utils/uuid_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'provider dashboard, booking reads and decisions use the MVP contract',
    () async {
      final api = ProviderApiService(
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer provider-token');
          switch (request.url.path) {
            case '/api/v1/provider/dashboard':
              return http.Response(
                jsonEncode({
                  'total_services': 5,
                  'published_services': 3,
                  'total_bookings': 2,
                  'pending_bookings': 1,
                  'confirmed_bookings': 1,
                  'wallet_balance': '1200.00',
                  'recent_bookings': [
                    {'id': 9, 'status': 'pending', 'total_amount': '500.00'},
                  ],
                }),
                200,
              );
            case '/api/v1/provider/bookings':
              expect(request.url.queryParameters, {
                'limit': '20',
                'offset': '0',
                'status': 'pending',
              });
              return http.Response(
                jsonEncode([
                  {
                    'id': 9,
                    'listing_id': 2,
                    'status': 'pending',
                    'total_amount': '500.00',
                    'payments': [
                      {'status': 'unpaid', 'method': 'at_location'},
                    ],
                  },
                ]),
                200,
              );
            case '/api/v1/bookings/9/status':
              expect(request.method, 'PATCH');
              expect(jsonDecode(request.body), {'to_status': 'confirmed'});
              return http.Response('{}', 200);
          }
          fail('Unexpected request: ${request.method} ${request.url}');
        }),
      );
      final dashboard = await api.getDashboard('provider-token');
      expect(dashboard.listings.active, 3);
      expect(dashboard.bookings.confirmed, 1);
      expect(dashboard.walletBalance, 1200);
      final page = await api.getProviderBookings(
        'provider-token',
        state: 'pending',
      );
      expect(page.items.single.actions, contains('accept'));
      expect(page.items.single.totalPrice, 500);
      await api.performBookingAction(
        'provider-token',
        bookingId: 9,
        action: 'accept',
      );
    },
  );

  test(
    'listing availability retains slot identity and capacity when closing',
    () async {
      final api = ProviderApiService(
        client: MockClient((request) async {
          if (request.method == 'GET') {
            expect(
              request.url.path,
              '/api/v1/provider/listings/4/availability',
            );
            return http.Response(
              jsonEncode([
                {
                  'id': 13,
                  'listing_id': 4,
                  'unit_id': 5,
                  'capacity': 6,
                  'starts_at': '2027-01-01T09:00:00',
                  'ends_at': '2027-01-01T11:00:00',
                  'is_open': true,
                },
              ]),
              200,
            );
          }
          expect(request.method, 'PUT');
          expect(
            request.url.path,
            '/api/v1/provider/listings/4/availability/13',
          );
          expect(jsonDecode(request.body), {
            'unit_id': 5,
            'capacity': 6,
            'starts_at': '2027-01-01T09:00:00',
            'ends_at': '2027-01-01T11:00:00',
            'is_open': false,
          });
          return http.Response('{}', 200);
        }),
      );
      final slots = await api.getListingAvailability('provider-token', 4);
      await api.updateListingSlot('provider-token', 4, slots.single, false);
    },
  );

  test(
    'wallet top-up uses a canonical request key and simulated outcome',
    () async {
      final key = UuidGenerator.v4();
      final api = RealEarningsApiService(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/provider/wallet/top-up');
          expect(request.method, 'POST');
          expect(request.headers['Authorization'], 'Bearer provider-token');
          expect(jsonDecode(request.body), {
            'request_key': key,
            'amount': '20.50',
            'simulate_outcome': 'success',
          });
          return http.Response('{"success":true}', 200);
        }),
      );
      expect(
        key,
        matches(
          RegExp(
            r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
          ),
        ),
      );
      await api.simulateTopUp('provider-token', '20.50', key);
    },
  );
}
