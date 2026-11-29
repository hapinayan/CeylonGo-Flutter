import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/provider_profile_model.dart';
import '../models/vendor_models.dart';
import '../services/provider_api_service.dart';
import '../services/vendor_demo_service.dart';

/// Vendor Availability Calendar Screen
/// Supports:
/// - Real API Mode (`tour_guide` calendar slots & `rental` vehicle blocks)
/// - Clear unsupported state for categories without date-level availability APIs
/// - Preserved Demo Mode (`VendorDemoService`)
class VendorAvailabilityScreen extends StatefulWidget {
  final ProviderApiService? providerService;
  final SecureStorageService? storageService;

  const VendorAvailabilityScreen({
    super.key,
    this.providerService,
    this.storageService,
  });

  @override
  State<VendorAvailabilityScreen> createState() =>
      _VendorAvailabilityScreenState();
}

class _VendorAvailabilityScreenState extends State<VendorAvailabilityScreen> {
  final VendorDemoService _service = VendorDemoService.instance;
  late final ProviderApiService _apiService;
  late final SecureStorageService _storageService;

  late DateTime _displayedMonth;
  late DateTime _selectedDate;
  String? _selectedListingId;

  bool _useRealApi = false;
  bool _isLoadingApi = false;
  bool _isMutatingApi = false;
  String? _accessToken;
  String? _providerType;
  String? _apiError;
  List<ProviderRealListingModel> _realVehicles = const [];
  int? _selectedVehicleId;
  List<ProviderRealAvailabilityItemModel> _realEntries = const [];

