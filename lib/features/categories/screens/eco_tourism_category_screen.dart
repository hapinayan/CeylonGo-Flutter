import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../eco_tourism/models/eco_experience_models.dart';
import '../../eco_tourism/screens/eco_booking_screen.dart';
import '../../eco_tourism/screens/eco_experience_detail_screen.dart';
import '../../eco_tourism/services/eco_tourism_api_service.dart';
import '../widgets/category_page_scaffold.dart';

class EcoTourismCategoryScreen extends StatefulWidget {
  final EcoTourismApiService? ecoService;
  final SecureStorageService? storageService;

  const EcoTourismCategoryScreen({
    super.key,
    this.ecoService,
    this.storageService,
  });

  @override
  State<EcoTourismCategoryScreen> createState() =>
      _EcoTourismCategoryScreenState();
}

class _EcoTourismCategoryScreenState extends State<EcoTourismCategoryScreen> {
  late final SecureStorageService _storageService;
  late final EcoTourismApiService _service;

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  String _selectedDistrict = 'All';
  bool _ecoBadgeOnly = false;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  int _page = 1;
  bool _hasMore = false;
  List<EcoExperienceSummaryModel> _items = [];

  static const _districts = [
    'All',
    'Kandy',
    'Matale',
    'Galle',
    'Ratnapura',
    'Ella',
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.ecoService ??
        EcoTourismApiService(storageService: _storageService);
    _fetchExperiences(reset: true);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchExperiences({required bool reset}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _page = 1;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() => _isLoadingMore = true);
    }

    final targetPage = reset ? 1 : _page + 1;
    try {
      final result = await _service.listEcoExperiences(
        page: targetPage,
        pageSize: 12,
        search: _searchController.text,
        district: _selectedDistrict == 'All' ? null : _selectedDistrict,
        ecoBadgeOnly: _ecoBadgeOnly,
      );
      if (!mounted) return;
      setState(() {
        _items = reset ? result.items : [..._items, ...result.items];
        _page = result.page;
        _hasMore = result.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load eco experiences right now.';
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _fetchExperiences(reset: true);
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedDistrict = 'All';
      _ecoBadgeOnly = false;
    });
    _fetchExperiences(reset: true);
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
          'Eco Tourism',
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
              key: const Key('eco_search_field'),
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search eco experiences...',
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
              _fetchExperiences(reset: true);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: const Text('Verified Eco Badge Only'),
                selected: _ecoBadgeOnly,
                onSelected: (val) {
                  setState(() => _ecoBadgeOnly = val);
                  _fetchExperiences(reset: true);
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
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
                                key: const Key('eco_retry_btn'),
                                onPressed: () => _fetchExperiences(reset: true),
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
                                    Icons.eco_outlined,
                                    size: 46,
                                    color: AppTheme.textSecondary,
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'No eco experiences found matching your filters.',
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
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, idx) {
                              if (idx == _items.length) {
                                return Center(
                                  child: OutlinedButton(
                                    onPressed: _isLoadingMore
                                        ? null
                                        : () => _fetchExperiences(reset: false),
                                    child: _isLoadingMore
                                        ? const SizedBox(
                                            height: 16,
                                            width: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text('Load More'),
                                  ),
                                );
                              }
                              final eco = _items[idx];
                              return Container(
                                key: Key('real_eco_card_${eco.id}'),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      eco.title,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${eco.displayLocation} • ${eco.durationHours.toStringAsFixed(1)}h • ${eco.ecoCategory}',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${eco.currency} ${eco.basePrice.toStringAsFixed(0)} (${eco.pricingType.replaceAll('_', ' ')})',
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
                                            key: Key('eco_details_btn_${eco.id}'),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      EcoExperienceDetailScreen(
                                                    experienceId: eco.id,
                                                    initialSummary: eco,
                                                    ecoService: _service,
                                                    storageService:
                                                        _storageService,
                                                  ),
                                                ),
                                              );
                                            },
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  AppTheme.primaryNavy,
                                              side: const BorderSide(
                                                color: AppTheme.primaryNavy,
                                              ),
                                            ),
                                            child: const Text('View Details'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: ElevatedButton(
                                            key: Key('eco_book_btn_${eco.id}'),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      EcoBookingScreen(
                                                    experienceId: eco.id,
                                                    initialSummary: eco,
                                                    ecoService: _service,
                                                    storageService:
                                                        _storageService,
                                                  ),
                                                ),
                                              );
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppTheme.primaryNavy,
                                              foregroundColor: Colors.white,
                                            ),
                                            child: const Text('Reserve Slot'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
