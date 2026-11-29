import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/activity_models.dart';
import '../services/activity_api_service.dart';
import 'activity_booking_history_screen.dart';

class ActivityBookingScreen extends StatefulWidget {
  final int activityId;
  final String? activityTitle;
  final ActivityApiService? activityService;
  final SecureStorageService? storageService;

  const ActivityBookingScreen({
    super.key,
    required this.activityId,
    this.activityTitle,
    this.activityService,
    this.storageService,
  });

  @override
  State<ActivityBookingScreen> createState() => _ActivityBookingScreenState();
}

class _ActivityBookingScreenState extends State<ActivityBookingScreen> {
  late final SecureStorageService _storageService;
  late final ActivityApiService _service;

  List<ActivitySlotAvailabilityModel> _slots = [];
  bool _loadingSlots = true;
  String? _slotsError;

  int? _selectedSlotId;
  int _participants = 1;
  String _paymentMethod = 'pay_at_location';
  bool _submitting = false;
  String? _errorMessage;
  String? _infoMessage;
  ActivityBookingModel? _createdBooking;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.activityService ??
        ActivityApiService(storageService: _storageService);
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    setState(() {
      _loadingSlots = true;
      _slotsError = null;
    });
    try {
      final slots = await _service.getPublicActivitySlots(widget.activityId);
      if (!mounted) return;
      setState(() {
        _slots = slots;
        _loadingSlots = false;
        if (_selectedSlotId == null) {
          for (final s in slots) {
            if (s.isAvailable && s.availablePlaces > 0) {
              _selectedSlotId = s.id;
              break;
            }
          }
        }
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _slotsError = e.message;
        _loadingSlots = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _slotsError = 'Could not load activity slots right now.';
        _loadingSlots = false;
      });
    }
  }

  String _formatSlotWindow(String startIso, String endIso) {
    final parsedStart = DateTime.tryParse(startIso);
    final parsedEnd = DateTime.tryParse(endIso);
    if (parsedStart == null || parsedEnd == null) {
      return '$startIso → $endIso';
    }
    final s = parsedStart.toLocal();
    final e = parsedEnd.toLocal();
    final date =
        '${s.year.toString().padLeft(4, '0')}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
    final sTime =
        '${s.hour.toString().padLeft(2, '0')}:${s.minute.toString().padLeft(2, '0')}';
    final eTime =
        '${e.hour.toString().padLeft(2, '0')}:${e.minute.toString().padLeft(2, '0')}';
    return '$date • $sTime – $eTime';
  }

  ActivitySlotAvailabilityModel? get _selectedSlot {
    if (_selectedSlotId == null) return null;
    for (final s in _slots) {
      if (s.id == _selectedSlotId) return s;
    }
    return null;
  }

  Future<void> _onConfirmTap() async {
    if (_submitting) return;
    final slot = _selectedSlot;
    if (slot == null || !slot.isAvailable || slot.availablePlaces <= 0) {
      setState(() => _errorMessage = 'Please select an available slot.');
      return;
    }
    if (_participants < 1 || _participants > slot.availablePlaces) {
      setState(() {
        _errorMessage =
            'Participants must be between 1 and ${slot.availablePlaces}.';
      });
      return;
    }

    final token = await _storageService.getToken();
    final user = await _storageService.getUser();
    final role = user?.role.trim().toLowerCase();
    final hasValidTravelerSession = token != null &&
        token.trim().isNotEmpty &&
        !token.trim().startsWith('demo-') &&
        role != 'provider' &&
        role != 'vendor' &&
        role != 'admin';

    if (!hasValidTravelerSession) {
      if (!mounted) return;
      final authed = await TravelerAuthGate.requireLogin(
        context,
        actionDescription: 'confirm your activity booking',
        storageService: _storageService,
      );
      if (!mounted) return;
      if (authed) {
        // Never auto-submit after login; require explicit user confirmation.
        setState(() {
          _infoMessage =
              'Signed in! Review your selected slot and tap Confirm Activity Booking to submit.';
          _errorMessage = null;
        });
      }
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final created = await _service.createBooking(
        ActivityBookingCreatePayload(
          activitySlotId: slot.id,
          participants: _participants,
          paymentMethod: _paymentMethod,
        ),
      );
      if (!mounted) return;
      setState(() {
        _createdBooking = created;
        _submitting = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not submit activity booking. Please try again.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_createdBooking != null) {
      final b = _createdBooking!;
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryNavy,
          elevation: 0,
          title: const Text('Activity Booked'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.check_circle_outline,
                size: 64,
                color: AppTheme.successGreen,
              ),
              const SizedBox(height: 14),
              const Text(
                'Activity Booking Confirmed',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryNavy,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Booking #${b.id}\n'
                'Status: ${b.bookingStatus.toUpperCase()}\n'
                'Participants: ${b.participants}\n'
                'Total: ${b.currency} ${b.totalPrice.toStringAsFixed(2)} (Pay at location)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                key: const Key('view_my_activity_bookings_btn'),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ActivityBookingHistoryScreen(
                        activityService: _service,
                        storageService: _storageService,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryNavy,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: const Text('View My Activity Bookings'),
              ),
            ],
          ),
        ),
      );
    }

    final selectedSlot = _selectedSlot;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: Text(
          widget.activityTitle ?? 'Select Activity Session',
          style: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: _loadingSlots
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryNavy),
            )
          : _slotsError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_slotsError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          key: const Key('activity_slots_retry_btn'),
                          onPressed: _loadSlots,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _slots.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'No upcoming sessions available for this activity.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              key: const Key('activity_slots_empty_refresh_btn'),
                              onPressed: _loadSlots,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Refresh Sessions'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Available Sessions',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ..._slots.map((slot) {
                            final selectable =
                                slot.isAvailable && slot.availablePlaces > 0;
                            final isSelected = _selectedSlotId == slot.id;
                            return InkWell(
                              key: Key('activity_slot_card_${slot.id}'),
                              onTap: selectable
                                  ? () {
                                      setState(() {
                                        _selectedSlotId = slot.id;
                                        if (_participants >
                                            slot.availablePlaces) {
                                          _participants = slot.availablePlaces;
                                        }
                                        _errorMessage = null;
                                      });
                                    }
                                  : null,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppTheme.primarySubtle
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppTheme.primaryNavy
                                        : AppTheme.borderSlate,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _formatSlotWindow(
                                              slot.startsAt,
                                              slot.endsAt,
                                            ),
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryNavy,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            selectable
                                                ? '${slot.availablePlaces} of ${slot.capacity} spots left'
                                                : 'Full / Unavailable',
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              color: selectable
                                                  ? AppTheme.successGreen
                                                  : AppTheme.errorRed,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      const Icon(
                                        Icons.check_circle,
                                        color: AppTheme.primaryNavy,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Participants',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    key: const Key('activity_part_dec_btn'),
                                    onPressed: _participants > 1
                                        ? () => setState(() => _participants--)
                                        : null,
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  Text(
                                    '$_participants',
                                    key: const Key('activity_part_count'),
                                  ),
                                  IconButton(
                                    key: const Key('activity_part_inc_btn'),
                                    onPressed: selectedSlot != null &&
                                            _participants <
                                                selectedSlot.availablePlaces
                                        ? () => setState(() => _participants++)
                                        : null,
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            key: const Key('activity_payment_method_dropdown'),
                            initialValue: _paymentMethod,
                            decoration: const InputDecoration(
                              labelText: 'Payment Method',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'pay_at_location',
                                child: Text('Pay at Location'),
                              ),
                              DropdownMenuItem(
                                value: 'online',
                                child: Text('Online Payment'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _paymentMethod = val);
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderSlate),
                            ),
                            child: const Text(
                              'Server calculates final price and currency upon booking confirmation.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          if (_infoMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _infoMessage!,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                color: AppTheme.primaryNavy,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                color: AppTheme.errorRed,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          ElevatedButton(
                            key: const Key('activity_confirm_booking_btn'),
                            onPressed: _submitting ? null : _onConfirmTap,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryNavy,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Confirm Activity Booking',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
    );
  }
}
