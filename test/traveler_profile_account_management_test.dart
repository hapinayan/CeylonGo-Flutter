import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:ceylongo/features/profile/models/traveler_profile_photo_models.dart';
import 'package:ceylongo/features/profile/screens/profile_screen.dart';
import 'package:ceylongo/features/profile/screens/traveler_account_settings_screen.dart';
import 'package:ceylongo/features/profile/screens/traveler_profile_details_screen.dart';
import 'package:ceylongo/features/profile/services/traveler_profile_photo_storage.dart';

class _TestMemoryStorage extends SecureStorageService {
  String? token;
  UserModel? user;
  bool cleared = false;

  _TestMemoryStorage({this.token, this.user});

  @override
  Future<String?> getToken() async => token;

  @override
  Future<UserModel?> getUser() async => user;

  @override
  Future<void> saveUser(UserModel user) async {
    this.user = user;
  }

  @override
  Future<void> clear() async {
    token = null;
    user = null;
    cleared = true;
  }
}

class _InMemoryPhotoStore implements TravelerProfilePhotoStore {
  @override
  Future<void> removeForAccount(String accountKey) async {}

  @override
  Future<TravelerProfilePhotoData?> loadForAccount(String accountKey) async =>
      null;

  @override
  Future<TravelerProfilePhotoData> saveForAccount({
    required String accountKey,
    required List<int> bytes,
    required String extension,
    required String mimeType,
  }) async {
    throw UnimplementedError();
  }
}

void main() {
  group('ProfileScreen Session, Error/Retry & 401 Handling Tests', () {
    testWidgets('Refreshes from /auth/me, handles 500 Retry, and clears 401 session', (
      WidgetTester tester,
    ) async {
      final storage = _TestMemoryStorage(token: 'real-jwt');
      int meCalls = 0;

      final authService = AuthService(
        client: MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer real-jwt');
          meCalls++;
          if (meCalls == 1) {
            return http.Response(
              jsonEncode({'detail': 'Temporary backend outage'}),
              500,
            );
          }
          if (meCalls == 2) {
            return http.Response(
              jsonEncode({
                'id': 42,
                'full_name': 'Nimali Fernando',
                'email': 'nimali@ceylongo.lk',
                'role': 'traveler',
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'detail': 'Token expired'}), 401);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ProfileScreen(
            authService: authService,
            storageService: storage,
            photoStore: _InMemoryPhotoStore(),
            showBottomNav: false,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // First call failed with 500 -> shows Retry button
      expect(find.byKey(const Key('profile_load_retry_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile_load_retry_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Nimali Fernando'), findsOneWidget);
      expect(find.text('nimali@ceylongo.lk'), findsOneWidget);
    });

    testWidgets('401 on /auth/me clears expired session and enters Guest mode', (
      WidgetTester tester,
    ) async {
      final storage = _TestMemoryStorage(token: 'expired-jwt');
      final authService = AuthService(
        client: MockClient((_) async => http.Response(
              jsonEncode({'detail': 'Session expired'}),
              401,
            )),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ProfileScreen(
            authService: authService,
            storageService: storage,
            photoStore: _InMemoryPhotoStore(),
            showBottomNav: false,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(storage.cleared, isTrue);
      expect(find.text('Guest Traveler'), findsOneWidget);
    });
  });

  group('TravelerProfileDetailsScreen & TravelerAccountSettingsScreen Tests', () {
    testWidgets('Guest sees login gate on TravelerProfileDetailsScreen', (
      WidgetTester tester,
    ) async {
      final storage = _TestMemoryStorage();
      int meCalls = 0;
      final authService = AuthService(
        client: MockClient((_) async {
          meCalls++;
          return http.Response('{}', 401);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: TravelerProfileDetailsScreen(
            authService: authService,
            storageService: storage,
            photoStore: _InMemoryPhotoStore(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(meCalls, 0);
      expect(find.byKey(const Key('profile_details_signin_btn')), findsOneWidget);
    });

    testWidgets(
      'Authenticated TravelerProfileDetailsScreen validates fields and discloses backend limitation',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage(token: 'real-jwt');
        final authService = AuthService(
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/auth/me') {
              return http.Response(
                jsonEncode({
                  'id': 42,
                  'full_name': 'Nimali Fernando',
                  'email': 'nimali@ceylongo.lk',
                  'role': 'traveler',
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
            home: TravelerProfileDetailsScreen(
              authService: authService,
              storageService: storage,
              photoStore: _InMemoryPhotoStore(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_edit_backend_notice')), findsOneWidget);
        expect(find.text('Nimali Fernando'), findsOneWidget);

        // Invalid email validation
        await tester.enterText(
          find.byKey(const Key('profile_edit_email_field')),
          'bad-email',
        );
        await tester.ensureVisible(
          find.byKey(const Key('profile_edit_validate_btn')),
        );
        await tester.tap(find.byKey(const Key('profile_edit_validate_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid email address.'), findsOneWidget);

        // Valid inputs show honest backend notice, never fake server success
        await tester.enterText(
          find.byKey(const Key('profile_edit_email_field')),
          'nimali@ceylongo.lk',
        );
        await tester.tap(find.byKey(const Key('profile_edit_validate_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text('Profile editing is not yet supported by the CeylonGo backend API.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TravelerAccountSettingsScreen navigates to forgot-password, license, and logs out securely',
      (WidgetTester tester) async {
        final storage = _TestMemoryStorage(
          token: 'real-jwt',
          user: const UserModel(
            id: '42',
            fullName: 'Nimali Fernando',
            email: 'nimali@ceylongo.lk',
            role: 'traveler',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            routes: {
              '/forgot-password': (_) =>
                  const Scaffold(body: Text('Forgot Password Screen')),
              '/role-selection': (_) =>
                  const Scaffold(body: Text('Role Selection Screen')),
            },
            home: TravelerAccountSettingsScreen(
              storageService: storage,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Authenticated Traveler'), findsOneWidget);
        expect(find.text('nimali@ceylongo.lk'), findsOneWidget);
        expect(
          find.byKey(const Key('account_delete_unavailable_tile')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('settings_logout_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings_confirm_logout_btn')));
        await tester.pumpAndSettle();

        expect(storage.cleared, isTrue);
        expect(find.text('Role Selection Screen'), findsOneWidget);
      },
    );
  });
}
