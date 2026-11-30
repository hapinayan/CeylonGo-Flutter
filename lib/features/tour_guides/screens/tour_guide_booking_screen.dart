import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/tour_guide_models.dart';
import '../services/tour_guide_api_service.dart';
import 'tour_guide_booking_history_screen.dart';

class TourGuideBookingScreen extends StatefulWidget {
  final int guideId;
  final TourGuideDetailModel? initialDetail;
  final TourGuideSummaryModel? initialSummary;
  final TourGuideApiService? guideService;
  final SecureStorageService? storageService;

  const TourGuideBookingScreen({
    super.key,
    required this.guideId,
    this.initialDetail,
    this.initialSummary,
    this.guideService,
    this.storageService,
  });

  @override
  State<TourGuideBookingScreen> createState() => _TourGuideBookingScreenState();
}

class _TourGuideBookingScreenState extends State<TourGuideBookingScreen> {
  late final SecureStorageService _storageService;
  late final TourGuideApiService _service;

  TourGuideDetailModel? _detail;
  bool _loadingGuide = false;

  late DateTime _bookingDate;
  String _startTime = '09:00:00';
  String _rateType = 'daily';
  int? _selectedPackageId;
  int _durationDays = 1;
  double _durationHours = 3.0;
  int _numberOfPeople = 2;
  String _paymentMethod = 'pay_at_location';

  final TextEditingController _pickupController = TextEditingController();
  final TextEditingController _requestsController = TextEditingController();

  bool _checkingPreview = false;
  bool _submitting = false;
  String? _errorMessage;
  String? _infoMessage;

  TourGuidePricePreviewModel? _pricePreview;
  TourGuideBookingModel? _createdBooking;

  static const _startTimeOptions = [
    ('08:00:00', '08:00 AM'),
    ('09:00:00', '09:00 AM'),
    ('10:00:00', '10:00 AM'),
    ('13:00:00', '01:00 PM'),
    ('14:00:00', '02:00 PM'),
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.guideService ??
        TourGuideApiService(storageService: _storageService);
    final now = DateTime.now();
    _bookingDate = DateTime(now.year, now.month, now.day)
        .add(const Duration(days: 2));

    _detail = widget.initialDetail;
    if (_detail == null) {
      _loadGuideDetail();
    } else {
      _initRateDefaults(_detail!);
    }
  }

  void _initRateDefaults(TourGuideDetailModel guide) {
    if (guide.packages.isNotEmpty) {
      _rateType = 'package';
      _selectedPackageId = guide.packages.first.id;
    } else {
      _rateType = 'daily';
    }
  }

