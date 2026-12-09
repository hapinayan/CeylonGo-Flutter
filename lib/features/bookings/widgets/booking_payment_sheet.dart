import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../auth/models/api_error.dart';
import '../models/booking_models.dart';
import '../services/booking_payment_service.dart';

/// Academic MVP Booking Payment Selection Screen
/// Supports Simulated Online Payment (success & failure) and Pay at Location
/// with canonical UUID v4 request_key preservation across retries.
class BookingPaymentScreen extends StatefulWidget {
  final BookingRecord booking;
  final String serviceTitle;
  final String summarySubtitle;
  final BookingPaymentService? service;
  final bool fromHistory;
  final bool dateOnly;

  const BookingPaymentScreen({
    super.key,
    required this.booking,
    required this.serviceTitle,
    required this.summarySubtitle,
    this.service,
    this.fromHistory = false,
    this.dateOnly = false,
  });

  @override
  State<BookingPaymentScreen> createState() => _BookingPaymentScreenState();
}

class _BookingPaymentScreenState extends State<BookingPaymentScreen> {
  late final BookingPaymentService _service;
  late BookingRecord _booking;

  // Idempotency state: preserve exact request_key + attempt_no across retries
  // for the same payment intent; generate a new key only for a new intent/attempt.
  String? _pendingRequestKey;
  String?
  _pendingMethod; // 'simulated_success' | 'simulated_failure' | 'at_location'
  int? _pendingAttemptNo;

