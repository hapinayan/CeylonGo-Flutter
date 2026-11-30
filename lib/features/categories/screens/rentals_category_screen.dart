import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../vehicle_rentals/models/rental_vehicle_models.dart';
import '../../vehicle_rentals/screens/rental_license_verification_screen.dart';
import '../../vehicle_rentals/screens/rental_vehicle_booking_screen.dart';
import '../../vehicle_rentals/screens/rental_vehicle_detail_screen.dart';
import '../../vehicle_rentals/services/rental_vehicle_api_service.dart';
import '../widgets/category_page_scaffold.dart';

class RentalsCategoryScreen extends StatefulWidget {
  final RentalVehicleApiService? rentalService;
  final SecureStorageService? storageService;

  const RentalsCategoryScreen({
    super.key,
    this.rentalService,
    this.storageService,
  });

  @override
  State<RentalsCategoryScreen> createState() => _RentalsCategoryScreenState();
}

class _RentalsCategoryScreenState extends State<RentalsCategoryScreen> {
  late final SecureStorageService _storageService;
  late final RentalVehicleApiService _service;

  final TextEditingController _searchController = TextEditingController();

  String _selectedType = 'all';
  String _selectedDistrict = 'All';
  String _selectedSort = 'newest';

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  int _page = 1;
  bool _hasMore = false;
  List<RentalVehicleSummaryModel> _items = [];

  static const _types = [
    ('all', 'All'),
    ('bike', 'Bikes & Scooters'),
    ('tuk_tuk', 'Tuk-Tuks'),
    ('bicycle', 'Bicycles'),
  ];
  static const _districts = [
    'All',
    'Kandy',
    'Galle',
    'Colombo',
    'Ella',
    'Jaffna',
  ];
  static const _sortOptions = [
    (value: 'newest', label: 'Newest'),
    (value: 'price_asc', label: 'Price: Low-High'),
    (value: 'price_desc', label: 'Price: High-Low'),
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service = widget.rentalService ??
        RentalVehicleApiService(storageService: _storageService);
    _fetchVehicles(reset: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchVehicles({required bool reset}) async {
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
      final result = await _service.listVehicles(
        page: targetPage,
        limit: 10,
        district: _selectedDistrict == 'All' ? null : _selectedDistrict,
        vehicleType: _selectedType == 'all' ? null : _selectedType,
        sortBy: _selectedSort,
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
        _errorMessage = 'Could not load rental vehicles right now.';
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  List<RentalVehicleSummaryModel> get _visibleItems {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return _items.where((v) {
      return v.vehicleName.toLowerCase().contains(query) ||
          v.displayLocation.toLowerCase().contains(query) ||
          v.displayTypeLabel.toLowerCase().contains(query);
    }).toList();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedType = 'all';
      _selectedDistrict = 'All';
      _selectedSort = 'newest';
    });
    _fetchVehicles(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleItems;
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
          'Rentals',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
        actions: [
          TextButton.icon(
            key: const Key('rentals_license_verification_btn'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RentalLicenseVerificationScreen(
                    rentalService: _service,
                    storageService: _storageService,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.badge_outlined, size: 18),
            label: const Text('License'),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.primaryNavy,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              key: const Key('rentals_search_field'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search vehicles or cities...',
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
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _types.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final item = _types[idx];
                return ChoiceChip(
                  label: Text(item.$2),
                  selected: _selectedType == item.$1,
                  onSelected: (_) {
                    setState(() => _selectedType = item.$1);
                    _fetchVehicles(reset: true);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          CategoryChipFilterRow(
            options: _districts,
            selected: _selectedDistrict,
            onSelected: (val) {
              setState(() => _selectedDistrict = val);
              _fetchVehicles(reset: true);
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
                return ChoiceChip(
                  label: Text(opt.label),
                  selected: _selectedSort == opt.value,
                  onSelected: (_) {
                    setState(() => _selectedSort = opt.value);
                    _fetchVehicles(reset: true);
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
                                key: const Key('rentals_retry_btn'),
                                onPressed: () => _fetchVehicles(reset: true),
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
                    : visible.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.two_wheeler_outlined,
                                    size: 46,
                                    color: AppTheme.textSecondary,
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'No rental vehicles found matching your filters.',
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
                            itemCount: visible.length + (_hasMore ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, idx) {
                              if (idx == visible.length) {
                                return Center(
                                  child: OutlinedButton(
                                    onPressed: _isLoadingMore
                                        ? null
                                        : () => _fetchVehicles(reset: false),
                                    child: _isLoadingMore
                                        ? const SizedBox(
                                            height: 16,
                                            width: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text('Load More Vehicles'),
                                  ),
                                );
                              }
                              final vehicle = visible[idx];
                              return _RealVehicleCard(
                                item: vehicle,
                                onViewDetails: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RentalVehicleDetailScreen(
                                        vehicleId: vehicle.id,
                                        initialSummary: vehicle,
                                        rentalService: _service,
                                        storageService: _storageService,
                                      ),
                                    ),
                                  );
                                },
                                onBookTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          RentalVehicleBookingScreen(
                                        vehicleId: vehicle.id,
                                        initialSummary: vehicle,
                                        rentalService: _service,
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

class _RealVehicleCard extends StatelessWidget {
  final RentalVehicleSummaryModel item;
  final VoidCallback onViewDetails;
  final VoidCallback onBookTap;

  const _RealVehicleCard({
    required this.item,
    required this.onViewDetails,
    required this.onBookTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('real_rental_card_${item.id}'),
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
            child: item.primaryImageUrl != null &&
                    item.primaryImageUrl!.trim().isNotEmpty
                ? CeylonGoNetworkImage(
                    imageUrl: item.primaryImageUrl!,
                    fit: BoxFit.cover,
                  )
                : Container(
                    color: AppTheme.primarySubtle,
                    child: const Icon(
                      Icons.two_wheeler_outlined,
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
                  item.vehicleName,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.displayTypeLabel} • ${item.displayLocation} • ${item.transmission}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${item.currency} ${item.pricePerDay.toStringAsFixed(0)} / day',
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
                        key: Key('rental_details_btn_${item.id}'),
                        onPressed: onViewDetails,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryNavy,
                          side: const BorderSide(color: AppTheme.primaryNavy),
                        ),
                        child: const Text('Vehicle Details'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        key: Key('rental_book_btn_${item.id}'),
                        onPressed: item.isAvailable ? onBookTap : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryNavy,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(
                          item.isAvailable ? 'Rent Vehicle' : 'Unavailable',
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
