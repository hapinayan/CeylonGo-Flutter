import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/tour_guide_models.dart';
import '../services/tour_guide_api_service.dart';

class TourGuideBookingHistoryScreen extends StatefulWidget {
  final TourGuideApiService? guideService;
  final SecureStorageService? storageService;

  const TourGuideBookingHistoryScreen({
    super.key,
    this.guideService,
    this.storageService,
  });

  @override
  State<TourGuideBookingHistoryScreen> createState() =>
      _TourGuideBookingHistoryScreenState();
}

class _TourGuideBookingHistoryScreenState
    extends State<TourGuideBookingHistoryScreen> {
  late final SecureStorageService _storageService;
  late final TourGuideApiService _service;

  List<TourGuideBookingModel> _bookings = [];
  String _selectedBucket = 'all';
  bool _loading = true;
  String? _error;

  static const _buckets = [
    ('all', 'All'),
    ('upcoming', 'Upcoming'),
    ('past', 'Past'),
    ('cancelled', 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.guideService ??
        TourGuideApiService(storageService: _storageService);
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.getMyBookings(bucket: _selectedBucket);
      if (!mounted) return;
      setState(() {
        _bookings = result.items;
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
        _error = 'Could not load your tour guide bookings.';
        _loading = false;
      });
    }
  }

  Future<void> _confirmCancel(TourGuideBookingModel booking) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelGuideBookingDialog(
        guideName: booking.guideDisplayName,
        bookingDate: booking.bookingDate,
      ),
    );

    if (reason == null || !mounted) return;

    try {
      await _service.cancelBooking(booking.id, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tour guide booking cancelled.'),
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
          'My Tour Guide Bookings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _buckets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final item = _buckets[idx];
                return ChoiceChip(
                  label: Text(item.$2),
                  selected: _selectedBucket == item.$1,
                  onSelected: (_) {
                    setState(() => _selectedBucket = item.$1);
                    _loadBookings();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child:
                        CircularProgressIndicator(color: AppTheme.primaryNavy),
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
                              'No tour guide bookings found.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _bookings.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, idx) {
                              final b = _bookings[idx];
                              return Container(
                                key: Key('guide_booking_card_${b.id}'),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border:
                                      Border.all(color: AppTheme.borderSlate),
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
                                            b.guideDisplayName.isNotEmpty
                                                ? b.guideDisplayName
                                                : b.guideBusinessName,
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
                                            b.bookingStatus.toUpperCase(),
                                            style:
                                                const TextStyle(fontSize: 11),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (b.bookingReference != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Ref: ${b.bookingReference}',
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                      'Date: ${b.bookingDate} • ${b.numberOfPeople} traveler(s)',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Total: ${b.currency} ${b.totalPrice.toStringAsFixed(2)} • ${b.paymentMethod.replaceAll('_', ' ')} (${b.paymentStatus})',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                    if (b.canCancel) ...[
                                      const SizedBox(height: 10),
                                      OutlinedButton(
                                        key: Key(
                                          'cancel_guide_booking_btn_${b.id}',
                                        ),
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
        ],
      ),
    );
  }
}

class _CancelGuideBookingDialog extends StatefulWidget {
  final String guideName;
  final String bookingDate;

  const _CancelGuideBookingDialog({
    required this.guideName,
    required this.bookingDate,
  });

  @override
  State<_CancelGuideBookingDialog> createState() =>
      _CancelGuideBookingDialogState();
}

class _CancelGuideBookingDialogState extends State<_CancelGuideBookingDialog> {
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
      title: const Text('Cancel Tour Guide Booking?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cancel your booking with ${widget.guideName} on ${widget.bookingDate}?',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('cancel_guide_reason_field'),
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
          key: const Key('confirm_cancel_guide_booking_btn'),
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