  bool _isSubmitting = false;
  bool _isRefreshing = false;
  bool _bookingVerified = false;
  String? _errorMessage;
  PaymentRecord? _lastResult;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? BookingPaymentService();
    _booking = widget.booking;
    _lastResult = _booking.latestPayment;
    _refreshBooking();
  }

  Future<void> _refreshBooking({bool preserveError = false}) async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _bookingVerified = false;
      if (!preserveError) _errorMessage = null;
    });
    try {
      final updated = await _service.getBookingDetails(_booking.id);
      if (mounted) {
        setState(() {
          final local = _lastResult;
          _booking =
              local == null ||
                  updated.payments.any(
                    (payment) => payment.attemptNo == local.attemptNo,
                  )
              ? updated
              : updated.withPayment(local);
          final payment = _booking.latestPayment;
          if (payment != null &&
              payment.attemptNo >= (_lastResult?.attemptNo ?? 0)) {
            _lastResult = payment;
          }
          _bookingVerified = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Booking status could not be verified. Refresh to continue.',
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _submitPayment(String intent) async {
    if (_isSubmitting ||
        !_bookingVerified ||
        _booking.status != 'pending' ||
        _booking.hasAcceptedPaymentMethod ||
        _lastResult?.status == 'demo_succeeded' ||
        _lastResult?.method == 'at_location' ||
        (_pendingMethod != null && _pendingMethod != intent)) {
      return;
    }

    // If the user is retrying the exact same failed network call, reuse the
    // existing request_key and attempt_no. Otherwise create a fresh canonical UUID v4.
    if (_pendingMethod != intent || _pendingRequestKey == null) {
      _pendingMethod = intent;
      _pendingRequestKey = UuidGenerator.v4();
      _pendingAttemptNo = (_lastResult?.attemptNo ?? 0) + 1;
    }

    final requestKey = _pendingRequestKey!;
    final attemptNo = _pendingAttemptNo ?? _booking.nextPaymentAttemptNo;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      PaymentRecord result;
      if (intent == 'at_location') {
        result = await _service.processAtLocationPayment(
          bookingId: _booking.id,
          requestKey: requestKey,
        );
      } else {
        final outcome = intent == 'simulated_success' ? 'success' : 'failure';
        result = await _service.processSimulatedPayment(
          bookingId: _booking.id,
          requestKey: requestKey,
          attemptNo: attemptNo,
          simulateOutcome: outcome,
        );
      }

      // Server responded and recorded this payment attempt -> clear pending retry key
      _pendingMethod = null;
      _pendingRequestKey = null;
      _pendingAttemptNo = null;

      if (!mounted) return;
      setState(() {
        _booking = _booking.withPayment(result);
        _lastResult = _booking.latestPayment;
      });
      await _refreshBooking();

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      // If non-network validation/conflict (4xx), reset key so next attempt gets fresh key
      if (e.statusCode >= 400 && e.statusCode < 500 && e.statusCode != 408) {
        _pendingMethod = null;
        _pendingRequestKey = null;
        _pendingAttemptNo = null;
      }
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
      if (e.statusCode == 409) await _refreshBooking(preserveError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Unable to reach server. Tap the same option to retry safely without duplicate charges.';
      });
    }
  }

  void _goHome() {
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }

  void _viewBookings() {
    final navigator = Navigator.of(context);
    if (widget.fromHistory) {
      navigator.pop(_booking);
      return;
    }
    _goHome();
    navigator.pushNamed('/bookings');
  }

  @override
  Widget build(BuildContext context) {
    final hasResolvedOption =
        _booking.hasAcceptedPaymentMethod ||
        _lastResult?.status == 'demo_succeeded' ||
        _lastResult?.method == 'at_location';
    final latest = _lastResult;

    final isComplete = hasResolvedOption && !_isSubmitting;
    return PopScope(
      canPop: widget.fromHistory && !_isSubmitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSubmitting) _viewBookings();
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundLight,
        appBar: AppBar(
          title: Text(
            isComplete ? 'Booking submitted' : 'Select Payment Option',
          ),
          automaticallyImplyLeading: widget.fromHistory,
          leading: widget.fromHistory
              ? null
              : BackButton(onPressed: _isSubmitting ? null : _viewBookings),
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryNavy,
          elevation: 0,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isComplete) ...[
                const Icon(
                  Icons.check_circle_outline,
                  color: AppTheme.successGreen,
                  size: 44,
                ),
                const SizedBox(height: 8),
                Text(
                  'Booking Request Submitted Successfully',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (_booking.status == 'pending')
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Provider confirmation is pending.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 18),
              ],
              // Booking Summary Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            widget.serviceTitle,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _booking.status.toUpperCase(),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0A4DF5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        _booking.scheduleLabel(showTime: !widget.dateOnly),
                        if (widget.summarySubtitle.isNotEmpty)
                          widget.summarySubtitle,
                      ].join('\n'),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Ref: ${_booking.bookingReference ?? '#${_booking.id}'}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        Text(
                          '${_booking.currency} ${_booking.totalAmount}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.accentOrange,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Academic MVP Simulated Notice
              if (!hasResolvedOption)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: Color(0xFF1D4ED8),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Academic MVP Payment Notice: Online payment is a simulated demonstration (no real money or card data). Bookings remain Pending until accepted by the service provider.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: Color(0xFF1E3A8A),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  key: const Key('payment_error_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.errorRed.withAlpha(22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.errorRed.withAlpha(80)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: AppTheme.errorRed),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: AppTheme.errorRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (latest != null) ...[
                const SizedBox(height: 14),
                Container(
                  key: const Key('payment_status_card'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: latest.status == 'demo_failed'
                        ? AppTheme.errorRed.withAlpha(18)
                        : AppTheme.successGreen.withAlpha(20),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: latest.status == 'demo_failed'
                          ? AppTheme.errorRed.withAlpha(90)
                          : AppTheme.successGreen.withAlpha(90),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            latest.status == 'demo_failed'
                                ? Icons.cancel_outlined
                                : Icons.check_circle_outline,
                            color: latest.status == 'demo_failed'
                                ? AppTheme.errorRed
                                : AppTheme.successGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              latest.readableLabel,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: latest.status == 'demo_failed'
                                    ? AppTheme.errorRed
                                    : AppTheme.successGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        latest.status == 'demo_failed'
                            ? 'Attempt #${latest.attemptNo} failed. Your booking remains Pending — you can retry Simulated Payment or choose Pay at Location.'
                            : 'Payment choice recorded (Attempt #${latest.attemptNo}).',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),

              if (_isRefreshing) const LinearProgressIndicator(),
              if (!_bookingVerified && !_isRefreshing)
                TextButton(
                  onPressed: () => _refreshBooking(),
                  child: const Text('Refresh booking'),
                ),
              if (_bookingVerified &&
                  !hasResolvedOption &&
                  _booking.status == 'pending') ...[
                // Option 1: Simulated Online Payment
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFDBEAFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.credit_card_outlined,
                            color: Color(0xFF0A4DF5),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Simulated Online Payment (Demo)',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Test either a successful or failed online payment outcome for demonstration.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              key: const Key('simulate_payment_success_btn'),
                              onPressed:
                                  _isSubmitting ||
                                      (_pendingMethod != null &&
                                          _pendingMethod != 'simulated_success')
                                  ? null
                                  : () => _submitPayment('simulated_success'),
                              icon: const Icon(
                                Icons.check_circle_outline,
                                size: 18,
                              ),
                              label: const Text('Simulate Success'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0A4DF5),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 44),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('simulate_payment_failure_btn'),
                              onPressed:
                                  _isSubmitting ||
                                      (_pendingMethod != null &&
                                          _pendingMethod != 'simulated_failure')
                                  ? null
                                  : () => _submitPayment('simulated_failure'),
                              icon: const Icon(Icons.error_outline, size: 18),
                              label: const Text('Simulate Failure'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.errorRed,
                                side: const BorderSide(
                                  color: AppTheme.errorRed,
                                ),
                                minimumSize: const Size(0, 44),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Option 2: Pay at Location
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFDBEAFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.storefront_outlined,
                            color: AppTheme.accentOrange,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pay at Location',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Submit your booking without online payment and pay directly at the service location.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          key: const Key('pay_at_location_btn'),
                          onPressed:
                              _isSubmitting ||
                                  (_pendingMethod != null &&
                                      _pendingMethod != 'at_location')
                              ? null
                              : () => _submitPayment('at_location'),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Select Pay at Location'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentOrange,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_isSubmitting) ...[
                const SizedBox(height: 16),
                const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.accentOrange,
                  ),
                ),
              ],

              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting ? null : _viewBookings,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryNavy,
                        side: const BorderSide(color: AppTheme.primaryNavy),
                        minimumSize: const Size(0, 44),
                      ),
                      child: const Text(
                        'View My Bookings',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _goHome,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryNavy,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 44),
                      ),
                      child: Text(isComplete ? 'Done' : 'Home'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
