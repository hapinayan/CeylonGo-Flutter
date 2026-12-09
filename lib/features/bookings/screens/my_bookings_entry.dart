import 'package:flutter/material.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../../reviews/services/reviews_service.dart';
import '../services/booking_payment_service.dart';
import 'my_bookings_screen.dart';

class MyBookingsEntry extends StatefulWidget {
  final SecureStorageService? storageService;
  final BookingPaymentService? bookingService;

  const MyBookingsEntry({super.key, this.storageService, this.bookingService});

  @override
  State<MyBookingsEntry> createState() => _MyBookingsEntryState();
}

class _MyBookingsEntryState extends State<MyBookingsEntry> {
  late final _storage = widget.storageService ?? SecureStorageService();
  late final _api = ApiClient(storageService: _storage);
  bool _allowed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkSession());
  }

  Future<void> _checkSession() async {
    if (!mounted) return;
    var allowed = await TravelerAuthGate.isAuthenticatedTraveler(_storage);
    if (!mounted) return;
    if (!allowed) {
      await Navigator.pushNamed(
        context,
        '/login',
        arguments: {'returnToCaller': true},
      );
      allowed = await TravelerAuthGate.isAuthenticatedTraveler(_storage);
      if (!mounted) return;
    }
    if (allowed) {
      setState(() => _allowed = true);
    } else {
      Navigator.maybePop(context);
      if (mounted) setState(() => _checking = false);
    }
  }

  bool _checking = true;

  @override
  Widget build(BuildContext context) {
    if (_allowed) {
      return MyBookingsScreen(
        service:
            widget.bookingService ?? BookingPaymentService(apiClient: _api),
        reviewsService: ReviewsService(apiClient: _api),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('My Bookings')),
      body: Center(
        child: _checking
            ? const CircularProgressIndicator()
            : TextButton(
                onPressed: () {
                  setState(() => _checking = true);
                  _checkSession();
                },
                child: const Text('Sign In'),
              ),
      ),
    );
  }
}
