import '../../bookings/services/booking_payment_service.dart';
import '../services/discovery_service.dart';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/rental_listing_image.dart';
import '../../auth/models/api_error.dart';
import '../../vehicle_rentals/models/rental_vehicle_models.dart';
import '../../vehicle_rentals/screens/rental_license_verification_screen.dart';
import '../../vehicle_rentals/screens/rental_vehicle_booking_screen.dart';
import '../../vehicle_rentals/screens/rental_vehicle_detail_screen.dart';
import '../../vehicle_rentals/services/rental_vehicle_api_service.dart';
import '../widgets/category_page_scaffold.dart';
import 'rental_detail_screen.dart';

class RentalsCategoryScreen extends StatefulWidget {
  final RentalVehicleApiService? rentalService;
  final SecureStorageService? storageService;
  final BookingPaymentService? bookingService;

  const RentalsCategoryScreen({
    super.key,
    this.rentalService,
    this.storageService,
    this.bookingService,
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
  bool _loadMoreFailed = false;
  String? _errorMessage;
  int _page = 1;
  int _requestVersion = 0;
  bool _hasMore = false;
  List<RentalVehicleSummaryModel> _items = [];

  static const _supportedTypes = [
    ('all', 'All'),
    ('bike', 'Bikes & Scooters'),
    ('bicycle', 'Bicycles'),
  ];
  List<(String, String)> _types = _supportedTypes;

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
  String _normalize(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  void _searchChanged(String text) {
    final district = _districts
        .skip(1)
        .where((d) => _normalize(d) == _normalize(text))
        .firstOrNull;
    final previous = _selectedDistrict;
    setState(() {
      if (district != null && district != previous) {
        _districtFromSearch = true;
        _selectedDistrict = district;
      } else if (district == null && _districtFromSearch) {
        _selectedDistrict = 'All';
        _districtFromSearch = false;
      }
    });
    if (_selectedDistrict != previous) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = _districtChip.currentContext;
        if (mounted && chip != null) {
          Scrollable.ensureVisible(chip, alignment: .5);
        }
      });
      _fetchVehicles(reset: true);
    }
  }

  static const _sortOptions = [
    (value: 'newest', label: 'Newest'),
    (value: 'price_asc', label: 'Price: Low-High'),
    (value: 'price_desc', label: 'Price: High-Low'),
  ];

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? SecureStorageService();
    _service =
        widget.rentalService ??
        RentalVehicleApiService(storageService: _storageService);
    _loadCategories();
    _fetchVehicles(reset: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final types = await _service.listVehicleCategories();
      if (!mounted || types.isEmpty) return;
      final previousType = _selectedType;
      setState(() {
        _types = _supportedTypes
            .where((type) => type.$1 == 'all' || types.contains(type.$1))
            .toList();
        if (!_types.any((type) => type.$1 == _selectedType)) {
          _selectedType = 'all';
        }
      });
      if (_selectedType != previousType) _fetchVehicles(reset: true);
    } on ApiError {
      // The Academic MVP enum is also available when category discovery fails.
    }
  }

  Future<void> _fetchVehicles({required bool reset}) async {
    if (!reset && (_isLoading || _isLoadingMore || !_hasMore)) return;
    final requestVersion = ++_requestVersion;
    if (reset) {
      setState(() {
        _isLoading = true;
        _loadMoreFailed = false;
        _errorMessage = null;
        _page = 1;
      });
    } else {
      if (_isLoadingMore || !_hasMore) return;
      setState(() {
        _isLoadingMore = true;
        _loadMoreFailed = false;
      });
    }

    final targetPage = reset ? 1 : _page + 1;
    try {
      final pageSize = ApiConstants.academicMvp ? 100 : 10;
      final district = _selectedDistrict == 'All' ? null : _selectedDistrict;
      final type = _selectedType == 'all' ? null : _selectedType;
      final sort = _selectedSort;
      var page = targetPage;
      final items = <RentalVehicleSummaryModel>[];
      bool more;
      do {
        final result = await _service.listVehicles(
          page: page,
          limit: pageSize,
          district: district,
          vehicleType: type,
          sortBy: sort,
        );
        if (!mounted || requestVersion != _requestVersion) return;
        if (result.page != page) {
          throw const FormatException('Invalid rental catalog page.');
        }
        items.addAll(result.items);
        more = result.hasMore;
        if (!ApiConstants.academicMvp || !more) break;
        page++;
      } while (more);
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _items = {
          for (final item in [
            ...(reset ? <RentalVehicleSummaryModel>[] : _items),
            ...items,
          ])
            item.id: item,
        }.values.toList();
        _page = page;
        _hasMore = more;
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
          _errorMessage = 'Could not load rental vehicles right now.';
        } else {
          _loadMoreFailed = true;
        }
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  List<RentalVehicleSummaryModel> get _visibleItems {
    final query = _normalize(_searchController.text);
    if (query.isEmpty) return _items;
    return _items.where((v) {
      return _normalize(v.vehicleName).contains(query) ||
          _normalize(v.displayLocation).contains(query) ||
          _normalize(v.displayTypeLabel).contains(query);
    }).toList();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedType = 'all';
      _districtFromSearch = false;
      _selectedDistrict = 'All';
      _selectedSort = 'newest';
    });
    _fetchVehicles(reset: true);
  }

  void _openMvpRental(int vehicleId, {bool openBooking = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RentalDetailScreen(
          vehicleId: vehicleId,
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
          if (!ApiConstants.academicMvp)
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
              onChanged: _searchChanged,
              decoration: InputDecoration(
                hintText: 'Search by vehicle, model or location',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.primaryNavy,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _searchChanged('');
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
            selectedChipKey: _districtChip,
            onSelected: (val) {
              setState(() {
                if (_districtFromSearch && val != _selectedDistrict) {
                  _searchController.clear();
                }
                _districtFromSearch = false;
                _selectedDistrict = val;
              });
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
                : visible.isEmpty && !_hasMore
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
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      if (idx == visible.length) {
                        return Center(
                          child: Column(
                            children: [
                              if (visible.isEmpty)
                                const Text('No matches on the loaded pages.'),
                              OutlinedButton(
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
                                    : Text(
                                        _loadMoreFailed
                                            ? 'Retry loading more'
                                            : 'Load More Vehicles',
                                      ),
                              ),
                            ],
                          ),
                        );
                      }
                      final vehicle = visible[idx];
                      return _RealVehicleCard(
                        item: vehicle,
                        onViewDetails: () {
                          if (ApiConstants.academicMvp) {
                            _openMvpRental(vehicle.id);
                            return;
                          }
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
                          if (ApiConstants.academicMvp) {
                            _openMvpRental(vehicle.id, openBooking: true);
                            return;
                          }
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RentalVehicleBookingScreen(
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
          AspectRatio(
            aspectRatio: 2.6,
            child: RentalListingImage(
              listingId: item.id,
              vehicleType: item.vehicleType,
              urls: [?item.primaryImageUrl],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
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
                  [item.displayTypeLabel, item.displayLocation]
                      .map((part) => part.trim())
                      .where((part) => part.isNotEmpty)
                      .join(' • '),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.currency} ${item.pricePerDay.toStringAsFixed(0)} / day',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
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
                        child: const Text('Details'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        key: Key('rental_book_btn_${item.id}'),
                        onPressed: ApiConstants.academicMvp || item.isAvailable
                            ? onBookTap
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryNavy,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(item.isAvailable ? 'Rent' : 'Unavailable'),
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
