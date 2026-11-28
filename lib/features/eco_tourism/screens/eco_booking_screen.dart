import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/eco_experience_models.dart';
import '../services/eco_tourism_api_service.dart';
import 'eco_booking_history_screen.dart';

class EcoBookingScreen extends StatefulWidget {
  final int experienceId;
  final EcoExperienceDetailModel? initialDetail;
  final EcoExperienceSummaryModel? initialSummary;
  final EcoTourismApiService? ecoService;
  final SecureStorageService? storageService;

  const EcoBookingScreen({
    super.key,
    required this.experienceId,
    this.initialDetail,
    this.initialSummary,
    this.ecoService,
    this.storageService,
  });

  @override
  State<EcoBookingScreen> createState() => _EcoBookingScreenState();
}

class _EcoBookingScreenState extends State<EcoBookingScreen> {
  late final SecureStorageService _storageService;
  late final EcoTourismApiService _service;

  EcoExperienceDetailModel? _detail;
  List<EcoSlotModel> _slots = [];
  bool _loading = true;
  String? _loadError;

  int? _selectedSlotId;
  int _participants = 1;
  bool _acceptsSafetyRules = false;
  final TextEditingController _agesController = TextEditingController();

  bool _submitting = false;
  String? _errorMessage;
  String? _infoMessage;
  EcoReservationModel? _createdReservation;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.ecoService ??
        EcoTourismApiService(storageService: _storageService);
    _detail = widget.initialDetail;
    _participants = _detail?.minParticipants ?? 1;
    _loadData();
  }

  @override
  void dispose() {
    _agesController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final detail = _detail ??
          await _service.getEcoExperienceDetail(widget.experienceId);
      final slots = await _service.getAvailability(widget.experienceId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _slots = slots;
        if (_participants < detail.minParticipants) {
          _participants = detail.minParticipants;
        }
        if (_selectedSlotId == null) {
          for (final s in slots) {
            if (s.isSelectable) {
              _selectedSlotId = s.id;
              break;
            }
          }
        }
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not load eco experience slots right now.';
        _loading = false;
      });
    }
  }

  EcoSlotModel? get _selectedSlot {
    if (_selectedSlotId == null) return null;
    for (final s in _slots) {
      if (s.id == _selectedSlotId) return s;
    }
    return null;
  }

  List<int>? _parseParticipantAges() {
    final raw = _agesController.text.trim();
    if (raw.isEmpty) return null;
    final parts = raw
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .toList();
    return parts;
  }

  Future<void> _onConfirmTap() async {
    if (_submitting) return;
    final slot = _selectedSlot;
    final detail = _detail;
    if (slot == null || !slot.isSelectable) {
      setState(() => _errorMessage = 'Please select an available slot.');
      return;
    }
    if (detail != null && detail.safetyRules.isNotEmpty && !_acceptsSafetyRules) {
      setState(() {
        _errorMessage = 'Please accept the safety rules before reserving.';
      });
      return;
    }

    List<int>? ages = _parseParticipantAges();
    if (detail?.minAge != null) {
      if (ages == null || ages.length != _participants) {
        setState(() {
          _errorMessage =
              'Please enter $_participants participant age(s) separated by commas (minimum age ${detail!.minAge}).';
        });
        return;
      }
      if (ages.any((a) => a < detail!.minAge!)) {
        setState(() {
          _errorMessage =
              'All participants must be at least ${detail!.minAge} years old.';
        });
        return;
      }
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
        actionDescription: 'confirm your eco-tourism reservation',
        storageService: _storageService,
      );
      if (!mounted) return;
      if (authed) {
        // Never auto-submit after login; require explicit user confirmation.
        setState(() {
          _infoMessage =
              'Signed in! Review your slot details and tap Confirm Eco Reservation to submit.';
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
      final created = await _service.createReservation(
        EcoReservationCreatePayload(
          slotId: slot.id,
          participants: _participants,
          acceptsSafetyRules: _acceptsSafetyRules,
          sponsoredTrackingToken: detail?.sponsoredTrackingToken ??
              widget.initialSummary?.sponsoredTrackingToken,
          participantAges: ages,
        ),
      );
      if (!mounted) return;
      setState(() {
        _createdReservation = created;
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
        _errorMessage = 'Could not submit eco reservation. Please try again.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_createdReservation != null) {
      final r = _createdReservation!;
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryNavy,
          elevation: 0,
          title: const Text('Eco Reservation Submitted'),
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
                'Eco-Tourism Reservation Requested',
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
                'Reference: ${r.reference}\n'
                'Status: ${r.status.toUpperCase()}\n'
                'Participants: ${r.participants}\n'
                'Total: ${r.currency} ${r.total.toStringAsFixed(2)} (${r.paymentMethod.replaceAll('_', ' ')})',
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
                key: const Key('view_my_eco_bookings_btn'),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EcoBookingHistoryScreen(
                        ecoService: _service,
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
                child: const Text('View My Eco Bookings'),
              ),
            ],
          ),
        ),
      );
    }

    final detail = _detail;
    final selectedSlot = _selectedSlot;
    final maxParticipants = detail == null
        ? (selectedSlot?.availablePlaces ?? 10)
        : (selectedSlot == null
            ? detail.maxGroupSize
            : (detail.maxGroupSize < selectedSlot.availablePlaces
                ? detail.maxGroupSize
                : selectedSlot.availablePlaces));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: Text(
          detail?.title ?? widget.initialSummary?.title ?? 'Reserve Eco Slot',
          style: const TextStyle(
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
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_loadError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          key: const Key('eco_slots_retry_btn'),
                          onPressed: _loadData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _slots.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No available slots for this eco experience right now.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (detail != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.primarySubtle,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${detail.currency} ${detail.basePrice.toStringAsFixed(0)} (${detail.pricingType.replaceAll('_', ' ')}) • Final total confirmed by backend',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          const Text(
                            'Select Available Slot',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._slots.map((slot) {
                            final isSelected = _selectedSlotId == slot.id;
                            return InkWell(
                              key: Key('eco_slot_card_${slot.id}'),
                              onTap: slot.isSelectable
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
                                            '${slot.startsAt} → ${slot.endsAt}',
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryNavy,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            slot.isSelectable
                                                ? '${slot.availablePlaces} of ${slot.capacity} places open'
                                                : 'Full / Closed',
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              color: slot.isSelectable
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
                          const SizedBox(height: 10),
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
                                    key: const Key('eco_part_dec_btn'),
                                    onPressed: _participants >
                                            (detail?.minParticipants ?? 1)
                                        ? () => setState(() => _participants--)
                                        : null,
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  Text(
                                    '$_participants',
                                    key: const Key('eco_part_count'),
                                  ),
                                  IconButton(
                                    key: const Key('eco_part_inc_btn'),
                                    onPressed: _participants < maxParticipants
                                        ? () => setState(() => _participants++)
                                        : null,
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (detail?.minAge != null) ...[
                            const SizedBox(height: 10),
                            TextField(
                              key: const Key('eco_ages_field'),
                              controller: _agesController,
                              decoration: InputDecoration(
                                labelText:
                                    'Participant ages (comma-separated, min ${detail!.minAge})',
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          CheckboxListTile(
                            key: const Key('eco_safety_checkbox'),
                            contentPadding: EdgeInsets.zero,
                            value: _acceptsSafetyRules,
                            onChanged: (val) => setState(
                              () => _acceptsSafetyRules = val ?? false,
                            ),
                            title: const Text(
                              'I accept the environmental & wildlife safety rules.',
                              style: TextStyle(fontFamily: 'Inter', fontSize: 13),
                            ),
                          ),
                          if (_infoMessage != null) ...[
                            const SizedBox(height: 10),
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
                            const SizedBox(height: 10),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                color: AppTheme.errorRed,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          ElevatedButton(
                            key: const Key('eco_confirm_booking_btn'),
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
                                    'Confirm Eco Reservation',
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
