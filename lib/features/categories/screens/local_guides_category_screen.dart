import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../tour_guides/models/tour_guide_models.dart';
import '../../tour_guides/screens/tour_guide_booking_screen.dart';
import '../../tour_guides/screens/tour_guide_detail_screen.dart';
import '../../tour_guides/services/tour_guide_api_service.dart';
import '../widgets/category_page_scaffold.dart';

class LocalGuidesCategoryScreen extends StatefulWidget {
  final TourGuideApiService? guideService;
  final SecureStorageService? storageService;

  const LocalGuidesCategoryScreen({
    super.key,
    this.guideService,
    this.storageService,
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
  String _selectedLanguage = 'All Languages';
  String _selectedCategory = 'all';
  String _selectedSort = 'recommended';

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  int _page = 1;
  int? _nextOffset;
  int _requestSequence = 0;
  bool _hasMore = false;
  List<TourGuideSummaryModel> _items = [];

  static const Map<String, String> _languageCodeMap = {
    'english': 'en',
    'sinhala': 'si',
    'tamil': 'ta',
    'german': 'de',
    'french': 'fr',
  };

  static const _districts = [
    'All',
    'Kandy',
    'Jaffna',
    'Ella',
    'Galle',
    'Colombo',
  ];
  static const _languages = [
    'All Languages',
    'English',
    'Sinhala',
    'Tamil',
    'German',
    'French',
  ];
  static const _categories = [
    ('all', 'All Specialties'),
    ('cultural_heritage', 'Cultural & Heritage'),
    ('adventure_nature', 'Adventure & Nature'),
    ('city_village', 'City & Village'),
    ('wildlife_eco', 'Wildlife & Eco'),
  ];
  static const _sortOptions = [
    (value: 'recommended', label: 'Recommended'),
    (value: 'price_asc', label: 'Price: Low-High'),
    (value: 'experience_desc', label: 'Most Experienced'),
  ];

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

  bool get _hasClientSideFilterOrSort =>
      _selectedLanguage != 'All Languages' ||
      _selectedCategory != 'all' ||
      _searchController.text.trim().isNotEmpty ||
      _selectedSort != 'recommended';

  bool _matchesLocation(TourGuideSummaryModel guide, String location) {
    final target = location.trim().toLowerCase();
    if (target.isEmpty || target == 'all') return true;
    if (guide.baseDistrict.trim().toLowerCase() == target ||
        guide.baseCity.trim().toLowerCase() == target) {
      return true;
    }
    return guide.serviceAreas.any(
      (area) =>
          area.district.trim().toLowerCase() == target ||
          area.city.trim().toLowerCase() == target ||
          area.province.trim().toLowerCase() == target,
    );
  }

  bool _matchesLanguage(TourGuideSummaryModel guide, String language) {
    final target = language.trim().toLowerCase();
    if (target.isEmpty || target == 'all languages') return true;
    final targetCode = _languageCodeMap[target];
    return guide.languages.any((lang) {
      final name = lang.languageName.trim().toLowerCase();
      final code = lang.languageCode.trim().toLowerCase();
      return name == target ||
          name.contains(target) ||
          (targetCode != null && code == targetCode);
    });
  }

  bool _matchesSpecialty(TourGuideSummaryModel guide, String category) {
    final target = category.trim().toLowerCase();
    if (target.isEmpty || target == 'all') return true;
    if (guide.categories.any((c) => c.trim().toLowerCase() == target)) {
      return true;
    }
    final normalizedLabel = target.replaceAll('_', ' ');
    return (guide.specialties ?? '').toLowerCase().contains(normalizedLabel);
  }

  bool _matchesSearch(TourGuideSummaryModel guide, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (guide.displayName.toLowerCase().contains(q) ||
        guide.businessName.toLowerCase().contains(q) ||
        guide.baseDistrict.toLowerCase().contains(q) ||
        guide.baseCity.toLowerCase().contains(q) ||
        guide.bio.toLowerCase().contains(q) ||
        (guide.specialties ?? '').toLowerCase().contains(q)) {
      return true;
    }
    if (guide.serviceAreas.any(
      (a) =>
          a.district.toLowerCase().contains(q) ||
          a.city.toLowerCase().contains(q) ||
          a.province.toLowerCase().contains(q),
    )) {
      return true;
    }
    return guide.categories.any(
      (c) =>
          c.toLowerCase().contains(q) ||
          c.replaceAll('_', ' ').toLowerCase().contains(q),
    );
  }

  List<TourGuideSummaryModel> _applyFiltersAndSort(
    List<TourGuideSummaryModel> source,
  ) {
    final seenIds = <int>{};
    final filtered = <TourGuideSummaryModel>[];
    final query = _searchController.text;

    for (final guide in source) {
      if (!seenIds.add(guide.id)) continue;
      if (_selectedDistrict != 'All' &&
          !_matchesLocation(guide, _selectedDistrict)) {
        continue;
      }
      if (_selectedLanguage != 'All Languages' &&
          !_matchesLanguage(guide, _selectedLanguage)) {
        continue;
      }
      if (_selectedCategory != 'all' &&
          !_matchesSpecialty(guide, _selectedCategory)) {
        continue;
      }
      if (query.trim().isNotEmpty && !_matchesSearch(guide, query)) {
        continue;
      }
      filtered.add(guide);
    }

    if (_selectedSort == 'price_asc') {
      filtered.sort((a, b) {
        final pa = a.minPackagePrice ?? a.dailyRate;
        final pb = b.minPackagePrice ?? b.dailyRate;
        return pa.compareTo(pb);
      });
    } else if (_selectedSort == 'experience_desc') {
      filtered.sort(
        (a, b) => b.yearsOfExperience.compareTo(a.yearsOfExperience),
      );
    }

    return filtered;
  }

  Future<void> _fetchGuides({required bool reset}) async {
    if (!reset && (_isLoadingMore || !_hasMore)) return;
    final requestId = ++_requestSequence;
    if (reset) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _page = 1;
        _nextOffset = null;
        _hasMore = false;
      });
    } else {
      setState(() => _isLoadingMore = true);
    }

