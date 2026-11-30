import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/services/api_client.dart';
import '../../activities/screens/activity_booking_screen.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/traveler_auth_gate.dart';

class ActivitiesCategoryScreen extends StatefulWidget {
  final SecureStorageService? storageService;
  final ApiClient? apiClient;

  const ActivitiesCategoryScreen({
    super.key,
    this.storageService,
    this.apiClient,
  });

  @override
  State<ActivitiesCategoryScreen> createState() =>
      _ActivitiesCategoryScreenState();
}

class _ActivitiesCategoryScreenState extends State<ActivitiesCategoryScreen> {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  late Future<List<Map<String, dynamic>>> _activities = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final result = await _api.get(ApiConstants.activitiesEndpoint, auth: false);
    if (result is! Map<String, dynamic> || result['items'] is! List) {
      throw const FormatException('Invalid activity discovery response.');
    }
    return (result['items'] as List).whereType<Map<String, dynamic>>().toList();
  }

  Future<void> _openMyActivityBookings(BuildContext context) async {
    final storage = widget.storageService ?? SecureStorageService();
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
      body: Column(
        children: [
          TextButton.icon(
            key: const Key('activities_open_my_bookings_btn'),
            onPressed: () => _openMyActivityBookings(context),
            icon: const Icon(Icons.event_note_outlined),
            label: const Text('My Activity Bookings'),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _activities,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () => setState(() => _activities = _load()),
                      child: const Text('Unable to load activities. Retry'),
                    ),
                  );
                }
                final activities = snapshot.data ?? const [];
                if (activities.isEmpty) {
                  return const Center(child: Text('No activities available.'));
                }
                return ListView.builder(
                  itemCount: activities.length,
                  itemBuilder: (context, index) {
                    final activity = activities[index];
                    final title = activity['title']?.toString() ?? 'Activity';
                    final id = activity['id'];
                    return ListTile(
                      title: Text(title),
                      subtitle: Text(
                        '${activity['district'] ?? ''} ? ${activity['currency'] ?? 'LKR'} ${activity['price_per_participant'] ?? ''}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: id is! int
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ActivityBookingScreen(
                                  activityId: id,
                                  activityTitle: title,
                                  storageService: widget.storageService,
                                ),
                              ),
                            ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
