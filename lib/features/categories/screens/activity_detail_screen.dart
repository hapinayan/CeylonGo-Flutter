import '../../reviews/widgets/listing_reviews_section.dart';
import '../../../core/constants/api_constants.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../bookings/services/booking_payment_service.dart';
import '../../bookings/widgets/booking_payment_sheet.dart';
import '../models/discovery_models.dart';
import '../services/discovery_service.dart';
import '../services/availability_suggestions_service.dart';
import '../widgets/availability_suggestions.dart';

class ActivityDetailScreen extends StatefulWidget {
  final int listingId;
  final BookingAlternative? initialAlternative;
  final int initialPartySize;
  final ActivityListingModel? initialListing;
  final DiscoveryService? discoveryService;
  final BookingPaymentService? bookingService;
  final SecureStorageService? storageService;
  final DateTime Function() now;

  const ActivityDetailScreen({
    super.key,
    required this.listingId,
    this.initialAlternative,
    this.initialPartySize = 1,
    this.initialListing,
    this.discoveryService,
    this.bookingService,
    this.storageService,
    this.now = DateTime.now,
  });

  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  late final DiscoveryService _discoveryService;
  late final BookingPaymentService _bookingService;
  late final SecureStorageService _storage;

  ActivityListingModel? _listing;
  List<ActivitySlotModel> _slots = [];
  bool _isLoading = true;
  bool _isLoadingSlots = false;
  bool _isBooking = false;
  int _slotRequestVersion = 0;
  bool _isWishlisted = false;
  bool _savingWishlist = false;

  String? _errorMessage;
  String? _slotError;
  String? _bookingError;

  // Asia/Colombo is UTC+05:30 throughout the supported booking horizon.
  static DateTime _colomboTime(DateTime instant) =>
      instant.toUtc().add(const Duration(hours: 5, minutes: 30));

  DateTime _colomboToday() {
    final now = _colomboTime(widget.now());
    return DateTime(now.year, now.month, now.day);
  }

  late DateTime _selectedDate = _colomboToday();
  late int _participants;
  int? _selectedSlotId;

  String? _pendingRequestKey;
  String? _pendingKeySignature;

