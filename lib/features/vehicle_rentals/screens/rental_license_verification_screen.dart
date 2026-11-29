import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/rental_vehicle_models.dart';
import '../services/rental_vehicle_api_service.dart';

/// Traveler Driving License & Rental Eligibility Screen.
/// Backed by:
/// - `GET /api/v1/rental-eligibility/me`
/// - `POST /api/v1/rental-eligibility/license`
class RentalLicenseVerificationScreen extends StatefulWidget {
  final RentalVehicleApiService? rentalService;
  final SecureStorageService? storageService;

  const RentalLicenseVerificationScreen({
    super.key,
    this.rentalService,
    this.storageService,
  });

  @override
  State<RentalLicenseVerificationScreen> createState() =>
      _RentalLicenseVerificationScreenState();
}

class _RentalLicenseVerificationScreenState
    extends State<RentalLicenseVerificationScreen> {
  late final SecureStorageService _storageService;
  late final RentalVehicleApiService _service;

  final _formKey = GlobalKey<FormState>();
  final _licenseNumberController = TextEditingController();
  final _countryController = TextEditingController(text: 'Sri Lanka');
  final _idpController = TextEditingController();
  final _recognitionPermitController = TextEditingController();

  DateTime? _expiryDate;
  DateTime? _dateOfBirth;

  bool _checkingSession = true;
  bool _isSignedIn = false;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _successMessage;
  String? _dateValidationError;
  RentalEligibilityModel? _eligibility;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.rentalService ??
        RentalVehicleApiService(storageService: _storageService);
    _checkSessionAndLoad();
  }

  @override
  void dispose() {
    _licenseNumberController.dispose();
    _countryController.dispose();
    _idpController.dispose();
    _recognitionPermitController.dispose();
    super.dispose();
  }

  Future<bool> _hasTravelerSession() async {
    final token = await _storageService.getToken();
    final user = await _storageService.getUser();
    final role = user?.role.trim().toLowerCase();
    return token != null &&
        token.trim().isNotEmpty &&
        !token.trim().startsWith('demo-') &&
        role != 'provider' &&
        role != 'vendor' &&
        role != 'admin';
  }

  Future<void> _checkSessionAndLoad() async {
    setState(() {
      _checkingSession = true;
      _errorMessage = null;
    });
    final signedIn = await _hasTravelerSession();
    if (!mounted) return;
    setState(() {
      _checkingSession = false;
      _isSignedIn = signedIn;
    });
    if (signedIn) {
      await _loadEligibility();
    }
  }

  Future<void> _promptSignIn() async {
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: 'verify your driving license for vehicle rentals',
      storageService: _storageService,
    );
    if (!authed || !mounted) return;
    await _checkSessionAndLoad();
  }

  Future<void> _loadEligibility() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final res = await _service.getMyEligibility();
      if (!mounted) return;
      setState(() {
        _eligibility = res;
        if (res.licenseCountry.trim().isNotEmpty &&
            res.licenseCountry.trim().toLowerCase() != 'none') {
          _countryController.text = res.licenseCountry;
        }
        _isLoading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load driving license verification status.';
        _isLoading = false;
      });
    }
  }

  bool get _isForeignCountry {
    final c = _countryController.text.trim().toLowerCase();
    return c.isNotEmpty && c != 'sri lanka';
  }

  String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(
      const Duration(days: 1),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _expiryDate != null && _expiryDate!.isAfter(now) ? _expiryDate! : tomorrow,
      firstDate: tomorrow,
      lastDate: DateTime(now.year + 20, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _expiryDate = picked;
        _dateValidationError = null;
      });
    }
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final maxDob = DateTime(now.year - 16, now.month, now.day);
    final defaultDob = DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? defaultDob,
      firstDate: DateTime(1925, 1, 1),
      lastDate: maxDob,
    );
    if (picked != null && mounted) {
      setState(() {
        _dateOfBirth = picked;
        _dateValidationError = null;
      });
    }
  }

  int _calculateAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  Future<void> _submitLicense() async {
    if (_isSubmitting) return;
    setState(() {
      _dateValidationError = null;
      _errorMessage = null;
      _successMessage = null;
    });

    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_expiryDate == null) {
      setState(() {
        _dateValidationError = 'Please select your driving license expiry date.';
      });
      return;
    }
    final expiryOnly = DateTime(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
    );
    if (!expiryOnly.isAfter(today)) {
      setState(() {
        _dateValidationError =
            'Driving license expiry date must be in the future.';
      });
      return;
    }

    if (_dateOfBirth != null) {
      final age = _calculateAge(_dateOfBirth!);
      if (age < 16) {
        setState(() {
          _dateValidationError =
              'Driver must be at least 16 years old (18+ for bikes, 21+ for tuk-tuks).';
        });
        return;
      }
    }

    setState(() => _isSubmitting = true);

    try {
      final res = await _service.submitDrivingLicense(
        RentalEligibilitySubmitPayload(
          driverLicenseNumber: _licenseNumberController.text.trim(),
          licenseCountry: _countryController.text.trim(),
          licenseExpiryDate: expiryOnly,
          dateOfBirth: _dateOfBirth,
          idpNumber: _isForeignCountry ? _idpController.text.trim() : null,
          recognitionPermitNumber: _isForeignCountry
              ? _recognitionPermitController.text.trim()
              : null,
        ),
      );
      if (!mounted) return;
      setState(() {
        _eligibility = res;
        _isSubmitting = false;
        _successMessage =
            'License details submitted for admin review. Status: ${res.verificationStatus.toUpperCase()}.';
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not submit driving license details. Please try again.';
        _isSubmitting = false;
      });
    }
  }

  Widget _buildStatusCard(RentalEligibilityModel e) {
    Color badgeColor;
    String statusTitle;
    String statusSubtitle;

    switch (e.normalizedStatus) {
      case 'approved':
        badgeColor = AppTheme.successGreen;
        statusTitle = 'Approved';
        statusSubtitle =
            'Your driving license is verified. Eligible categories are unlocked.';
        break;
      case 'pending':
        badgeColor = const Color(0xFFD97706);
        statusTitle = 'Pending Admin Review';
        statusSubtitle =
            'Motorized vehicle bookings stay locked until an administrator reviews your submission.';
        break;
      case 'rejected':
        badgeColor = AppTheme.errorRed;
        statusTitle = 'Rejected';
        statusSubtitle = e.rejectionReason?.trim().isNotEmpty == true
            ? 'Reason: ${e.rejectionReason}'
            : 'Please update your driving license details and resubmit.';
        break;
      case 'expired':
        badgeColor = AppTheme.errorRed;
        statusTitle = 'Expired';
        statusSubtitle = 'Your driving license has expired. Resubmit a valid license.';
        break;
      default:
        badgeColor = AppTheme.textSecondary;
        statusTitle = 'Not Submitted';
        statusSubtitle =
            'Submit your driving license details to unlock motorbike and tuk-tuk rentals.';
    }

    return Container(
      key: const Key('license_status_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.primarySubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: badgeColor.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withAlpha(28),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusTitle,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
              const Spacer(),
              if (!e.isUnregistered)
                Text(
                  e.driverLicenseNumberMasked,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryNavy,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            statusSubtitle,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              color: AppTheme.textPrimary,
            ),
          ),
          if (!e.isUnregistered) ...[
            const SizedBox(height: 8),
            Text(
              'Country: ${e.licenseCountry} • Expires: ${_formatDate(e.licenseExpiryDate)}'
              '${e.dateOfBirthMasked != null ? ' • DOB: ${e.dateOfBirthMasked}' : ''}',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _eligibilityChip('Bikes (18+)', e.isEligibleForMotorcycles),
              _eligibilityChip('Tuk-Tuks (21+)', e.isEligibleForTuktuks),
              _eligibilityChip('Bicycles (16+)', e.isEligibleForBicycles),
            ],
          ),
        ],
      ),
    );
  }

  Widget _eligibilityChip(String label, bool eligible) {
    final color = eligible ? AppTheme.successGreen : AppTheme.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            eligible ? Icons.check_circle_outline : Icons.lock_outline,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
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
          'Driving License Verification',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: _checkingSession
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryNavy),
            )
          : !_isSignedIn
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          size: 48,
                          color: AppTheme.primaryNavy,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Sign in to check or submit your driving license for motorized rentals.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          key: const Key('license_guest_signin_btn'),
                          onPressed: _promptSignIn,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryNavy,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Sign In as Traveler'),
                        ),
                      ],
                    ),
                  ),
                )
              : _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.primaryNavy,
                      ),
                    )
                  : _errorMessage != null && _eligibility == null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  key: const Key('license_retry_btn'),
                                  onPressed: _loadEligibility,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_eligibility != null) ...[
                                  _buildStatusCard(_eligibility!),
                                  const SizedBox(height: 18),
                                ],
                                const Text(
                                  'Submit Driving Credentials',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Resubmitting resets approval status to Pending until reviewed by an administrator.',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  key: const Key('license_number_field'),
                                  controller: _licenseNumberController,
                                  decoration: const InputDecoration(
                                    labelText: 'Driving License Number *',
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: (val) {
                                    final trimmed = val?.trim() ?? '';
                                    if (trimmed.isEmpty) {
                                      return 'License number is required.';
                                    }
                                    if (trimmed.length < 3 ||
                                        trimmed.length > 100) {
                                      return 'Enter 3 to 100 characters.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  key: const Key('license_country_field'),
                                  controller: _countryController,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Issuing Country *',
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: (val) {
                                    final trimmed = val?.trim() ?? '';
                                    if (trimmed.length < 2 ||
                                        trimmed.length > 100) {
                                      return 'Enter a valid issuing country.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  key: const Key('license_expiry_picker'),
                                  onPressed: _pickExpiryDate,
                                  icon: const Icon(Icons.event_outlined),
                                  label: Text(
                                    _expiryDate == null
                                        ? 'Select License Expiry Date *'
                                        : 'Expiry Date: ${_formatDate(_expiryDate!)}',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  key: const Key('license_dob_picker'),
                                  onPressed: _pickDateOfBirth,
                                  icon: const Icon(Icons.cake_outlined),
                                  label: Text(
                                    _dateOfBirth == null
                                        ? 'Select Date of Birth (Optional)'
                                        : 'Date of Birth: ${_formatDate(_dateOfBirth!)}',
                                  ),
                                ),
                                if (_isForeignCountry) ...[
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    key: const Key('license_idp_field'),
                                    controller: _idpController,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'International Driving Permit (IDP) Number',
                                      helperText:
                                          'Required for foreign drivers renting tuk-tuks',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    key: const Key(
                                      'license_recognition_permit_field',
                                    ),
                                    controller: _recognitionPermitController,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'AAC Recognition Permit Number (Optional)',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primarySubtle,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'Note: Direct mobile photo upload for license images is not supported by the current backend endpoint. Credentials are submitted securely over HTTPS for admin review.',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                                if (_dateValidationError != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    _dateValidationError!,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      color: AppTheme.errorRed,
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
                                if (_successMessage != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    _successMessage!,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      color: AppTheme.successGreen,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                SizedBox(
                                  width: double.infinity,
                                  height: 48,
                                  child: ElevatedButton(
                                    key: const Key('license_submit_btn'),
                                    onPressed:
                                        _isSubmitting ? null : _submitLicense,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryNavy,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text(
                                            'Submit License for Verification',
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
                        ),
    );
  }
}

