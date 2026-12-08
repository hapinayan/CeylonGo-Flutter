import '../models/discovery_models.dart'
    show formatLkrAmount, guidePricingLabel;
import '../../bookings/services/booking_payment_service.dart';
import '../services/discovery_service.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../tour_guides/models/tour_guide_models.dart';
import './tour_guide_detail_screen.dart';
import '../../tour_guides/services/tour_guide_api_service.dart';
import '../widgets/category_page_scaffold.dart';

class LocalGuidesCategoryScreen extends StatefulWidget {
  final TourGuideApiService? guideService;
  final SecureStorageService? storageService;
  final BookingPaymentService? bookingService;

  const LocalGuidesCategoryScreen({
    super.key,
    this.guideService,
    this.storageService,
    this.bookingService,
  });

  @override
  State<LocalGuidesCategoryScreen> createState() =>
      _LocalGuidesCategoryScreenState();
}

class _LocalGuidesCategoryScreenState extends State<LocalGuidesCategoryScreen> {
  late final SecureStorageService _storageService;
  late final TourGuideApiService _service;

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  String _selectedDistrict = 'All';

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _loadMoreFailed = false;
  String? _errorMessage;
  int? _nextOffset;
  int _requestVersion = 0;
  bool _hasMore = false;
  List<TourGuideSummaryModel> _items = [];

  static const _districts = [
    'All',
    'Ampara',
    'Anuradhapura',
    'Badulla',
    'Batticaloa',
    'Colombo',
    'Galle',
    'Gampaha',
    'Hambantota',
    'Jaffna',
    'Kalutara',
    'Kandy',
    'Kegalle',
    'Kilinochchi',
    'Kurunegala',
    'Mannar',
    'Matale',
    'Matara',
    'Monaragala',
    'Mullaitivu',
    'Nuwara Eliya',
    'Polonnaruwa',
    'Puttalam',
    'Ratnapura',
    'Trincomalee',
    'Vavuniya',
  ];
  final _districtChip = GlobalKey();
  bool _districtFromSearch = false;
  String _language = '';
  String _sort = 'newest';
  final _languages = <String>{};
  Future<List<TourGuideSummaryModel>>? _catalog;
  final _catalogPages = <int, TourGuideListResponseModel>{};

  Future<List<TourGuideSummaryModel>> _readCatalog() async {
    final items = <int, TourGuideSummaryModel>{};
    int? offset = 0;
    do {
      final cursor = offset!;
      final page =
          _catalogPages[cursor] ??
          await _service.listTourGuides(offset: cursor, pageSize: 100);
      for (final item in page.items) {
        items.putIfAbsent(item.id, () => item);
      }
      offset = page.nextOffset;
      if (offset != null && offset <= cursor) {
        throw const FormatException('Invalid guide discovery cursor.');
      }
      _catalogPages[cursor] = page;
    } while (offset != null);
    return items.values.toList();
  }

