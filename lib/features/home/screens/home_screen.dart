import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../artisan/services/artisan_demo_service.dart';
import '../../auth/models/user_model.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../widgets/home_bottom_navigation_bar.dart';
import '../widgets/home_category_filters.dart';
import '../widgets/home_category_showcase.dart';
import '../widgets/home_featured_homestays.dart';
import '../widgets/home_header.dart';
import '../widgets/home_popular_destinations.dart';
import '../widgets/home_recommended_for_you_card.dart';
import '../widgets/home_search_bar.dart';

/// CeylonGo Traveler Home Screen
/// Matches the approved white-theme reference design:
/// A. White Header (Dark navy CeylonGo, Notification bell with dot, Profile button)
/// B. Rounded Search Bar ("Start your search")
/// C. Horizontally Scrollable Category Filter Row (All, Homestays, Eco, Activities, Guides, Rentals)
/// D. Popular Destinations (Jaffna, Ella, Kandy)
/// E. Featured Homestays (Traditional Villa with garden, Ella Mountain Homestay)
/// F. Fixed Floating Bottom Navigation Bar (Home, Explore, AI Planner, Community, Profile)
class HomeScreen extends StatefulWidget {
  final UserModel? initialUser;
  final AuthService? authService;
  final SecureStorageService? storageService;
  final bool showBottomNav;

