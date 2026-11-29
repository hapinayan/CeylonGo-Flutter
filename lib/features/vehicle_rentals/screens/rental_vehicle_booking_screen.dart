import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/rental_vehicle_models.dart';
import '../services/rental_vehicle_api_service.dart';
import 'rental_license_verification_screen.dart';
import 'rental_vehicle_booking_history_screen.dart';

class RentalVehicleBookingScreen extends StatefulWidget {
  final int vehicleId;
  final RentalVehicleDetailModel? initialDetail;
  final RentalVehicleSummaryModel? initialSummary;
  final RentalVehicleApiService? rentalService;
  final SecureStorageService? storageService;

  const RentalVehicleBookingScreen({
    super.key,
    required this.vehicleId,
    this.initialDetail,
    this.initialSummary,
    this.rentalService,
    this.storageService,
  });

  @override
  State<RentalVehicleBookingScreen> createState() =>
      _RentalVehicleBookingScreenState();
}

class _RentalVehicleBookingScreenState
    extends State<RentalVehicleBookingScreen> {
  late final SecureStorageService _storageService;
  late final RentalVehicleApiService _service;

  RentalVehicleDetailModel? _detail;
  List<RentalLocationModel> _locations = [];
  bool _loadingVehicle = false;

  late DateTime _pickupDate;
  late DateTime _returnDate;
  int? _pickupLocationId;
  int? _returnLocationId;
  String _paymentMethod = 'pay_at_location';
  int _passengerCount = 1;
  bool _selfDriveAgreementAccepted = false;

  bool _checking = false;
  bool _submitting = false;
  String? _errorMessage;
  String? _infoMessage;

  RentalDateValidationModel? _dateValidation;
  RentalQuoteModel? _quote;
  RentalBookingModel? _createdBooking;
  RentalEligibilityModel? _eligibility;
  bool _eligibilityRejectedByServer = false;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.rentalService ??
        RentalVehicleApiService(storageService: _storageService);

    final now = DateTime.now();
    _pickupDate = DateTime(now.year, now.month, now.day, 9, 0)
        .add(const Duration(days: 2));
    _returnDate = _pickupDate.add(const Duration(days: 2));

    _detail = widget.initialDetail;
    _pickupLocationId = _detail?.locationId ?? widget.initialSummary?.locationId;
    _returnLocationId = _pickupLocationId;

    if (_detail == null) {
      _loadVehicleAndLocations();
    } else {
      _loadLocationsOnly();
    }
    _loadEligibilitySilently();
  }

  Future<void> _loadEligibilitySilently() async {
    if (_vehicleType == 'bicycle') return;
    final token = await _storageService.getToken();
    final user = await _storageService.getUser();
    final role = user?.role.trim().toLowerCase();
    final hasTraveler = token != null &&
        token.trim().isNotEmpty &&
        !token.trim().startsWith('demo-') &&
        role != 'provider' &&
        role != 'vendor' &&
        role != 'admin';
    if (!hasTraveler) return;
    try {
      final res = await _service.getMyEligibility();
      if (!mounted) return;
      setState(() => _eligibility = res);
    } catch (_) {
      // Leave null when endpoint is unavailable or unmocked in isolated tests.
    }
  }

  Future<void> _openLicenseVerification() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RentalLicenseVerificationScreen(
          rentalService: _service,
          storageService: _storageService,
        ),
      ),
    );
    if (!mounted) return;
    await _loadEligibilitySilently();
  }

  Future<void> _loadVehicleAndLocations() async {
    setState(() {
      _loadingVehicle = true;
      _errorMessage = null;
    });
    try {
      final detail = await _service.getVehicleDetail(widget.vehicleId);
      List<RentalLocationModel> locs = [];
      try {
        locs = await _service.getVehicleLocations(widget.vehicleId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _locations = locs;
        _pickupLocationId ??= detail.locationId ?? (locs.isNotEmpty ? locs.first.id : null);
        _returnLocationId ??= _pickupLocationId;
        _loadingVehicle = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _loadingVehicle = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load vehicle details.';
        _loadingVehicle = false;
      });
    }
  }

  Future<void> _loadLocationsOnly() async {
    try {
      final locs = await _service.getVehicleLocations(widget.vehicleId);
      if (!mounted) return;
      setState(() {
        _locations = locs;
        _pickupLocationId ??= locs.isNotEmpty ? locs.first.id : null;
        _returnLocationId ??= _pickupLocationId;
      });
    } catch (_) {}
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String get _vehicleType =>
      (_detail?.vehicleType ?? widget.initialSummary?.vehicleType ?? 'bike')
          .toLowerCase();

  bool get _isTukTuk => _vehicleType == 'tuk_tuk';

  int get _maxPassengers {
    final seats = _detail?.seatingCapacity ??
        widget.initialSummary?.seatingCapacity ??
        2;
    return seats > 1 ? seats - 1 : 1;
  }

  Future<void> _pickPickupDate() async {
    final now = DateTime.now();
    final firstDate =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: _pickupDate.isBefore(firstDate) ? firstDate : _pickupDate,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _pickupDate = DateTime(picked.year, picked.month, picked.day, 9, 0);
        if (!_returnDate.isAfter(_pickupDate)) {
          _returnDate = _pickupDate.add(const Duration(days: 1));
        }
        _dateValidation = null;
        _quote = null;
        _errorMessage = null;
      });
    }
  }

  Future<void> _pickReturnDate() async {
    final minReturn = _pickupDate.add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: _returnDate.isBefore(minReturn) ? minReturn : _returnDate,
      firstDate: minReturn,
      lastDate: minReturn.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _returnDate = DateTime(picked.year, picked.month, picked.day, 9, 0);
        _dateValidation = null;
        _quote = null;
        _errorMessage = null;
      });
    }
  }

  Future<void> _checkAvailabilityAndQuote() async {
    if (!_returnDate.isAfter(_pickupDate)) {
      setState(() => _errorMessage = 'Return date must be after pickup date.');
      return;
    }

    setState(() {
      _checking = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final pickupIso = _pickupDate.toUtc().toIso8601String();
    final returnIso = _returnDate.toUtc().toIso8601String();

    try {
      final validation = await _service.validateDates(
        vehicleId: widget.vehicleId,
        pickupAtIso: pickupIso,
        returnAtIso: returnIso,
      );
      RentalQuoteModel? quote;
      if (validation.isValid) {
        quote = await _service.calculateQuote(
          vehicleId: widget.vehicleId,
          pickupAtIso: pickupIso,
          returnAtIso: returnIso,
        );
      }
      if (!mounted) return;
      setState(() {
        _dateValidation = validation;
        _quote = quote;
        if (!validation.isValid) {
          _errorMessage =
              validation.errorMessage ?? 'Vehicle is unavailable for these dates.';
        }
        _checking = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not check availability right now.';
        _checking = false;
      });
    }
  }

  Future<void> _onConfirmTap() async {
    if (_submitting) return;
    if (!_returnDate.isAfter(_pickupDate)) {
      setState(() => _errorMessage = 'Return date must be after pickup date.');
      return;
    }
    if (_isTukTuk && !_selfDriveAgreementAccepted) {
      setState(() {
        _errorMessage =
            'Please accept the tuk-tuk self-drive rental agreement to continue.';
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
        actionDescription: 'confirm your vehicle rental booking',
        storageService: _storageService,
      );
      if (!mounted) return;
      if (authed) {
        // Never auto-submit after login; require explicit user confirmation.
        await _loadEligibilitySilently();
        if (!mounted) return;
        setState(() {
          _infoMessage =
              'Signed in! Review your rental details and tap Confirm Rental Booking to submit.';
          _errorMessage = null;
        });
      }
      return;
    }

    if (_vehicleType != 'bicycle' && _eligibility != null) {
      final e = _eligibility!;
      if (!e.isEligibleForVehicle(_vehicleType)) {
        final msg = e.isPending
            ? 'Your driving license is currently Pending Admin Review. Motorized bookings unlock once approved.'
            : e.isRejected
                ? 'Your driving license was rejected${e.rejectionReason?.isNotEmpty == true ? ': ${e.rejectionReason}' : ''}. Please resubmit.'
                : (_isTukTuk && e.isApproved && !e.isEligibleForTuktuks)
                    ? 'Foreign drivers renting a tuk-tuk require an International Driving Permit (IDP) or AAC recognition permit.'
                    : 'An approved driving license is required before booking motorized vehicles.';
        setState(() {
          _errorMessage = msg;
          _eligibilityRejectedByServer = true;
        });
        return;
      }
      if (!e.coversReturnDate(_returnDate)) {
        setState(() {
          _errorMessage =
              'Your driving license expires before the selected return date (${_formatDate(_returnDate)}).';
          _eligibilityRejectedByServer = true;
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _infoMessage = null;
      _eligibilityRejectedByServer = false;
    });

    try {
      final created = await _service.createBooking(
        RentalBookingCreatePayload(
          vehicleId: widget.vehicleId,
          pickupAtIso: _pickupDate.toUtc().toIso8601String(),
          returnAtIso: _returnDate.toUtc().toIso8601String(),
          pickupLocationId: _pickupLocationId,
          returnLocationId: _returnLocationId,
          paymentMethod: _paymentMethod,
          selfDriveAgreementAccepted: _selfDriveAgreementAccepted,
          passengerCount: _isTukTuk ? _passengerCount : null,
        ),
      );
      if (!mounted) return;
      setState(() {
        _createdBooking = created;
        _submitting = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      final lowerMsg = e.message.toLowerCase();
      final isEligErr = e.statusCode == 403 ||
          lowerMsg.contains('license') ||
          lowerMsg.contains('permit') ||
          lowerMsg.contains('date of birth') ||
          lowerMsg.contains('age');
      setState(() {
        _errorMessage = e.message;
        _eligibilityRejectedByServer = isEligErr;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not submit rental booking. Please try again.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = _detail;
    final vehicleTitle = vehicle?.vehicleName ??
        widget.initialSummary?.vehicleName ??
        'Rental Vehicle';
    final vehicleLocation = vehicle?.displayLocation ??
        widget.initialSummary?.displayLocation ??
        'Sri Lanka';

    if (_createdBooking != null) {
      final b = _createdBooking!;
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primaryNavy,
          elevation: 0,
          title: const Text('Rental Requested'),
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
                'Vehicle Rental Request Submitted',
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
                'Reference: ${b.bookingReference ?? '#${b.id}'}\n'
                'Status: ${b.status.toUpperCase()}\n'
                'Total: ${b.currency} ${b.totalPrice.toStringAsFixed(2)} (${b.paymentMethod.replaceAll('_', ' ')})',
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
                key: const Key('view_my_rental_bookings_btn'),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => RentalVehicleBookingHistoryScreen(
                        rentalService: _service,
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
                child: const Text('View My Rental Bookings'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Book Rental Vehicle',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: _loadingVehicle
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryNavy),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primarySubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vehicleTitle,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          vehicleLocation,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_vehicleType != 'bicycle' &&
                      (_eligibility != null || _eligibilityRejectedByServer)) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const Key('rental_eligibility_banner'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.primarySubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (_eligibility != null &&
                                  _eligibility!.isEligibleForVehicle(_vehicleType) &&
                                  _eligibility!.coversReturnDate(_returnDate))
                              ? AppTheme.successGreen.withAlpha(90)
                              : AppTheme.primaryNavy.withAlpha(60),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            (_eligibility != null &&
                                    _eligibility!.isEligibleForVehicle(_vehicleType) &&
                                    _eligibility!.coversReturnDate(_returnDate))
                                ? Icons.verified_user_outlined
                                : Icons.badge_outlined,
                            color: (_eligibility != null &&
                                    _eligibility!.isEligibleForVehicle(_vehicleType) &&
                                    _eligibility!.coversReturnDate(_returnDate))
                                ? AppTheme.successGreen
                                : AppTheme.primaryNavy,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _eligibility == null
                                  ? 'Driving license verification required for motorized rentals.'
                                  : (_eligibility!.isEligibleForVehicle(_vehicleType) &&
                                          _eligibility!.coversReturnDate(_returnDate))
                                      ? 'License Verified (${_eligibility!.driverLicenseNumberMasked})'
                                      : 'License Status: ${_eligibility!.verificationStatus.toUpperCase()}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('rental_verify_license_btn'),
                            onPressed: _openLicenseVerification,
                            child: Text(
                              (_eligibility != null &&
                                      _eligibility!.isApproved)
                                  ? 'Details'
                                  : 'Verify License',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('rental_pickup_date_btn'),
                          onPressed: _pickPickupDate,
                          icon: const Icon(Icons.date_range_outlined),
                          label: Text('Pickup: ${_formatDate(_pickupDate)}'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('rental_return_date_btn'),
                          onPressed: _pickReturnDate,
                          icon: const Icon(Icons.event_available_outlined),
                          label: Text('Return: ${_formatDate(_returnDate)}'),
                        ),
                      ),
                    ],
                  ),
                  if (_locations.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _pickupLocationId,
                      decoration: const InputDecoration(
                        labelText: 'Pickup Hub',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _locations
                          .map(
                            (loc) => DropdownMenuItem<int>(
                              value: loc.id,
                              child: Text(
                                loc.displayLabel,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => setState(() {
                        _pickupLocationId = val;
                        _returnLocationId ??= val;
                      }),
                    ),
                  ],
                  if (_isTukTuk) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Passengers (Max $_maxPassengers)',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _passengerCount > 1
                                  ? () => setState(() => _passengerCount--)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('$_passengerCount'),
                            IconButton(
                              onPressed: _passengerCount < _maxPassengers
                                  ? () => setState(() => _passengerCount++)
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                    CheckboxListTile(
                      key: const Key('rental_self_drive_checkbox'),
                      contentPadding: EdgeInsets.zero,
                      value: _selfDriveAgreementAccepted,
                      onChanged: (val) => setState(
                        () => _selfDriveAgreementAccepted = val ?? false,
                      ),
                      title: const Text(
                        'I accept the tuk-tuk self-drive rental agreement terms.',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('rental_payment_method_dropdown'),
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'pay_at_location',
                        child: Text('Pay at Pickup (Cash)'),
                      ),
                      DropdownMenuItem(
                        value: 'online',
                        child: Text('Online Payment'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _paymentMethod = val);
                    },
                  ),
                  if (_vehicleType != 'bicycle') ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Text(
                        'Note: Motorized vehicle rentals require an approved driving license & age verification on the CeylonGo backend.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  OutlinedButton(
                    key: const Key('rental_check_availability_btn'),
                    onPressed: _checking ? null : _checkAvailabilityAndQuote,
                    child: _checking
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Check Availability & Price'),
                  ),
                  if (_dateValidation != null &&
                      _dateValidation!.isValid &&
                      _quote != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const Key('rental_quote_box'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderSlate),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available • ${_quote!.durationDays} day(s)',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.successGreen,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Total: ${_quote!.currency} ${_quote!.totalPrice.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          if ((_quote!.securityDeposit ?? 0) > 0) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Security Deposit: ${_quote!.currency} ${_quote!.securityDeposit!.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                          if (_quote!.includedKm != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Included Mileage: ${_quote!.includedKm} km',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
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
                    key: const Key('rental_confirm_booking_btn'),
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
                            'Confirm Rental Booking',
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
