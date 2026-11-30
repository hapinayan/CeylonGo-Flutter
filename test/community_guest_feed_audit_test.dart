import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/community/screens/community_feed_screen.dart';
import 'package:ceylongo/features/community/services/community_api_service.dart';

class _GuestMemoryStorage extends SecureStorageService {
  @override
  Future<String?> getToken() async => null;

  @override
  Future<UserModel?> getUser() async => null;
}

void main() {
  group('Community Guest Public Feed Audit Tests', () {
    testWidgets(
      'Guest Community loads public feed without JWT, handles error/retry, and gates protected actions on 360x800',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        int feedCalls = 0;
        final storage = _GuestMemoryStorage();
        final apiService = CommunityApiService(
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/community/feed') {
              expect(req.headers.containsKey('Authorization'), isFalse);
              feedCalls++;
              if (feedCalls == 1) {
                return http.Response(
                  jsonEncode({'detail': 'Temporary outage'}),
                  500,
                );
              }
              return http.Response(
                jsonEncode({
                  'items': [
                    {
                      'id': 101,
                      'author_id': 7,
                      'content': 'Live public Ella sunrise update!',
                      'location_tag': 'Ella',
                      'district': 'Badulla',
                      'hashtags': ['Ella', 'SriLanka'],
                      'likes_count': 4,
                      'comments_count': 1,
                      'is_liked': false,
                      'is_saved': false,
                      'created_at': '2026-11-28T06:00:00Z',
                      'author': {
                        'id': 7,
                        'full_name': 'Nimal Silva',
                        'is_verified_provider': false,
                      },
                      'media': [],
                    },
                  ],
                  'total': 1,
                  'page': 1,
                  'page_size': 20,
                  'has_more': false,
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
            home: CommunityFeedScreen(
              storageService: storage,
              apiService: apiService,
              enablePublicGuestFeed: true,
              showBottomNav: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Error + Retry
        expect(find.byKey(const Key('community_real_error')), findsOneWidget);
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        // Real public post rendered for Guest without demo fallback
        expect(
          find.text('Live public Ella sunrise update!'),
          findsOneWidget,
        );
        expect(find.text('Nimal Silva'), findsOneWidget);
        expect(find.text('Demo Traveler'), findsNothing);

        // Following tab requires Traveler login
        await tester.tap(find.byKey(const Key('tab_following')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('traveler_auth_gate_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('auth_gate_cancel_btn')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

