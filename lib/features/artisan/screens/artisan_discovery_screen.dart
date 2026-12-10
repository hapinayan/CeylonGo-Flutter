import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../home/widgets/home_bottom_navigation_bar.dart';
import '../models/artisan_listing_model.dart';
import '../services/artisan_demo_service.dart';
import '../services/artisan_location_service.dart';
import '../services/artisan_service.dart';
import '../widgets/artisan_demo_banner.dart';
import '../widgets/artisan_listing_card.dart';
import 'artisan_business_detail_screen.dart';
import 'artisan_product_catalog_screen.dart';
import 'artisan_wishlist_screen.dart';

const _sriLankanDistricts = <String>[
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

class ArtisanDiscoveryScreen extends StatefulWidget {
  final ArtisanService? artisanService;
  final ArtisanLocationService? locationService;
  final bool showBottomNav;

  const ArtisanDiscoveryScreen({
    super.key,
    this.artisanService,
    this.locationService,
    this.showBottomNav = true,
  });

  @override
  State<ArtisanDiscoveryScreen> createState() => _ArtisanDiscoveryScreenState();
}

class _ArtisanDiscoveryScreenState extends State<ArtisanDiscoveryScreen> {
  late final ArtisanService _artisanService;
  late final ArtisanLocationService _locationService;

  // Filter State
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _selectedDistrict = 'All';
  String _sortBy = 'newest';
  bool _districtSelectedFromSearch = false;
  bool _featuredOnly = false;
  bool _isNearbyMode = false;
  bool _isAcquiringLocation = false;
  double? _userLatitude;
  double? _userLongitude;
  final double _searchRadiusKm = 50.0;

  // Data State
  List<ArtisanListingSummary> _listings = [];
  List<ArtisanListingSummary> _featuredListings = [];
  List<String> _categories = ['All'];

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  String? _loadMoreError;

  int _currentPage = 1;
  int _totalPages = 1;
  int _totalListings = 0;
  int _featuredTotal = 0;
  int? _showcaseTotal;
  int _requestGeneration = 0;
  Timer? _searchDebounce;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _artisanService =
        widget.artisanService ??
        (ArtisanDemoService.isDemoMode
            ? ArtisanDemoService.instance
            : ArtisanService());
    _locationService = widget.locationService ?? ArtisanLocationService();
    _scrollController.addListener(_onScroll);
    _loadInitialData();
    _loadShowcaseCount();
  }

  Future<void> _loadShowcaseCount() async {
    try {
      final pagination = await _artisanService.getShowcaseItems(
        page: 1,
        pageSize: 1,
      );
      if (mounted) setState(() => _showcaseTotal = pagination.total);
    } catch (_) {
      // Unknown catalog state keeps Browse All Products available.
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoading &&
        !_isLoadingMore &&
        _currentPage < _totalPages) {
      _loadMore();
    }
  }

  Future<void> _loadInitialData() async {
    _searchDebounce?.cancel();
    final generation = ++_requestGeneration;
    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _errorMessage = null;
      _loadMoreError = null;
    });

    try {
      final futures = await Future.wait([
        _artisanService.getCategories().catchError((_) => <String>[]),
        _artisanService
            .getFeaturedListings(pageSize: 6)
            .catchError(
              (_) => const ArtisanListingPagination(
                items: [],
                total: 0,
                page: 1,
                pageSize: 6,
                totalPages: 0,
              ),
            ),
        _fetchListingsPage(1),
      ]);

      final fetchedCategories = futures[0] as List<String>;
      final featuredPagination = futures[1] as ArtisanListingPagination;
      final listingsPagination = futures[2] as ArtisanListingPagination;

      if (mounted) {
        setState(() {
          _categories = ['All', ...fetchedCategories];
          _featuredListings = featuredPagination.items;
          _featuredTotal = featuredPagination.items.isEmpty
              ? 0
              : featuredPagination.total;
          if (generation == _requestGeneration) {
            _listings = listingsPagination.items;
            _currentPage = listingsPagination.page;
            _totalPages = listingsPagination.totalPages;
            _totalListings = listingsPagination.total;
            _isLoading = false;
          }
        });
      }
    } catch (e) {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<ArtisanListingPagination> _fetchListingsPage(int page) async {
    final rawSearch = _searchController.text.trim();
    final exactDistrict = _districtForSearch(rawSearch);
    final search = _isNearbyMode || exactDistrict == null ? rawSearch : null;
    if (_isNearbyMode && _userLatitude != null && _userLongitude != null) {
      final nearbyResult = await _artisanService.getNearbyListings(
        latitude: _userLatitude!,
        longitude: _userLongitude!,
        radiusKm: _searchRadiusKm,
        category: _selectedCategory == 'All' ? null : _selectedCategory,
        search: search?.isEmpty == true ? null : search,
        page: page,
        pageSize: 12,
      );
      return ArtisanListingPagination(
        items: nearbyResult.items,
        total: nearbyResult.total,
        page: nearbyResult.page,
        pageSize: nearbyResult.pageSize,
        totalPages: nearbyResult.totalPages,
      );
    }
    return _artisanService.getListings(
      search: search?.isEmpty == true ? null : search,
      district: _selectedDistrict == 'All' ? null : _selectedDistrict,
      category: _selectedCategory == 'All' ? null : _selectedCategory,
      isFeatured: _featuredOnly ? true : null,
      sortBy: _sortBy,
      page: page,
      pageSize: 12,
    );
  }

  Future<void> _toggleNearbyMode() async {
    if (_isNearbyMode) {
      setState(() {
        _isNearbyMode = false;
        _userLatitude = null;
        _userLongitude = null;
      });
      _applyFilters();
      return;
    }

    final consent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.location_on, color: AppTheme.accentOrange),
            SizedBox(width: 8),
            Text('Find Nearby Artisans'),
          ],
        ),
        content: const Text(
          'CeylonGo requests access to your device location to discover traditional craft workshops and artisan businesses near you.\n\nDo you want to share your location for nearby discovery?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Deny'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentOrange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow Location'),
          ),
        ],
      ),
    );

    if (consent != true) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Location permission was not granted. Showing all workshops by district.',
            ),
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    // Traveler granted consent: query actual device hardware GPS via ArtisanLocationService
    setState(() {
      _isAcquiringLocation = true;
    });

    final locationResult = await _locationService.getCurrentLocation();

    if (!mounted) return;

    setState(() {
      _isAcquiringLocation = false;
    });

    if (locationResult.isSuccess) {
      setState(() {
        _userLatitude = locationResult.latitude;
        _userLongitude = locationResult.longitude;
        _isNearbyMode = true;
      });
      _applyFilters();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            locationResult.errorMessage ??
                'Unable to obtain GPS location. Showing all workshops.',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _applyFilters() async {
    _searchDebounce?.cancel();
    final generation = ++_requestGeneration;
    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _errorMessage = null;
      _loadMoreError = null;
      _currentPage = 1;
    });

    try {
      final result = await _fetchListingsPage(1);
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _listings = result.items;
          _currentPage = result.page;
          _totalPages = result.totalPages;
          _totalListings = result.total;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final generation = _requestGeneration;
    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });

    try {
      final nextPage = _currentPage + 1;
      final result = await _fetchListingsPage(nextPage);
      if (mounted && generation == _requestGeneration) {
        setState(() {
          final knownIds = _listings.map((item) => item.id).toSet();
          _listings.addAll(result.items.where((item) => knownIds.add(item.id)));
          _currentPage = result.page;
          _totalPages = result.totalPages;
          _totalListings = result.total;
          _isLoadingMore = false;
        });
      }
    } catch (error) {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _isLoadingMore = false;
          _loadMoreError = error.toString();
        });
      }
    }
  }

  void _onSearchChanged(String value) {
    final matchedDistrict = _districtForSearch(value);
    _requestGeneration++;
    setState(() {
      if (matchedDistrict != null) {
        _selectedDistrict = matchedDistrict;
        _districtSelectedFromSearch = true;
        _isNearbyMode = false;
        _userLatitude = null;
        _userLongitude = null;
      } else if (_districtSelectedFromSearch) {
        _selectedDistrict = 'All';
        _districtSelectedFromSearch = false;
      }
    });
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _applyFilters);
  }

  String? _districtForSearch(String value) {
    final normalized = _normalizeDistrict(value);
    if (normalized.isEmpty) return null;
    for (final district in _sriLankanDistricts) {
      if (_normalizeDistrict(district) == normalized) return district;
    }
    return null;
  }

  String _normalizeDistrict(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _selectDistrict() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final height = MediaQuery.sizeOf(sheetContext).height * 0.78;
        final options = ['All', ..._sriLankanDistricts];
        return Container(
          height: height,
          decoration: const BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Choose a district',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryNavy,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('close_district_sheet'),
                      tooltip: 'Close district selector',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: GridView.builder(
                  key: const Key('district_grid'),
                  padding: const EdgeInsets.all(16),
                  itemCount: options.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisExtent: 52,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemBuilder: (context, index) {
                    final district = options[index];
                    final isSelected = _selectedDistrict == district;
                    return Semantics(
                      button: true,
                      selected: isSelected,
                      child: OutlinedButton(
                        key: Key(
                          'district_option_${district == 'All' ? 'all' : district.toLowerCase().replaceAll(' ', '_')}',
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: isSelected
                              ? AppTheme.primaryNavy
                              : AppTheme.backgroundWhite,
                          foregroundColor: isSelected
                              ? Colors.white
                              : AppTheme.primaryNavy,
                          side: BorderSide(
                            color: isSelected
                                ? AppTheme.primaryNavy
                                : AppTheme.borderSlate,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(sheetContext, district),
                        child: Text(
                          district == 'All' ? 'All Districts' : district,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (selected != null && mounted) {
      setState(() {
        _selectedDistrict = selected;
        _districtSelectedFromSearch = false;
        _isNearbyMode = false;
        _userLatitude = null;
        _userLongitude = null;
      });
      _applyFilters();
    }
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _selectedCategory = 'All';
      _selectedDistrict = 'All';
      _districtSelectedFromSearch = false;
      _featuredOnly = false;
      _sortBy = 'newest';
      _isNearbyMode = false;
      _userLatitude = null;
      _userLongitude = null;
    });
    _applyFilters();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        title: const Text('Artisan Discovery'),
        actions: [
          IconButton(
            key: const Key('nav_wishlist_btn'),
            icon: const Icon(Icons.favorite_border),
            tooltip: 'Saved Workshops',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ArtisanWishlistScreen(artisanService: _artisanService),
                ),
              );
            },
          ),
          if (_showcaseTotal != 0)
            IconButton(
              key: const Key('nav_products_btn'),
              icon: const Icon(Icons.shopping_bag_outlined),
              tooltip: 'Browse All Products',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ArtisanProductCatalogScreen(
                      artisanService: _artisanService,
                    ),
                  ),
                );
              },
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ArtisanDemoBanner(),
          _buildFixedFilterSection(),
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.accentOrange,
              onRefresh: _loadInitialData,
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Featured Spotlights (Visible when not filtering by specific category/search)
                  if (_featuredListings.isNotEmpty &&
                      !_featuredOnly &&
                      _searchController.text.isEmpty &&
                      _selectedCategory == 'All') ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.stars,
                                    color: Color(0xFFD97706),
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Featured Spotlights',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Curated Artisans',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 220,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: _featuredListings.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final item = _featuredListings[index];
                            return SizedBox(
                              width: 240,
                              child: ArtisanListingCard(
                                listing: item,
                                isCompact: true,
                                onTap: () => _navigateToDetail(item.id),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],

                  // Main Listing Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        _featuredOnly
                            ? 'Featured Workshops ($_totalListings)'
                            : 'All Artisan Workshops ($_totalListings)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryNavy,
                        ),
                      ),
                    ),
                  ),

                  // Content or Loading or Empty
                  if (_isLoading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.accentOrange,
                        ),
                      ),
                    )
                  else if (_errorMessage != null)
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 48,
                                color: AppTheme.errorRed,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Unable to Load Artisans',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _loadInitialData,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Try Again'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryNavy,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (_listings.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.search_off,
                                size: 48,
                                color: AppTheme.textMuted,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No Artisan Workshops Found',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Try adjusting your search query, craft category, or district filter.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              OutlinedButton(
                                onPressed: _resetFilters,
                                child: const Text('Clear Filters'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final item = _listings[index];
                          return ArtisanListingCard(
                            listing: item,
                            onTap: () => _navigateToDetail(item.id),
                          );
                        }, childCount: _listings.length),
                      ),
                    ),

                  // Pagination loader at bottom
                  if (_isLoadingMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.accentOrange,
                          ),
                        ),
                      ),
                    ),
                  if (_loadMoreError != null)
                    SliverToBoxAdapter(
                      child: Center(
                        child: TextButton.icon(
                          onPressed: _loadMore,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Could not load more. Retry'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.showBottomNav
          ? HomeBottomNavigationBar(
              currentIndex: 1,
              onTabSelected: _onBottomNavSelected,
            )
          : null,
    );
  }

  void _onBottomNavSelected(int index) {
    if (index == 1) return; // Already on Explore

    if (index == 0) {
      // Home
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (r) => false);
      }
    } else if (index == 2) {
      // AI Planner -> /ai-planner
      Navigator.pushReplacementNamed(context, '/ai-planner');
    } else if (index == 3) {
      // Community -> /community
      Navigator.pushReplacementNamed(context, '/community');
    } else if (index == 4) {
      // Profile -> /profile
      Navigator.pushReplacementNamed(context, '/profile');
    }
  }

  Widget _buildFixedFilterSection() {
    final districtButton = OutlinedButton(
      key: const Key('district_selector_button'),
      onPressed: _selectDistrict,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.primaryNavy,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        side: const BorderSide(color: AppTheme.borderSlate),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _selectedDistrict == 'All' ? 'All Districts' : _selectedDistrict,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, size: 18),
        ],
      ),
    );
    final nearbyChip = FilterChip(
      key: const Key('nearby_filter_chip'),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isAcquiringLocation)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.accentOrange,
              ),
            )
          else
            const Icon(Icons.near_me, size: 13),
          const SizedBox(width: 4),
          Text(_isAcquiringLocation ? 'Locating...' : 'Nearby'),
        ],
      ),
      selected: _isNearbyMode,
      selectedColor: const Color(0xFFFFEDD5),
      checkmarkColor: AppTheme.accentOrange,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: _isNearbyMode ? FontWeight.bold : FontWeight.normal,
        color: _isNearbyMode ? AppTheme.accentOrange : AppTheme.textSecondary,
      ),
      side: BorderSide(
        color: _isNearbyMode ? AppTheme.accentOrange : AppTheme.borderSlate,
      ),
      onSelected: (_) => _toggleNearbyMode(),
    );
    final featuredChip = FilterChip(
      key: const Key('featured_filter_chip'),
      label: const Text('Featured'),
      selected: _featuredOnly,
      selectedColor: const Color(0xFFFEF3C7),
      checkmarkColor: const Color(0xFF92400E),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: _featuredOnly ? FontWeight.bold : FontWeight.normal,
        color: _featuredOnly ? const Color(0xFF92400E) : AppTheme.textSecondary,
      ),
      side: BorderSide(
        color: _featuredOnly ? const Color(0xFFFDE68A) : AppTheme.borderSlate,
      ),
      onSelected: (value) {
        setState(() {
          _featuredOnly = value;
          if (value) {
            _isNearbyMode = false;
            _userLatitude = null;
            _userLongitude = null;
          }
        });
        _applyFilters();
      },
    );

    final sortOptions = {
      'newest': 'Newest',
      'title': 'Name (A–Z)',
      if (!ArtisanDemoService.isDemoMode) ...{
        'price_asc': 'Price: Low to High',
        'price_desc': 'Price: High to Low',
      },
    };
    final sortButton = PopupMenuButton<String>(
      key: const Key('artisan_sort_menu'),
      tooltip: 'Sort artisan listings',
      enabled: !_isNearbyMode,
      initialValue: _sortBy,
      icon: Icon(
        Icons.sort,
        color: !_isNearbyMode && _sortBy != 'newest'
            ? AppTheme.accentOrange
            : null,
      ),
      itemBuilder: (context) => [
        for (final option in sortOptions.entries)
          PopupMenuItem(value: option.key, child: Text(option.value)),
      ],
      onSelected: (value) {
        setState(() => _sortBy = value);
        _applyFilters();
      },
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.backgroundWhite,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Search Bar
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search craft, workshop, or city...',
              prefixIcon: const Icon(
                Icons.search,
                color: AppTheme.textSecondary,
              ),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                    )
                  : null,
            ),
            onChanged: _onSearchChanged,
            onSubmitted: (value) {
              _searchDebounce?.cancel();
              _onSearchChanged(value);
              _searchDebounce?.cancel();
              _applyFilters();
            },
          ),
          const SizedBox(height: 12),

          // Category Filter Pills
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  selectedColor: AppTheme.primaryNavy,
                  backgroundColor: AppTheme.backgroundLight,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? AppTheme.primaryNavy
                        : AppTheme.borderSlate,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedCategory = cat;
                      });
                      _applyFilters();
                    }
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // District and location controls. Move Featured below on narrow phones.
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 390) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: districtButton),
                        const SizedBox(width: 8),
                        nearbyChip,
                        sortButton,
                      ],
                    ),
                    if (_featuredTotal > 0) ...[
                      const SizedBox(height: 4),
                      featuredChip,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: districtButton),
                  const SizedBox(width: 8),
                  nearbyChip,
                  sortButton,
                  if (_featuredTotal > 0) ...[
                    const SizedBox(width: 8),
                    featuredChip,
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _navigateToDetail(int id) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArtisanBusinessDetailScreen(
          listingId: id,
          artisanService: _artisanService,
        ),
      ),
    );
  }
}
