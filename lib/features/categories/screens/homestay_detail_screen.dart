import '../../reviews/widgets/listing_reviews_section.dart';
import '../../../core/constants/api_constants.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../artisan/services/artisan_launcher_service.dart';
import '../../auth/models/api_error.dart';
import '../../bookings/services/booking_payment_service.dart';
import '../../bookings/widgets/booking_payment_sheet.dart';
import '../models/discovery_models.dart';
import '../services/discovery_service.dart';
import '../services/availability_suggestions_service.dart';
import '../utils/homestay_booking_dates.dart';
import '../widgets/availability_suggestions.dart';

class HomestayDetailScreen extends StatefulWidget {
  final int listingId;
  final BookingAlternative? initialAlternative;
  final int initialPartySize;
  final bool openBooking;
  final DateTime Function() now;
  final HomestayListingModel? initialListing;
  final DiscoveryService? discoveryService;
  final BookingPaymentService? bookingService;
  final SecureStorageService? storageService;

  const HomestayDetailScreen({
    super.key,
    required this.listingId,
    this.initialAlternative,
    this.initialPartySize = 1,
    this.openBooking = false,
    this.now = DateTime.now,
    this.initialListing,
    this.discoveryService,
    this.bookingService,
    this.storageService,
  });

  @override
  State<HomestayDetailScreen> createState() => _HomestayDetailScreenState();
}

class _HomestayDetailScreenState extends State<HomestayDetailScreen> {
  late final DiscoveryService _discoveryService;
  late final BookingPaymentService _bookingService;
  late final SecureStorageService _storage;

  HomestayListingModel? _listing;
  bool _isLoading = true;
  String? _errorMessage;

  bool _isWishlisted = false;
  final _bookingPanelKey = GlobalKey();
  int _quoteVersion = 0;
  bool _isCheckingAvailability = false;
  bool _isBooking = false;
  String? _availabilityError;
  String? _bookingError;

  late DateTime _checkIn;
  late DateTime _checkOut;
  int _guests = 1;
  HomestayQuoteModel? _quote;
  int? _selectedRoomId;
  int? _roomPreference;
  String? _roomType;
  int? _preferredSuggestionRoom;

  int get _stayNights =>
      calendarDay(_checkOut).difference(calendarDay(_checkIn)).inDays;

  Stream<BookingAlternative> _otherStays(
    DateTime from,
    DateTime until,
    bool Function() cancelled,
  ) async* {
    final item = _listing!;
    final service = AvailabilitySuggestionsService(
      _discoveryService,
      widget.now,
    );
    final guests = _guests;
    final nights = _stayNights;
    final roomType = _roomType;
    final seen = <int>{item.id};
    final horizon = colomboDay(widget.now()).add(const Duration(days: 365));
    for (
      var day = from;
      day.isBefore(until) && !cancelled();
      day = day.add(const Duration(days: 1))
    ) {
      final checkout = day.add(Duration(days: nights));
      if (checkout.isAfter(horizon)) return;
      await for (final candidate in service.candidates(
        (cursor) => _discoveryService.alternativeCatalog(
          endpoint: ApiConstants.homestaysEndpoint,
          parse: HomestayListingModel.fromJson,
          district: item.district,
          cursor: cursor,
          category: item.propertyType,
          guests: guests,
          stays: true,
          checkIn: bookingDay(day),
          checkOut: bookingDay(checkout),
        ),
        (candidate) => candidate.id,
        cancelled,
      )) {
        if (cancelled()) return;
        if (seen.contains(candidate.id) ||
            !candidate.rooms.any(
              (room) =>
                  room.isActive &&
                  room.capacity >= guests &&
                  (roomType == null || room.roomType == roomType),
            )) {
          continue;
        }
        await for (final option in service.stays(
          listing: candidate.id,
          guests: guests,
          nights: nights,
          from: day,
          until: day.add(const Duration(days: 1)),
          cancelled: cancelled,
          roomType: roomType,
          label: candidate.title,
          alternateListing: candidate.id,
        )) {
          seen.add(candidate.id);
          yield option;
          break;
        }
      }
    }
  }