  const HomeScreen({
    super.key,
    this.initialUser,
    this.authService,
    this.storageService,
    this.showBottomNav = true,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AuthService _authService;
  late final SecureStorageService _storageService;
  late final AnimationController _entranceController;

  UserModel? _user;
  bool _isLoading = true;
  String _selectedCategoryId = 'all';

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _storageService = widget.storageService ?? SecureStorageService();

    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this,
    );

    _loadUser();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (MediaQuery.of(context).disableAnimations) {
          _entranceController.value = 1.0;
        } else {
          _entranceController.forward();
        }
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    if (widget.initialUser != null) {
      if (mounted) {
        setState(() {
          _user = widget.initialUser;
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final cachedUser = await _storageService.getUser();
      if (cachedUser != null && mounted) {
        setState(() {
          _user = cachedUser;
          _isLoading = false;
        });
      }

      final token = await _storageService.getToken();
      if (token != null && token.isNotEmpty) {
        if (token.startsWith('demo-') || ArtisanDemoService.isDemoMode) {
          if (mounted) {
            setState(() {
              _isLoading = false;
            });
          }
          return;
        }

        final verifiedUser = await _authService.getMe(token);
        if (mounted) {
          setState(() {
            _user = verifiedUser;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _onNotificationTap() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(
                  Icons.notifications_active_outlined,
                  color: Color(0xFF2563EB),
                ),
                SizedBox(width: 10),
                Text(
                  'Notifications',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F7FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.stars, color: Color(0xFF2563EB), size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Welcome to CeylonGo! Explore authentic Sri Lankan artisan craft workshops in Galle & Kandy.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryNavy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pushNamed(context, '/artisan');
                },
                child: const Text('View Artisan Discoveries'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openProtectedRoute(
    String routeName,
    String actionDescription,
  ) async {
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: actionDescription,
      storageService: _storageService,
    );
    if (authed && mounted) {
      Navigator.pushNamed(context, routeName);
    }
  }

  Widget _buildTravelerShortcuts(BuildContext context) {
    final items = [
      (
        key: const Key('home_shortcut_map'),
        icon: Icons.map_outlined,
        label: 'Interactive Map',
        onTap: () => Navigator.pushNamed(context, '/map'),
      ),
      (
        key: const Key('home_shortcut_weather'),
        icon: Icons.wb_sunny_outlined,
        label: 'Live Weather',
        onTap: () => Navigator.pushNamed(context, '/weather'),
      ),
      (
        key: const Key('home_shortcut_wishlist'),
        icon: Icons.favorite_border_rounded,
        label: 'Artisan Wishlist',
        onTap: () => _openProtectedRoute(
          '/artisan/wishlist',
          'view your saved artisan wishlist',
        ),
      ),
      (
        key: const Key('home_shortcut_artisan_reservations'),
        icon: Icons.storefront_outlined,
        label: 'Artisan Reservations',
        onTap: () => _openProtectedRoute(
          '/artisan/reservations',
          'view your artisan reservations',
        ),
      ),
      (
        key: const Key('home_shortcut_homestay_bookings'),
        icon: Icons.home_work_outlined,
        label: 'Homestay Bookings',
        onTap: () => _openProtectedRoute(
          '/homestay/bookings',
          'view your homestay bookings',
        ),
      ),
      (
        key: const Key('home_shortcut_guide_bookings'),
        icon: Icons.tour_outlined,
        label: 'Tour Guide Bookings',
        onTap: () => _openProtectedRoute(
          '/tour-guide/bookings',
          'view your tour guide bookings',
        ),
      ),
      (
        key: const Key('home_shortcut_rental_bookings'),
        icon: Icons.two_wheeler_outlined,
        label: 'Rental Bookings',
        onTap: () => _openProtectedRoute(
          '/rental/bookings',
          'view your vehicle rental bookings',
        ),
      ),
      (
        key: const Key('home_shortcut_activity_bookings'),
        icon: Icons.terrain_outlined,
        label: 'Activity Bookings',
        onTap: () => _openProtectedRoute(
          '/activity/bookings',
          'view your activity bookings',
        ),
      ),
      (
        key: const Key('home_shortcut_eco_bookings'),
        icon: Icons.eco_outlined,
        label: 'Eco Bookings',
        onTap: () => _openProtectedRoute(
          '/eco/bookings',
          'view your eco-tourism bookings',
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Explore & Bookings',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryNavy,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final item = items[idx];
              return InkWell(
                key: item.key,
                onTap: item.onTap,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 112,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primarySubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.primaryNavy.withAlpha(35),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(item.icon, size: 22, color: AppTheme.primaryNavy),
                      const SizedBox(height: 6),
                      Text(
                        item.label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryNavy,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _onProfileTap() {
    Navigator.pushNamed(context, '/profile');
  }

  void _onBottomNavSelected(int index) {
    if (index == 0) {
      // Already on Home
      return;
    } else if (index == 1) {
      // Explore -> Navigate to Artisan Discovery
      Navigator.pushNamed(context, '/artisan');
    } else if (index == 2) {
      // AI Planner
      Navigator.pushNamed(context, '/ai-planner');
    } else if (index == 3) {
      // Community -> Navigate to Community Feed
      Navigator.pushNamed(context, '/community');
    } else if (index == 4) {
      // Profile
      _onProfileTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.accentOrange),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // A. Fixed White Header (Dark navy CeylonGo, Notification & Profile)
                  HomeHeader(
                    animation: _entranceController,
                    user: _user,
                    onNotificationTap: _onNotificationTap,
                    onProfileTap: _onProfileTap,
                  ),

                  // B. Fixed Rounded Search Bar ("Start your search")
                  HomeSearchBar(
                    animation: _entranceController,
                    onSearch: (query) {
                      Navigator.pushNamed(context, '/artisan');
                    },
                  ),

                  const SizedBox(height: 8),

                  // C. Horizontally Scrollable Category Filter Row
                  HomeCategoryFilters(
                    animation: _entranceController,
                    selectedCategoryId: _selectedCategoryId,
                    onCategorySelected: (category) {
                      if (category.id == 'all') {
                        setState(() {
                          _selectedCategoryId = 'all';
                        });
                        return;
                      }
                      Navigator.pushNamed(
                        context,
                        '/category/${category.id}',
                      );
                    },
                  ),

                  const SizedBox(height: 6),

                  // D-G. Scrollable Home Content
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // D. Popular Destinations (Jaffna, Ella, Kandy)
                          HomePopularDestinations(
                            animation: _entranceController,
                          ),

                          const SizedBox(height: 14),

                          // E. Featured Homestays
                          HomeFeaturedHomestays(
                            animation: _entranceController,
                            onViewAllTap: () => Navigator.pushNamed(
                              context,
                              '/category/homestays',
                            ),
                          ),

                          if (_selectedCategoryId == 'all') ...[
                            const SizedBox(height: 14),
                            const HomeCategoryShowcase(),
                            const SizedBox(height: 14),
                            HomeRecommendedForYouCard(
                              onExploreTap: () => Navigator.pushNamed(
                                context,
                                '/recommendations',
                              ),
                            ),
                            const SizedBox(height: 14),
                            _buildTravelerShortcuts(context),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
        // H. Floating Bottom Navigation Bar
        bottomNavigationBar: widget.showBottomNav
            ? HomeBottomNavigationBar(
                currentIndex: 0,
                onTabSelected: _onBottomNavSelected,
              )
            : null,
      ),
    );
  }
}