  Future<void> _loadGuideDetail() async {
    setState(() {
      _loadingGuide = true;
      _errorMessage = null;
    });
    try {
      final detail = await _service.getTourGuideDetail(widget.guideId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _initRateDefaults(detail);
        _loadingGuide = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _loadingGuide = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load guide details.';
        _loadingGuide = false;
      });
    }
  }

  @override
  void dispose() {
    _pickupController.dispose();
    _requestsController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  int get _maxGroupAllowed {
    final guide = _detail;
    if (guide == null) return widget.initialSummary?.maxGroupSize ?? 10;
    if (_rateType == 'package' && _selectedPackageId != null) {
      for (final pkg in guide.packages) {
        if (pkg.id == _selectedPackageId) return pkg.maxPeople;
      }
    }
    return guide.maxGroupSize;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: _bookingDate.isBefore(firstDate) ? firstDate : _bookingDate,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() {
        _bookingDate = picked;
        _pricePreview = null;
        _errorMessage = null;
      });
    }
  }

  Future<void> _checkPriceAndAvailability() async {
    if (_rateType == 'package' && _selectedPackageId == null) {
      setState(() => _errorMessage = 'Please select a tour package.');
      return;
    }
    setState(() {
      _checkingPreview = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      final preview = await _service.previewPrice(
        widget.guideId,
        TourGuidePricePreviewRequestPayload(
          packageId: _rateType == 'package' ? _selectedPackageId : null,
          rateType: _rateType,
          numberOfPeople: _numberOfPeople,
          durationHours: _rateType == 'hourly' ? _durationHours : null,
          durationDays: _rateType == 'daily' ? _durationDays : null,
          bookingDate: _formatDate(_bookingDate),
          startTime: _startTime,
        ),
      );
      if (!mounted) return;
      setState(() {
        _pricePreview = preview;
        _checkingPreview = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _checkingPreview = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not preview tour price right now.';
        _checkingPreview = false;
      });
    }
  }

  Future<void> _onConfirmTap() async {
    if (_submitting) return;
    if (_rateType == 'package' && _selectedPackageId == null) {
      setState(() => _errorMessage = 'Please select a tour package.');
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
        actionDescription: 'confirm your tour guide booking',
        storageService: _storageService,
      );
      if (!mounted) return;
      if (authed) {
        // Never auto-submit after login; require explicit user confirmation.
        setState(() {
          _infoMessage =
              'Signed in! Review your booking details and tap Confirm Booking to submit.';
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
        widget.guideId,
        TourGuideBookingCreatePayload(
          packageId: _rateType == 'package' ? _selectedPackageId : null,
          rateType: _rateType,
          bookingDate: _formatDate(_bookingDate),
          startTime: _startTime,
          durationHours: _rateType == 'hourly' ? _durationHours : null,
          durationDays: _rateType == 'daily' ? _durationDays : null,
          numberOfPeople: _numberOfPeople,
          pickupLocation: _pickupController.text,
          specialRequests: _requestsController.text,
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
        _errorMessage = 'Could not submit booking. Please try again.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = _detail;
    final guideTitle = guide?.displayName ??
        widget.initialSummary?.displayName ??
        'Tour Guide';
    final guideLocation = guide?.displayLocation ??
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
          title: const Text('Booking Requested'),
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
                'Tour Guide Request Submitted',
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
                'Status: ${b.bookingStatus.toUpperCase()}\n'
                'Date: ${b.bookingDate} • ${b.numberOfPeople} traveler(s)\n'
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
                key: const Key('view_my_guide_bookings_btn'),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TourGuideBookingHistoryScreen(
                        guideService: _service,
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
                child: const Text('View My Tour Guide Bookings'),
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
          'Book Tour Guide',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: _loadingGuide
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
                          guideTitle,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$guideLocation • Max $_maxGroupAllowed travelers',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Booking Mode',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (guide != null && guide.packages.isNotEmpty)
                        ChoiceChip(
                          key: const Key('rate_type_package'),
                          label: const Text('Package'),
                          selected: _rateType == 'package',
                          onSelected: (_) => setState(() {
                            _rateType = 'package';
                            _selectedPackageId ??= guide.packages.first.id;
                            _pricePreview = null;
                          }),
                        ),
                      ChoiceChip(
                        key: const Key('rate_type_daily'),
                        label: const Text('Daily Rate'),
                        selected: _rateType == 'daily',
                        onSelected: (_) => setState(() {
                          _rateType = 'daily';
                          _pricePreview = null;
                        }),
                      ),
                      if (guide?.hourlyRate != null)
                        ChoiceChip(
                          key: const Key('rate_type_hourly'),
                          label: const Text('Hourly Rate'),
                          selected: _rateType == 'hourly',
                          onSelected: (_) => setState(() {
                            _rateType = 'hourly';
                            _pricePreview = null;
                          }),
                        ),
                    ],
                  ),
                  if (_rateType == 'package' &&
                      guide != null &&
                      guide.packages.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _selectedPackageId,
                      decoration: const InputDecoration(
                        labelText: 'Select Tour Package',
                        border: OutlineInputBorder(),
                      ),
                      items: guide.packages
                          .map(
                            (pkg) => DropdownMenuItem<int>(
                              value: pkg.id,
                              child: Text(
                                '${pkg.title} (${pkg.currency} ${pkg.price.toStringAsFixed(0)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => setState(() {
                        _selectedPackageId = val;
                        _pricePreview = null;
                      }),
                    ),
                  ],
                  if (_rateType == 'daily') ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Duration (Days)',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _durationDays > 1
                                  ? () => setState(() {
                                        _durationDays--;
                                        _pricePreview = null;
                                      })
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('$_durationDays'),
                            IconButton(
                              onPressed: _durationDays < 30
                                  ? () => setState(() {
                                        _durationDays++;
                                        _pricePreview = null;
                                      })
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                  if (_rateType == 'hourly') ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Duration (Hours)',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _durationHours > 1
                                  ? () => setState(() {
                                        _durationHours--;
                                        _pricePreview = null;
                                      })
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('${_durationHours.toStringAsFixed(0)}h'),
                            IconButton(
                              onPressed: _durationHours < 12
                                  ? () => setState(() {
                                        _durationHours++;
                                        _pricePreview = null;
                                      })
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('guide_date_btn'),
                          onPressed: _pickDate,
                          icon: const Icon(Icons.date_range_outlined),
                          label: Text(_formatDate(_bookingDate)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: const Key('guide_start_time_dropdown'),
                          initialValue: _startTime,
                          decoration: const InputDecoration(
                            labelText: 'Start Time',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _startTimeOptions
                              .map(
                                (opt) => DropdownMenuItem<String>(
                                  value: opt.$1,
                                  child: Text(opt.$2),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _startTime = val;
                                _pricePreview = null;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Travelers',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            key: const Key('guide_guests_dec_btn'),
                            onPressed: _numberOfPeople > 1
                                ? () => setState(() {
                                      _numberOfPeople--;
                                      _pricePreview = null;
                                    })
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$_numberOfPeople',
                            key: const Key('guide_guests_count'),
                          ),
                          IconButton(
                            key: const Key('guide_guests_inc_btn'),
                            onPressed: _numberOfPeople < _maxGroupAllowed
                                ? () => setState(() {
                                      _numberOfPeople++;
                                      _pricePreview = null;
                                    })
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('guide_pickup_field'),
                    controller: _pickupController,
                    decoration: const InputDecoration(
                      labelText: 'Pickup / Meeting Location (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('guide_requests_field'),
                    controller: _requestsController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Special Requests (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('guide_payment_method_dropdown'),
                    initialValue: _paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'pay_at_location',
                        child: Text('Pay at Location (Cash)'),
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
                  const SizedBox(height: 14),
                  OutlinedButton(
                    key: const Key('guide_check_price_btn'),
                    onPressed:
                        _checkingPreview ? null : _checkPriceAndAvailability,
                    child: _checkingPreview
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Check Availability & Price'),
                  ),
                  if (_pricePreview != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const Key('guide_price_preview_box'),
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
                            'Total: ${_pricePreview!.currency} ${_pricePreview!.totalPrice.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _pricePreview!.quantityDescription,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (_pricePreview!.availabilityNote != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              _pricePreview!.availabilityNote!,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _pricePreview!
                                            .isAvailableForRequestedWindow ==
                                        false
                                    ? AppTheme.errorRed
                                    : AppTheme.successGreen,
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
                    key: const Key('guide_confirm_booking_btn'),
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
                            'Confirm Booking',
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
