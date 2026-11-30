import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/traveler_auth_gate.dart';

/// Activities Category Screen.
///
/// Honest backend-contract status:
/// `CeylonGo-Backend` currently exposes public activity slots
/// (`GET /api/v1/activities/{activity_id}/slots`) and authenticated traveler
/// bookings (`POST /api/v1/activity-bookings`, `GET /api/v1/activity-bookings/me`,
/// `POST /api/v1/activity-bookings/{booking_id}/cancel`), but does NOT yet expose
/// public activity discovery (`GET /api/v1/activities`) or activity detail
/// (`GET /api/v1/activities/{activity_id}`) endpoints.
class ActivitiesCategoryScreen extends StatelessWidget {
  final SecureStorageService? storageService;

  const ActivitiesCategoryScreen({super.key, this.storageService});

  Future<void> _openMyActivityBookings(BuildContext context) async {
    final storage = storageService ?? SecureStorageService();
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: 'view your activity bookings',
      storageService: storage,
    );
    if (!context.mounted || !authed) return;
    Navigator.pushNamed(context, '/activity/bookings');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        leading: IconButton(
          key: const Key('category_back_btn'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppTheme.primaryNavy,
            size: 24,
          ),
        ),
        title: const Text(
          'Activities',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppTheme.primarySubtle,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.terrain_rounded,
                  size: 38,
                  color: AppTheme.primaryNavy,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Public Activity Discovery Pending Backend API',
                key: Key('activities_backend_blocker_title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryNavy,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Live public activity listings (GET /api/v1/activities) and activity details are not yet available in the backend API. '
                'You can still view or cancel your existing activity bookings.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                key: const Key('activities_open_my_bookings_btn'),
                onPressed: () => _openMyActivityBookings(context),
                icon: const Icon(Icons.event_note_outlined),
                label: const Text('My Activity Bookings'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryNavy,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(220, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
