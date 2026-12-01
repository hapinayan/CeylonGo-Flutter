import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../models/eco_experience_models.dart';
import '../services/eco_tourism_api_service.dart';
import 'eco_booking_screen.dart';

class EcoExperienceDetailScreen extends StatefulWidget {
  final int experienceId;
  final EcoExperienceSummaryModel? initialSummary;
  final EcoTourismApiService? ecoService;
  final SecureStorageService? storageService;

  const EcoExperienceDetailScreen({
    super.key,
    required this.experienceId,
    this.initialSummary,
    this.ecoService,
    this.storageService,
  });

  @override
  State<EcoExperienceDetailScreen> createState() =>
      _EcoExperienceDetailScreenState();
}

class _EcoExperienceDetailScreenState extends State<EcoExperienceDetailScreen> {
  late final SecureStorageService _storageService;
  late final EcoTourismApiService _service;

  EcoExperienceDetailModel? _detail;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.ecoService ??
        EcoTourismApiService(storageService: _storageService);
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final detail = await _service.getEcoExperienceDetail(widget.experienceId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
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
        _errorMessage = 'Could not load eco experience details.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final eco = _detail;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: Text(
          eco?.title ?? widget.initialSummary?.title ?? 'Eco Experience',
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
          : _errorMessage != null || eco == null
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
                          _errorMessage ?? 'Eco experience not found.',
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
                          child: eco.primaryImageUrl != null
                              ? CeylonGoNetworkImage(
                                  imageUrl: eco.primaryImageUrl!,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: AppTheme.primarySubtle,
                                  child: const Icon(
                                    Icons.eco_outlined,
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
                            eco.title,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          if (eco.hasVerifiedEcoBadge)
                            const Chip(
                              avatar: Icon(
                                Icons.verified_rounded,
                                size: 16,
                                color: AppTheme.successGreen,
                              ),
                              label: Text('Verified Eco Badge'),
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
                              '${eco.displayLocation} • ${eco.durationHours.toStringAsFixed(1)}h',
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
                            Text(
                              '${eco.currency} ${eco.basePrice.toStringAsFixed(0)} (${eco.pricingType.replaceAll('_', ' ')})',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            Chip(
                              label: Text(
                                '${eco.minParticipants}-${eco.maxGroupSize} travelers',
                              ),
                              backgroundColor: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      if (eco.description != null &&
                          eco.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'About this experience',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          eco.description!.trim(),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            color: AppTheme.textSecondary,
                            height: 1.45,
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
                              'Environmental & Wildlife Guidelines',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            if (eco.environmentalGuidelines.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                eco.environmentalGuidelines.trim(),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                            if (eco.wildlifeSafetySummary.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                eco.wildlifeSafetySummary.trim(),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                            if (eco.conservationFactualContribution != null &&
                                eco.conservationFactualContribution!
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Conservation: ${eco.conservationFactualContribution!.trim()}',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              eco.cancellationPolicy?.trim().isNotEmpty == true
                                  ? eco.cancellationPolicy!.trim()
                                  : 'Free cancellation window: ${eco.freeCancellationHours} hours before start.',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (eco.providerBusinessName != null &&
                          eco.providerBusinessName!.trim().isNotEmpty) ...[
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
                                'Eco Operator',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                eco.providerBusinessName!,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              if (eco.providerPhone != null &&
                                  eco.providerPhone!.trim().isNotEmpty)
                                Text(
                                  'Phone: ${eco.providerPhone}',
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
                          key: const Key('eco_detail_book_btn'),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EcoBookingScreen(
                                  experienceId: eco.id,
                                  initialDetail: eco,
                                  ecoService: _service,
                                  storageService: _storageService,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: const Text(
                            'View Available Slots & Reserve',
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
