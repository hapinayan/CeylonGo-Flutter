import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../artisan/services/artisan_demo_service.dart';
import '../../auth/models/user_model.dart';
import '../../vehicle_rentals/screens/rental_license_verification_screen.dart';

/// Traveler Account & Security Settings Screen.
/// Accurately distinguishes supported flows (Email Password Reset, Driving
/// License Verification, Secure Logout) from backend-blocked flows
/// (in-app Traveler Change Password and Account Deletion).
class TravelerAccountSettingsScreen extends StatefulWidget {
  final UserModel? initialUser;
  final SecureStorageService? storageService;

  const TravelerAccountSettingsScreen({
    super.key,
    this.initialUser,
    this.storageService,
  });

  @override
  State<TravelerAccountSettingsScreen> createState() =>
      _TravelerAccountSettingsScreenState();
}

class _TravelerAccountSettingsScreenState
    extends State<TravelerAccountSettingsScreen> {
  late final SecureStorageService _storageService;
  UserModel? _user;
  bool _isDemo = false;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _user = widget.initialUser;
    _loadSessionState();
  }

  Future<void> _loadSessionState() async {
    final token = await _storageService.getToken();
    final user = _user ?? await _storageService.getUser();
    if (!mounted) return;
    setState(() {
      _user = user;
      _isDemo = token != null && token.trim().startsWith('demo-');
    });
  }

  Future<void> _confirmLogout() async {
    if (_isLoggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out of CeylonGo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('settings_confirm_logout_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    try {
      await _storageService.clear();
    } catch (_) {}
    ArtisanDemoService.isDemoMode = false;
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/role-selection',
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final emailText =
        (_user?.email.trim().isNotEmpty ?? false) ? _user!.email : 'Guest User';
    final sessionLabel = _user == null
        ? 'Guest (Not Signed In)'
        : (_isDemo ? 'Demo Traveler Session' : 'Authenticated Traveler');

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Account & Settings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primarySubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sessionLabel,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  emailText,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Security & Verification',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryNavy,
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            key: const Key('account_reset_password_btn'),
            leading: const Icon(Icons.lock_reset_rounded, color: AppTheme.primaryNavy),
            title: const Text('Reset Password via Email'),
            subtitle: const Text(
              'Uses /api/v1/auth/forgot-password (in-app Traveler change-password endpoint is unavailable)',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.pushNamed(context, '/forgot-password'),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('account_rental_license_btn'),
            leading: const Icon(Icons.badge_outlined, color: AppTheme.primaryNavy),
            title: const Text('Driving License Verification'),
            subtitle: const Text('Check rental eligibility or submit license'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RentalLicenseVerificationScreen(
                    storageService: _storageService,
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1),
          const ListTile(
            key: Key('account_delete_unavailable_tile'),
            leading: Icon(Icons.delete_outline_rounded, color: AppTheme.textSecondary),
            title: Text('Account Deletion'),
            subtitle: Text(
              'Self-service account deletion is not supported by the current backend API.',
            ),
          ),
          const SizedBox(height: 24),
          if (_user != null)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                key: const Key('settings_logout_btn'),
                onPressed: _isLoggingOut ? null : _confirmLogout,
                icon: const Icon(Icons.logout_rounded, color: AppTheme.errorRed),
                label: const Text(
                  'Log Out',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.bold,
                    color: AppTheme.errorRed,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppTheme.errorRed.withAlpha(90)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

