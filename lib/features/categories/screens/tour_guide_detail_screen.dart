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

class TourGuideDetailScreen extends StatefulWidget {
  final int listingId;
  final BookingAlternative? initialAlternative;
  final int initialPartySize;
  final bool openBooking;
  final DateTime Function() now;
  final TourGuideListingModel? initialListing;
  final DiscoveryService? discoveryService;
  final BookingPaymentService? bookingService;
  final SecureStorageService? storageService;

  const TourGuideDetailScreen({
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
  State<TourGuideDetailScreen> createState() => _TourGuideDetailScreenState();
}

class _TourGuideDetailScreenState extends State<TourGuideDetailScreen> {
  late final DiscoveryService _discoveryService;
  late final BookingPaymentService _bookingService;
  late final SecureStorageService _storage;

  TourGuideListingModel? _guide;
  bool _isLoading = true;
  int _quoteVersion = 0;
  bool _isLoadingSlots = false;
  bool _isBooking = false;
  bool _isWishlisted = false;

  String? _errorMessage;
  String? _slotError;
  String? _bookingError;

  int? _selectedPackageId;
  late DateTime _selectedDate = _today();
  final _bookingPanel = GlobalKey();

  DateTime _colombo(DateTime value) =>
      value.toUtc().add(const Duration(hours: 5, minutes: 30));

  DateTime _today() {
    final today = _colombo(widget.now());
    return DateTime(today.year, today.month, today.day);
  }

  bool _validSlot(GuideSlotModel slot) {
    final total = double.tryParse(slot.totalAmount);
    return slot.id > 0 &&
        slot.packageId == _selectedPackageId &&
        slot.available &&
        slot.capacity >= _participants &&
        slot.currency == 'LKR' &&
        total != null &&
        total.isFinite &&
        total > 0 &&
        slot.startsAt.isUtc &&
        slot.endsAt.isUtc &&
        slot.startsAt.isAfter(widget.now()) &&
        slot.endsAt.isAfter(slot.startsAt) &&
        _formatDate(_colombo(slot.startsAt)) == _formatDate(_selectedDate);
  }

  GuideSlotModel? get _quote => _isLoadingSlots
      ? null
      : _slots
            .where((slot) => slot.id == _selectedSlotId && _validSlot(slot))
            .firstOrNull;

  String _timeLabel(BuildContext context, GuideSlotModel slot) {
    final start = _colombo(slot.startsAt);
    final end = _colombo(slot.endsAt);
    final localizations = MaterialLocalizations.of(context);
    final startLabel = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(start),
    );
    final endLabel = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(end));
    final endDate = _formatDate(end) == _formatDate(start)
        ? ''
        : ' ${_formatDate(end)}';
    return '$startLabel – $endLabel$endDate';
  }

  bool _validCoordinates(double? lat, double? lon) =>
      lat != null &&
      lat.isFinite &&
      lat.abs() <= 90 &&
      lon != null &&
      lon.isFinite &&
      lon.abs() <= 180;

