import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/homestay_models.dart';
import '../services/homestay_api_service.dart';

/// Authenticated Traveler Homestay Booking History Screen
/// Backed by `GET /api/v1/bookings/me` and `POST /api/v1/bookings/{id}/cancel`.
class HomestayBookingHistoryScreen extends StatefulWidget {
  final HomestayApiService? homestayService;
  final SecureStorageService? storageService;

  const HomestayBookingHistoryScreen({
    super.key,
    this.homestayService,
    this.storageService,
  });

  @override
  State<HomestayBookingHistoryScreen> createState() =>
      _HomestayBookingHistoryScreenState();
}

class _HomestayBookingHistoryScreenState
    extends State<HomestayBookingHistoryScreen> {
  late final SecureStorageService _storageService;
  late final HomestayApiService _service;

  bool _isLoading = true;
  bool _requiresAuth = false;
  String? _errorMessage;
  List<HomestayBookingModel> _bookings = const [];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.homestayService ??
        HomestayApiService(storageService: _storageService);
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _requiresAuth = false;
    });

    final isAuthed =
        await TravelerAuthGate.isAuthenticatedTraveler(_storageService);
    if (!isAuthed) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _requiresAuth = true;
      });
      return;
    }

    try {
      final list = await _service.getMyBookings();
      if (!mounted) return;
      setState(() {
        _bookings = list;
        _isLoading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (e.statusCode == 401 || e.statusCode == 403) {
          _requiresAuth = true;
        } else {
          _errorMessage = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load your homestay bookings.';
      });
    }
  }

  Future<void> _confirmAndCancel(HomestayBookingModel booking) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Homestay Booking'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Cancel booking #${booking.id} (${booking.checkIn} → ${booking.checkOut})?',
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('homestay_cancel_reason_field'),
              controller: reasonController,
              decoration: const InputDecoration(
                hintText: 'Optional cancellation reason',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            key: const Key('confirm_cancel_homestay_booking_btn'),
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Cancel'),
          ),
        ],
      ),
    );

    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed != true || !mounted) return;

    try {
      final updated = await _service.cancelBooking(
        booking.id,
        reason: reason.isEmpty ? null : reason,
      );
      if (!mounted) return;
      setState(() {
        _bookings = _bookings
            .map((b) => b.id == updated.id ? updated : b)
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Booking #${updated.id} cancelled.'),
          backgroundColor: AppTheme.primaryNavy,
        ),
      );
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
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'My Homestay Bookings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryNavy),
            )
          : _requiresAuth
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          size: 48,
                          color: AppTheme.primaryNavy,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Sign in with a Traveler account to view your homestay bookings.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () async {
                            final ok = await TravelerAuthGate.requireLogin(
                              context,
                              actionDescription: 'view your homestay bookings',
                              storageService: _storageService,
                            );
                            if (ok && mounted) {
                              await _loadBookings();
                            }
                          },
                          child: const Text('Sign In'),
                        ),
                      ],
                    ),
                  ),
                )
              : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_errorMessage!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            ElevatedButton(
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
                            'No homestay bookings found yet.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _bookings.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final b = _bookings[index];
                            return Container(
                              key: Key('homestay_booking_card_${b.id}'),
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
                                          b.homestayName ??
                                              'Homestay #${b.homestayId}',
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.primaryNavy,
                                          ),
                                        ),
                                      ),
                                      Chip(label: Text(b.statusLabel)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Ref #${b.id} • ${b.checkIn} → ${b.checkOut} • ${b.guests} guest(s)',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Total: ${b.currency} ${b.totalPrice.toStringAsFixed(0)} (${b.paymentMethod})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryNavy,
                                    ),
                                  ),
                                  if (b.isCancellable) ...[
                                    const SizedBox(height: 10),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton(
                                        key: Key(
                                          'cancel_homestay_booking_${b.id}',
                                        ),
                                        onPressed: () => _confirmAndCancel(b),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppTheme.errorRed,
                                          side: const BorderSide(
                                            color: AppTheme.errorRed,
                                          ),
                                        ),
                                        child: const Text('Cancel Booking'),
                                      ),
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
