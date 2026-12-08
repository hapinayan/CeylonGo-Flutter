import 'dart:async';
import 'dart:convert';

import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/screens/register_screen.dart';
import 'package:ceylongo/features/auth/screens/verify_email_otp_screen.dart';
import 'package:ceylongo/features/auth/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response reply(int status, Map<String, Object> body, {String? retry}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'retry-after': ?retry},
    );

void main() {
  test('auth errors retain server retry intervals and status', () async {
    final auth = AuthService(
      client: MockClient((request) async {
        return request.url.path.endsWith('/register')
            ? reply(503, {
                'detail': 'Verification email could not be sent',
              }, retry: '60')
            : reply(429, {
                'detail': 'Wait before requesting another verification code',
              }, retry: '18');
      }),
    );
    await expectLater(
      auth.register(
        fullName: 'Fixture Traveler',
        email: 'test@example.test',
        password: 'FixturePassword123',
      ),
      throwsA(
        isA<ApiError>()
            .having((e) => e.statusCode, 'status', 503)
            .having((e) => e.retryAfterSeconds, 'retry', 60),
      ),
    );
    await expectLater(
      auth.resendEmailOtp(
        email: 'test@example.test',
        registrationId: 'fixture',
      ),
      throwsA(
        isA<ApiError>()
            .having((e) => e.statusCode, 'status', 429)
            .having((e) => e.retryAfterSeconds, 'retry', 18),
      ),
    );
  });

  testWidgets(
    'button and repeated keyboard submits share one registration request',
    (tester) async {
      final pending = Completer<http.Response>();
      var sends = 0;
      final auth = AuthService(
        client: MockClient((request) {
          sends++;
          return pending.future;
        }),
      );
      await tester.pumpWidget(
        MaterialApp(home: RegisterScreen(authService: auth)),
      );
      for (final field in {
        'full_name': 'Fixture Traveler',
        'email': 'phase10b@example.com',
        'phone': '771234567',
        'password': 'FixturePassword123!',
        'confirm_password': 'FixturePassword123!',
      }.entries) {
        final finder = find.byKey(Key('register_${field.key}_field'));
        await tester.ensureVisible(finder);
        await tester.enterText(finder, field.value);
      }
      final terms = find.byKey(const Key('register_terms_checkbox'));
      await tester.ensureVisible(terms);
      await tester.tap(terms);
      final submit = find.byKey(const Key('register_submit_button'));
      await tester.ensureVisible(submit);
      final keyboard = tester.widget<TextFormField>(
        find.byKey(const Key('register_confirm_password_field')),
      );
      // Invoke the underlying field action as Android can dispatch it before rebuild.
      final editable = find.descendant(
        of: find.byWidget(keyboard),
        matching: find.byType(EditableText),
      );
      final sendFromKeyboard = tester
          .widget<EditableText>(editable)
          .onSubmitted!;
      tester.widget<ElevatedButton>(submit).onPressed!();
      sendFromKeyboard('');
      await tester.pump();
      expect(sends, 1);
      pending.complete(reply(503, {'detail': 'Mail unavailable'}, retry: '60'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('couldn’t send the verification email'),
        findsOneWidget,
      );
      expect(find.text('phase10b@example.com'), findsOneWidget);
    },
  );

  testWidgets(
    'OTP honors resumed deadlines, resend retry and return navigation',
    (tester) async {
      var now = DateTime.utc(2026, 12, 8);
      var sends = 0;
      Object? success;
      final auth = AuthService(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/verify-email')) {
            return reply(200, {'message': 'Email verified'});
          }
          if (++sends == 1) return reply(429, {'detail': 'Wait'}, retry: '12');
          return reply(202, {
            'email': 'otp-fixture@example.com',
            'registration_id': 'fixture-two',
            'expires_in': 300,
            'resend_after': 60,
          });
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          initialRoute: '/verify',
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings.name == '/verify'
                ? RouteSettings(
                    name: '/verify',
                    arguments: {
                      'returnToCaller': true,
                      'resendDeadline': now.add(const Duration(seconds: 60)),
                      'expiresAt': now.add(const Duration(seconds: 61)),
                    },
                  )
                : settings,
            builder: (_) {
              if (settings.name == '/verify') {
                return VerifyEmailOtpScreen(
                  authService: auth,
                  email: 'otp-fixture@example.com',
                  registrationId: 'fixture-one',
                  now: () => now,
                );
              }
              if (settings.name == '/registration-success') {
                success = settings.arguments;
              }
              return const Scaffold(body: Text('Booking return destination'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final resend = find.byKey(const Key('resend_otp_btn'));
      final verify = find.byKey(const Key('verify_otp_submit_btn'));
      expect(tester.widget<TextButton>(resend).onPressed, isNull);
      now = now.add(const Duration(seconds: 70));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.textContaining('Your code has expired'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(verify).onPressed, isNull);
      tester.widget<TextButton>(resend).onPressed!();
      await tester.pumpAndSettle();
      expect(find.text('Resend code in 12s'), findsOneWidget);
      now = now.add(const Duration(seconds: 13));
      await tester.pump(const Duration(seconds: 1));
      tester.widget<TextButton>(resend).onPressed!();
      await tester.pumpAndSettle();
      expect(find.text('Resend code in 60s'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('verify_otp_field')),
        '123456',
      );
      tester.widget<ElevatedButton>(verify).onPressed!();
      await tester.pumpAndSettle();
      expect((success as Map)['returnToCaller'], isTrue);
    },
  );
}