    final districtParam = _selectedDistrict == 'All' ? null : _selectedDistrict;
    final languageParam = _selectedLanguage == 'All Languages'
        ? null
        : _selectedLanguage;
    final categoryParam = _selectedCategory == 'all' ? null : _selectedCategory;
    final queryText = _searchController.text.trim();

    try {
      if (reset && _hasClientSideFilterOrSort) {
        final collected = <TourGuideSummaryModel>[];
        final seenOffsets = <int>{};
        int pageNum = 1;
        int? offsetCursor;
        const int maxPages = 10;

        while (pageNum <= maxPages) {
          final result = await _service.listTourGuides(
            page: pageNum,
            pageSize: 50,
            offset: offsetCursor,
            q: queryText.isNotEmpty ? queryText : null,
            district: districtParam,
            language: languageParam,
            category: categoryParam,
            sortBy: _selectedSort,
          );
          if (!mounted || requestId != _requestSequence) return;
          collected.addAll(result.items);

          final nextOff = result.nextOffset;
          final hasNextOffset = nextOff != null && seenOffsets.add(nextOff);
          final hasNextPage =
              nextOff == null &&
              result.hasMore &&
              result.page < result.totalPages;
          if (!hasNextOffset && !hasNextPage) break;

          offsetCursor = nextOff;
          pageNum++;
        }

        if (!mounted || requestId != _requestSequence) return;
        final filtered = _applyFiltersAndSort(collected);
        setState(() {
          _items = filtered;
          _page = 1;
          _nextOffset = null;
          _hasMore = false;
          _isLoading = false;
          _isLoadingMore = false;
        });
        return;
      }

      final targetPage = reset ? 1 : _page + 1;
      final result = await _service.listTourGuides(
        page: targetPage,
        pageSize: 10,
        offset: reset ? null : _nextOffset,
        q: queryText.isNotEmpty ? queryText : null,
        district: districtParam,
        language: languageParam,
        category: categoryParam,
        sortBy: _selectedSort,
      );
      if (!mounted || requestId != _requestSequence) return;

      final combined = reset ? result.items : [..._items, ...result.items];
      final filtered = _applyFiltersAndSort(combined);
      setState(() {
        _items = filtered;
        _page = result.page;
        _nextOffset = result.nextOffset;
        _hasMore = result.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } on ApiError catch (e) {
      if (!mounted || requestId != _requestSequence) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestSequence) return;
      setState(() {
        _errorMessage = 'Could not load tour guides right now.';
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _fetchGuides(reset: true);
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedDistrict = 'All';
      _selectedLanguage = 'All Languages';
      _selectedCategory = 'all';
      _selectedSort = 'recommended';
    });
    _fetchGuides(reset: true);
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
                hintText: 'Search guides, locations, specialties...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.primaryNavy,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: _clearFilters,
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
            onSelected: (val) {
              setState(() => _selectedDistrict = val);
              _fetchGuides(reset: true);
            },
          ),
          const SizedBox(height: 6),
          CategoryChipFilterRow(
            options: _languages,
            selected: _selectedLanguage,
            onSelected: (val) {
              setState(() => _selectedLanguage = val);
              _fetchGuides(reset: true);
            },
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length + _sortOptions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                if (idx < _categories.length) {
                  final cat = _categories[idx];
                  return ChoiceChip(
                    label: Text(cat.$2),
                    selected: _selectedCategory == cat.$1,
                    onSelected: (_) {
                      setState(() => _selectedCategory = cat.$1);
                      _fetchGuides(reset: true);
                    },
                  );
                }
                final sortOpt = _sortOptions[idx - _categories.length];
                return ChoiceChip(
                  label: Text(sortOpt.label),
                  selected: _selectedSort == sortOpt.value,
                  onSelected: (_) {
                    setState(() => _selectedSort = sortOpt.value);
                    _fetchGuides(reset: true);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),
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
                                : const Text('Load More Guides'),
                          ),
                        );
                      }
                      final guide = _items[idx];
                      return _RealTourGuideCard(
                        item: guide,
                        onViewDetails: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TourGuideDetailScreen(
                                guideId: guide.id,
                                initialSummary: guide,
                                guideService: _service,
                                storageService: _storageService,
                              ),
                            ),
                          );
                        },
                        onBookTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TourGuideBookingScreen(
                                guideId: guide.id,
                                initialSummary: guide,
                                guideService: _service,
                                storageService: _storageService,
                              ),
                            ),
                          );
                        },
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
            child:
                item.primaryImageUrl != null &&
                    item.primaryImageUrl!.trim().isNotEmpty
                ? CeylonGoNetworkImage(
                    imageUrl: item.primaryImageUrl!,
                    fit: BoxFit.cover,
                  )
                : Container(
                    color: AppTheme.primarySubtle,
                    child: const Icon(
                      Icons.person_outline_rounded,
                      size: 48,
                      color: AppTheme.primaryNavy,
                    ),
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
                  '${item.currency} ${item.dailyRate.toStringAsFixed(0)} / day',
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
                          item.isAvailable ? 'Book Guide' : 'Unavailable',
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
