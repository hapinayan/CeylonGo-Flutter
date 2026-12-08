import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/provider_profile_model.dart';
import '../models/vendor_models.dart';
import '../services/provider_api_service.dart';
import '../services/vendor_demo_service.dart';

/// Vendor Reviews & Ratings Screen
/// Uses `GET /api/v1/providers/me/reviews` and `/summary` when a real provider
/// JWT is active; preserves `VendorDemoService` in Demo Mode.
class VendorReviewsScreen extends StatefulWidget {
  final ProviderApiService? providerService;
  final SecureStorageService? storageService;

  const VendorReviewsScreen({
    super.key,
    this.providerService,
    this.storageService,
  });

  @override
  State<VendorReviewsScreen> createState() => _VendorReviewsScreenState();
}

class _VendorReviewsScreenState extends State<VendorReviewsScreen> {
  final VendorDemoService _service = VendorDemoService.instance;
  late final ProviderApiService _apiService;
  late final SecureStorageService _storageService;

  int? _ratingFilter; // null = All, 1..5
  bool _useRealApi = false;
  bool _isLoadingApi = false;
  String? _accessToken;
  String? _apiError;
  ProviderRealReviewSummaryModel? _summary;
  List<ProviderRealReviewItemModel> _apiReviews = const [];

  @override
  void initState() {
    super.initState();
    _apiService = widget.providerService ?? ProviderApiService();
    _storageService = widget.storageService ?? SecureStorageService();
    _initSession();
  }

  Future<void> _initSession() async {
    String? token;
    try {
      token = await _storageService.getToken().timeout(
            const Duration(milliseconds: 200),
            onTimeout: () => null,
          );
    } catch (_) {}
    if (!mounted) return;
    if (token != null &&
        token.trim().isNotEmpty &&
        !token.trim().startsWith('demo-')) {
      setState(() {
        _useRealApi = true;
        _accessToken = token!.trim();
      });
      await _loadRealReviews();
    }
  }

