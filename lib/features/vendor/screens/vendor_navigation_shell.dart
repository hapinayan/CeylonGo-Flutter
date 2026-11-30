import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../services/vendor_photo_picker.dart';
import '../widgets/vendor_bottom_nav_bar.dart';
import 'vendor_bookings_screen.dart';
import 'vendor_dashboard_screen.dart';
import 'vendor_listings_screen.dart';
import 'vendor_more_screen.dart';

/// Shared 4-Tab Horizontal Swipe Navigation Shell for the Vendor Portal.
/// Hosts Home (0), My Listings (1), Bookings (2), and More (3) inside a single
/// PageView with a synchronized VendorBottomNavigationBar.
class VendorNavigationShell extends StatefulWidget {
  final int initialIndex;
  final SecureStorageService? storageService;
  final VendorPhotoPicker? photoPicker;

  const VendorNavigationShell({
    super.key,
    this.initialIndex = 0,
    this.storageService,
    this.photoPicker,
  });

  @override
  State<VendorNavigationShell> createState() => _VendorNavigationShellState();
}

class _VendorNavigationShellState extends State<VendorNavigationShell> {
  late final PageController _pageController;
  late int _currentIndex;
  int? _programmaticTargetIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _onTabSelected(int index) async {
    if (index < 0 || index > 3 || index == _currentIndex) return;

    setState(() {
      _currentIndex = index;
      _programmaticTargetIndex = index;
    });

    await _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );

    if (mounted && _programmaticTargetIndex == index) {
      _programmaticTargetIndex = null;
    }
  }

  void _onPageChanged(int index) {
    if (_programmaticTargetIndex != null && index != _programmaticTargetIndex) {
      return;
    }
    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          _onTabSelected(0);
        }
      },
      child: Scaffold(
        key: const Key('vendor_navigation_shell'),
        backgroundColor: Colors.white,
        body: PageView(
          key: const Key('vendor_navigation_page_view'),
          controller: _pageController,
          physics: const ClampingScrollPhysics(),
          onPageChanged: _onPageChanged,
          children: [
            _KeepAliveVendorTab(
              child: VendorDashboardScreen(
                storageService: widget.storageService,
                showBottomNav: false,
                onOpenBookings: () => _onTabSelected(2),
              ),
            ),
            _KeepAliveVendorTab(
              child: VendorListingsScreen(
                storageService: widget.storageService,
                photoPicker: widget.photoPicker,
                showBottomNav: false,
              ),
            ),
            _KeepAliveVendorTab(
              child: VendorBookingsScreen(
                storageService: widget.storageService,
                showBottomNav: false,
              ),
            ),
            _KeepAliveVendorTab(
              child: VendorMoreScreen(
                storageService: widget.storageService,
                showBottomNav: false,
              ),
            ),
          ],
        ),
        bottomNavigationBar: VendorBottomNavigationBar(
          currentIndex: _currentIndex,
          onTabSelected: _onTabSelected,
        ),
      ),
    );
  }
}

class _KeepAliveVendorTab extends StatefulWidget {
  final Widget child;

  const _KeepAliveVendorTab({required this.child});

  @override
  State<_KeepAliveVendorTab> createState() => _KeepAliveVendorTabState();
}

class _KeepAliveVendorTabState extends State<_KeepAliveVendorTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
