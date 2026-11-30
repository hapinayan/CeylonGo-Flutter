import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/eco_experience_models.dart';
import '../services/eco_tourism_api_service.dart';

class EcoBookingHistoryScreen extends StatefulWidget {
  final EcoTourismApiService? ecoService;
  final SecureStorageService? storageService;

  const EcoBookingHistoryScreen({
    super.key,
    this.ecoService,
    this.storageService,
  });

  @override
  State<EcoBookingHistoryScreen> createState() =>
      _EcoBookingHistoryScreenState();
}

class _EcoBookingHistoryScreenState extends State<EcoBookingHistoryScreen> {
  late final SecureStorageService _storageService;
  late final EcoTourismApiService _service;

  List<EcoReservationModel> _reservations = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.ecoService ??
        EcoTourismApiService(storageService: _storageService);
    _loadReservations();
  }

  Future<void> _loadReservations() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.getMyReservations();
      if (!mounted) return;
      setState(() {
        _reservations = result;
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
        _error = 'Could not load your eco-tourism bookings.';
        _loading = false;
      });
    }
  }

  Future<void> _confirmCancel(EcoReservationModel reservation) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) =>
          _CancelEcoReservationDialog(reference: reservation.reference),
    );
    if (reason == null || !mounted) return;

    try {
      await _service.cancelReservation(
        reservation.id,
        reason: reason.isEmpty ? null : reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Eco reservation cancelled.'),
          backgroundColor: AppTheme.primaryNavy,
        ),
      );
      await _loadReservations();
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
          'My Eco Bookings',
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
                          key: const Key('eco_bookings_retry_btn'),
                          onPressed: _loadReservations,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _reservations.isEmpty
                  ? const Center(
                      child: Text(
                        'No eco-tourism bookings found.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _reservations.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final r = _reservations[idx];
                        return Container(
                          key: Key('eco_booking_card_${r.id}'),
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
                                  Expanded(
                                    child: Text(
                                      r.reference,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                  ),
                                  Chip(
                                    label: Text(
                                      r.status.toUpperCase(),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Slot #${r.slotId} • ${r.participants} participant(s)',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Total: ${r.currency} ${r.total.toStringAsFixed(2)} • ${r.paymentMethod.replaceAll('_', ' ')} (${r.paymentStatus})',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              if (r.canCancel) ...[
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  key: Key('cancel_eco_booking_btn_${r.id}'),
                                  onPressed: () => _confirmCancel(r),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.errorRed,
                                    side: const BorderSide(
                                      color: AppTheme.errorRed,
                                    ),
                                  ),
                                  child: const Text('Cancel Reservation'),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}

class _CancelEcoReservationDialog extends StatefulWidget {
  final String reference;

  const _CancelEcoReservationDialog({required this.reference});

  @override
  State<_CancelEcoReservationDialog> createState() =>
      _CancelEcoReservationDialogState();
}

class _CancelEcoReservationDialogState
    extends State<_CancelEcoReservationDialog> {
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Cancel ${widget.reference}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to cancel this eco reservation?'),
            const SizedBox(height: 12),
            TextField(
              key: const Key('cancel_eco_reason_field'),
              controller: _reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                border: OutlineInputBorder(),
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
          key: const Key('confirm_cancel_eco_booking_btn'),
          onPressed: () => Navigator.pop(context, _reasonController.text.trim()),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.errorRed,
            foregroundColor: Colors.white,
          ),
          child: const Text('Cancel Reservation'),
        ),
      ],
    );
  }
}
