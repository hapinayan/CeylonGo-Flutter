import 'dart:async';

import '../../bookings/services/booking_payment_service.dart';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/services/api_client.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../models/discovery_models.dart';
import '../services/discovery_service.dart';
import '../widgets/category_page_scaffold.dart';
import 'activity_detail_screen.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/widgets/traveler_auth_gate.dart';

typedef _ActivityPage = ({List<ActivityListingModel> items, int? nextOffset});
typedef _CatalogFilters = ({String? district, String category, String sort});

class ActivitiesCategoryScreen extends StatefulWidget {
  final SecureStorageService? storageService;
  final BookingPaymentService? bookingService;
  final ApiClient? apiClient;

  const ActivitiesCategoryScreen({
    super.key,
    this.storageService,
    this.bookingService,
    this.apiClient,
  });

  @override
  State<ActivitiesCategoryScreen> createState() =>
      _ActivitiesCategoryScreenState();
}

class _ActivitiesCategoryScreenState extends State<ActivitiesCategoryScreen> {
  late final ApiClient _api =
      widget.apiClient ?? ApiClient(storageService: widget.storageService);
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
  static const _categories = {
    '': 'All categories',
    'adventure-sports': 'Adventure sports',
    'cultural-village': 'Cultural and village',
    'cycling': 'Cycling',
    'food-cooking': 'Food and cooking',
    'hiking-trekking': 'Hiking and trekking',
    'nature-eco': 'Nature and eco',
    'water-activities': 'Water activities',
    'wildlife-safari': 'Wildlife and safari',
  };

  final _search = TextEditingController();
  final _selectedDistrictChip = GlobalKey();
  final _items = <int, ActivityListingModel>{};
  Timer? _debounce;
  int _generation = 0;
  int? _nextOffset;
  bool _loading = true;
  bool _failed = false;
  String _district = 'All';
  bool _districtFromSearch = false;
  String _category = '';
  String _sort = 'newest';
  _CatalogFilters? _catalogFilters;
  Map<int, Future<_ActivityPage>> _pages = {};

  bool get _hasFilters =>
      _search.text.trim().isNotEmpty ||
      _district != 'All' ||
      _category.isNotEmpty ||
      _sort != 'newest';

