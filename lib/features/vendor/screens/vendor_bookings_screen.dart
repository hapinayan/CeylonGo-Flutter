import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/provider_profile_model.dart';
import '../models/vendor_models.dart';
import '../services/provider_api_service.dart';
import '../services/vendor_demo_service.dart';
import '../widgets/vendor_bottom_nav_bar.dart';

/// Vendor Booking Management Screen.
/// Uses `GET /api/v1/provider/bookings`, `GET /api/v1/provider/bookings/{id}`,
/// and `POST /api/v1/provider/bookings/{id}/action` when a real provider JWT
/// is active; preserves `VendorDemoService` in Demo Mode.
class VendorBookingsScreen extends StatefulWidget {
  final bool showBottomNav;
  final ProviderApiService? providerService;
  final SecureStorageService? storageService;

  const VendorBookingsScreen({
    super.key,
    this.showBottomNav = true,
    this.providerService,
    this.storageService,
  });

  @override
  State<VendorBookingsScreen> createState() => _VendorBookingsScreenState();
}

class _VendorBookingsScreenState extends State<VendorBookingsScreen> {
  final VendorDemoService _service = VendorDemoService.instance;
  final TextEditingController _searchController = TextEditingController();
  late final ProviderApiService _apiService;
  late final SecureStorageService _storageService;

  VendorBookingStatus? _statusFilter;
  bool _useRealApi = false;
  bool _isLoadingApi = false;
  String? _accessToken;
  String? _apiError;
  String? _realStateFilter;
  List<ProviderRealBookingModel> _realBookings = const [];
  final Set<int> _pendingBookingIds = <int>{};

  static const List<({String? state, String label})> _realStates = [
    (state: null, label: 'All'),
    (state: 'pending', label: 'Pending'),
    (state: 'confirmed', label: 'Confirmed'),
    (state: 'completed', label: 'Completed'),
    (state: 'rejected', label: 'Rejected'),
  ];

  @override
  void initState() {
    super.initState();
    _apiService = widget.providerService ?? ProviderApiService();
    _storageService = widget.storageService ?? SecureStorageService();
    _initSession();
  }

  Future<void> _initSession() async {
    String? token;
    try {
      token = await _storageService.getToken();
    } catch (_) {}
    if (!mounted) return;
    if (token != null &&
        token.trim().isNotEmpty &&
        !token.trim().startsWith('demo-')) {
      setState(() {
        _useRealApi = true;
        _accessToken = token!.trim();
      });
      await _loadRealBookings();
    }
  }