  Future<void> _handleUnauthorized() async {
    try {
      if (!await _storageService.clearIfTokenMatches(_accessToken)) return;
    } on SecureStorageException catch (_) {}
    VendorDemoService.instance.signOutVendor();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/vendor/login',
      (route) => false,
    );
  }

  Future<void> _loadRealReviews() async {
    final token = _accessToken;
    if (!_useRealApi || token == null) return;
    setState(() {
      _isLoadingApi = true;
      _apiError = null;
    });
    try {
      final results = await Future.wait([
        _apiService.getProviderReviewSummary(token),
        _apiService.getProviderReviews(token, minRating: _ratingFilter),
      ]);
      if (!mounted) return;
      setState(() {
        _isLoadingApi = false;
        _summary = results[0] as ProviderRealReviewSummaryModel;
        _apiReviews = (results[1] as ProviderRealReviewListModel).items;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() {
        _isLoadingApi = false;
        _apiError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingApi = false;
        _apiError = 'Unable to load reviews right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_useRealApi) {
      return _buildRealScaffold();
    }
    final allReviews = _service.reviews;
    final total = allReviews.length;
    final avg = total == 0
        ? 0.0
        : allReviews.fold<int>(0, (s, r) => s + r.rating) / total;

    final List<VendorReview> filtered = _ratingFilter == null
        ? allReviews
        : allReviews.where((r) => r.rating == _ratingFilter).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Reviews & Ratings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          avg.toStringAsFixed(1),
                          key: const Key('reviews_avg_rating'),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFF59E0B),
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '$total sample review${total == 1 ? '' : 's'} (Demo Mode)',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...List.generate(5, (idx) {
                      final stars = 5 - idx;
                      final count =
                          allReviews.where((r) => r.rating == stars).length;
                      final ratio = total == 0 ? 0.0 : count / total;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '$stars★',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 7,
                                  backgroundColor: const Color(0xFFE2E8F0),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF0A4DF5),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 20,
                              child: Text(
                                '$count',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [null, 5, 4, 3, 2, 1].map((rating) {
                    final isSelected = _ratingFilter == rating;
                    final label = rating == null ? 'All' : '$rating★';
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key(
                          rating == null
                              ? 'reviews_filter_all'
                              : 'reviews_filter_$rating',
                        ),
                        label: Text(label),
                        selected: isSelected,
                        selectedColor: const Color(0xFF0A4DF5),
                        backgroundColor: const Color(0xFFF8FAFC),
                        checkmarkColor: Colors.white,
                        labelStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : AppTheme.primaryNavy,
                        ),
                        onSelected: (_) =>
                            setState(() => _ratingFilter = rating),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Container(
                  key: const Key('reviews_empty_state'),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.rate_review_outlined,
                        size: 36,
                        color: Color(0xFF94A3B8),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'No reviews match this rating filter.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map(
                  (r) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDBEAFE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.customerName,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                            ),
                            Text(
                              '${r.rating}★',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${r.listingTitle} • ${r.dateLabel}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0A4DF5),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          r.comment,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRealScaffold() {
    final avg = _summary?.averageRating ?? 0.0;
    final total = _summary?.totalReviews ?? 0;
    final dist = _summary?.distribution ?? const <int, int>{};

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Reviews & Ratings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: SafeArea(
        child: _isLoadingApi
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryNavy),
              )
            : _apiError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_apiError!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            key: const Key('vendor_reviews_retry_btn'),
                            onPressed: _loadRealReviews,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadRealReviews,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  Border.all(color: const Color(0xFFDBEAFE)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      avg.toStringAsFixed(1),
                                      key: const Key('reviews_avg_rating'),
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 30,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.star_rounded,
                                      color: Color(0xFFF59E0B),
                                      size: 28,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '$total verified review${total == 1 ? '' : 's'}',
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ...List.generate(5, (idx) {
                                  final stars = 5 - idx;
                                  final count = dist[stars] ?? 0;
                                  final ratio = total == 0 ? 0.0 : count / total;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 28,
                                          child: Text(
                                            '$stars★',
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryNavy,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            child: LinearProgressIndicator(
                                              value: ratio,
                                              minHeight: 7,
                                              backgroundColor:
                                                  const Color(0xFFE2E8F0),
                                              valueColor:
                                                  const AlwaysStoppedAnimation<
                                                      Color>(Color(0xFF0A4DF5)),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        SizedBox(
                                          width: 20,
                                          child: Text(
                                            '$count',
                                            textAlign: TextAlign.end,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 12,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Provider review replies are not supported by the current backend.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [null, 5, 4, 3, 2, 1].map((rating) {
                                final isSelected = _ratingFilter == rating;
                                final label =
                                    rating == null ? 'All' : '$rating★';
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    key: Key(
                                      rating == null
                                          ? 'reviews_filter_all'
                                          : 'reviews_filter_$rating',
                                    ),
                                    label: Text(label),
                                    selected: isSelected,
                                    selectedColor: const Color(0xFF0A4DF5),
                                    backgroundColor: const Color(0xFFF8FAFC),
                                    checkmarkColor: Colors.white,
                                    onSelected: (_) {
                                      setState(() => _ratingFilter = rating);
                                      _loadRealReviews();
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_apiReviews.isEmpty)
                            Container(
                              key: const Key('reviews_empty_state'),
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: const Text(
                                'No reviews found.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            )
                          else
                            ..._apiReviews.map((r) {
                              final dateStr = r.createdAt != null
                                  ? '${r.createdAt!.year}-${r.createdAt!.month.toString().padLeft(2, '0')}-${r.createdAt!.day.toString().padLeft(2, '0')}'
                                  : 'Recent';
                              return Container(
                                key: Key('real_review_card_${r.id}'),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFDBEAFE),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            r.reviewerName,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.primaryNavy,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${r.rating.toStringAsFixed(1)}★',
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFF59E0B),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${r.listingTitle ?? 'Listing'} • $dateStr',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF0A4DF5),
                                      ),
                                    ),
                                    if (r.title != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        r.title!,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.primaryNavy,
                                        ),
                                      ),
                                    ],
                                    if (r.comment != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        r.comment!,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}

