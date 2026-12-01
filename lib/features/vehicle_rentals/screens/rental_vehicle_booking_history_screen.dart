import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/rental_vehicle_models.dart';
import '../services/rental_vehicle_api_service.dart';

class RentalVehicleBookingHistoryScreen extends StatefulWidget {
  final RentalVehicleApiService? rentalService;
  final SecureStorageService? storageService;

  const RentalVehicleBookingHistoryScreen({
    super.key,
    this.rentalService,
    this.storageService,
  });

  @override
  State<RentalVehicleBookingHistoryScreen> createState() =>
      _RentalVehicleBookingHistoryScreenState();
}

class _RentalVehicleBookingHistoryScreenState
    extends State<RentalVehicleBookingHistoryScreen> {
  late final SecureStorageService _storageService;
  late final RentalVehicleApiService _service;

  List<RentalBookingHistoryItemModel> _bookings = [];
  String _selectedFilter = 'all';
  bool _loading = true;
  String? _error;

  static const _filters = [
    ('all', 'All'),
    ('upcoming', 'Upcoming'),
    ('active', 'Active'),
    ('past', 'Past'),
    ('cancelled', 'Cancelled'),
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.rentalService ??
        RentalVehicleApiService(storageService: _storageService);
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.getMyBookings(statusFilter: _selectedFilter);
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
        _error = 'Could not load your vehicle rental bookings.';
        _loading = false;
      });
    }
  }

  Future<void> _confirmCancel(RentalBookingHistoryItemModel booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Rental Booking?'),
        content: Text(
          'Cancel your rental booking for ${booking.vehicleName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Booking'),
          ),
          ElevatedButton(
            key: const Key('confirm_cancel_rental_booking_btn'),
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _service.cancelBooking(booking.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vehicle rental booking cancelled.'),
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
          'My Vehicle Rental Bookings',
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
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final item = _filters[idx];
                return ChoiceChip(
                  label: Text(item.$2),
                  selected: _selectedFilter == item.$1,
                  onSelected: (_) {
                    setState(() => _selectedFilter = item.$1);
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
                              'No vehicle rental bookings found.',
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
                                key: Key('rental_booking_card_${b.id}'),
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
                                            b.vehicleName,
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
                                            b.status.toUpperCase(),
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
                                          'cancel_rental_booking_btn_${b.id}',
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
