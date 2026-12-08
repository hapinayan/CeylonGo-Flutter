import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/uuid_generator.dart';
import '../widgets/rental_listing_image.dart';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/availability_suggestions_service.dart';
import '../widgets/availability_suggestions.dart';
import '../widgets/rental_time_sheet.dart';
import '../../auth/models/api_error.dart';
import '../../bookings/services/booking_payment_service.dart';
import '../../bookings/widgets/booking_payment_sheet.dart';
import '../models/discovery_models.dart';
import '../services/discovery_service.dart';

class RentalDetailScreen extends StatefulWidget {
  final int vehicleId;
  final bool openBooking;
  final BookingAlternative? initialAlternative;
  final int initialQuantity;
  final RentalVehicleModel? initialVehicle;
  final DiscoveryService? discoveryService;
  final BookingPaymentService? bookingService;
  final SecureStorageService? storageService;

  const RentalDetailScreen({
    super.key,
    required this.vehicleId,
    this.openBooking = false,
    this.initialAlternative,
    this.initialQuantity = 1,
    this.initialVehicle,
    this.discoveryService,
    this.bookingService,
    this.storageService,
  });

  @override
  State<RentalDetailScreen> createState() => _RentalDetailScreenState();
}

class _RentalDetailScreenState extends State<RentalDetailScreen> {
  late final DiscoveryService _discoveryService;
  late final BookingPaymentService _bookingService;
  late final SecureStorageService _storage;

  RentalVehicleModel? _vehicle;
  RentalQuoteModel? _quote;
  final _bookingPanel = GlobalKey();
  static const _maxRequestedVehicles = 20;
  static const _suggestionRequestTimeout = Duration(seconds: 4);
  static const _suggestionAlternateBudget = 72;
  final _sampleQuotes = <DateTime, RentalQuoteModel>{};

  DateTime _colombo(DateTime value) =>
      value.toUtc().add(const Duration(hours: 5, minutes: 30));

  bool _matchesQuote(
    RentalQuoteModel quote,
    DateTime pickup,
    DateTime returned,
    int quantity, {
    int? vehicleId,
  }) {
    final total = double.tryParse(quote.totalPrice);
    return quote.vehicleId == (vehicleId ?? widget.vehicleId) &&
        quote.quantity == quantity &&
        quote.pickupAt.isAtSameMomentAs(pickup) &&
        quote.returnAt.isAtSameMomentAs(returned) &&
        quote.currency == 'LKR' &&
        total != null &&
        total.isFinite &&
        total > 0 &&
        (!quote.isAvailable || quote.availableQuantity >= quantity);
  }

  bool _isLoading = true;
  int _quoteVersion = 0;
  bool _isQuoting = false;
  bool _isBooking = false;
  bool _isWishlisted = false;
  bool _descriptionExpanded = false;

  String? _errorMessage;
  String? _quoteError;
  String? _bookingError;

  late DateTime _pickupAt;
  late DateTime _returnAt;
  int _quantity = 1;

  bool _licenseConfirmed = false;
  DateTime? _licenseValidUntil;

  String? _pendingRequestKey;
  String? _pendingKeySignature;

  @override
  void initState() {
    super.initState();
    _discoveryService = widget.discoveryService ?? DiscoveryService();
    _bookingService = widget.bookingService ?? BookingPaymentService();
    _storage = widget.storageService ?? SecureStorageService();

    final tomorrow = colomboDay(DateTime.now()).add(const Duration(days: 1));
    _pickupAt =
        widget.initialAlternative?.startsAt ??
        tomorrow.add(const Duration(hours: 3, minutes: 30));
    _returnAt =
        widget.initialAlternative?.endsAt ??
        _pickupAt.add(const Duration(days: 1));
    _quantity = widget.initialQuantity;
    _vehicle = widget.initialVehicle;
    _loadDetail();
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _periodLabel(BuildContext context, DateTime instant) {
    final local = _colombo(instant);
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return '${_formatDate(local)} $time';
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = _vehicle == null;
      _errorMessage = null;
    });

