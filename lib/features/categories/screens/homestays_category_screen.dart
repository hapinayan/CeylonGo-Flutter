import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../homestays/models/homestay_models.dart';
import '../../homestays/screens/homestay_booking_screen.dart';
import '../../homestays/screens/homestay_detail_screen.dart';
import '../../homestays/services/homestay_api_service.dart';
import '../widgets/category_page_scaffold.dart';

/// Real FastAPI-backed Homestays Discovery Screen (`GET /api/v1/homestays`).
/// Supports Guest browsing, search, district filter, sort order, pagination,
/// and loading/empty/error/retry states without fabricated data.
class HomestaysCategoryScreen extends StatefulWidget {
  final HomestayApiService? homestayService;
  final SecureStorageService? storageService;
  final String? initialDestination;

  const HomestaysCategoryScreen({
    super.key,
    this.homestayService,
    this.storageService,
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
  String _selectedSort = 'newest';

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  List<HomestayModel> _items = const [];
  int _page = 1;
  bool _hasMore = false;

  static const _districts = ['All', 'Kandy', 'Ella', 'Galle', 'Jaffna'];
  static const List<({String label, String value})> _sortOptions = [
    (label: 'Newest', value: 'newest'),
    (label: 'Price: Low-High', value: 'price_asc'),
    (label: 'Price: High-Low', value: 'price_desc'),
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.homestayService ??
        HomestayApiService(storageService: _storageService);
    final dest = widget.initialDestination?.trim();
    if (dest != null && dest.isNotEmpty) {
      if (_districts.any((d) => d.toLowerCase() == dest.toLowerCase())) {
        _selectedDistrict = _districts.firstWhere(
          (d) => d.toLowerCase() == dest.toLowerCase(),
        );
      } else {
        _searchController.text = dest;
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
    final nextPage = reset ? 1 : _page + 1;
    setState(() {
      if (reset) {
        _isLoading = true;
        _errorMessage = null;
      } else {
        _isLoadingMore = true;
      }
    });

    final query = _searchController.text.trim();
    try {
      final response = await _service.listHomestays(
        page: nextPage,
        pageSize: 10,
        name: query.isNotEmpty ? query : null,
        district: _selectedDistrict != 'All' ? _selectedDistrict : null,
        sortBy: _selectedSort,
      );
      if (!mounted) return;
      setState(() {
        _items = reset ? response.items : [..._items, ...response.items];
        _page = response.page;
        _hasMore = response.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        if (reset) _errorMessage = 'Unable to load homestays right now.';
      });
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _fetchHomestays(reset: true);
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedDistrict = 'All';
      _selectedSort = 'newest';
    });
    _fetchHomestays(reset: true);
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
                hintText: 'Search homestays by name...',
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
              _fetchHomestays(reset: true);
            },
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _sortOptions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final opt = _sortOptions[idx];
                final selected = opt.value == _selectedSort;
                return ChoiceChip(
                  label: Text(opt.label),
                  selected: selected,
                  onSelected: (_) {
                    setState(() => _selectedSort = opt.value);
                    _fetchHomestays(reset: true);
                  },
                );
              },
            ),
          ),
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
                                        : const Text('Load More Homestays'),
                                  ),
                                );
                              }

                              final item = _items[index];
                              return _RealHomestayCard(
                                item: item,
                                onViewDetails: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => HomestayDetailScreen(
                                        homestayId: item.id,
                                        initialHomestay: item,
                                        homestayService: _service,
                                        storageService: _storageService,
                                      ),
                                    ),
                                  );
                                },
                                onBookTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => HomestayBookingScreen(
                                        homestay: item,
                                        homestayService: _service,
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
            child: item.primaryImageUrl != null
                ? CeylonGoNetworkImage(
                    imageUrl: item.primaryImageUrl!,
                    fit: BoxFit.cover,
                  )
                : Container(
                    color: AppTheme.primarySubtle,
                    child: const Icon(
                      Icons.home_work_outlined,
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
                  '${item.displayLocation} • Max ${item.maxGuests} guests',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'LKR ${item.pricePerNight.toStringAsFixed(0)} / night',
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
                        child: const Text('Book Stay'),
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
