import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../reviews/widgets/listing_reviews_section.dart';
import '../models/homestay_models.dart';
import '../services/homestay_api_service.dart';
import 'homestay_booking_screen.dart';

/// Public Homestay Detail Screen backed by `GET /api/v1/homestays/{id}`
/// and `GET /api/v1/homestays/{id}/contact`.
class HomestayDetailScreen extends StatefulWidget {
  final int homestayId;
  final HomestayModel? initialHomestay;
  final HomestayApiService? homestayService;
  final SecureStorageService? storageService;

  const HomestayDetailScreen({
    super.key,
    required this.homestayId,
    this.initialHomestay,
    this.homestayService,
    this.storageService,
  });

  @override
  State<HomestayDetailScreen> createState() => _HomestayDetailScreenState();
}

class _HomestayDetailScreenState extends State<HomestayDetailScreen> {
  late final HomestayApiService _service;
  late final SecureStorageService _storageService;

  HomestayModel? _homestay;
  HomestayProviderContactModel? _contact;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.homestayService ??
        HomestayApiService(storageService: _storageService);
    _homestay = widget.initialHomestay;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = _homestay == null;
      _errorMessage = null;
    });

    try {
      final detail = await _service.getHomestayDetail(widget.homestayId);
      HomestayProviderContactModel? contact;
      try {
        contact = await _service.getHomestayContact(widget.homestayId);
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _homestay = detail;
        _contact = contact;
        _isLoading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_homestay == null) {
          _errorMessage = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_homestay == null) {
          _errorMessage = 'Unable to load homestay details.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final homestay = _homestay;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: Text(
          homestay?.name ?? 'Homestay Details',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
          : _errorMessage != null || homestay == null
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
                          _errorMessage ?? 'Homestay not found.',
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
                          child: homestay.primaryImageUrl != null
                              ? CeylonGoNetworkImage(
                                  imageUrl: homestay.primaryImageUrl!,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: AppTheme.primarySubtle,
                                  child: const Icon(
                                    Icons.home_work_outlined,
                                    size: 56,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        homestay.name,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryNavy,
                        ),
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
                              homestay.displayLocation,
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
                                  'LKR ${homestay.pricePerNight.toStringAsFixed(0)} / night',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                                if (homestay.discountedPricePerNight != null &&
                                    homestay.discountedPricePerNight! <
                                        homestay.pricePerNight)
                                  Text(
                                    'Promo: LKR ${homestay.discountedPricePerNight!.toStringAsFixed(0)} / night',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.successGreen,
                                    ),
                                  ),
                              ],
                            ),
                            Chip(
                              label: Text('Max ${homestay.maxGuests} guests'),
                              backgroundColor: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      if (homestay.description != null &&
                          homestay.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'About this stay',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          homestay.description!.trim(),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (homestay.amenities.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Amenities',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: homestay.amenities
                              .map(
                                (a) => Chip(
                                  label: Text(a.name),
                                  backgroundColor: const Color(0xFFF8FAFC),
                                ),
                              )
                              .toList(),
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
                              'House Rules & Cancellation',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Check-in: ${homestay.checkInTime ?? 'Not specified'}  •  Check-out: ${homestay.checkOutTime ?? 'Not specified'}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              homestay.cancellationPolicy?.trim().isNotEmpty ==
                                      true
                                  ? homestay.cancellationPolicy!.trim()
                                  : 'Free cancellation window: ${homestay.freeCancellationHours} hours.',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ListingReviewsSection(listingId: homestay.id),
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
                                'Host Business Contact',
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
                          key: const Key('homestay_detail_book_btn'),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HomestayBookingScreen(
                                  homestay: homestay,
                                  homestayService: _service,
                                  storageService: _storageService,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: const Text(
                            'Check Availability & Book',
                            style: TextStyle(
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