    try {
      final detail = await _discoveryService.getRentalDetail(widget.vehicleId);
      bool saved = false;
      if (await _storage.hasToken()) {
        try {
          final wl = await _discoveryService.getRentalWishlist();
          saved = wl.any((e) => e.id == widget.vehicleId);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _vehicle = detail;
        _isWishlisted = saved;
        _isLoading = false;
      });
      if (widget.openBooking) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final panel = _bookingPanel.currentContext;
          if (mounted && panel != null) Scrollable.ensureVisible(panel);
        });
      }
      if (mounted) await _calculateQuote();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load vehicle details.';
        _isLoading = false;
      });
    }
  }

  Future<void> _calculateQuote() async {
    final version = ++_quoteVersion;
    _sampleQuotes.clear();
    setState(() {
      _quote = null;
      _isQuoting = true;
      _quoteError = null;
    });
    final pickup = _pickupAt;
    final returned = _returnAt;
    final quantity = _quantity;
    if (!pickup.isAfter(DateTime.now()) ||
        !returned.isAfter(pickup) ||
        returned.difference(pickup) > const Duration(days: 90)) {
      setState(() {
        _isQuoting = false;
        _quoteError =
            'Choose a future pickup and a return within 90 days of pickup.';
      });
      return;
    }
    try {
      final quote = await _discoveryService.calculateRentalQuote(
        vehicleId: widget.vehicleId,
        pickupAt: pickup,
        returnAt: returned,
        quantity: quantity,
      );
      if (!mounted || version != _quoteVersion) return;
      if (!_matchesQuote(quote, pickup, returned, quantity)) {
        throw const FormatException(
          'Rental quote does not match the selected period.',
        );
      }
      setState(() {
        _quote = quote;
        _isQuoting = false;
      });
    } on ApiError catch (e) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isQuoting = false;
        _quote = null;
        _quoteError = e.message;
      });
    } catch (_) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isQuoting = false;
        _quote = null;
        _quoteError = 'Unable to check rental availability.';
      });
    }
  }

  Future<void> _pickPeriod({required bool pickup, required bool time}) async {
    final current = _colombo(pickup ? _pickupAt : _returnAt);
    final today = colomboDay(DateTime.now());
    final first = DateTime(today.year, today.month, today.day);
    final pickupLimit = DateTime(first.year, first.month, first.day + 91);
    final returnLimit = _colombo(_pickupAt.add(const Duration(days: 90)));
    final last = pickup
        ? pickupLimit
        : DateTime(returnLimit.year, returnLimit.month, returnLimit.day);
    final date = DateTime(current.year, current.month, current.day);
    DateTime selected = current;
    if (time) {
      final picked = await showRentalTimeSheet(
        context,
        title: pickup ? 'Pickup time' : 'Return time',
        initialTime: TimeOfDay.fromDateTime(current),
      );
      if (picked == null) return;
      selected = DateTime.utc(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
    } else {
      final initial = date.isBefore(first)
          ? first
          : date.isAfter(last)
          ? last
          : date;
      final picked = await showDatePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDate: initial,
        currentDate: first,
      );
      if (picked == null) return;
      selected = DateTime.utc(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
    }
    if (!mounted || _isBooking) return;
    final instant = selected.subtract(const Duration(hours: 5, minutes: 30));
    setState(() {
      if (pickup) {
        final duration = _returnAt.difference(_pickupAt);
        _pickupAt = instant;
        if (!_returnAt.isAfter(instant) ||
            _returnAt.difference(instant) > const Duration(days: 90)) {
          _returnAt = instant.add(
            duration > Duration.zero ? duration : const Duration(days: 1),
          );
        }
      } else {
        _returnAt = instant;
      }
      _bookingError = null;
    });
    await _calculateQuote();
  }

  Future<void> _directions(Uri uri, {bool copy = false}) async {
    try {
      if (!copy && await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
      if (copy) await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy
                  ? 'Maps link copied.'
                  : 'Could not open Maps. Use Copy Maps Link.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Maps action failed. You can try Copy Maps Link.'),
          ),
        );
      }
    }
  }

  Iterable<DateTime> _pickupSamples(
    DateTime from,
    DateTime until,
    DateTime requested,
  ) sync* {
    final local = _colombo(requested);
    final preferred = Duration(hours: local.hour, minutes: local.minute);
    final later = preferred + const Duration(hours: 3);
    final now = DateTime.now();
    for (
      var day = from;
      day.isBefore(until);
      day = day.add(const Duration(days: 1))
    ) {
      // These are quote probes, not advertised provider pickup hours.
      for (final time in [
        preferred,
        if (later < const Duration(days: 1)) later,
      ]) {
        final pickup = day
            .add(time)
            .subtract(const Duration(hours: 5, minutes: 30));
        if (pickup.isAfter(now)) yield pickup;
      }
    }
  }

  Stream<BookingAlternative> _rentalAlternatives(
    DateTime from,
    DateTime until,
    bool Function() cancelled,
  ) async* {
    final requested = _pickupAt;
    final duration = _returnAt.difference(requested);
    final quantity = _quantity;
    final samples = _pickupSamples(
      from,
      until,
      requested,
    ).where((pickup) => !pickup.isAtSameMomentAs(requested)).toList();
    Future<({DateTime pickup, RentalQuoteModel? quote, Object? error})> probe(
      DateTime pickup,
    ) async {
      final returned = pickup.add(duration);
      try {
        final quote =
            _sampleQuotes[pickup] ??
            await _discoveryService
                .calculateRentalQuote(
                  vehicleId: widget.vehicleId,
                  pickupAt: pickup,
                  returnAt: returned,
                  quantity: quantity,
                )
                .timeout(_suggestionRequestTimeout);
        if (!_matchesQuote(quote, pickup, returned, quantity)) {
          throw const FormatException('Invalid alternative rental quote.');
        }
        if (!cancelled()) _sampleQuotes[pickup] = quote;
        return (pickup: pickup, quote: quote, error: null);
      } catch (error) {
        return (pickup: pickup, quote: null, error: error);
      }
    }

    var index = 0;
    while (index < samples.length && !cancelled()) {
      final sameDay = colomboDay(samples[index]) == colomboDay(requested);
      final batch = samples.skip(index).take(sameDay ? 1 : 3).toList();
      index += batch.length;
      final pending = {for (final pickup in batch) pickup: probe(pickup)};
      Object? batchError;
      while (pending.isNotEmpty && !cancelled()) {
        final result = await Future.any(pending.values);
        if (cancelled()) return;
        pending.remove(result.pickup);
        batchError ??= result.error;
        final quote = result.quote;
        if (quote?.isAvailable != true) continue;
        yield BookingAlternative(
          day: colomboDay(result.pickup),
          startsAt: result.pickup,
          endsAt: result.pickup.add(duration),
          label:
              '${formatLkrAmount(quote!.totalPrice)} · ${quote.availableQuantity} available',
        );
      }
      if (batchError != null && !cancelled()) throw batchError;
    }
  }

  Stream<BookingAlternative> _otherRentals(
    DateTime from,
    DateTime until,
    bool Function() cancelled,
  ) async* {
    final vehicle = _vehicle!;
    final requested = _pickupAt;
    final duration = _returnAt.difference(requested);
    final quantity = _quantity;
    final suggested = <int>{vehicle.id};
    var requests = 0;
    for (final pickup in _pickupSamples(from, until, requested)) {
      if (cancelled()) return;
      final checked = <int>{};
      final returned = pickup.add(duration);
      for (var page = 1; !cancelled(); page++) {
        if (++requests > _suggestionAlternateBudget) return;
        final result = await _discoveryService
            .availableRentalPage(
              page: page,
              vehicleType: vehicle.vehicleType,
              district: vehicle.district ?? '',
              pickup: pickup,
              returned: returned,
              quantity: quantity,
            )
            .timeout(_suggestionRequestTimeout);
        if (cancelled()) return;
        for (final candidate in result.items) {
          if (cancelled()) return;
          if (suggested.contains(candidate.id) ||
              candidate.vehicleType != vehicle.vehicleType ||
              candidate.category != vehicle.category ||
              !checked.add(candidate.id)) {
            continue;
          }
          if (++requests > _suggestionAlternateBudget) return;
          final quote = await _discoveryService
              .calculateRentalQuote(
                vehicleId: candidate.id,
                pickupAt: pickup,
                returnAt: returned,
                quantity: quantity,
              )
              .timeout(_suggestionRequestTimeout);
          if (cancelled()) return;
          if (!_matchesQuote(
            quote,
            pickup,
            returned,
            quantity,
            vehicleId: candidate.id,
          )) {
            throw const FormatException('Invalid alternative vehicle quote.');
          }
          if (quote.isAvailable) {
            suggested.add(candidate.id);
            yield BookingAlternative(
              day: colomboDay(pickup),
              startsAt: pickup,
              endsAt: returned,
              listingId: candidate.id,
              label:
                  '${candidate.vehicleName} · ${candidate.locationLabel} · ${formatLkrAmount(quote.totalPrice)} · ${quote.availableQuantity} available',
            );
          }
        }
        if (!result.more) break;
      }
    }
  }

  void _selectAlternative(BookingAlternative option) {
    if (_isBooking) return;
    if (option.listingId case final id?) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RentalDetailScreen(
            vehicleId: id,
            openBooking: true,
            initialAlternative: option,
            initialQuantity: _quantity,
            discoveryService: _discoveryService,
            bookingService: _bookingService,
            storageService: _storage,
          ),
        ),
      );
      return;
    }
    setState(() {
      _pickupAt = option.startsAt!;
      _returnAt = option.endsAt!;
    });
    _calculateQuote();
  }

  Future<void> _toggleWishlist() async {
    if (!await _storage.hasToken()) {
      if (!mounted) return;
      _promptSignIn('save rentals');
      return;
    }
    final next = !_isWishlisted;
    setState(() => _isWishlisted = next);
    try {
      await _discoveryService.setRentalWishlist(widget.vehicleId, save: next);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _isWishlisted = !next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorRed),
      );
    }
  }

  Future<void> _bookRental() async {
    if (_isBooking || _isQuoting || _quote == null || !_quote!.isAvailable) {
      return;
    }
    final version = _quoteVersion;
    if (!await _storage.hasToken()) {
      if (!mounted) return;
      _promptSignIn('book this rental');
      return;
    }

    if (!mounted ||
        _isBooking ||
        _isQuoting ||
        _quote == null ||
        !_quote!.isAvailable) {
      return;
    }
    if (version != _quoteVersion || !_pickupAt.isAfter(DateTime.now())) return;
    final quote = _quote!;
    final quantity = _quantity;
    final needsLicense =
        _vehicle?.requiresDrivingLicense == true ||
        quote.requiresDrivingLicense;
    final sriLankaReturn = _returnAt.toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final returnDay = DateTime(
      sriLankaReturn.year,
      sriLankaReturn.month,
      sriLankaReturn.day,
    );
    if (needsLicense &&
        (!_licenseConfirmed ||
            _licenseValidUntil == null ||
            _licenseValidUntil!.isBefore(returnDay))) {
      setState(() {
        _bookingError = 'Motorcycle rentals require confirming a valid driving license through the return date.';
      });
      return;
    }

    final signature =
        '${widget.vehicleId}|${_pickupAt.toIso8601String()}|${_returnAt.toIso8601String()}|$_quantity|${quote.totalPrice}';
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
        listingId: widget.vehicleId,
        startsAt: quote.pickupAt,
        endsAt: quote.returnAt,
        quantity: quantity,
        requestKey: _pendingRequestKey!,
        expectedTotal: quote.totalPrice,
        motorcycleLicenseConfirmed: needsLicense ? _licenseConfirmed : false,
        licenseValidUntil: needsLicense && _licenseValidUntil != null
            ? _formatDate(_licenseValidUntil!)
            : null,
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
            serviceTitle: _vehicle?.vehicleName ?? 'Rental Booking',
            summarySubtitle:
                '${_periodLabel(context, _pickupAt)} → ${_periodLabel(context, _returnAt)} (Asia/Colombo) · $quantity vehicles',
          ),
        ),
      );
      if (mounted) {
        setState(() => _isBooking = false);
        await _calculateQuote();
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
      if (e.statusCode == 409 && mounted) await _calculateQuote();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBooking = false;
        _bookingError = 'Network error while booking rental. Tap Book Vehicle again to retry safely.';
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
              Navigator.pushNamed(context, '/login', arguments: {'returnToCaller': true});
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

  String _count(int count, String unit) =>
      '$count $unit${count == 1 ? '' : 's'}';

  Widget _periodCard(BuildContext context, {required bool pickup}) {
    final label = pickup ? 'Pickup' : 'Return';
    final local = _colombo(pickup ? _pickupAt : _returnAt);
    final strings = MaterialLocalizations.of(context);
    final date = '${strings.formatShortMonthDay(local)} ${local.year}';
    final time = strings.formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return Material(
      color: AppTheme.backgroundLight,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryNavy,
                ),
              ),
            ),
            TextButton(
              key: Key('rental_${pickup ? 'pickup' : 'return'}_date'),
              onPressed: _isBooking
                  ? null
                  : () => _pickPeriod(pickup: pickup, time: false),
              child: Semantics(label: '$label date:', child: Text(date)),
            ),
            TextButton(
              key: Key('rental_${pickup ? 'pickup' : 'return'}_time'),
              onPressed: _isBooking
                  ? null
                  : () => _pickPeriod(pickup: pickup, time: true),
              child: Semantics(label: '$label time:', child: Text(time)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bookingBar(RentalQuoteModel? quote) {
    final available = !_isQuoting && quote?.isAvailable == true;
    return Material(
      color: Colors.white,
      elevation: 6,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final action = ElevatedButton(
                key: const Key('rental_book_btn'),
                onPressed: _isBooking || !available ? null : _bookRental,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentOrange,
                  foregroundColor: AppTheme.primaryNavy,
                  minimumSize: const Size(0, 48),
                ),
                child: _isBooking
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Request Rental', textAlign: TextAlign.center),
              );
              if (!available) {
                return SizedBox(width: double.infinity, child: action);
              }
              final total = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total'),
                  Text(
                    formatLkrAmount(quote!.totalPrice),
                    style: const TextStyle(
                      fontSize: 18,
                      color: AppTheme.primaryNavy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 260 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.4) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [total, action],
                );
              }
              return Row(
                children: [
                  Expanded(child: total),
                  const SizedBox(width: 12),
                Expanded(flex: 2, child: action),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Vehicle Details')),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.accentOrange),
        ),
      );
    }

    if (_errorMessage != null || _vehicle == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Vehicle Details')),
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
                Text(_errorMessage ?? 'Vehicle not found.'),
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

    final item = _vehicle!;
    final quote = _quote;
    final needsLicense =
        item.requiresDrivingLicense ||
        (_quote?.requiresDrivingLicense ?? false);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        title: const Text('Rental details'),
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
      bottomNavigationBar: _bookingBar(quote),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 2.2,
              child: RentalListingImage(
                listingId: item.id,
                vehicleType: item.vehicleType,
                urls: [item.primaryImageUrl, ...item.imageUrls],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.vehicleName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppTheme.primaryNavy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.locationLabel,
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  if (item.pickupAddress?.trim().isNotEmpty == true &&
                      item.pickupAddress != item.locationLabel)
                    Text(
                      item.pickupAddress!,
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  if (item.hasCoordinates &&
                      item.latitude!.isFinite &&
                      item.longitude!.isFinite &&
                      item.latitude!.abs() <= 90 &&
                      item.longitude!.abs() <= 180)
                    Builder(
                      builder: (context) {
                        final uri = Uri.https('www.google.com', '/maps/dir/', {
                          'api': '1',
                          'destination': '${item.latitude},${item.longitude}',
                        });
                        return Wrap(
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              onPressed: () => _directions(uri),
                              icon: const Icon(
                                Icons.directions_outlined,
                                size: 18,
                              ),
                              label: const Text('Directions'),
                            ),
                            TextButton(
                              onPressed: () => _directions(uri, copy: true),
                              child: const Text('Copy Maps Link'),
                            ),
                          ],
                        );
                      },
                    )
                  else
                    const Text('Pickup directions are unavailable.'),
                  Text(
                    '${formatLkrAmount(item.pricePerDay)} / day',
                    style: const TextStyle(
                      color: AppTheme.primaryNavy,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (item.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 6),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final style = Theme.of(context).textTheme.bodyMedium!;
                        final painter = TextPainter(
                          text: TextSpan(text: item.description!, style: style),
                          textDirection: Directionality.of(context),
                          textScaler: MediaQuery.textScalerOf(context),
                          maxLines: 2,
                        )..layout(maxWidth: constraints.maxWidth);
                        final canExpand = painter.didExceedMaxLines;
                        painter.dispose();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.description!,
                              style: style,
                              maxLines: _descriptionExpanded ? null : 2,
                              overflow: _descriptionExpanded
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                            ),
                            if (canExpand)
                              TextButton(
                                onPressed: () => setState(
                                  () => _descriptionExpanded =
                                      !_descriptionExpanded,
                                ),
                                child: Text(
                                  _descriptionExpanded
                                      ? 'Read less'
                                      : 'Read More',
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                  if ([
                        item.providerBusinessName,
                        item.requirements,
                        item.rentalTerms,
                        item.cancellationPolicy,
                      ].any((text) => text?.trim().isNotEmpty == true) ||
                      item.vehicleName.startsWith('[DEMO'))
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Rental conditions'),
                      children: [
                        if (item.providerBusinessName?.trim().isNotEmpty == true)
                          ListTile(title: Text(item.providerBusinessName!)),
                        if (item.vehicleName.startsWith('[DEMO'))
                          const ListTile(
                            title: Text(
                              'Demo listing. Images may be illustrative.',
                            ),
                          ),
                        for (final text in [
                          item.requirements,
                          item.rentalTerms,
                          item.cancellationPolicy,
                        ])
                          if (text?.trim().isNotEmpty == true)
                            ListTile(title: Text(text!)),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Container(
                    key: _bookingPanel,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Rental period',
                          style: TextStyle(
                            color: AppTheme.primaryNavy,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _periodCard(context, pickup: true)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _periodCard(context, pickup: false),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Quantity',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Rental quantity and time help',
                              icon: const Icon(Icons.info_outline, size: 20),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Rental selection'),
                                  content: const Text(
                                    'Request up to $_maxRequestedVehicles vehicles. Availability depends on the rental period. Times are in Asia/Colombo. Suggestions sample your pickup time and a later time.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: !_isBooking && _quantity > 1
                                      ? () {
                                          setState(() => _quantity--);
                                          _calculateQuote();
                                        }
                                      : null,
                                  tooltip: 'Remove one vehicle',
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text(
                                  '$_quantity',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                IconButton(
                                  onPressed:
                                      !_isBooking &&
                                          _quantity < _maxRequestedVehicles
                                      ? () {
                                          setState(() => _quantity++);
                                          _calculateQuote();
                                        }
                                      : null,
                                  tooltip: 'Add one vehicle',
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_isQuoting)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(
                                color: AppTheme.accentOrange,
                              ),
                            ),
                          )
                        else if (_quoteError != null) ...[
                          Text(
                            _quoteError!,
                            style: const TextStyle(color: AppTheme.errorRed),
                          ),
                          TextButton(
                            onPressed: _calculateQuote,
                            child: const Text('Retry quote'),
                          ),
                        ] else if (quote != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: quote.isAvailable
                                  ? const Color(0xFFF0FDF4)
                                  : const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  quote.availableQuantity == 0
                                      ? 'Not available for these dates'
                                      : '${quote.isAvailable ? '' : 'Only '}${_count(quote.availableQuantity, 'vehicle')} available',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: quote.isAvailable
                                        ? AppTheme.successGreen
                                        : AppTheme.errorRed,
                                  ),
                                ),
                                if (quote.isAvailable) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '${_count(quote.quantity, 'vehicle')} \u00d7 ${_count(quote.durationDays, 'day')}',
                                  ),
                                  Text(formatLkrAmount(quote.rate)),
                                ] else if (quote.availableQuantity > 0 &&
                                    quote.availableQuantity < _quantity)
                                  TextButton(
                                    onPressed: _isBooking
                                        ? null
                                        : () {
                                            setState(
                                              () => _quantity =
                                                  quote.availableQuantity,
                                            );
                                            _calculateQuote();
                                          },
                                    child: Text(
                                      'Request ${quote.availableQuantity} instead',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                        if (needsLicense) ...[
                          const SizedBox(height: 12),
                          Material(
                            type: MaterialType.transparency,
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _licenseConfirmed,
                              onChanged: _isBooking
                                  ? null
                                  : (val) => setState(
                                      () => _licenseConfirmed = val ?? false,
                                    ),
                              title: const Text(
                                'I have a valid motorcycle license',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _isBooking
                                ? null
                                : () async {
                                    final lastDate = _returnAt.add(
                                      const Duration(days: 3650),
                                    );
                                    final expiry = _licenseValidUntil;
                                    final picked = await showDatePicker(
                                      context: context,
                                      firstDate: DateTime(1900),
                                      lastDate: _returnAt.add(
                                        const Duration(days: 3650),
                                      ),
                                      initialDate:
                                          expiry != null &&
                                              !expiry.isAfter(lastDate)
                                          ? expiry
                                          : DateUtils.dateOnly(_returnAt),
                                    );
                                    if (mounted &&
                                        !_isBooking &&
                                        picked != null) {
                                      setState(
                                        () => _licenseValidUntil = picked,
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.badge_outlined, size: 18),
                            label: Text(
                              'License expiry: ${_licenseValidUntil != null ? _formatDate(_licenseValidUntil!) : 'Select'}',
                            ),
                          ),
                        ],
                        if (!_isQuoting &&
                            !_isBooking &&
                            quote?.isAvailable == false) ...[
                          AvailabilitySuggestions(
                            key: ValueKey(_quoteVersion),
                            from: colomboDay(_pickupAt),
                            until: colomboDay(DateTime.now())
                                .add(const Duration(days: 92)),
                            search: _rentalAlternatives,
                            otherOptions: _otherRentals,
                            showOtherOptionsEarly: true,
                            searchTimeout: const Duration(seconds: 12),
                            allowCancellation: true,
                            manualStart: true,
                            startLabel: 'Find available dates',
                            alternativesLabel: 'Explore similar vehicles',
                            onSelected: _selectAlternative,
                          ),
                        ],
                        if (_bookingError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _bookingError!,
                            style: const TextStyle(color: AppTheme.errorRed),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
