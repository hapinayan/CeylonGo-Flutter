import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../reviews/widgets/listing_reviews_section.dart';
import '../models/rental_vehicle_models.dart';
import '../services/rental_vehicle_api_service.dart';
import 'rental_vehicle_booking_screen.dart';

class RentalVehicleDetailScreen extends StatefulWidget {
  final int vehicleId;
  final RentalVehicleSummaryModel? initialSummary;
  final RentalVehicleApiService? rentalService;
  final SecureStorageService? storageService;

  const RentalVehicleDetailScreen({
    super.key,
    required this.vehicleId,
    this.initialSummary,
    this.rentalService,
    this.storageService,
  });

  @override
  State<RentalVehicleDetailScreen> createState() =>
      _RentalVehicleDetailScreenState();
}

class _RentalVehicleDetailScreenState extends State<RentalVehicleDetailScreen> {
  late final SecureStorageService _storageService;
  late final RentalVehicleApiService _service;

  RentalVehicleDetailModel? _detail;
  RentalProviderContactModel? _contact;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.rentalService ??
        RentalVehicleApiService(storageService: _storageService);
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final detail = await _service.getVehicleDetail(widget.vehicleId);
      RentalProviderContactModel? contact;
      try {
        contact = await _service.getProviderContact(widget.vehicleId);
      } catch (_) {
        contact = null;
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _contact = contact;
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
        _errorMessage = 'Could not load vehicle details.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = _detail;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: Text(
          vehicle?.vehicleName ??
              widget.initialSummary?.vehicleName ??
              'Vehicle Details',
          style: const TextStyle(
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
          : _errorMessage != null || vehicle == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: AppTheme.errorRed,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage ?? 'Vehicle not found.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadDetails,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryNavy,
                            foregroundColor: Colors.white,
                          ),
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
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 210,
                          child: vehicle.coverImageUrl != null
                              ? CeylonGoNetworkImage(
                                  imageUrl: vehicle.coverImageUrl!,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: AppTheme.primarySubtle,
                                  child: const Icon(
                                    Icons.two_wheeler_outlined,
                                    size: 56,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            vehicle.vehicleName,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          Chip(
                            label: Text(vehicle.displayTypeLabel),
                            backgroundColor: AppTheme.primarySubtle,
                          ),
                          if (vehicle.isProviderVerified)
                            const Chip(
                              avatar: Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: AppTheme.successGreen,
                              ),
                              label: Text('Verified Provider'),
                              backgroundColor: Color(0xFFECFDF5),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              vehicle.displayLocation,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.primarySubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.primaryNavy.withAlpha(35),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${vehicle.currency} ${vehicle.pricePerDay.toStringAsFixed(0)} / day',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                                if (vehicle.securityDeposit > 0)
                                  Text(
                                    'Refundable Deposit: ${vehicle.currency} ${vehicle.securityDeposit.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                            Chip(
                              label: Text(
                                '${vehicle.seatingCapacity} seats • ${vehicle.transmission}',
                              ),
                              backgroundColor: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            label: Text('Fuel: ${vehicle.fuelType}'),
                            backgroundColor: const Color(0xFFF8FAFC),
                          ),
                          Chip(
                            label: Text(
                              'Policy: ${vehicle.fuelPolicy.replaceAll('_', ' ')}',
                            ),
                            backgroundColor: const Color(0xFFF8FAFC),
                          ),
                          if (vehicle.modelYear != null)
                            Chip(
                              label: Text('Year: ${vehicle.modelYear}'),
                              backgroundColor: const Color(0xFFF8FAFC),
                            ),
                        ],
                      ),
                      if (vehicle.description != null &&
                          vehicle.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'About this vehicle',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          vehicle.description!.trim(),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (vehicle.ratePlans.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Rate Plans',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...vehicle.ratePlans.map(
                          (plan) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderSlate),
                            ),
                            child: Text(
                              '${plan.planName} (${plan.durationType}): ${plan.currency} ${plan.rate.toStringAsFixed(0)}'
                              '${plan.includedKmPerDay != null ? ' • ${plan.includedKmPerDay} km/day included' : ''}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderSlate),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Rental Terms & Insurance',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              vehicle.cancellationPolicy?.trim().isNotEmpty ==
                                      true
                                  ? vehicle.cancellationPolicy!.trim()
                                  : 'Free cancellation window: ${vehicle.freeCancellationHours} hours before pickup.',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (vehicle.insurance != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Insurance status: ${vehicle.insurance!.insuranceStatus.replaceAll('_', ' ')}'
                                '${vehicle.insurance!.policyNumberMasked != null ? ' (${vehicle.insurance!.policyNumberMasked})' : ''}',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                            if (vehicle.helmets != null &&
                                vehicle.helmets!.requiresHelmet) ...[
                              const SizedBox(height: 4),
                              Text(
                                vehicle.helmets!.helmetProvided
                                    ? 'Helmets provided: ${vehicle.helmets!.helmetCount ?? 1}'
                                    : 'Helmet required for this vehicle type.',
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
                      ListingReviewsSection(listingId: vehicle.id),
                      if (_contact != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderSlate),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Rental Provider Contact',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _contact!.businessName,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Phone: ${_contact!.phone}',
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
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          key: const Key('rental_detail_book_btn'),
                          onPressed: vehicle.isAvailable
                              ? () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RentalVehicleBookingScreen(
                                        vehicleId: vehicle.id,
                                        initialDetail: vehicle,
                                        rentalService: _service,
                                        storageService: _storageService,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(
                            vehicle.isAvailable
                                ? 'Check Availability & Book'
                                : 'Currently Unavailable',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryNavy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