  @override
  void initState() {
    super.initState();
    _discoveryService = widget.discoveryService ?? DiscoveryService();
    _bookingService = widget.bookingService ?? BookingPaymentService();
    _storage = widget.storageService ?? SecureStorageService();
    _listing = widget.initialListing;
    _participants = widget.initialAlternative == null
        ? (_listing?.minParticipants ?? 1)
        : widget.initialPartySize;
    if (widget.initialAlternative case final option?) {
      _selectedDate = option.day;
      _preferredSlot = option.slotId;
    }
    _loadDetail();
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = _listing == null;
      _errorMessage = null;
    });
    try {
      final detail = await _discoveryService.getActivityDetail(
        widget.listingId,
      );
      bool saved = false;
      if (await _storage.hasToken()) {
        try {
          final wl = await _discoveryService.getActivityWishlist(
            allPages: true,
          );
          saved = wl.any((e) => e.id == widget.listingId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _listing = detail;
        if (_participants < detail.minParticipants) {
          _participants = detail.minParticipants;
        } else if (_participants > detail.maxParticipants) {
          _participants = detail.maxParticipants;
        }
        _isWishlisted = saved;
        _isLoading = false;
      });
      await _loadSlots();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load activity details.';
        _isLoading = false;
      });
    }
  }

  int? _preferredSlot;

  Stream<BookingAlternative> _otherActivities(
    DateTime from,
    DateTime until,
    bool Function() cancelled,
  ) async* {
    final item = _listing!;
    final suggestions = AvailabilitySuggestionsService(
      _discoveryService,
      widget.now,
    );
    await for (final candidate in suggestions.candidates(
      (cursor) => _discoveryService.alternativeCatalog(
        endpoint: ApiConstants.activitiesEndpoint,
        parse: ActivityListingModel.fromJson,
        district: item.district,
        cursor: cursor,
        category: item.hasBookingMetadata ? item.category : null,
      ),
      (candidate) => candidate.id,
      cancelled,
    )) {
      if (cancelled()) return;
      if (candidate.id == item.id ||
          !candidate.hasBookingMetadata ||
          _participants < candidate.minParticipants ||
          _participants > candidate.maxParticipants) {
        continue;
      }
      await for (final option in suggestions.activities(
        listing: candidate.id,
        people: _participants,
        from: from,
        until: until,
        cancelled: cancelled,
        label: candidate.title,
        alternateListing: candidate.id,
      )) {
        yield option;
        break;
      }
    }
  }

  void _chooseAlternative(BookingAlternative option) {
    if (_isBooking) return;
    if (option.listingId case final id?) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ActivityDetailScreen(
            listingId: id,
            initialAlternative: option,
            initialPartySize: _participants,
            discoveryService: _discoveryService,
            bookingService: _bookingService,
            storageService: _storage,
            now: widget.now,
          ),
        ),
      );
      return;
    }
    setState(() {
      _selectedDate = option.day;
      _preferredSlot = option.slotId;
    });
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    if (_listing?.hasBookingMetadata != true) return;
    final requestVersion = ++_slotRequestVersion;
    final preferred = _preferredSlot;
    _preferredSlot = null;
    setState(() {
      _isLoadingSlots = true;
      _slotError = null;
      _slots = [];
      _selectedSlotId = null;
    });
    try {
      final date = _formatDate(_selectedDate);
      final slots = <int, ActivitySlotModel>{};
      const pageSize = 100;
      for (var offset = 0; ; offset += pageSize) {
        final page = await _discoveryService.getActivityAvailability(
          listingId: widget.listingId,
          date: date,
          participants: _participants,
          limit: pageSize,
          offset: offset,
        );
        if (!mounted || requestVersion != _slotRequestVersion) return;
        for (final slot in page) {
          slots[slot.id] = slot;
        }
        if (page.length < pageSize) break;
      }
      setState(() {
        _slots = slots.values.toList();
        _isLoadingSlots = false;
        final valid = _slots.where(_validQuote);
        _selectedSlotId = preferred == null
            ? valid.firstOrNull?.id
            : valid.where((slot) => slot.id == preferred).firstOrNull?.id;
      });
    } on ApiError catch (e) {
      if (!mounted || requestVersion != _slotRequestVersion) return;
      setState(() {
        _isLoadingSlots = false;
        _slotError = e.message;
        _slots = [];
      });
    } catch (_) {
      if (!mounted || requestVersion != _slotRequestVersion) return;
      setState(() {
        _isLoadingSlots = false;
        _slotError = 'Unable to load activity slots.';
        _slots = [];
      });
    }
  }

  bool _validQuote(ActivitySlotModel slot) {
    final amount = double.tryParse(slot.totalAmount);
    return slot.available &&
        slot.id > 0 &&
        slot.currency == 'LKR' &&
        amount != null &&
        amount.isFinite &&
        amount > 0 &&
        slot.remainingCapacity >= _participants &&
        slot.startsAt.isUtc &&
        slot.endsAt.isUtc &&
        slot.startsAt.isAfter(widget.now()) &&
        slot.endsAt.isAfter(slot.startsAt) &&
        slot.date == _formatDate(_selectedDate) &&
        _formatDate(_colomboTime(slot.startsAt)) == slot.date;
  }

  ActivitySlotModel? get _currentQuote => _isLoadingSlots
      ? null
      : _slots
            .where((slot) => slot.id == _selectedSlotId && _validQuote(slot))
            .firstOrNull;

  Future<void> _toggleWishlist() async {
    if (_savingWishlist) return;
    if (!await _storage.hasToken()) {
      if (mounted) _promptSignIn('save activities');
      return;
    }
    if (!mounted || _savingWishlist) return;
    final next = !_isWishlisted;
    setState(() {
      _savingWishlist = true;
      _isWishlisted = next;
    });
    try {
      await _discoveryService.setActivityWishlist(widget.listingId, save: next);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isWishlisted = !next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiError
                ? error.message
                : 'Could not update your wishlist.',
          ),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _savingWishlist = false);
    }
  }

  Future<void> _bookActivity() async {
    final quote = _currentQuote;
    if (_isBooking || quote == null) return;
    if (!await _storage.hasToken()) {
      if (mounted) _promptSignIn('book this activity');
      return;
    }
    if (!mounted || _isBooking) return;
    final slot = _currentQuote;
    if (slot == null) {
      await _loadSlots();
      return;
    }
    if (!identical(slot, quote)) return;
    final participants = _participants;
    final signature =
        '${widget.listingId}|${slot.id}|$participants|${slot.totalAmount}';
    if (_pendingKeySignature != signature || _pendingRequestKey == null) {
      _pendingKeySignature = signature;
      _pendingRequestKey = UuidGenerator.v4();
    }

    setState(() {
      _isBooking = true;
      _bookingError = null;
    });

    try {
      final booking = await _bookingService.createBooking(
        listingId: widget.listingId,
        startsAt: slot.startsAt,
        endsAt: slot.endsAt,
        quantity: participants,
        requestKey: _pendingRequestKey!,
        slotId: slot.id,
        expectedTotal: slot.totalAmount,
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
            serviceTitle: _listing?.title ?? 'Activity Booking',
            summarySubtitle: '$participants participant(s)',
          ),
        ),
      );
      if (mounted) {
        setState(() => _isBooking = false);
        await _loadSlots();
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
      if (e.statusCode == 409) await _loadSlots();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBooking = false;
        _bookingError = 'Network error while booking. Tap Book Activity again to retry safely.';
      });
    }
  }

  void _promptSignIn(String action) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign In Required'),
        content: Text('Please sign in to $action.'),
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

  String _formatTimeRange(ActivitySlotModel slot) {
    final start = _colomboTime(slot.startsAt);
    final end = _colomboTime(slot.endsAt);
    String hhmm(DateTime time) =>
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final endLabel = _formatDate(start) == _formatDate(end)
        ? hhmm(end)
        : '${_formatDate(end)} ${hhmm(end)}';
    return '${hhmm(start)} – $endLabel (Asia/Colombo)';
  }

  Uri _directionsUri(ActivityListingModel item) => Uri.https(
    'www.google.com',
    '/maps/dir/',
    {'api': '1', 'destination': '${item.latitude},${item.longitude}'},
  );

  Future<void> _openDirections(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The copy action is also available when Android cannot launch Maps.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not open Google Maps. Use Copy Maps Link instead.',
        ),
      ),
    );
  }

  Future<void> _copyDirections(Uri url) async {
    try {
      await Clipboard.setData(ClipboardData(text: url.toString()));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Maps link copied.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not copy the Maps link.')),
        );
      }
    }
  }

  Widget _bookingSummary(ActivityListingModel item, ActivitySlotModel quote) {
    final rows = {
      'Activity': item.title,
      'Date': quote.date,
      'Time': _formatTimeRange(quote),
      'Participants': '$_participants',
      'Per-person rate': formatLkrAmount(
        double.parse(quote.totalAmount) / _participants,
      ),
      'Quoted total': formatLkrAmount(quote.totalAmount),
    };
    return Card(
      color: AppTheme.backgroundLight,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Booking summary',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            for (final row in rows.entries)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(row.key)),
                    Expanded(child: Text(row.value, textAlign: TextAlign.end)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Activity Details')),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.accentOrange),
        ),
      );
    }

    if (_errorMessage != null || _listing == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Activity Details')),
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
                Text(_errorMessage ?? 'Activity not found.'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadDetail,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final item = _listing!;
    final quote = _currentQuote;

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        title: Text(item.title),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              _isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: _isWishlisted ? AppTheme.errorRed : AppTheme.primaryNavy,
            ),
            tooltip: _isWishlisted
                ? 'Remove from wishlist'
                : 'Save to wishlist',
            onPressed: _savingWishlist ? null : _toggleWishlist,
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
                fallbackLabel: 'No image available',
                fallbackIcon: Icons.terrain_rounded,
                iconSize: 48,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.category.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${formatLkrAmount(item.pricePerParticipant)} / person',
                        style: const TextStyle(
                          fontSize: 17,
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
                  Text(
                    '${item.locationLabel} • ${item.durationMinutes} min • ${item.providerName}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (item.meetingPoint.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Meeting Point: ${item.meetingPoint}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (item.hasValidCoordinates)
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () =>
                              _openDirections(_directionsUri(item)),
                          icon: const Icon(Icons.directions_outlined, size: 18),
                          label: const Text('Get Directions'),
                        ),
                        TextButton(
                          onPressed: () =>
                              _copyDirections(_directionsUri(item)),
                          child: const Text('Copy Maps Link'),
                        ),
                      ],
                    )
                  else
                    const Text('Directions are unavailable for this activity.'),
                  const SizedBox(height: 12),
                  Text(
                    item.description,
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                  if (item.safetyInstructions != null &&
                      item.safetyInstructions!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Safety: ${item.safetyInstructions}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Slot & Participant Selection
                  Container(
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
                          'Select Date, Participants & Time Slot',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: !item.hasBookingMetadata || _isBooking
                              ? null
                              : () async {
                                  final today = _colomboToday();
                                  final picked = await showDatePicker(
                                    context: context,
                                    firstDate: today,
                                    lastDate: today.add(
                                      const Duration(days: 365),
                                    ),
                                    initialDate: _selectedDate.isBefore(today)
                                        ? today
                                        : _selectedDate,
                                    currentDate: today,
                                  );
                                  if (picked != null && mounted) {
                                    setState(() => _selectedDate = picked);
                                    await _loadSlots();
                                  }
                                },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: Text(_formatDate(_selectedDate)),
                        ),
                        const Text(
                          'Session dates and times are in Asia/Colombo.',
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Participants (${item.minParticipants}–${item.maxParticipants})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed:
                                      item.hasBookingMetadata &&
                                          !_isBooking &&
                                          _participants > item.minParticipants
                                      ? () {
                                          setState(() => _participants--);
                                          _loadSlots();
                                        }
                                      : null,
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text(
                                  '$_participants',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                IconButton(
                                  onPressed:
                                      item.hasBookingMetadata &&
                                          !_isBooking &&
                                          _participants < item.maxParticipants
                                      ? () {
                                          setState(() => _participants++);
                                          _loadSlots();
                                        }
                                      : null,
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_isLoadingSlots)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                color: AppTheme.accentOrange,
                              ),
                            ),
                          )
                        else if (_slotError != null)
                          Column(
                            children: [
                              Text(
                                _slotError!,
                                style: const TextStyle(
                                  color: AppTheme.errorRed,
                                ),
                              ),
                              TextButton(
                                onPressed: _loadSlots,
                                child: const Text('Retry sessions'),
                              ),
                            ],
                          )
                        else if (_slots.isEmpty)
                          Text(
                            item.hasBookingMetadata
                                ? 'No sessions are scheduled for this date. Choose another date.'
                                : 'The provider has not configured booking for this activity.',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                            ),
                          )
                        else ...[
                          if (!_slots.any(_validQuote))
                            const Text(
                              'No sessions can accommodate this selection. Try a different date or party size.',
                            ),
                          ..._slots.map((slot) {
                            final available = _validQuote(slot);
                            final selected = _selectedSlotId == slot.id;
                            return InkWell(
                              onTap: !_isBooking && available
                                  ? () => setState(
                                      () => _selectedSlotId = slot.id,
                                    )
                                  : null,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: !available
                                      ? const Color(0xFFF8FAFC)
                                      : (selected
                                            ? const Color(0xFFEFF6FF)
                                            : Colors.white),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected
                                        ? const Color(0xFF0A4DF5)
                                        : AppTheme.borderSlate,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      selected
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_off,
                                      color: !available
                                          ? AppTheme.textMuted
                                          : (selected
                                                ? const Color(0xFF0A4DF5)
                                                : AppTheme.textMuted),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _formatTimeRange(slot),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primaryNavy,
                                            ),
                                          ),
                                          Text(
                                            available
                                                ? '${slot.remainingCapacity} spot(s) left'
                                                : 'Unavailable / Full',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: available
                                                  ? AppTheme.textSecondary
                                                  : AppTheme.errorRed,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatLkrAmount(slot.totalAmount),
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
                        if (quote != null) _bookingSummary(item, quote),
                        if (!_isLoadingSlots &&
                            _slotError == null &&
                            !_isBooking &&
                            !_slots.any(_validQuote))
                          AvailabilitySuggestions(
                            key: ValueKey(_slotRequestVersion),
                            from: calendarDay(_selectedDate),
                            until: colomboDay(widget.now())
                                .add(const Duration(days: 366)),
                            search: (from, until, cancelled) =>
                                item.hasBookingMetadata
                                ? AvailabilitySuggestionsService(
                                    _discoveryService,
                                    widget.now,
                                  ).activities(
                                    listing: item.id,
                                    people: _participants,
                                    from: from,
                                    until: until,
                                    cancelled: cancelled,
                                  )
                                : const Stream.empty(),
                            otherOptions: _otherActivities,
                            onSelected: _chooseAlternative,
                          ),
                        if (_bookingError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _bookingError!,
                            style: const TextStyle(color: AppTheme.errorRed),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            key: const Key('activity_book_btn'),
                            onPressed: (_isBooking || quote == null)
                                ? null
                                : _bookActivity,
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
                                    'Request Activity Booking',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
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
