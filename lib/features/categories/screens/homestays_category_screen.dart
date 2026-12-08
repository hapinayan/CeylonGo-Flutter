import '../models/discovery_models.dart';
import '../../bookings/services/booking_payment_service.dart';
import '../services/discovery_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../homestays/models/homestay_models.dart';
import './homestay_detail_screen.dart';
import '../../homestays/services/homestay_api_service.dart';
import '../widgets/category_page_scaffold.dart';

/// Real FastAPI-backed Homestays Discovery Screen (`GET /api/v1/homestays`).
/// Supports guest browsing, destination search, and cursor pagination.
/// and loading/empty/error/retry states without fabricated data.
class HomestaysCategoryScreen extends StatefulWidget {
  final HomestayApiService? homestayService;
  final SecureStorageService? storageService;
  final BookingPaymentService? bookingService;
  final String? initialDestination;

  const HomestaysCategoryScreen({
    super.key,
    this.homestayService,
    this.storageService,
    this.bookingService,
    this.initialDestination,
  });

  @override
  State<HomestaysCategoryScreen> createState() =>
      _HomestaysCategoryScreenState();
}

class _HomestaysCategoryScreenState extends State<HomestaysCategoryScreen> {
  late final SecureStorageService _storageService;
  late final HomestayApiService _service;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  String _selectedDistrict = 'All';
  bool _districtFromSearch = false;
  final _selectedDistrictChipKey = GlobalKey();

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _loadMoreFailed = false;
  String? _errorMessage;
  List<HomestayModel> _items = const [];
  int? _nextBeforeId;
  int _requestVersion = 0;
  bool _hasMore = false;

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
  String _sortBy = 'newest';
  String? _initialLocality;