  Future<void> _loadRealBookings() async {
    final token = _accessToken;
    if (!_useRealApi || token == null) return;
    setState(() {
      _isLoadingApi = true;
      _apiError = null;
    });
    try {
      final res = await _apiService.getProviderBookings(
        token,
        state: _realStateFilter,
        query: _searchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _isLoadingApi = false;
        _realBookings = res.items;
      });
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
        _apiError = 'Unable to load bookings right now.';
      });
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

  Future<void> _confirmAndPerformAction(
    ProviderRealBookingModel booking,
    String action,
  ) async {
    final token = _accessToken;
    if (token == null || _pendingBookingIds.contains(booking.id)) return;

    final isReject = action == 'reject';
    var reasonText = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isReject ? 'Reject Booking?' : 'Accept Booking?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${booking.title} (Booking #${booking.id})'),
            if (isReject) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('vendor_booking_reject_reason'),
                maxLines: 2,
                onChanged: (v) => reasonText = v,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('vendor_booking_action_confirm_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isReject ? AppTheme.errorRed : AppTheme.primaryNavy,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isReject ? 'Reject' : 'Accept'),
          ),
        ],
      ),
    );
    final reason = reasonText.trim();

    if (confirmed != true || !mounted) return;

    setState(() => _pendingBookingIds.add(booking.id));
    try {
      await _apiService.performBookingAction(
        token,
        bookingId: booking.id,
        action: action,
        reason: reason.isNotEmpty ? reason : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Booking #${booking.id} ${action == 'accept' ? 'accepted' : 'rejected'}.',
          ),
          backgroundColor: AppTheme.primaryNavy,
        ),
      );
      await _loadRealBookings();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _pendingBookingIds.remove(booking.id));
      }
    }
  }

  Future<void> _showRealBookingDetails(ProviderRealBookingModel booking) async {
    final token = _accessToken;
    ProviderRealBookingDetailModel? detail;
    if (token != null) {
      try {
        detail = await _apiService.getProviderBookingDetail(token, booking.id);
      } catch (_) {}
    }
    if (!mounted) return;
    final b = detail?.booking ?? booking;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                b.title,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryNavy,
                ),
              ),
              const SizedBox(height: 8),
              Text('Booking #${b.id} • Status: ${b.status.toUpperCase()}'),
              Text('Total: ${b.currency} ${b.totalPrice.toStringAsFixed(2)}'),
              if (b.paymentStatus != null)
                Text('Payment: ${b.paymentStatus}'),
              if (b.starts != null) Text('Starts: ${b.starts}'),
              if (b.ends != null) Text('Ends: ${b.ends}'),
              if (detail != null && detail.history.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Status History',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 4),
                ...detail.history.map(
                  (h) => Text(
                    '${h.previousStatus ?? 'new'} → ${h.status}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A4DF5),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VendorBookingRequest> get _filteredBookings {
    final q = _searchController.text.trim().toLowerCase();
    return _service.bookings.where((b) {
      if (_statusFilter != null && b.status != _statusFilter) return false;
      if (q.isNotEmpty &&
          !b.listingTitle.toLowerCase().contains(q) &&
          !b.customerName.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _updateStatus(VendorBookingRequest booking, VendorBookingStatus status) {
    _service.updateBookingStatus(booking.id, status);
    setState(() {});
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Simulated demo status updated to ${status.label} (no real booking confirmation sent).',
        ),
        backgroundColor: AppTheme.primaryNavy,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showBookingDetails(VendorBookingRequest b) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              b.listingTitle,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryNavy,
              ),
            ),
            const SizedBox(height: 8),
            Text('Customer: ${b.customerName}'),
            Text('Email: ${b.customerEmail}'),
            Text('Phone: ${b.customerPhone}'),
            Text('Dates: ${b.dateRange} (${b.unitsLabel})'),
            Text('Total: LKR ${b.totalLkr}'),
            const SizedBox(height: 6),
            Text('Notes: ${b.notes}'),
            const SizedBox(height: 12),
            const Text(
              'Demo mode: status changes are simulated locally.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A4DF5),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredBookings;

    return Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: widget.showBottomNav
          ? const VendorBottomNavigationBar(currentIndex: 2)
          : null,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.primaryNavy,
        elevation: 0,
        title: const Text(
          'Booking Management',
          style: TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.w800,
            color: AppTheme.primaryNavy,
          ),
        ),
      ),
      body: Column(
        children: [
          if (!_useRealApi)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F7FF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                ),
                child: const Text(
                  'Simulated Demo Mode: booking actions update local state only.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: TextField(
              key: const Key('vendor_bookings_search'),
              controller: _searchController,
              onChanged: (_) {
                if (_useRealApi) {
                  _loadRealBookings();
                } else {
                  setState(() {});
                }
              },
              decoration: InputDecoration(
                hintText: 'Search customer or listing...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTheme.primaryNavy,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: Color(0xFFDBEAFE)),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: _useRealApi
                ? Row(
                    children: _realStates
                        .map(
                          (st) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              key: Key('vendor_booking_filter_${st.state ?? 'all'}'),
                              label: Text(st.label),
                              selected: _realStateFilter == st.state,
                              onSelected: (_) {
                                setState(() => _realStateFilter = st.state);
                                _loadRealBookings();
                              },
                            ),
                          ),
                        )
                        .toList(),
                  )
                : Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _statusFilter == null,
                    onSelected: (_) => setState(() => _statusFilter = null),
                  ),
                ),
                ...VendorBookingStatus.values.map(
                  (st) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(st.label),
                      selected: _statusFilter == st,
                      onSelected: (_) => setState(() => _statusFilter = st),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _useRealApi
                ? (_isLoadingApi
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.primaryNavy,
                        ),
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
                                    key: const Key('vendor_bookings_retry_btn'),
                                    onPressed: _loadRealBookings,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _realBookings.isEmpty
                            ? const Center(
                                child: Text(
                                  'No booking requests found.',
                                  style: TextStyle(color: Color(0xFF64748B)),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _loadRealBookings,
                                child: ListView.separated(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                  itemCount: _realBookings.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final b = _realBookings[index];
                                    final busy = _pendingBookingIds.contains(b.id);
                                    return InkWell(
                                      key: Key('real_booking_card_${b.id}'),
                                      onTap: () => _showRealBookingDetails(b),
                                      borderRadius: BorderRadius.circular(14),
                                      child: Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: const Color(0xFFDBEAFE),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    b.title,
                                                    style: const TextStyle(
                                                      fontFamily: 'Inter',
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color:
                                                          AppTheme.primaryNavy,
                                                    ),
                                                  ),
                                                ),
                                                Chip(
                                                  label: Text(
                                                    b.status.toUpperCase(),
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Booking #${b.id} • ${b.currency} ${b.totalPrice.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Color(0xFF334155),
                                              ),
                                            ),
                                            if (b.actions.contains('accept') ||
                                                b.actions.contains('reject')) ...[
                                              const SizedBox(height: 10),
                                              Row(
                                                children: [
                                                  if (b.actions
                                                      .contains('accept'))
                                                    Expanded(
                                                      child: ElevatedButton(
                                                        key: Key(
                                                          'real_booking_accept_${b.id}',
                                                        ),
                                                        onPressed: busy
                                                            ? null
                                                            : () =>
                                                                _confirmAndPerformAction(
                                                                  b,
                                                                  'accept',
                                                                ),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor: AppTheme
                                                              .primaryNavy,
                                                          foregroundColor:
                                                              Colors.white,
                                                        ),
                                                        child: const Text(
                                                          'Accept',
                                                        ),
                                                      ),
                                                    ),
                                                  if (b.actions
                                                          .contains('accept') &&
                                                      b.actions
                                                          .contains('reject'))
                                                    const SizedBox(width: 10),
                                                  if (b.actions
                                                      .contains('reject'))
                                                    Expanded(
                                                      child: OutlinedButton(
                                                        key: Key(
                                                          'real_booking_reject_${b.id}',
                                                        ),
                                                        onPressed: busy
                                                            ? null
                                                            : () =>
                                                                _confirmAndPerformAction(
                                                                  b,
                                                                  'reject',
                                                                ),
                                                        style: OutlinedButton
                                                            .styleFrom(
                                                          foregroundColor:
                                                              AppTheme.errorRed,
                                                          side: const BorderSide(
                                                            color: AppTheme
                                                                .errorRed,
                                                          ),
                                                        ),
                                                        child: const Text(
                                                          'Reject',
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ))
                : items.isEmpty
                ? const Center(
                    child: Text(
                      'No booking requests found.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final b = items[index];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFDBEAFE)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(8),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    b.listingTitle,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryNavy,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    b.status.label,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0A4DF5),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${b.customerName} • ${b.dateRange} • ${b.unitsLabel}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'LKR ${b.totalLkr}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0A4DF5),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton(
                                  onPressed: () => _showBookingDetails(b),
                                  child: const Text('Details'),
                                ),
                                if (b.status == VendorBookingStatus.pending) ...[
                                  ElevatedButton(
                                    key: Key('accept_booking_${b.id}'),
                                    onPressed: () => _updateStatus(
                                      b,
                                      VendorBookingStatus.accepted,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF16A34A),
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Accept'),
                                  ),
                                  OutlinedButton(
                                    key: Key('reject_booking_${b.id}'),
                                    onPressed: () => _updateStatus(
                                      b,
                                      VendorBookingStatus.rejected,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.errorRed,
                                    ),
                                    child: const Text('Reject'),
                                  ),
                                ],
                                if (b.status ==
                                    VendorBookingStatus.accepted) ...[
                                  ElevatedButton(
                                    key: Key('complete_booking_${b.id}'),
                                    onPressed: () => _updateStatus(
                                      b,
                                      VendorBookingStatus.completed,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0A4DF5),
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('Mark Completed'),
                                  ),
                                ],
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