  String _normalize(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service =
        widget.guideService ??
        TourGuideApiService(storageService: _storageService);
    _fetchGuides(reset: true);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchGuides({required bool reset}) async {
    if (!reset && (_isLoading || _isLoadingMore || !_hasMore)) return;
    final requestVersion = ++_requestVersion;
    if (reset) {
      setState(() {
        _isLoading = true;
        _loadMoreFailed = false;
        _errorMessage = null;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() {
        _isLoadingMore = true;
        _loadMoreFailed = false;
      });
    }

    try {
      final catalog = _catalog ??= _readCatalog();
      final all = await catalog.onError((Object error, StackTrace stack) {
        if (identical(_catalog, catalog)) _catalog = null;
        Error.throwWithStackTrace(error, stack);
      });
      if (!mounted || requestVersion != _requestVersion) return;
      final term = _normalize(_searchController.text);
      final matches = all.where((item) {
        return (_selectedDistrict == 'All' ||
                _normalize(item.baseDistrict) ==
                    _normalize(_selectedDistrict)) &&
            (_language.isEmpty ||
                item.languages.any((lang) => lang.languageName == _language)) &&
            [
              item.displayName,
              item.businessName,
              item.baseCity,
              item.baseDistrict,
            ].any((value) => _normalize(value).contains(term));
      }).toList();
      if (_sort != 'newest') {
        matches.sort((a, b) {
          final left = a.minPackagePrice;
          final right = b.minPackagePrice;
          if (left == null) return right == null ? b.id.compareTo(a.id) : 1;
          if (right == null) return -1;
          final order = left.compareTo(right);
          return order == 0
              ? b.id.compareTo(a.id)
              : _sort == 'price_asc'
              ? order
              : -order;
        });
      }
      final offset = reset ? 0 : _nextOffset!;
      final next = matches.skip(offset).take(10).toList();
      setState(() {
        _languages.addAll(
          all
              .expand((item) => item.languages)
              .map((language) => language.languageName)
              .where((name) => name.isNotEmpty),
        );
        _items = reset ? next : [..._items, ...next];
        _nextOffset = offset + next.length;
        _hasMore = _nextOffset! < matches.length;
        _isLoading = false;
        _isLoadingMore = false;
        _loadMoreFailed = false;
      });
    } on ApiError catch (e) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        if (reset) {
          _errorMessage = e.message;
        } else {
          _loadMoreFailed = true;
        }
        _isLoading = false;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        if (reset) {
          _errorMessage = 'Could not load tour guides right now.';
        } else {
          _loadMoreFailed = true;
        }
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _revealDistrict() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _districtChip.currentContext;
      if (mounted && chip != null) {
        Scrollable.ensureVisible(
          chip,
          alignment: .5,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  void _onSearchChanged(String text) {
    _searchDebounce?.cancel();
    ++_requestVersion;
    final previous = _selectedDistrict;
    final exact = _districts
        .skip(1)
        .where((district) => _normalize(district) == _normalize(text))
        .firstOrNull;
    setState(() {
      if (exact != null) {
        if (exact != previous) _districtFromSearch = true;
        _selectedDistrict = exact;
      } else if (_districtFromSearch) {
        _selectedDistrict = 'All';
        _districtFromSearch = false;
      }
      _isLoading = true;
    });
    if (previous != _selectedDistrict) _revealDistrict();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _fetchGuides(reset: true);
    });
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _selectedDistrict = 'All';
    _districtFromSearch = false;
    _sort = 'newest';
    _language = '';
    _revealDistrict();
    _fetchGuides(reset: true);
  }

  void _openListing(int listingId, {bool openBooking = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TourGuideDetailScreen(
          listingId: listingId,
          openBooking: openBooking,
          discoveryService: DiscoveryService(
            apiClient: _service.discoveryClient,
          ),
          bookingService:
              widget.bookingService ??
              BookingPaymentService(apiClient: _service.discoveryClient),
          storageService: _storageService,
        ),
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
        leading: IconButton(
          key: const Key('category_back_btn'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppTheme.primaryNavy,
            size: 24,
          ),
        ),
        title: const Text(
          'Local Guides',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              key: const Key('guides_search_field'),
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search by guide name, district or town',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.primaryNavy,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: true,
              ),
            ),
          ),
          CategoryChipFilterRow(
            options: _districts,
            selected: _selectedDistrict,
            selectedChipKey: _districtChip,
            onSelected: (val) {
              _searchDebounce?.cancel();
              if (_districtFromSearch && val != _selectedDistrict) {
                _searchController.clear();
              }
              _districtFromSearch = false;
              _selectedDistrict = val;
              _fetchGuides(reset: true);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _language,
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('All languages'),
                      ),
                      for (final language in (_languages.toList()..sort()))
                        DropdownMenuItem(
                          value: language,
                          child: Text(language),
                        ),
                    ],
                    onChanged: (value) {
                      _searchDebounce?.cancel();
                      _language = value!;
                      _fetchGuides(reset: true);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _sort,
                    items: const [
                      DropdownMenuItem(value: 'newest', child: Text('Newest')),
                      DropdownMenuItem(
                        value: 'price_asc',
                        child: Text('Price low to high'),
                      ),
                      DropdownMenuItem(
                        value: 'price_desc',
                        child: Text('Price high to low'),
                      ),
                    ],
                    onChanged: (value) {
                      _searchDebounce?.cancel();
                      _sort = value!;
                      _fetchGuides(reset: true);
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_sort != 'newest')
            const Text('Sorted by lowest package price. Pricing units vary.'),
          const SizedBox(height: 8),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.primaryNavy,
                    ),
                  )
                : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_outlined,
                            size: 46,
                            color: AppTheme.errorRed,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            key: const Key('guides_retry_btn'),
                            onPressed: () => _fetchGuides(reset: true),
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
                : _items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.person_search_outlined,
                            size: 46,
                            color: AppTheme.textSecondary,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'No tour guides found matching your filters.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _clearFilters,
                            child: const Text('Reset Filters'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: _items.length + (_hasMore ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      if (idx == _items.length) {
                        return Center(
                          child: OutlinedButton(
                            onPressed: _isLoadingMore
                                ? null
                                : () => _fetchGuides(reset: false),
                            child: _isLoadingMore
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _loadMoreFailed
                                        ? 'Retry loading more'
                                        : 'Load More Guides',
                                  ),
                          ),
                        );
                      }
                      final guide = _items[idx];
                      return _RealTourGuideCard(
                        item: guide,
                        onViewDetails: () => _openListing(guide.id),
                        onBookTap: () =>
                            _openListing(guide.id, openBooking: true),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _RealTourGuideCard extends StatelessWidget {
  final TourGuideSummaryModel item;
  final VoidCallback onViewDetails;
  final VoidCallback onBookTap;

  const _RealTourGuideCard({
    required this.item,
    required this.onViewDetails,
    required this.onBookTap,
  });

  @override
  Widget build(BuildContext context) {
    final languageSummary = item.languages
        .map((l) => l.languageName)
        .where((n) => n.trim().isNotEmpty)
        .join(' • ');

    return Container(
      key: Key('real_guide_card_${item.id}'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 150,
            child: CeylonGoNetworkImage(
              imageUrl: item.primaryImageUrl ?? '',
              fallbackIcon: Icons.person_outline_rounded,
              fallbackLabel: 'No image available',
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayName,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.displayLocation}${item.experienceLabel.isNotEmpty ? ' • ${item.experienceLabel}' : ''}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (languageSummary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Languages: $languageSummary',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  item.minPackagePrice == null ||
                          item.minPackagePricingType == null
                      ? 'Package price unavailable'
                      : '${item.activePackagesCount > 1 ? 'From ' : ''}${formatLkrAmount(item.minPackagePrice)} ${guidePricingLabel(item.minPackagePricingType)}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: Key('guide_details_btn_${item.id}'),
                        onPressed: onViewDetails,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryNavy,
                          side: const BorderSide(color: AppTheme.primaryNavy),
                        ),
                        child: const Text('View Profile'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        key: Key('guide_book_btn_${item.id}'),
                        onPressed: item.isAvailable ? onBookTap : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryNavy,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(
                          item.isAvailable
                              ? 'Book Guide'
                              : 'No packages available',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
