import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ceylongo_network_image.dart';
import '../../auth/models/api_error.dart';
import '../../categories/models/discovery_models.dart';
import '../models/booking_listing.dart';
import '../models/booking_models.dart';
import '../services/booking_payment_service.dart';
import '../widgets/booking_payment_sheet.dart';
import '../../reviews/models/review_models.dart';
import '../../reviews/services/reviews_service.dart';
import '../../reviews/widgets/review_form_sheet.dart';

/// Academic MVP Traveler My Bookings Screen (GET /api/v1/bookings/my).
class MyBookingsScreen extends StatefulWidget {
  final BookingPaymentService? service;
  final ReviewsService? reviewsService;
  final String? initialCategory;

  const MyBookingsScreen({
    super.key,
    this.service,
    this.reviewsService,
    this.initialCategory,
  });

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  late final BookingPaymentService _service;
  late final _reviewsService = widget.reviewsService ?? ReviewsService();

  bool _isLoading = true;
  String? _error;
  List<BookingRecord> _bookings = [];
  String? _selectedCategory;
  int _loadVersion = 0;
  int? _busyBookingId;
  bool _openingBookingDetail = false;
  final _listingReads = <int, Future<BookingListing?>>{};
  final _paymentLabels = <int, String>{};

  static const _categories = <(String?, String)>[
    (null, 'All'),
    ('homestay', 'Homestays'),
    ('adventure', 'Activities'),
    ('guide', 'Guides'),
    ('rental', 'Rentals'),
  ];

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? BookingPaymentService();
    _selectedCategory = widget.initialCategory;
    _loadBookings();
  }

  Future<BookingListing?> _loadListing(int listingId) async {
    try {
      return await _service.getPublicBookingListing(listingId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshBookings() {
    _listingReads.clear();
    return _loadBookings();
  }

  Future<void> _loadBookings() async {
    final version = ++_loadVersion;
    final category = _selectedCategory;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = category == 'rental'
          ? (await Future.wait([
              _service.getMyBookings(category: 'bike'),
              _service.getMyBookings(category: 'bicycle'),
            ])).expand((items) => items).toList()
          : await _service.getMyBookings(category: category);
      if (category == 'rental') {
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      }
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _bookings = list;
        _isLoading = false;
      });
    } on ApiError catch (e) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _isLoading = false;
        _error = 'Unable to load bookings. Please try again.';
      });
    }
  }

  Future<void> _openBookingDetail(
    BookingRecord item,
    BookingListing? listing,
    String? category,
  ) async {
    if (_openingBookingDetail) return;
    setState(() => _openingBookingDetail = true);
    BookingRecord full = item;
    try {
      full = category == 'homestay'
          ? await _service.getHomestayBookingDetails(item.listingId, item.id)
          : await _service.getBookingDetails(item.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Unable to load booking details.'),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _openBookingDetail(item, listing, category),
          ),
        ),
      );
      return;
    } finally {
      if (mounted) setState(() => _openingBookingDetail = false);
    }

    if (!mounted) return;

    setState(() {
      _paymentLabels[item.id] =
          full.latestPayment?.readableLabel ?? 'Payment not selected';
    });

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final payment = full.latestPayment;
        final canPay =
            full.status == 'pending' && !full.hasAcceptedPaymentMethod;
        final canCancel =
            full.status == 'pending' || full.status == 'confirmed';

        return FractionallySizedBox(
          heightFactor: 0.9,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          full.bookingReference ?? 'Booking #${full.id}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                      _StatusBadge(status: full.status),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (listing?.imageUrl case final String imageUrl)
                    _BookingImage(imageUrl: imageUrl),
                  Text(
                    listing?.title ?? 'Listing details unavailable',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (category != null) Text(_categoryLabel(category)),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Dates',
                    value: full.scheduleLabel(showTime: category != 'homestay'),
                  ),
                  _DetailRow(
                    label: _quantityLabel(category),
                    value: '${full.quantity}',
                  ),
                  for (final (label, value) in _selectionDetails(full, listing))
                    _DetailRow(label: label, value: value),
                  _DetailRow(
                    label: 'Total Amount',
                    value: _formatAmount(full.totalAmount, full.currency),
                  ),
                  _DetailRow(
                    label: 'Payment Status',
                    value: payment != null
                        ? payment.readableLabel
                        : 'Not selected yet',
                  ),
                  if (full.payments.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Payment Attempts (${full.payments.length})',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...full.payments.map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'Attempt #${p.attemptNo}: ${p.readableLabel} (${_formatAmount(p.displayAmount, p.currency)})',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (canPay)
                    ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookingPaymentScreen(
                              booking: full,
                              fromHistory: true,
                              serviceTitle:
                                  listing?.title ?? full.referenceLabel,
                              summarySubtitle: '',
                              dateOnly: category == 'homestay',
                              service: _service,
                            ),
                          ),
                        );
                        if (mounted) {
                          _paymentLabels.remove(full.id);
                          _loadBookings();
                        }
                      },
                      icon: const Icon(Icons.payment_outlined, size: 18),
                      label: Text(
                        payment == null
                            ? 'Select Payment Method'
                            : 'Retry Payment',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  if (full.status == 'completed')
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openReview(full, listing);
                      },
                      icon: const Icon(Icons.star_outline, size: 18),
                      label: const Text('Rate & Review / View My Review'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  if (canCancel) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busyBookingId == full.id
                          ? null
                          : () async {
                              Navigator.pop(ctx);
                              await _cancelBooking(full);
                            },
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Cancel Booking'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorRed,
                        side: const BorderSide(color: AppTheme.errorRed),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openReview(
    BookingRecord booking,
    BookingListing? listing,
  ) async {
    TravelerReviewItem? existing;
    try {
      existing = await _reviewsService.getBookingReview(booking.id);
    } on ApiError catch (error) {
      if (error.statusCode != 404) {
        _showReviewLoadError(booking, listing);
        return;
      }
    } catch (_) {
      _showReviewLoadError(booking, listing);
      return;
    }
    if (!mounted) return;
    final saved = await showModalBottomSheet<TravelerReviewItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ReviewFormSheet(
        bookingId: booking.id,
        serviceName: listing?.title ?? booking.referenceLabel,
        bookingReference: booking.bookingReference,
        existingReview: existing,
        service: _reviewsService,
      ),
    );
    if (saved == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved.status == 'withdrawn'
              ? 'Your review has been withdrawn.'
              : 'Thank you! Your review has been saved.',
        ),
      ),
    );
  }

  void _showReviewLoadError(BookingRecord booking, BookingListing? listing) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Unable to load your review.'),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _openReview(booking, listing),
        ),
      ),
    );
  }

  Future<void> _cancelBooking(BookingRecord booking) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: Text(
          'Cancel ${booking.bookingReference ?? 'Booking #${booking.id}'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            child: const Text(
              'Cancel Booking',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;

    setState(() => _busyBookingId = booking.id);
    try {
      await _service.updateBookingStatus(
        booking.id,
        toStatus: 'cancelled',
        reason: 'Cancelled by traveler',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
      await _loadBookings();
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to cancel booking.')),
      );
    } finally {
      if (mounted) setState(() => _busyBookingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        title: const Text('My Bookings'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final selected = _selectedCategory == cat.$1;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat.$2),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _selectedCategory = cat.$1);
                        if (mounted) _loadBookings();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 46,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: _loadBookings,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _bookings.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.luggage_outlined,
                            size: 52,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No bookings yet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Your homestay, activity, tour guide, and rental bookings will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _refreshBookings,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: _bookings.length,
                      itemBuilder: (_, index) {
                        final item = _bookings[index];
                        return FutureBuilder<BookingListing?>(
                          key: ValueKey(item.id),
                          future: _listingReads.putIfAbsent(
                            item.listingId,
                            () => _loadListing(item.listingId),
                          ),
                          builder: (context, snapshot) {
                            final listing = snapshot.data;
                            final category =
                                listing?.category ?? _selectedCategory;
                            return _BookingCard(
                              booking: item,
                              listing: listing,
                              category: category,
                              isLoadingListing:
                                  snapshot.connectionState !=
                                  ConnectionState.done,
                              paymentLabel:
                                  _paymentLabels[item.id] ??
                                  item.latestPayment?.readableLabel,
                              onDetails: _openingBookingDetail
                                  ? null
                                  : () => _openBookingDetail(
                                      item,
                                      listing,
                                      category,
                                    ),
                            );
                          },
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _categoryLabel(String category) => switch (category) {
  'homestay' => 'Homestay',
  'adventure' => 'Activity',
  'guide' => 'Local Guide',
  'bike' => 'Bike Rental',
  'bicycle' => 'Bicycle Rental',
  'rental' => 'Rental',
  _ => 'Service',
};

String _quantityLabel(String? category) => switch (category) {
  'homestay' => 'Guests',
  'adventure' || 'guide' => 'Participants',
  'rental' || 'bike' || 'bicycle' => 'Vehicles',
  _ => 'Quantity',
};

String _formatAmount(String amount, String currency) =>
    currency == 'LKR' ? formatLkrAmount(amount) : '$currency $amount';

List<(String, String)> _selectionDetails(
  BookingRecord booking,
  BookingListing? listing,
) {
  String labels(List<int> ids) =>
      ids.map((id) => listing?.unitLabels[id] ?? '#$id').join(', ');
  return [
    if (booking.roomIds.isNotEmpty) ('Rooms', labels(booking.roomIds)),
    if (booking.rentalUnitIds.isNotEmpty)
      ('Vehicles selected', labels(booking.rentalUnitIds)),
    if (booking.packageId case final int id) ('Package', '#$id'),
  ];
}

class _BookingImage extends StatelessWidget {
  final String imageUrl;

  const _BookingImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      height: 100,
      width: double.infinity,
      child: CeylonGoNetworkImage(
        imageUrl: imageUrl,
        fallbackIcon: Icons.luggage_outlined,
      ),
    ),
  );
}

class _BookingCard extends StatelessWidget {
  final BookingRecord booking;
  final BookingListing? listing;
  final String? category;
  final String? paymentLabel;
  final bool isLoadingListing;
  final VoidCallback? onDetails;

  const _BookingCard({
    required this.booking,
    required this.listing,
    required this.category,
    required this.paymentLabel,
    required this.isLoadingListing,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderSlate),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (listing?.imageUrl case final String imageUrl) ...[
              _BookingImage(imageUrl: imageUrl),
              const SizedBox(height: 10),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(booking.referenceLabel),
                _StatusBadge(status: booking.status),
                if (category != null) Text(_categoryLabel(category!)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              listing?.title ??
                  (isLoadingListing
                      ? 'Loading listing...'
                      : 'Listing details unavailable'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppTheme.primaryNavy,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(booking.scheduleLabel(showTime: category != 'homestay')),
            Text('${_quantityLabel(category)}: ${booking.quantity}'),
            for (final (label, value) in _selectionDetails(booking, listing))
              Text('$label: $value'),
            const SizedBox(height: 6),
            Text(
              _formatAmount(booking.totalAmount, booking.currency),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryNavy,
              ),
            ),
            if (paymentLabel != null) Text(paymentLabel!),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onDetails,
                child: const Text('View booking details'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status.toLowerCase()) {
      case 'confirmed':
      case 'completed':
        bg = AppTheme.successGreen.withValues(alpha: 0.12);
        fg = AppTheme.successGreen;
        break;
      case 'rejected':
      case 'cancelled':
        bg = AppTheme.errorRed.withValues(alpha: 0.12);
        fg = AppTheme.errorRed;
        break;
      default:
        bg = AppTheme.accentOrange.withValues(alpha: 0.15);
        fg = AppTheme.accentHover;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
