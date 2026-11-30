import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/activity_models.dart';
import '../services/activity_api_service.dart';

class ActivityBookingHistoryScreen extends StatefulWidget {
  final ActivityApiService? activityService;
  final SecureStorageService? storageService;

  const ActivityBookingHistoryScreen({
    super.key,
    this.activityService,
    this.storageService,
  });

  @override
  State<ActivityBookingHistoryScreen> createState() =>
      _ActivityBookingHistoryScreenState();
}

class _ActivityBookingHistoryScreenState
    extends State<ActivityBookingHistoryScreen> {
  late final SecureStorageService _storageService;
  late final ActivityApiService _service;

  List<ActivityBookingModel> _bookings = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.activityService ??
        ActivityApiService(storageService: _storageService);
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.getMyBookings();
      if (!mounted) return;
      setState(() {
        _bookings = result;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your activity bookings.';
        _loading = false;
      });
    }
  }

  Future<void> _confirmCancel(ActivityBookingModel booking) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelActivityBookingDialog(bookingId: booking.id),
    );
    if (reason == null || !mounted) return;

    try {
      await _service.cancelBooking(booking.id, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Activity booking cancelled.'),
          backgroundColor: AppTheme.primaryNavy,
        ),
      );
      await _loadBookings();
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'My Activity Bookings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryNavy),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          key: const Key('activity_bookings_retry_btn'),
                          onPressed: _loadBookings,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _bookings.isEmpty
                  ? const Center(
                      child: Text(
                        'No activity bookings found.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadBookings,
                      color: AppTheme.primaryNavy,
                      child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _bookings.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final b = _bookings[idx];
                        return Container(
                          key: Key('activity_booking_card_${b.id}'),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppTheme.borderSlate),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Booking #${b.id} • Slot #${b.activitySlotId}',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryNavy,
                                    ),
                                  ),
                                  Chip(
                                    label: Text(
                                      b.bookingStatus.toUpperCase(),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Participants: ${b.participants} • ${b.currency} ${b.totalPrice.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${b.paymentMethod.replaceAll('_', ' ')} (${b.paymentStatus})',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              if (b.cancellationReason != null &&
                                  b.cancellationReason!.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Cancellation Reason: ${b.cancellationReason}',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: AppTheme.errorRed,
                                  ),
                                ),
                              ],
                              if (b.canCancel) ...[
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  key: Key('cancel_activity_booking_btn_${b.id}'),
                                  onPressed: () => _confirmCancel(b),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.errorRed,
                                    side: const BorderSide(
                                      color: AppTheme.errorRed,
                                    ),
                                  ),
                                  child: const Text('Cancel Booking'),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                    ),
    );
  }
}

class _CancelActivityBookingDialog extends StatefulWidget {
  final int bookingId;

  const _CancelActivityBookingDialog({required this.bookingId});

  @override
  State<_CancelActivityBookingDialog> createState() =>
      _CancelActivityBookingDialogState();
}

class _CancelActivityBookingDialogState
    extends State<_CancelActivityBookingDialog> {
  final TextEditingController _reasonController = TextEditingController();
  String? _dialogError;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Cancel Booking #${widget.bookingId}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cancellations require at least 24 hours notice before the session start time.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('cancel_activity_reason_field'),
              controller: _reasonController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Cancellation reason (min 5 chars)',
                errorText: _dialogError,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep Booking'),
        ),
        ElevatedButton(
          key: const Key('confirm_cancel_activity_booking_btn'),
          onPressed: () {
            final text = _reasonController.text.trim();
            if (text.length < 5) {
              setState(() {
                _dialogError = 'Please enter at least 5 characters.';
              });
              return;
            }
            Navigator.pop(context, text);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.errorRed,
            foregroundColor: Colors.white,
          ),
          child: const Text('Cancel Booking'),
        ),
      ],
    );
  }
}