  static const Color _royalBlue = Color(0xFF0A4DF5);
  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const List<String> _weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void initState() {
    super.initState();
    _apiService = widget.providerService ?? ProviderApiService();
    _storageService = widget.storageService ?? SecureStorageService();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _displayedMonth = DateTime(now.year, now.month, 1);
    final listings = _service.listings;
    if (listings.isNotEmpty) {
      _selectedListingId = listings.first.id;
    }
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
      await _loadRealAvailability();
    }
  }

  Future<void> _handleUnauthorized() async {
    try {
      await _storageService.clear();
    } on SecureStorageException catch (_) {}
    VendorDemoService.instance.signOutVendor();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/vendor/login',
      (route) => false,
    );
  }

  String _formatDateIso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool get _isRental =>
      _providerType == 'rental' || _providerType == 'vehicle_rental';

  bool get _isSupportedRealCategory =>
      _providerType == 'tour_guide' || _isRental;

  Future<void> _loadRealAvailability() async {
    final token = _accessToken;
    if (!_useRealApi || token == null) return;
    setState(() {
      _isLoadingApi = true;
      _apiError = null;
    });
    try {
      final profile = await _apiService.getProfile(token);
      final pType = profile.providerType.trim().toLowerCase();
      _providerType = pType;

      if (pType == 'tour_guide') {
        final monthStart = DateTime(_displayedMonth.year, _displayedMonth.month, 1);
        final monthEnd = DateTime(
          _displayedMonth.year,
          _displayedMonth.month + 1,
          0,
        );
        final slots = await _apiService.getTourGuideAvailability(
          token,
          dateFrom: _formatDateIso(monthStart),
          dateTo: _formatDateIso(monthEnd),
        );
        if (!mounted) return;
        setState(() {
          _isLoadingApi = false;
          _realEntries = slots;
        });
      } else if (pType == 'rental' || pType == 'vehicle_rental') {
        final vehicles = await _apiService.getProviderListingsByCategory(
          token,
          providerType: 'rental',
        );
        final targetId = _selectedVehicleId ??
            (vehicles.isNotEmpty ? vehicles.first.id : null);
        final blocks = targetId != null
            ? await _apiService.getRentalVehicleBlocks(token, targetId)
            : const <ProviderRealAvailabilityItemModel>[];
        if (!mounted) return;
        setState(() {
          _isLoadingApi = false;
          _realVehicles = vehicles;
          _selectedVehicleId = targetId;
          _realEntries = blocks;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _isLoadingApi = false;
          _realEntries = const [];
        });
      }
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
        _apiError = 'Unable to load availability right now.';
      });
    }
  }

  ProviderRealAvailabilityItemModel? _findRealBlockForDate(DateTime day) {
    final target = DateTime(day.year, day.month, day.day);
    for (final entry in _realEntries) {
      if (!entry.isAvailable) {
        final start = entry.date;
        final end = entry.endDate ?? entry.date;
        if (!target.isBefore(start) && !target.isAfter(end)) {
          return entry;
        }
      }
    }
    return null;
  }

  Future<void> _setRealDateAvailable(bool makeAvailable) async {
    final token = _accessToken;
    if (token == null || _isMutatingApi || !_isSupportedRealCategory) return;
    final existingBlock = _findRealBlockForDate(_selectedDate);
    setState(() {
      _isMutatingApi = true;
      _apiError = null;
    });
    try {
      if (_providerType == 'tour_guide') {
        if (makeAvailable) {
          if (existingBlock != null) {
            await _apiService.deleteTourGuideAvailability(token, existingBlock.id);
          }
        } else {
          if (existingBlock == null) {
            await _apiService.createTourGuideAvailability(
              token,
              availableDate: _formatDateIso(_selectedDate),
              isAvailable: false,
              notes: 'Blocked via mobile calendar',
            );
          }
        }
      } else if (_isRental && _selectedVehicleId != null) {
        if (makeAvailable) {
          if (existingBlock != null) {
            await _apiService.deleteRentalVehicleBlock(
              token,
              _selectedVehicleId!,
              existingBlock.id,
            );
          }
        } else {
          if (existingBlock == null) {
            final iso = _formatDateIso(_selectedDate);
            await _apiService.createRentalVehicleBlock(
              token,
              _selectedVehicleId!,
              startDatetime: '${iso}T00:00:00Z',
              endDatetime: '${iso}T23:59:59Z',
              reason: 'Blocked via mobile calendar',
            );
          }
        }
      }
      if (!mounted) return;
      setState(() => _isMutatingApi = false);
      await _loadRealAvailability();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      setState(() => _isMutatingApi = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool _isPastDate(DateTime date) => date.isBefore(_today);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _previousMonth() {
    final prev = DateTime(_displayedMonth.year, _displayedMonth.month - 1, 1);
    final currentMonthStart = DateTime(_today.year, _today.month, 1);
    if (prev.isBefore(currentMonthStart)) return;
    setState(() => _displayedMonth = prev);
  }

  void _nextMonth() {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + 1,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_useRealApi) {
      return _buildRealScaffold();
    }
    final listings = _service.listings;
    final activeListing = listings.isEmpty
        ? null
        : listings.firstWhere(
            (l) => l.id == _selectedListingId,
            orElse: () => listings.first,
          );
    final listingId = activeListing?.id;
    final canGoPrev = _displayedMonth.isAfter(
      DateTime(_today.year, _today.month, 1),
    );

    final daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    final firstWeekdayOffset = _displayedMonth.weekday - 1; // Mon=0..Sun=6
    final totalCells = firstWeekdayOffset + daysInMonth;

    final isSelectedAvailable = listingId != null
        ? _service.isDateAvailable(listingId, _selectedDate)
        : true;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Availability Calendar',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: SafeArea(
        child: listings.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Create a listing first to manage its calendar availability.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFDBEAFE)),
                      ),
                      child: const Text(
                        'Demo Mode: Availability changes are stored per listing in local memory only.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: const Key('availability_listing_dropdown'),
                      initialValue: listingId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Select Listing',
                        filled: true,
                        isDense: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: listings
                          .map(
                            (VendorListing l) => DropdownMenuItem<String>(
                              value: l.id,
                              child: Text(
                                l.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedListingId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFDBEAFE)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                key: const Key('calendar_prev_month_btn'),
                                onPressed: canGoPrev ? _previousMonth : null,
                                icon: const Icon(Icons.chevron_left_rounded),
                              ),
                              Text(
                                '${_monthNames[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                                key: const Key('calendar_month_label'),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              IconButton(
                                key: const Key('calendar_next_month_btn'),
                                onPressed: _nextMonth,
                                icon: const Icon(Icons.chevron_right_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: _weekdayLabels
                                .map(
                                  (day) => Expanded(
                                    child: Center(
                                      child: Text(
                                        day,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 8),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: totalCells,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 4,
                              childAspectRatio: 1,
                            ),
                            itemBuilder: (context, index) {
                              if (index < firstWeekdayOffset) {
                                return const SizedBox.shrink();
                              }
                              final dayNumber = index - firstWeekdayOffset + 1;
                              final cellDate = DateTime(
                                _displayedMonth.year,
                                _displayedMonth.month,
                                dayNumber,
                              );
                              final isPast = _isPastDate(cellDate);
                              final isSelected =
                                  _isSameDay(cellDate, _selectedDate);
                              final isAvail = listingId != null
                                  ? _service.isDateAvailable(
                                      listingId,
                                      cellDate,
                                    )
                                  : true;

                              Color bgColor = Colors.transparent;
                              Color textColor = AppTheme.primaryNavy;
                              if (isPast) {
                                textColor = const Color(0xFFCBD5E1);
                              } else if (isSelected) {
                                bgColor = _royalBlue;
                                textColor = Colors.white;
                              } else if (!isAvail) {
                                bgColor = const Color(0xFFFEE2E2);
                                textColor = const Color(0xFFB91C1C);
                              } else {
                                bgColor = const Color(0xFFECFDF5);
                                textColor = const Color(0xFF047857);
                              }

                              return InkWell(
                                key: Key('calendar_day_$dayNumber'),
                                onTap: isPast
                                    ? null
                                    : () => setState(
                                          () => _selectedDate = cellDate,
                                        ),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: bgColor,
                                    borderRadius: BorderRadius.circular(10),
                                    border: isSelected
                                        ? Border.all(
                                            color: AppTheme.primaryNavy,
                                            width: 1.5,
                                          )
                                        : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '$dayNumber',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          const Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              _LegendDot(
                                color: Color(0xFFECFDF5),
                                borderColor: Color(0xFF047857),
                                label: 'Available',
                              ),
                              _LegendDot(
                                color: Color(0xFFFEE2E2),
                                borderColor: Color(0xFFB91C1C),
                                label: 'Unavailable',
                              ),
                              _LegendDot(
                                color: _royalBlue,
                                borderColor: _royalBlue,
                                label: 'Selected',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFDBEAFE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Selected Date: ${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isSelectedAvailable
                                ? 'Status: Available'
                                : 'Status: Unavailable',
                            key: const Key('selected_date_status_text'),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isSelectedAvailable
                                  ? const Color(0xFF047857)
                                  : const Color(0xFFB91C1C),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  key: const Key('mark_date_available_btn'),
                                  onPressed: listingId == null
                                      ? null
                                      : () {
                                          _service.setDateAvailability(
                                            listingId,
                                            _selectedDate,
                                            available: true,
                                          );
                                          setState(() {});
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text('Mark Available'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('mark_date_unavailable_btn'),
                                  onPressed: listingId == null
                                      ? null
                                      : () {
                                          _service.setDateAvailability(
                                            listingId,
                                            _selectedDate,
                                            available: false,
                                          );
                                          setState(() {});
                                        },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFB91C1C),
                                    side: const BorderSide(
                                      color: Color(0xFFB91C1C),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  child: const Text('Mark Unavailable'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildRealScaffold() {
    final canGoPrev = _displayedMonth.isAfter(
      DateTime(_today.year, _today.month, 1),
    );
    final daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    final firstWeekdayOffset = _displayedMonth.weekday - 1;
    final totalCells = firstWeekdayOffset + daysInMonth;
    final isSelectedAvailable = _findRealBlockForDate(_selectedDate) == null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Availability Calendar',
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
                            key: const Key('vendor_availability_retry_btn'),
                            onPressed: _loadRealAvailability,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : !_isSupportedRealCategory
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Container(
                            key: const Key(
                              'vendor_availability_unsupported_banner',
                            ),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              'Date-level availability calendar API is not supported for "${_providerType ?? 'this'}" providers in the current backend.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ),
                      )
                    : (_isRental && _realVehicles.isEmpty)
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Add a rental vehicle first to manage its availability blocks.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Color(0xFF64748B)),
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_isRental) ...[
                                  DropdownButtonFormField<int>(
                                    key: const Key(
                                      'availability_vehicle_dropdown',
                                    ),
                                    initialValue: _selectedVehicleId,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Vehicle',
                                      border: OutlineInputBorder(),
                                    ),
                                    items: _realVehicles
                                        .map(
                                          (v) => DropdownMenuItem<int>(
                                            value: v.id,
                                            child: Text(v.title),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) {
                                      setState(() => _selectedVehicleId = val);
                                      _loadRealAvailability();
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      onPressed: canGoPrev
                                          ? () {
                                              _previousMonth();
                                              _loadRealAvailability();
                                            }
                                          : null,
                                      icon: const Icon(Icons.chevron_left),
                                    ),
                                    Text(
                                      '${_monthNames[_displayedMonth.month - 1]} ${_displayedMonth.year}',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () {
                                        _nextMonth();
                                        _loadRealAvailability();
                                      },
                                      icon: const Icon(Icons.chevron_right),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: _weekdayLabels
                                      .map(
                                        (d) => Expanded(
                                          child: Center(
                                            child: Text(
                                              d,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(height: 6),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 7,
                                    mainAxisSpacing: 6,
                                    crossAxisSpacing: 6,
                                  ),
                                  itemCount: totalCells,
                                  itemBuilder: (context, index) {
                                    if (index < firstWeekdayOffset) {
                                      return const SizedBox.shrink();
                                    }
                                    final day = index - firstWeekdayOffset + 1;
                                    final date = DateTime(
                                      _displayedMonth.year,
                                      _displayedMonth.month,
                                      day,
                                    );
                                    final isPast = _isPastDate(date);
                                    final isSelected =
                                        _isSameDay(date, _selectedDate);
                                    final isAvail =
                                        _findRealBlockForDate(date) == null;
                                    return InkWell(
                                      key: Key(
                                        'real_calendar_day_${_formatDateIso(date)}',
                                      ),
                                      onTap: isPast
                                          ? null
                                          : () => setState(
                                                () => _selectedDate = date,
                                              ),
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? _royalBlue
                                              : (isPast
                                                  ? const Color(0xFFF1F5F9)
                                                  : (isAvail
                                                      ? const Color(0xFFECFDF5)
                                                      : const Color(0xFFFEF2F2))),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected
                                                ? _royalBlue
                                                : (isAvail
                                                    ? const Color(0xFFA7F3D0)
                                                    : const Color(0xFFFECACA)),
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '$day',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: isSelected
                                                  ? Colors.white
                                                  : (isPast
                                                      ? const Color(0xFF94A3B8)
                                                      : AppTheme.primaryNavy),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Selected: ${_formatDateIso(_selectedDate)} (${isSelectedAvailable ? 'Available' : 'Blocked'})',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryNavy,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        key: const Key(
                                          'real_mark_available_btn',
                                        ),
                                        onPressed: (_isMutatingApi ||
                                                isSelectedAvailable)
                                            ? null
                                            : () => _setRealDateAvailable(true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF10B981),
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Mark Available'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ElevatedButton(
                                        key: const Key(
                                          'real_mark_unavailable_btn',
                                        ),
                                        onPressed: (_isMutatingApi ||
                                                !isSelectedAvailable)
                                            ? null
                                            : () =>
                                                _setRealDateAvailable(false),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.errorRed,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Block Date'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final String label;

  const _LegendDot({
    required this.color,
    required this.borderColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            color: Color(0xFF475569),
          ),
        ),
      ],
    );
  }
}