  bool get _hasFilters => _searchController.text.trim().isNotEmpty ||
      _initialLocality != null || _selectedDistrict != 'All' || _sortBy != 'newest';

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.homestayService ??
        HomestayApiService(storageService: _storageService);
    final dest = widget.initialDestination?.trim();
    if (dest != null && dest.isNotEmpty) {
      final district = _matchDistrict(dest);
      if (district == null) {
        _initialLocality = dest;
      } else {
        _selectedDistrict = district;
        _revealSelectedDistrict();
      }
    }
    _fetchHomestays(reset: true);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchHomestays({required bool reset}) async {
    if (!reset && (_isLoading || _isLoadingMore || !_hasMore)) return;
    final requestVersion = ++_requestVersion;
    setState(() {
      if (reset) {
        _nextBeforeId = null;
        _hasMore = false;
        _isLoading = true;
        _isLoadingMore = false;
        _loadMoreFailed = false;
        _errorMessage = null;
      } else {
        _isLoadingMore = true;
      }
    });

    final query = _searchController.text.trim();
    final requestedCursor = reset ? null : _nextBeforeId;
    try {
      final response = await _service.listHomestays(
        beforeId: requestedCursor,
        pageSize: 10,
        location: query.isNotEmpty ? query : _initialLocality,
        sortBy: _sortBy,
        district: _selectedDistrict != 'All' ? _selectedDistrict : null,
      );
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _items = {
          if (!reset) for (final item in _items) item.id: item,
          for (final item in response.items) item.id: item,
        }.values.toList();
        _nextBeforeId = response.nextBeforeId == requestedCursor
            ? null : response.nextBeforeId;
        _hasMore = _nextBeforeId != null;
        _isLoading = false;
        _isLoadingMore = false;
        _loadMoreFailed = false;
      });
    } on ApiError catch (e) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) {
          _errorMessage = e.message;
        } else {
          _loadMoreFailed = true;
        }
      });
      if (!reset) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) {
          _errorMessage = 'Unable to load homestays right now.';
        } else {
          _loadMoreFailed = true;
        }
      });
    }
  }

  String? _matchDistrict(String input) {
    final normalized = input.trim().toLowerCase();
    return _districts.skip(1)
        .where((district) => district.toLowerCase() == normalized)
        .firstOrNull;
  }

  void _revealSelectedDistrict() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedDistrictChipKey.currentContext;
      if (chip == null) return;
      Scrollable.ensureVisible(
        chip,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
      );
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _requestVersion++;
    final district = _matchDistrict(value);
    final previousDistrict = _selectedDistrict;
    setState(() {
      if (district != null) {
        _selectedDistrict = district;
        _districtFromSearch = true;
      } else if (_districtFromSearch) {
        _selectedDistrict = 'All';
        _districtFromSearch = false;
      }
      _initialLocality = null;
      _isLoading = true;
      _isLoadingMore = false;
    });
    if (_selectedDistrict != previousDistrict) _revealSelectedDistrict();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _fetchHomestays(reset: true);
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    final resetDistrict = _districtFromSearch;
    setState(() {
      _initialLocality = null;
      if (resetDistrict) {
        _selectedDistrict = 'All';
        _districtFromSearch = false;
      }
    });
    if (resetDistrict) _revealSelectedDistrict();
    _fetchHomestays(reset: true);
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _selectedDistrict = 'All';
      _districtFromSearch = false;
      _sortBy = 'newest';
      _initialLocality = null;
    });
    _revealSelectedDistrict();
    _fetchHomestays(reset: true);
  }

  void _openListing(int listingId, {bool openBooking = false}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => HomestayDetailScreen(
        listingId: listingId,
        openBooking: openBooking,
        discoveryService: DiscoveryService(apiClient: _service.discoveryClient),
        bookingService: widget.bookingService ?? BookingPaymentService(apiClient: _service.discoveryClient),
        storageService: _storageService,
      ),
    ));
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
          'Homestays',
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
              key: const Key('homestays_search_field'),
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search by name, district or town',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.primaryNavy,
                ),
                suffixIcon: _searchController.text.isNotEmpty || _initialLocality != null
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear search',
                        onPressed: _clearSearch,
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
            selectedChipKey: _selectedDistrictChipKey,
            onSelected: (val) {
              _searchDebounce?.cancel();
              setState(() {
                final searchedDistrict = _matchDistrict(_searchController.text);
                if (searchedDistrict != null && searchedDistrict != val) {
                  _searchController.clear();
                }
                _districtFromSearch = false;
                _initialLocality = null;
                _selectedDistrict = val;
              });
              _fetchHomestays(reset: true);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  if (_hasFilters &&
                      (_items.isNotEmpty || _isLoading || _errorMessage != null))
                    TextButton(onPressed: _clearFilters, child: const Text('Clear Filters')),
                  DropdownButton<String>(
                    key: const Key('homestays_sort'),
                    value: _sortBy,
                    items: const [
                      DropdownMenuItem(value: 'newest', child: Text('Newest')),
                      DropdownMenuItem(value: 'price_asc', child: Text('Price: Low–High')),
                      DropdownMenuItem(value: 'price_desc', child: Text('Price: High–Low')),
                    ],
                    onChanged: (value) {
                      if (value == null || value == _sortBy) return;
                      _searchDebounce?.cancel();
                      setState(() => _sortBy = value);
                      _fetchHomestays(reset: true);
                    },
                  ),
                ],
              ),
            ),
          ),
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
                                Icons.cloud_off_rounded,
                                size: 48,
                                color: AppTheme.errorRed,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                key: const Key('homestays_retry_btn'),
                                onPressed: () => _fetchHomestays(reset: true),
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
                                    Icons.home_outlined,
                                    size: 48,
                                    color: AppTheme.textMuted,
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'No homestays match your search.',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextButton(
                                    onPressed: _clearFilters,
                                    child: const Text('Clear Filters'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: _items.length + (_hasMore ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (index >= _items.length) {
                                return Center(
                                  child: OutlinedButton(
                                    onPressed: _isLoadingMore
                                        ? null
                                        : () => _fetchHomestays(reset: false),
                                    child: _isLoadingMore
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Text(_loadMoreFailed ? 'Retry loading more' : 'Load More Homestays'),
                                  ),
                                );
                              }

                              final item = _items[index];
                              return _RealHomestayCard(
                                item: item,
                                onViewDetails: () => _openListing(item.id),
                                onBookTap: () => _openListing(item.id, openBooking: true),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class _RealHomestayCard extends StatelessWidget {
  final HomestayModel item;
  final VoidCallback onViewDetails;
  final VoidCallback onBookTap;

  const _RealHomestayCard({
    required this.item,
    required this.onViewDetails,
    required this.onBookTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('real_homestay_card_${item.id}'),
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
              imageUrl: homestayImageForDisplay(item.primaryImageUrl ?? ''),
              fallbackIcon: Icons.home_work_outlined,
              fallbackLabel: 'No image available',
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    item.displayLocation.trim(),
                    if (item.maxGuests > 0) 'Max ${item.maxGuests} ${item.maxGuests == 1 ? 'guest' : 'guests'}',
                  ].where((part) => part.isNotEmpty).join(' • '),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${formatLkrAmount(item.pricePerNight)} / night',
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
                        key: Key('homestay_details_btn_${item.id}'),
                        onPressed: onViewDetails,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryNavy,
                          side: const BorderSide(color: AppTheme.primaryNavy),
                        ),
                        child: const Text('View Details'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        key: Key('homestay_book_btn_${item.id}'),
                        onPressed: onBookTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryNavy,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(item.units.any((room) => room.isActive)
                            ? 'Book Stay' : 'Booking unavailable'),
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