  void _chooseAlternative(BookingAlternative option) {
    if (_isBooking) return;
    if (option.listingId case final id?) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HomestayDetailScreen(
            listingId: id,
            initialAlternative: option,
            initialPartySize: _guests,
            openBooking: true,
            now: widget.now,
            discoveryService: _discoveryService,
            bookingService: _bookingService,
            storageService: _storage,
          ),
        ),
      );
      return;
    }
    final checkIn = homestayUtcCalendarDay(option.day);
    final suggestedCheckOut = homestayUtcCalendarDay(option.checkOut!);
    setState(() {
      _checkIn = checkIn;
      _checkOut = homestayCalendarDayIsAfter(suggestedCheckOut, checkIn)
          ? suggestedCheckOut
          : nextHomestayUtcCalendarDay(checkIn);
      _preferredSuggestionRoom = option.roomId;
    });
    _checkAvailability();
  }

  // Idempotency key preserved across network retries for the same booking parameters
  String? _pendingRequestKey;
  String? _pendingKeySignature;

  @override
  void initState() {
    super.initState();
    _discoveryService = widget.discoveryService ?? DiscoveryService();
    _bookingService = widget.bookingService ?? BookingPaymentService();
    _storage = widget.storageService ?? SecureStorageService();

    _checkIn = homestayUtcCalendarDay(
      colomboDay(widget.now()).add(const Duration(days: 1)),
    );
    _checkOut = nextHomestayUtcCalendarDay(_checkIn);
    if (widget.initialAlternative case final option?) {
      _checkIn = homestayUtcCalendarDay(option.day);
      final suggestedCheckOut = homestayUtcCalendarDay(option.checkOut!);
      _checkOut = homestayCalendarDayIsAfter(suggestedCheckOut, _checkIn)
          ? suggestedCheckOut
          : nextHomestayUtcCalendarDay(_checkIn);
      _guests = widget.initialPartySize;
      _preferredSuggestionRoom = option.roomId;
    }
    _listing = widget.initialListing;
    _loadDetail();
  }

  String _formatDateParam(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = _listing == null;
      _errorMessage = null;
    });

    try {
      final detail = await _discoveryService.getHomestayDetail(
        widget.listingId,
      );
      bool saved = false;
      if (await _storage.hasToken()) {
        try {
          final wishlist = await _discoveryService.getHomestayWishlist();
          saved = wishlist.any((item) => item.id == widget.listingId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _listing = detail;
        _isWishlisted = saved;
        _isLoading = false;
      });
      if (widget.openBooking) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final panel = _bookingPanelKey.currentContext;
          if (panel != null) Scrollable.ensureVisible(panel);
        });
      }
      if (detail.rooms.any((room) => room.isActive)) {
        await _checkAvailability();
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load homestay details.';
        _isLoading = false;
      });
    }
  }

  Future<void> _checkAvailability() async {
    final version = ++_quoteVersion;
    final preferred = _preferredSuggestionRoom ?? _roomPreference;
    _preferredSuggestionRoom = null;
    setState(() {
      _quote = null;
      _isCheckingAvailability = true;
      _availabilityError = null;
    });
    try {
      final checkIn = _formatDateParam(_checkIn);
      final checkOut = _formatDateParam(_checkOut);
      final guests = _guests;
      final quote = await _discoveryService.checkHomestayAvailability(
        listingId: widget.listingId,
        checkIn: checkIn,
        checkOut: checkOut,
        guests: guests,
      );
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isCheckingAvailability = false;
        if (quote.listingId != widget.listingId ||
            quote.checkIn != checkIn ||
            quote.checkOut != checkOut ||
            quote.guests != guests ||
            quote.availableRooms.any(
              (room) =>
                  !room.isActive ||
                  room.capacity < guests ||
                  (double.tryParse(room.nightlyPrice ?? quote.nightlyRate) ??
                          0) <=
                      0 ||
                  homestayTotal(
                        room.nightlyPrice ?? quote.nightlyRate,
                        quote.nights,
                      ) ==
                      null,
            )) {
          _selectedRoomId = null;
          _availabilityError =
              'Availability could not be verified. Select dates to try again.';
          return;
        }
        _quote = quote;
        if (preferred != null) {
          _selectedRoomId = quote.availableRooms
              .where((r) => r.id == preferred)
              .firstOrNull
              ?.id;
          return;
        }
        if (quote.availableRooms.isNotEmpty) {
          final stillValid = quote.availableRooms.any(
            (r) => r.id == _selectedRoomId,
          );
          if (!stillValid) {
            _selectedRoomId = quote.availableRooms.first.id;
          }
        } else {
          _selectedRoomId = null;
        }
      });
    } on ApiError catch (e) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isCheckingAvailability = false;
        _quote = null;
        _selectedRoomId = null;
        _availabilityError = e.message;
      });
    } catch (_) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isCheckingAvailability = false;
        _quote = null;
        _selectedRoomId = null;
        _availabilityError = 'Failed to check room availability.';
      });
    }
  }

  String _count(int value, String unit) =>
      '$value $unit${value == 1 ? '' : 's'}';

  Widget _summaryRow(String label, String value, {bool emphasized = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: emphasized ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openMap(HomestayListingModel listing) async {
    final link = ArtisanLauncherService.buildGoogleMapsUrl(
      listing.latitude!,
      listing.longitude!,
    );
    try {
      if (await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // Offer the same link when the platform cannot launch Maps.
    }
    if (!mounted) return;
    await ArtisanLauncherService.copyToClipboard(context, link, 'Map link');
  }

  Future<void> _pickCheckIn() async {
    final now = colomboDay(widget.now());
    final today = homestayPickerCalendarDay(now);
    final lastDate = DateTime(today.year, today.month, today.day + 365);
    final lastCheckIn = DateTime(
      lastDate.year,
      lastDate.month,
      lastDate.day - 1,
    );
    final current = homestayPickerCalendarDay(_checkIn);
    final initial = current.isBefore(today)
        ? today
        : current.isAfter(lastCheckIn)
        ? lastCheckIn
        : current;
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: lastCheckIn,
      initialDate: initial,
      currentDate: today,
    );
    if (!mounted || _isBooking || picked == null) return;
    // Keep booking dates as UTC calendar days so picker-local timezone offsets
    // cannot make same-day checkout comparisons appear valid.
    final checkIn = homestayUtcCalendarDay(picked);
    final currentCheckOut = homestayUtcCalendarDay(_checkOut);
    final checkOut = homestayCalendarDayIsAfter(currentCheckOut, checkIn)
        ? currentCheckOut
        : nextHomestayUtcCalendarDay(checkIn);
    setState(() {
      _checkIn = checkIn;
      _checkOut = checkOut;
      _bookingError = null;
    });
    await _checkAvailability();
  }

  Future<void> _pickCheckOut() async {
    final now = colomboDay(widget.now());
    final today = homestayPickerCalendarDay(now);
    final pickerCheckIn = homestayPickerCalendarDay(_checkIn);
    final firstDate = DateTime(
      pickerCheckIn.year,
      pickerCheckIn.month,
      pickerCheckIn.day + 1,
    );
    final lastDate = DateTime(today.year, today.month, today.day + 365);
    if (firstDate.isAfter(lastDate)) return;
    final currentCheckOut = homestayPickerCalendarDay(_checkOut);
    final initialDate = currentCheckOut.isBefore(firstDate)
        ? firstDate
        : currentCheckOut.isAfter(lastDate)
        ? lastDate
        : currentCheckOut;
    final picked = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: initialDate,
      currentDate: today,
    );
    if (!mounted || _isBooking || picked == null) return;
    final checkOut = homestayUtcCalendarDay(picked);
    if (!homestayCalendarDayIsAfter(checkOut, _checkIn) ||
        checkOut == homestayUtcCalendarDay(_checkOut)) {
      return;
    }
    setState(() {
      _checkOut = checkOut;
      _bookingError = null;
    });
    await _checkAvailability();
  }

  Future<void> _toggleWishlist() async {
    if (!await _storage.hasToken()) {
      if (!mounted) return;
      _promptSignIn('save homestays to your wishlist');
      return;
    }
    final next = !_isWishlisted;
    setState(() => _isWishlisted = next);
    try {
      await _discoveryService.setHomestayWishlist(widget.listingId, save: next);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _isWishlisted = !next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  Future<void> _submitBooking() async {
    if (_isBooking ||
        _isCheckingAvailability ||
        _selectedRoomId == null ||
        _quote == null) {
      return;
    }
    final version = _quoteVersion;
    final roomId = _selectedRoomId;
    if (!await _storage.hasToken()) {
      if (!mounted) return;
      _promptSignIn('book this homestay');
      return;
    }

    if (!mounted ||
        _isBooking ||
        _isCheckingAvailability ||
        _selectedRoomId == null ||
        _quote == null) {
      return;
    }
    if (version != _quoteVersion || roomId != _selectedRoomId) return;
    final quote = _quote!;
    final selectedRoom = quote.availableRooms
        .where((r) => r.id == _selectedRoomId)
        .firstOrNull;
    if (selectedRoom == null) return;
    final expectedTotal = homestayTotal(
      selectedRoom.nightlyPrice ?? quote.nightlyRate,
      quote.nights,
    );
    if (expectedTotal == null) {
      setState(
        () => _bookingError = 'Invalid nightly rate. Refresh availability.',
      );
      return;
    }
    final checkIn = _formatDateParam(_checkIn);
    final checkOut = _formatDateParam(_checkOut);
    final guests = _guests;

    final signature =
        '${widget.listingId}|${_formatDateParam(_checkIn)}|${_formatDateParam(_checkOut)}|$_guests|$_selectedRoomId|$expectedTotal';
    if (_pendingKeySignature != signature || _pendingRequestKey == null) {
      _pendingKeySignature = signature;
      _pendingRequestKey = UuidGenerator.v4();
    }

    setState(() {
      _isBooking = true;
      _bookingError = null;
    });

    try {
      final booking = await _bookingService.createHomestayBooking(
        listingId: widget.listingId,
        checkIn: checkIn,
        checkOut: checkOut,
        guests: guests,
        roomId: selectedRoom.id,
        requestKey: _pendingRequestKey!,
        expectedTotal: expectedTotal,
      );

      _pendingKeySignature = null;
      _pendingRequestKey = null;

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BookingPaymentScreen(
            booking: booking,
            service: _bookingService,
            serviceTitle: _listing?.title ?? 'Homestay Booking',
            dateOnly: true,
            summarySubtitle:
                '${_count(quote.nights, 'night')} • ${_count(guests, 'guest')}',
          ),
        ),
      );
      if (mounted) {
        setState(() => _isBooking = false);
        await _checkAvailability();
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode >= 400 && e.statusCode < 500 && e.statusCode != 408) {
        _pendingKeySignature = null;
        _pendingRequestKey = null;
      }
      setState(() {
        _isBooking = false;
        _bookingError = e.message;
      });
      if (e.statusCode == 409 && mounted) await _checkAvailability();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBooking = false;
        _bookingError = 'Network error while creating booking. Tap Book Stay again to retry safely.';
      });
    }
  }

  void _promptSignIn(String action) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign In Required'),
        content: Text('Please sign in with your traveler account to $action.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushNamed(
                context,
                '/login',
                arguments: {'returnToCaller': true},
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentOrange,
              foregroundColor: Colors.white,
            ),
            child: const Text('Sign In'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Homestay Details')),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.accentOrange),
        ),
      );
    }

    if (_errorMessage != null || _listing == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Homestay Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppTheme.errorRed,
                ),
                const SizedBox(height: 12),
                Text(
                  _errorMessage ?? 'Homestay not found.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _loadDetail,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final item = _listing!;
    final quote = _quote;
    final selectedRoom = quote?.availableRooms
        .where((room) => room.id == _selectedRoomId)
        .firstOrNull;
    final nightlyRate = selectedRoom?.nightlyPrice ?? quote?.nightlyRate;
    final total = quote == null || nightlyRate == null
        ? null
        : homestayTotal(nightlyRate, quote.nights);
    final maxGuests = item.rooms
        .where((room) => room.isActive)
        .fold<int>(0, (max, room) => room.capacity > max ? room.capacity : max);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        title: Text(item.title),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('homestay_wishlist_btn'),
            icon: Icon(
              _isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: _isWishlisted ? AppTheme.errorRed : AppTheme.primaryNavy,
            ),
            onPressed: _toggleWishlist,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 220,
              child: CeylonGoNetworkImage(
                imageUrl: item.displayCoverImageUrl,
                fallbackIcon: Icons.home_outlined,
                fallbackLabel: 'No image available',
                iconSize: 48,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (item.propertyType != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.propertyType!.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0A4DF5),
                            ),
                          ),
                        ),
                      Text(
                        '${formatLkrAmount(item.price)} / night',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accentOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${item.locationLabel} • Hosted by ${item.hostName.isNotEmpty ? item.hostName : 'Local Host'}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (item.hasCoordinates) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _openMap(item),
                      icon: const Icon(Icons.directions_outlined, size: 18),
                      label: const Text('Directions & Map Coordinates'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (item.description.isNotEmpty) ...[
                    Text(
                      item.description,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textPrimary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (item.amenities.isNotEmpty) ...[
                    const Text(
                      'Amenities',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: item.amenities
                          .map(
                            (a) => Chip(
                              label: Text(
                                a,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFDBEAFE)),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Availability & Booking Panel
                  Container(
                    key: _bookingPanelKey,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFDBEAFE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Check Availability & Book',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (maxGuests == 0)
                          const Text(
                            'Booking unavailable. This homestay has no active rooms.',
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key('homestay_check_in_btn'),
                                  onPressed: _isBooking ? null : _pickCheckIn,
                                  icon: const Icon(
                                    Icons.calendar_today,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Check-in\n${_formatDateParam(_checkIn)}',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key('homestay_check_out_btn'),
                                  onPressed: _isBooking ? null : _pickCheckOut,
                                  icon: const Icon(
                                    Icons.calendar_today,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Check-out\n${_formatDateParam(_checkOut)}',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text(
                                'Guests',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: !_isBooking && _guests > 1
                                        ? () {
                                            setState(() => _guests--);
                                            _checkAvailability();
                                          }
                                        : null,
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  Text(
                                    '$_guests',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed:
                                        !_isBooking &&
                                            _guests <
                                                (maxGuests > 0 ? maxGuests : 50)
                                        ? () {
                                            setState(() => _guests++);
                                            _checkAvailability();
                                          }
                                        : null,
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (_isCheckingAvailability)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppTheme.accentOrange,
                                ),
                              ),
                            )
                          else if (_availabilityError != null)
                            Text(
                              _availabilityError!,
                              style: const TextStyle(
                                color: AppTheme.errorRed,
                                fontSize: 13,
                              ),
                            )
                          else if (quote != null) ...[
                            if (quote.availableRooms.isEmpty)
                              Text(
                                maxGuests > 0 && _guests > maxGuests
                                    ? 'No room can accommodate ${_count(_guests, 'guest')}.'
                                    : 'No rooms available for these dates and guest count. Try different dates or fewer guests.',
                                style: const TextStyle(
                                  color: AppTheme.errorRed,
                                  fontSize: 13,
                                ),
                              )
                            else ...[
                              const Text(
                                'Select Available Room',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...quote.availableRooms.map((room) {
                                final rate =
                                    room.nightlyPrice ?? quote.nightlyRate;
                                final total = homestayTotal(rate, quote.nights);
                                final selected = _selectedRoomId == room.id;
                                return InkWell(
                                  onTap: _isBooking
                                      ? null
                                      : () => setState(() {
                                          _selectedRoomId = room.id;
                                          _roomPreference = room.id;
                                          _roomType = room.roomType;
                                        }),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? const Color(0xFFEFF6FF)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: selected
                                            ? const Color(0xFF0A4DF5)
                                            : AppTheme.borderSlate,
                                        width: selected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          selected
                                              ? Icons.radio_button_checked
                                              : Icons.radio_button_off,
                                          color: selected
                                              ? const Color(0xFF0A4DF5)
                                              : AppTheme.textMuted,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                room.label,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.primaryNavy,
                                                ),
                                              ),
                                              Text(
                                                'Up to ${_count(room.capacity, 'guest')} • ${_count(quote.nights, 'night')}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          formatLkrAmount(total),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.accentOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ],
                          if (!_isCheckingAvailability &&
                              _availabilityError == null &&
                              !_isBooking &&
                              _selectedRoomId == null)
                            AvailabilitySuggestions(
                              key: ValueKey(_quoteVersion),
                              from: calendarDay(_checkIn),
                              until: colomboDay(widget.now())
                                  .add(const Duration(days: 366)),
                              search: (from, until, cancelled) =>
                                  item.rooms.any(
                                    (room) =>
                                        room.isActive &&
                                        room.capacity >= _guests,
                                  )
                                  ? AvailabilitySuggestionsService(
                                      _discoveryService,
                                      widget.now,
                                    ).stays(
                                      listing: item.id,
                                      guests: _guests,
                                      nights: _stayNights,
                                      room: _roomPreference,
                                      from: from == calendarDay(_checkIn)
                                          ? from.add(const Duration(days: 1))
                                          : from,
                                      until: until,
                                      cancelled: cancelled,
                                    )
                                  : const Stream.empty(),
                              otherOptions: _otherStays,
                              onSelected: _chooseAlternative,
                            ),
                          if (_bookingError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _bookingError!,
                              style: const TextStyle(
                                color: AppTheme.errorRed,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          if (quote != null &&
                              selectedRoom != null &&
                              total != null)
                            Card(
                              key: const Key('homestay_booking_summary'),
                              color: AppTheme.backgroundLight,
                              elevation: 0,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Booking summary',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 8),
                                    _summaryRow('Check-in', quote.checkIn),
                                    _summaryRow('Check-out', quote.checkOut),
                                    _summaryRow(
                                      'Nights',
                                      _count(quote.nights, 'night'),
                                    ),
                                    _summaryRow(
                                      'Guests',
                                      _count(quote.guests, 'guest'),
                                    ),
                                    _summaryRow(
                                      'Room type',
                                      selectedRoom.roomType ??
                                          selectedRoom.label,
                                    ),
                                    _summaryRow(
                                      'Price per night',
                                      formatLkrAmount(nightlyRate),
                                    ),
                                    const Divider(),
                                    _summaryRow(
                                      'Total amount',
                                      formatLkrAmount(total),
                                      emphasized: true,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          SizedBox(
                            height: 46,
                            child: ElevatedButton(
                              key: const Key('homestay_book_btn'),
                              onPressed:
                                  (_isBooking ||
                                      total == null ||
                                      selectedRoom == null ||
                                      _isCheckingAvailability)
                                  ? null
                                  : _submitBooking,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.accentOrange,
                                foregroundColor: Colors.white,
                              ),
                              child: _isBooking
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Request Homestay Booking',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ListingReviewsSection(listingId: item.id),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