  Future<void> _directions(Uri uri, {required bool copy}) async {
    String message;
    try {
      if (!copy && await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
      if (copy) await Clipboard.setData(ClipboardData(text: uri.toString()));
      message = copy
          ? 'Maps link copied.'
          : 'Could not open Maps. Use Copy Maps Link.';
    } catch (_) {
      message = copy
          ? 'Could not copy the Maps link.'
          : 'Could not open Maps. Use Copy Maps Link.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  int _participants = 1;
  List<GuideSlotModel> _slots = [];
  int? _selectedSlotId;

  String? _pendingRequestKey;
  String? _pendingKeySignature;

  @override
  void initState() {
    super.initState();
    _discoveryService = widget.discoveryService ?? DiscoveryService();
    _bookingService = widget.bookingService ?? BookingPaymentService();
    _storage = widget.storageService ?? SecureStorageService();
    _guide = widget.initialListing;
    if (_guide != null && _guide!.packages.isNotEmpty) {
      _selectedPackageId = _guide!.packages.first.id;
    }
    if (widget.initialAlternative case final option?) {
      _selectedDate = option.day;
      _participants = widget.initialPartySize;
      _selectedPackageId = option.packageId;
      _preferredSlot = option.slotId;
    }
    _loadDetail();
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = _guide == null;
      _errorMessage = null;
    });

    try {
      final detail = await _discoveryService.getTourGuideDetail(
        widget.listingId,
      );
      bool saved = false;
      if (await _storage.hasToken()) {
        try {
          final wl = await _discoveryService.getTourGuideWishlist();
          saved = wl.any((e) => e.id == widget.listingId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _guide = detail;
        _isWishlisted = saved;
        _isLoading = false;
        if (!detail.packages.any((p) => p.id == _selectedPackageId)) {
          _selectedPackageId = detail.packages.firstOrNull?.id;
        }
      });
      if (widget.openBooking) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final panel = _bookingPanel.currentContext;
          if (mounted && panel != null) Scrollable.ensureVisible(panel);
        });
      }
      if (_selectedPackageId != null) {
        await _loadSlots();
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
        _errorMessage = 'Unable to load tour guide details.';
        _isLoading = false;
      });
    }
  }

  int? _preferredSlot;

  Stream<BookingAlternative> _otherGuides(
    DateTime from,
    DateTime until,
    bool Function() cancelled,
  ) async* {
    final item = _guide!;
    final service = AvailabilitySuggestionsService(
      _discoveryService,
      widget.now,
    );
    var foundPackage = false;
    for (final package in item.packages.where(
      (p) =>
          p.id != _selectedPackageId &&
          p.isActive &&
          p.maxPeople >= _participants,
    )) {
      await for (final option in service.guides(
        listing: item.id,
        package: package.id,
        people: _participants,
        from: from,
        until: until,
        cancelled: cancelled,
        label: package.title,
      )) {
        foundPackage = true;
        yield option;
        break;
      }
    }
    if (foundPackage || cancelled()) return;
    await for (final candidate in service.candidates(
      (cursor) => _discoveryService.alternativeCatalog(
        endpoint: ApiConstants.tourGuidesEndpoint,
        parse: TourGuideListingModel.fromJson,
        district: item.district,
        cursor: cursor,
        nestedListingId: true,
      ),
      (candidate) => candidate.id,
      cancelled,
    )) {
      if (cancelled()) return;
      if (candidate.id == item.id ||
          (item.languages.isNotEmpty &&
              !candidate.languages.any(item.languages.contains))) {
        continue;
      }
      for (final package in candidate.packages.where(
        (p) => p.isActive && p.maxPeople >= _participants,
      )) {
        var found = false;
        await for (final option in service.guides(
          listing: candidate.id,
          package: package.id,
          people: _participants,
          from: from,
          until: until,
          cancelled: cancelled,
          label: '${candidate.title} · ${package.title}',
          alternateListing: candidate.id,
        )) {
          found = true;
          yield option;
          break;
        }
        if (found || cancelled()) break;
      }
    }
  }

  void _chooseAlternative(BookingAlternative option) {
    if (_isBooking) return;
    if (option.listingId case final id?) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TourGuideDetailScreen(
            listingId: id,
            initialAlternative: option,
            initialPartySize: _participants,
            openBooking: true,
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
      _selectedPackageId = option.packageId;
      _preferredSlot = option.slotId;
    });
    _loadSlots();
  }

  Widget _suggestions(TourGuideListingModel item) => AvailabilitySuggestions(
    key: ValueKey(_quoteVersion),
    from: calendarDay(_selectedDate),
    until: colomboDay(widget.now()).add(const Duration(days: 366)),
    search: (from, until, cancelled) => _selectedPackageId == null
        ? const Stream.empty()
        : AvailabilitySuggestionsService(_discoveryService, widget.now).guides(
            listing: item.id,
            package: _selectedPackageId!,
            people: _participants,
            from: from,
            until: until,
            cancelled: cancelled,
          ),
    otherOptions: _otherGuides,
    onSelected: _chooseAlternative,
  );

  Future<void> _loadSlots() async {
    if (_selectedPackageId == null) return;
    final version = ++_quoteVersion;
    final preferred = _preferredSlot;
    _preferredSlot = null;
    setState(() {
      _slots = [];
      _selectedSlotId = null;
      _isLoadingSlots = true;
      _slotError = null;
    });
    try {
      final packageId = _selectedPackageId!;
      final date = _formatDate(_selectedDate);
      final participants = _participants;
      final slots = <int, GuideSlotModel>{};
      const pageSize = 100;
      for (var offset = 0; ; offset += pageSize) {
        final page = await _discoveryService.getTourGuideAvailability(
          listingId: widget.listingId,
          packageId: packageId,
          date: date,
          participants: participants,
          limit: pageSize,
          offset: offset,
        );
        if (!mounted || version != _quoteVersion) return;
        for (final slot in page.where(_validSlot)) {
          slots.putIfAbsent(slot.id, () => slot);
        }
        if (page.length < pageSize) break;
      }
      setState(() {
        _slots = slots.values.toList();
        _isLoadingSlots = false;
        _selectedSlotId = preferred == null
            ? _slots.firstOrNull?.id
            : _slots.where((slot) => slot.id == preferred).firstOrNull?.id;
      });
    } on ApiError catch (e) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isLoadingSlots = false;
        _slotError = e.message;
        _slots = [];
      });
    } catch (_) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isLoadingSlots = false;
        _slotError = 'Unable to check guide availability.';
        _slots = [];
      });
    }
  }

  Future<void> _toggleWishlist() async {
    if (!await _storage.hasToken()) {
      if (!mounted) return;
      _promptSignIn('save tour guides');
      return;
    }
    final next = !_isWishlisted;
    setState(() => _isWishlisted = next);
    try {
      await _discoveryService.setTourGuideWishlist(
        widget.listingId,
        save: next,
      );
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _isWishlisted = !next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  Future<void> _bookGuide() async {
    final slot = _quote;
    if (_isBooking || slot == null) return;
    if (!await _storage.hasToken()) {
      if (mounted) _promptSignIn('book this tour guide');
      return;
    }
    if (!mounted || _isBooking || !identical(_quote, slot)) return;
    final participants = _participants;
    final signature =
        '${widget.listingId}|${slot.id}|$_participants|${slot.totalAmount}';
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
            serviceTitle: _guide?.title ?? 'Tour Guide Booking',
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
      if (e.statusCode == 409 && mounted) await _loadSlots();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBooking = false;
        _bookingError = 'Network error while booking guide. Tap Book Guide again to retry safely.';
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Tour Guide Profile')),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.accentOrange),
        ),
      );
    }

    if (_errorMessage != null || _guide == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Tour Guide Profile')),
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
                Text(_errorMessage ?? 'Tour guide not found.'),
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

    final item = _guide!;
    final selectedPkg = item.packages
        .where((p) => p.id == _selectedPackageId)
        .firstOrNull;
    final maxPeople = selectedPkg?.maxPeople ?? 10;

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
            onPressed: _toggleWishlist,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 210,
              child: CeylonGoNetworkImage(
                imageUrl: item.displayCoverImageUrl,
                fallbackLabel: 'No image available',
                fallbackIcon: Icons.person_outline_rounded,
                iconSize: 48,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    '${item.locationLabel} • ${item.yearsOfExperience} yrs exp • ${item.providerName}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (item.languages.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: item.languages
                          .map(
                            (l) => Chip(
                              label: Text(
                                l,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: const Color(0xFFFFF7ED),
                              side: const BorderSide(color: Color(0xFFFED7AA)),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (selectedPkg?.meetingPoint.isNotEmpty == true)
                    Text('Meeting point: ${selectedPkg!.meetingPoint}'),
                  Builder(
                    builder: (context) {
                      final usePackage = _validCoordinates(
                        selectedPkg?.meetingLatitude,
                        selectedPkg?.meetingLongitude,
                      );
                      final lat = usePackage
                          ? selectedPkg?.meetingLatitude
                          : item.latitude;
                      final lon = usePackage
                          ? selectedPkg?.meetingLongitude
                          : item.longitude;
                      if (!_validCoordinates(lat, lon)) {
                        return const Text(
                          'Directions are unavailable for this guide.',
                        );
                      }
                      final uri = Uri.https('www.google.com', '/maps/dir/', {
                        'api': '1',
                        'destination': '$lat,$lon',
                      });
                      return Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _directions(uri, copy: false),
                            icon: const Icon(Icons.directions_outlined),
                            label: const Text('Get Directions'),
                          ),
                          TextButton(
                            onPressed: () => _directions(uri, copy: true),
                            child: const Text('Copy Maps Link'),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.description,
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                  const SizedBox(height: 16),

                  // Packages & Availability
                  Container(
                    key: _bookingPanel,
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
                          'Select Guide Package',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (item.packages.isEmpty) ...[
                          const Text('No active tour packages published yet.'),
                          _suggestions(item),
                        ] else ...[
                          ...item.packages.map((pkg) {
                            final selected = pkg.id == _selectedPackageId;
                            return InkWell(
                              onTap: _isBooking
                                  ? null
                                  : () {
                                      setState(() {
                                        _selectedPackageId = pkg.id;
                                        if (_participants > pkg.maxPeople) {
                                          _participants = pkg.maxPeople;
                                        }
                                      });
                                      _loadSlots();
                                    },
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
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          pkg.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.primaryNavy,
                                          ),
                                        ),
                                        Text(
                                          '${formatLkrAmount(pkg.price)} ${guidePricingLabel(pkg.pricingType)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.accentOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${pkg.durationHours}h • Max ${pkg.maxPeople} people • Meet: ${pkg.meetingPoint}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _isBooking
                                ? null
                                : () async {
                                    final today = _today();
                                    final picked = await showDatePicker(
                                      context: context,
                                      firstDate: today,
                                      lastDate: DateTime(
                                        today.year,
                                        today.month,
                                        today.day + 365,
                                      ),
                                      initialDate: _selectedDate.isBefore(today)
                                          ? today
                                          : _selectedDate,
                                      currentDate: today,
                                    );
                                    if (mounted &&
                                        !_isBooking &&
                                        picked != null) {
                                      setState(() => _selectedDate = picked);
                                      await _loadSlots();
                                    }
                                  },
                            icon: const Icon(Icons.calendar_today),
                            label: Text(
                              'Select Date: ${MaterialLocalizations.of(context).formatFullDate(_selectedDate)}',
                            ),
                          ),
                          const Text('Session times are in Asia/Colombo.'),
                          const SizedBox(height: 8),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Participants (Max $maxPeople)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: !_isBooking && _participants > 1
                                        ? () {
                                            setState(() => _participants--);
                                            _loadSlots();
                                          }
                                        : null,
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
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
                                        !_isBooking && _participants < maxPeople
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
                          const SizedBox(height: 8),
                          const Text('Select Available Time'),
                          if (_isLoadingSlots)
                            const Center(child: CircularProgressIndicator())
                          else if (_slotError != null) ...[
                            Text(_slotError!),
                            TextButton(
                              onPressed: _loadSlots,
                              child: const Text('Retry sessions'),
                            ),
                          ] else if (_slots.isEmpty)
                            const Text(
                              'No available sessions for this date and party size. Select another date.',
                            )
                          else
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final slot in _slots)
                                  ChoiceChip(
                                    label: Text(_timeLabel(context, slot)),
                                    selected: _selectedSlotId == slot.id,
                                    onSelected: _isBooking
                                        ? null
                                        : (_) => setState(
                                            () => _selectedSlotId = slot.id,
                                          ),
                                  ),
                              ],
                            ),
                          if (_quote case final quote?)
                            if (selectedPkg != null)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Booking summary',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(item.title),
                                      Text(selectedPkg.title),
                                      Text(
                                        MaterialLocalizations.of(context)
                                            .formatFullDate(_selectedDate),
                                      ),
                                      Text(
                                        '${_timeLabel(context, quote)} (Asia/Colombo)',
                                      ),
                                      Text(
                                        'Duration: ${selectedPkg.durationHours} hours',
                                      ),
                                      Text('Participants: $_participants'),
                                      Text(
                                        'Unit price: ${formatLkrAmount(selectedPkg.price)} ${guidePricingLabel(selectedPkg.pricingType)}',
                                      ),
                                      Text(
                                        'Total: ${formatLkrAmount(quote.totalAmount)}',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          if (!_isLoadingSlots &&
                              _slotError == null &&
                              !_isBooking &&
                              !_slots.any(_validSlot))
                            _suggestions(item),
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
                              key: const Key('guide_book_btn'),
                              onPressed:
                                  (_isBooking ||
                                      _isLoadingSlots ||
                                      _quote == null)
                                  ? null
                                  : _bookGuide,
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
                                      'Request Guide Booking',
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