  @override
  void initState() {
    super.initState();
    unawaited(_fetch(0));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _reload({bool debounce = false}) {
    _debounce?.cancel();
    ++_generation;
    setState(() {
      _items.clear();
      _nextOffset = null;
      _failed = false;
      _loading = true;
    });
    if (debounce) {
      _debounce = Timer(const Duration(milliseconds: 300), () => _fetch(0));
    } else {
      unawaited(_fetch(0));
    }
  }

  String? _exactDistrict(String text) => _districts
      .skip(1)
      .where((district) => district.toLowerCase() == text.trim().toLowerCase())
      .firstOrNull;

  void _searchChanged(String text) {
    final district = _exactDistrict(text);
    final previous = _district;
    if (district != null) {
      if (district != previous) _districtFromSearch = true;
      _district = district;
    } else if (_districtFromSearch) {
      _district = 'All';
      _districtFromSearch = false;
    }
    if (_district != previous) _revealDistrict();
    _reload(debounce: true);
  }

  void _revealDistrict() {
    final district = _district;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedDistrictChip.currentContext;
      if (mounted && chip != null && _district == district) {
        Scrollable.ensureVisible(
          chip,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  void _clearSearch() {
    _search.clear();
    if (_districtFromSearch) {
      _district = 'All';
      _districtFromSearch = false;
      _revealDistrict();
    }
    _reload();
  }

  Future<_ActivityPage> _fetchPage(
    Map<int, Future<_ActivityPage>> pages,
    _CatalogFilters filters,
    int offset,
  ) async {
    try {
      final response = ApiClient.requireObject(
        await _api.get(
          ApiConstants.activitiesEndpoint,
          queryParameters: {
            'limit': '20',
            'offset': '$offset',
            'sort': filters.sort,
            'destination': ?filters.district,
            if (filters.category.isNotEmpty) 'category': filters.category,
          },
          auth: false,
        ),
      );
      final rows = response['items'];
      if (rows is! List) {
        throw const FormatException('Invalid activity discovery response.');
      }
      final items = rows.map((row) {
        final item = ActivityListingModel.fromJson(
          ApiClient.requireObject(row),
        );
        if (item.id <= 0 || item.title.trim().isEmpty) {
          throw const FormatException('Invalid activity listing.');
        }
        return item;
      }).toList();
      final cursor = response['next_offset'];
      if (cursor != null && (cursor is! int || cursor <= offset)) {
        throw const FormatException('Invalid activity pagination cursor.');
      }
      return (items: items, nextOffset: cursor as int?);
    } catch (_) {
      pages.remove(offset);
      rethrow;
    }
  }

  Future<void> _fetch(int offset) async {
    final generation = _generation;
    final district = _district == 'All' ? null : _district;
    final term = _search.text.trim().toLowerCase();
    final filters = (district: district, category: _category, sort: _sort);
    if (_catalogFilters != filters) {
      _catalogFilters = filters;
      _pages = {};
    }
    // Reuse fetched and in-flight pages while the server filters stay the same.
    // A title-only search may still need to scan every page under those filters.
    final pages = _pages;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final matches = <int, ActivityListingModel>{};
      int? next = offset;
      do {
        final cursor = next!;
        final page = await pages.putIfAbsent(
          cursor,
          () => _fetchPage(pages, filters, cursor),
        );
        if (!mounted || generation != _generation) return;
        for (final item in page.items) {
          // The API exposes destination only. Match titles locally while
          // retaining server order, category filtering and offset pagination.
          if (!_items.containsKey(item.id) &&
              (district == null ||
                  item.district.trim().toLowerCase() ==
                      district.toLowerCase()) &&
              [
                item.title,
                item.district,
                item.locality,
              ].any((field) => field.toLowerCase().contains(term))) {
            matches[item.id] = item;
          }
        }
        next = page.nextOffset;
      } while (matches.isEmpty && next != null);
      setState(() {
        _items.addAll(matches);
        _nextOffset = next;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _openMyActivityBookings(BuildContext context) async {
    final storage = widget.storageService ?? SecureStorageService();
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: 'view your activity bookings',
      storageService: storage,
    );
    if (!context.mounted || !authed) return;
    Navigator.pushNamed(context, '/activity/bookings');
  }

  @override
  Widget build(BuildContext context) {
    final activities = _items.values.toList();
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
          'Activities',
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              key: const Key('activities_search'),
              controller: _search,
              onChanged: _searchChanged,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search by activity, district or town',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
          CategoryChipFilterRow(
            options: _districts,
            selected: _district,
            selectedChipKey: _selectedDistrictChip,
            onSelected: (district) {
              final searched = _exactDistrict(_search.text);
              if (searched != null && searched != district) _search.clear();
              _districtFromSearch = false;
              _district = district;
              _reload();
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    key: const Key('activities_category'),
                    isExpanded: true,
                    value: _category,
                    items: [
                      for (final category in _categories.entries)
                        DropdownMenuItem(
                          value: category.key,
                          child: Text(category.value),
                        ),
                    ],
                    onChanged: (value) {
                      _category = value!;
                      _reload();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    key: const Key('activities_sort'),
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
                      _sort = value!;
                      _reload();
                    },
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            children: [
              TextButton.icon(
                key: const Key('activities_open_my_bookings_btn'),
                onPressed: () => _openMyActivityBookings(context),
                icon: const Icon(Icons.event_note_outlined),
                label: const Text('My Activity Bookings'),
              ),
              if (_hasFilters)
                TextButton(
                  onPressed: () {
                    _search.clear();
                    _district = 'All';
                    _districtFromSearch = false;
                    _revealDistrict();
                    _category = '';
                    _sort = 'newest';
                    _reload();
                  },
                  child: const Text('Clear Filters'),
                ),
            ],
          ),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: _loading
                        ? const CircularProgressIndicator()
                        : _failed
                        ? TextButton(
                            onPressed: () => _fetch(0),
                            child: const Text(
                              'Unable to load activities. Retry',
                            ),
                          )
                        : Text(
                            _hasFilters
                                ? 'No activities match your filters.'
                                : 'No activities available.',
                          ),
                  )
                : ListView.builder(
                    key: ValueKey(_generation),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                    itemCount:
                        activities.length + (_nextOffset == null ? 0 : 1),
                    itemBuilder: (context, index) {
                      if (index == activities.length) {
                        return Center(
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => _fetch(_nextOffset!),
                            child: Text(
                              _loading
                                  ? 'Loading\u2026'
                                  : _failed
                                  ? 'Could not load more. Retry'
                                  : 'Load more activities',
                            ),
                          ),
                        );
                      }
                      final activity = activities[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ActivityDetailScreen(
                                listingId: activity.id,
                                initialListing: activity,
                                storageService: widget.storageService,
                                bookingService:
                                    widget.bookingService ??
                                    BookingPaymentService(apiClient: _api),
                                discoveryService: DiscoveryService(
                                  apiClient: _api,
                                ),
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: 140,
                                child: CeylonGoNetworkImage(
                                  imageUrl: activity.displayCoverImageUrl,
                                  fallbackLabel: 'No image available',
                                  fallbackIcon: Icons.hiking,
                                ),
                              ),
                              ListTile(
                                title: Text(activity.title),
                                subtitle: Text(
                                  [
                                    activity.locationLabel,
                                    '${formatLkrAmount(activity.pricePerParticipant)} per person',
                                    if (activity.description.isNotEmpty)
                                      activity.description,
                                  ].join('\n'),
                                ),
                                trailing: const Text('View Details'),
                              ),
                            ],
                          ),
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
