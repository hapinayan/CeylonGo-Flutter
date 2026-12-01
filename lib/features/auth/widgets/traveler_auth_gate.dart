import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';

/// Shared authentication gate for Traveler-only protected actions
/// (booking/reservation submission, community posting, and profile editing).
///
/// Guest Travelers can browse public content freely; this gate prompts for
/// Login / Create Account only when a protected action is requested.
class TravelerAuthGate {
  const TravelerAuthGate._();

  /// Returns true only when a non-demo Traveler token is stored and the
  /// cached user (if any) is not a Vendor/Provider or Admin account.
  static Future<bool> isAuthenticatedTraveler(
    SecureStorageService storage,
  ) async {
    try {
      final token = await storage.getToken();
      if (token == null || token.trim().isEmpty) return false;
      if (token.startsWith('demo-')) return false;

      String? role;
      try {
        final user = await storage.getUser();
        role = user?.role.trim().toLowerCase();
      } catch (_) {}
      if (role == 'provider' || role == 'vendor' || role == 'admin') {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Ensures the user has an authenticated Traveler session before proceeding
  /// with [actionDescription]. Returns true only if authenticated.
  static Future<bool> requireLogin(
    BuildContext context, {
    required String actionDescription,
    SecureStorageService? storageService,
  }) async {
    final storage = storageService ?? SecureStorageService();
    if (await isAuthenticatedTraveler(storage)) {
      return true;
    }
    if (!context.mounted) return false;

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('traveler_auth_gate_dialog'),
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Login Required',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
        content: Text(
          'Please sign in or create a CeylonGo traveler account to $actionDescription.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            key: const Key('auth_gate_cancel_btn'),
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Continue Exploring'),
          ),
          OutlinedButton(
            key: const Key('auth_gate_register_btn'),
            onPressed: () => Navigator.pop(ctx, 'register'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.primaryNavy,
              side: const BorderSide(color: AppTheme.primaryNavy),
            ),
            child: const Text('Create Account'),
          ),
          ElevatedButton(
            key: const Key('auth_gate_login_btn'),
            onPressed: () => Navigator.pop(ctx, 'login'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryNavy,
              foregroundColor: AppTheme.backgroundWhite,
            ),
            child: const Text('Sign In'),
          ),
        ],
      ),
    );

    if (!context.mounted) return false;

    if (choice == 'login') {
      await Navigator.pushNamed(
        context,
        '/login',
        arguments: {'returnToCaller': true},
      );
      return isAuthenticatedTraveler(storage);
    }

    if (choice == 'register') {
      await Navigator.pushNamed(
        context,
        '/register',
        arguments: {'returnToCaller': true},
      );
      return isAuthenticatedTraveler(storage);
    }

    return false;
  }
}
