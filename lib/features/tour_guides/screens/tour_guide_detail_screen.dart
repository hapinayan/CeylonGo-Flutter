import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../reviews/widgets/listing_reviews_section.dart';
import '../models/tour_guide_models.dart';
import '../services/tour_guide_api_service.dart';
import 'tour_guide_booking_screen.dart';

class TourGuideDetailScreen extends StatefulWidget {
  final int guideId;
  final TourGuideSummaryModel? initialSummary;
  final TourGuideApiService? guideService;
  final SecureStorageService? storageService;

  const TourGuideDetailScreen({
    super.key,
    required this.guideId,
    this.initialSummary,
    this.guideService,
    this.storageService,
  });

  @override
  State<TourGuideDetailScreen> createState() => _TourGuideDetailScreenState();
}

class _TourGuideDetailScreenState extends State<TourGuideDetailScreen> {
  late final SecureStorageService _storageService;
  late final TourGuideApiService _service;

  TourGuideDetailModel? _detail;
  TourGuideContactModel? _contact;
  TourGuideAvailabilityCalendarModel? _availability;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.guideService ??
        TourGuideApiService(storageService: _storageService);
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final detail = await _service.getTourGuideDetail(widget.guideId);
      TourGuideContactModel? contact;
      try {
        contact = await _service.getContact(widget.guideId);
      } catch (_) {
        contact = null;
      }
      TourGuideAvailabilityCalendarModel? availability;
      try {
        availability = await _service.getAvailabilityCalendar(widget.guideId);
      } catch (_) {
        availability = null;
      }

      if (!mounted) return;
      setState(() {
        _detail = detail;
        _contact = contact;
        _availability = availability;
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
        _errorMessage = 'Could not load tour guide details.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = _detail;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: Text(
          guide?.displayName ??
              widget.initialSummary?.displayName ??
              'Guide Profile',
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
          : _errorMessage != null || guide == null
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
                          _errorMessage ?? 'Tour guide not found.',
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
                          child: guide.primaryImageUrl != null
                              ? CeylonGoNetworkImage(
                                  imageUrl: guide.primaryImageUrl!,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: AppTheme.primarySubtle,
                                  child: const Icon(
                                    Icons.person_outline_rounded,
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
                            guide.displayName,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          if (guide.isVerified)
                            const Chip(
                              avatar: Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: AppTheme.successGreen,
                              ),
                              label: Text('Verified Guide'),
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
                              guide.displayLocation,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (guide.experienceLabel.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          guide.experienceLabel,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                      if (guide.reviewCount > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Rating: ${guide.ratingAverage.toStringAsFixed(1)} (${guide.reviewCount} reviews)',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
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
                                  '${guide.currency} ${guide.dailyRate.toStringAsFixed(0)} / day',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                                if (guide.hourlyRate != null)
                                  Text(
                                    'Hourly: ${guide.currency} ${guide.hourlyRate!.toStringAsFixed(0)} / hr',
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
                              label: Text('Max ${guide.maxGroupSize} travelers'),
                              backgroundColor: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      if (guide.bio.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'About this guide',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          guide.bio.trim(),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (guide.languages.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Languages Spoken',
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
                          children: guide.languages
                              .map(
                                (l) => Chip(
                                  label: Text(
                                    '${l.languageName} (${l.proficiencyLevel})',
                                  ),
                                  backgroundColor: const Color(0xFFF8FAFC),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      if (guide.serviceAreas.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Service Areas',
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
                          children: guide.serviceAreas
                              .map(
                                (a) => Chip(
                                  label: Text(a.displayLabel),
                                  backgroundColor: const Color(0xFFF8FAFC),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      if (guide.specialties != null &&
                          guide.specialties!.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Specialties',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          guide.specialties!.trim(),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                      if (guide.verifiedCredentials.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Verified Credentials',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...guide.verifiedCredentials.map(
                          (c) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.verified_user_outlined,
                                  size: 16,
                                  color: AppTheme.successGreen,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${c.title} • ${c.issuingAuthority}',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (guide.packages.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Tour Packages',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...guide.packages.map(
                          (pkg) => Container(
                            margin: const EdgeInsets.only(bottom: 10),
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
                                  pkg.title,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${pkg.currency} ${pkg.price.toStringAsFixed(0)} (${pkg.pricingType.replaceAll('_', ' ')}) • ${pkg.durationHours.toStringAsFixed(1)}h • Max ${pkg.maxPeople}',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  pkg.description,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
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
                              'Booking Terms & Cancellation',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              guide.cancellationPolicy?.trim().isNotEmpty == true
                                  ? guide.cancellationPolicy!.trim()
                                  : 'Free cancellation window: ${guide.freeCancellationHours} hours before tour start.',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (_availability != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _availability!.guideIsAvailable
                                    ? 'Calendar synced (${_availability!.days.where((d) => d.isBookable).length} open day(s) in current window).'
                                    : 'Guide is currently paused for new bookings.',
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
                      ListingReviewsSection(listingId: guide.id),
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
                                'Guide Contact',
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
                              if (_contact!.privacyNote.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _contact!.privacyNote,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          key: const Key('guide_detail_book_btn'),
                          onPressed: guide.isAvailable
                              ? () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TourGuideBookingScreen(
                                        guideId: guide.id,
                                        initialDetail: guide,
                                        guideService: _service,
                                        storageService: _storageService,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(
                            guide.isAvailable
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
