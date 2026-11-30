import '../../../core/utils/uuid_generator.dart';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/homestay_models.dart';
import '../services/homestay_api_service.dart';

/// Homestay Availability Check & Authenticated Booking Form Screen.
/// - Availability & price preview use public FastAPI endpoints.
/// - Booking creation enforces Traveler authentication via [TravelerAuthGate]
///   and never auto-submits after login.
class HomestayBookingScreen extends StatefulWidget {
  final HomestayModel homestay;
  final HomestayApiService? homestayService;
  final SecureStorageService? storageService;

  const HomestayBookingScreen({
    super.key,
    required this.homestay,
    this.homestayService,
    this.storageService,
  });

  @override
  State<HomestayBookingScreen> createState() => _HomestayBookingScreenState();
}

class _HomestayBookingScreenState extends State<HomestayBookingScreen> {
  late final SecureStorageService _storageService;
  late final HomestayApiService _service;

  late DateTime _checkIn;
  late DateTime _checkOut;
  int _guests = 1;
  String _paymentMethod = 'pay_at_location';

  bool _isCheckingAvailability = false;
  HomestayAvailabilityModel? _availability;
  HomestayPricePreviewModel? _pricePreview;
  String? _availabilityError;

  bool _isSubmitting = false;
  String? _requestSelection;
  String? _bookingKey;
  String? _paymentKey;
  String? _submitError;
  HomestayBookingModel? _createdBooking;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service =
        widget.homestayService ??
        HomestayApiService(storageService: _storageService);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _checkIn = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    _checkOut = _checkIn.add(const Duration(days: 2));
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickCheckIn() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _checkIn.isBefore(today) ? today : _checkIn,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _checkIn = picked;
        if (!_checkOut.isAfter(_checkIn)) {
          _checkOut = _checkIn.add(const Duration(days: 1));
        }
        _availability = null;
        _pricePreview = null;
        _availabilityError = null;
      });
    }
  }

  Future<void> _pickCheckOut() async {
    final minOut = _checkIn.add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: _checkOut.isBefore(minOut) ? minOut : _checkOut,
      firstDate: minOut,
      lastDate: minOut.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _checkOut = picked;
        _availability = null;
        _pricePreview = null;
        _availabilityError = null;
      });
    }
  }

  Future<void> _checkAvailabilityAndPrice() async {
    if (_isCheckingAvailability) return;
    if (!_checkOut.isAfter(_checkIn)) {
      setState(() {
        _availabilityError = 'Check-out date must be after check-in date.';
      });
      return;
    }

    setState(() {
      _isCheckingAvailability = true;
      _availabilityError = null;
    });

    final checkInStr = _formatDate(_checkIn);
    final checkOutStr = _formatDate(_checkOut);

    try {
      final avail = await _service.checkAvailability(
        homestayId: widget.homestay.id,
        checkIn: checkInStr,
        checkOut: checkOutStr,
        guests: _guests,
      );
      final preview = await _service.previewPrice(
        homestayId: widget.homestay.id,
        checkIn: checkInStr,
        checkOut: checkOutStr,
        guests: _guests,
      );
      if (!mounted) return;
      setState(() {
        _availability = avail;
        _pricePreview = preview;
        _isCheckingAvailability = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _availabilityError = e.message;
        _isCheckingAvailability = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _availabilityError = 'Unable to verify availability right now.';
        _isCheckingAvailability = false;
      });
    }
  }

  Future<void> _submitBooking() async {
    if (_isSubmitting) return;
    if (!_checkOut.isAfter(_checkIn)) {
      setState(() {
        _submitError = 'Check-out date must be after check-in date.';
      });
      return;
    }
    if (_guests < 1 || _guests > widget.homestay.maxGuests) {
      setState(() {
        _submitError =
            'Guests must be between 1 and ${widget.homestay.maxGuests}.';
      });
      return;
    }

    final wasAuthed = await TravelerAuthGate.isAuthenticatedTraveler(
      _storageService,
    );
    if (!wasAuthed) {
      if (!mounted) return;
      final signedIn = await TravelerAuthGate.requireLogin(
        context,
        actionDescription: 'request a booking for ${widget.homestay.name}',
        storageService: _storageService,
      );
      if (!mounted) return;
      if (signedIn) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Signed in! Review your stay details and tap Confirm Booking Request.',
            ),
            backgroundColor: AppTheme.primaryNavy,
          ),
        );
      }
      return;
    }

    if (!mounted || _isSubmitting) return;
    final selection =
        '${_formatDate(_checkIn)}/${_formatDate(_checkOut)}/$_guests';
    if (_requestSelection != selection) {
      _requestSelection = selection;
      _bookingKey = UuidGenerator.v4();
      _paymentKey = UuidGenerator.v4();
    }
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      final created = await _service.createBooking(
        HomestayBookingCreatePayload(
          homestayId: widget.homestay.id,
          checkIn: _formatDate(_checkIn),
          checkOut: _formatDate(_checkOut),
          guests: _guests,
          paymentMethod: _paymentMethod,
          requestKey: _bookingKey,
          paymentKey: _paymentKey,
        ),
      );
      if (!mounted) return;
      setState(() {
        _createdBooking = created;
        _isSubmitting = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError = e.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Unable to submit booking request.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_createdBooking != null) {
      return _buildSuccessScaffold(_createdBooking!);
    }

    final nights = _checkOut.difference(_checkIn).inDays.clamp(1, 365);

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Request Booking',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.primarySubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.primaryNavy.withAlpha(35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.homestay.name,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.homestay.displayLocation} • LKR ${widget.homestay.pricePerNight.toStringAsFixed(0)} / night',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Dates
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('homestay_checkin_btn'),
                    onPressed: _pickCheckIn,
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: Text('In: ${_formatDate(_checkIn)}'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('homestay_checkout_btn'),
                    onPressed: _pickCheckOut,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: Text('Out: ${_formatDate(_checkOut)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Guests stepper
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderSlate),
              ),
              child: Row(
                children: [
                  const Text(
                    'Guests',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('homestay_guests_minus'),
                    onPressed: _guests > 1
                        ? () => setState(() => _guests--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    '$_guests',
                    key: const Key('homestay_guests_count'),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  IconButton(
                    key: const Key('homestay_guests_plus'),
                    onPressed: _guests < widget.homestay.maxGuests
                        ? () => setState(() => _guests++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Payment method selector
            const Text(
              'Payment Method',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryNavy,
              ),
            ),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'pay_at_location',
                  label: Text('Pay at Location'),
                ),
                ButtonSegment(
                  value: 'online',
                  label: Text('Simulated Online Payment'),
                ),
              ],
              selected: {_paymentMethod},
              onSelectionChanged: (val) {
                setState(() => _paymentMethod = val.first);
              },
            ),
            const SizedBox(height: 14),

            // Check Availability & Price
            OutlinedButton.icon(
              key: const Key('homestay_check_availability_btn'),
              onPressed: _isCheckingAvailability
                  ? null
                  : _checkAvailabilityAndPrice,
              icon: _isCheckingAvailability
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.event_available_outlined),
              label: const Text('Check Availability & Price'),
            ),

            if (_availabilityError != null) ...[
              const SizedBox(height: 10),
              Text(
                _availabilityError!,
                style: const TextStyle(
                  color: AppTheme.errorRed,
                  fontSize: 12.5,
                ),
              ),
            ],

            if (_availability != null) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('homestay_availability_banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _availability!.available
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _availability!.available
                        ? AppTheme.successGreen
                        : AppTheme.errorRed,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _availability!.available
                          ? 'Available for selected dates ($nights night(s))'
                          : 'Not available for selected dates',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.bold,
                        color: _availability!.available
                            ? AppTheme.successGreen
                            : AppTheme.errorRed,
                      ),
                    ),
                    if (_pricePreview != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Total: LKR ${_pricePreview!.finalPrice.toStringAsFixed(0)} (${_pricePreview!.nights} night(s))',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryNavy,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(height: 10),
              const Text(
                'Availability and final rate are verified by the CeylonGo booking service upon check or submission.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],

            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.errorRed),
                ),
                child: Text(
                  _submitError!,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppTheme.errorRed,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                key: const Key('homestay_confirm_booking_btn'),
                onPressed: _isSubmitting || (_availability?.available == false)
                    ? null
                    : _submitBooking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryNavy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Confirm Booking Request',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessScaffold(HomestayBookingModel booking) {
    return Scaffold(
      key: const Key('homestay_booking_success_screen'),
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text('Booking Requested'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 64,
              color: AppTheme.successGreen,
            ),
            const SizedBox(height: 16),
            const Text(
              'Booking Request Submitted',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryNavy,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.primarySubtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Booking Reference: #${booking.id}'),
                  Text('Status: ${booking.statusLabel}'),
                  Text('Dates: ${booking.checkIn} → ${booking.checkOut}'),
                  Text('Guests: ${booking.guests}'),
                  Text(
                    'Total: ${booking.currency} ${booking.totalPrice.toStringAsFixed(0)}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, '/homestay/bookings');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryNavy,
                foregroundColor: Colors.white,
              ),
              child: const Text('View My Homestay Bookings'),
            ),
          ],
        ),
      ),
    );
  }
}
