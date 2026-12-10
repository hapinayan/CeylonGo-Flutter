import '../../../core/widgets/ceylongo_network_image.dart';

import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/artisan_listing_model.dart';
import '../models/artisan_promotion_model.dart';
import '../models/artisan_reservation_model.dart';
import '../models/artisan_review_model.dart';
import '../models/artisan_wishlist_model.dart';
import '../models/showcase_item_model.dart';
import '../services/artisan_demo_service.dart';
import '../services/artisan_launcher_service.dart';
import '../services/artisan_service.dart';
import '../utils/artisan_opening_hours.dart';
import '../widgets/artisan_gallery_viewer.dart';
import '../widgets/artisan_product_card.dart';
import '../widgets/featured_badge.dart';
import '../widgets/promotion_banner_card.dart';
import '../widgets/review_breakdown_widget.dart';
import '../widgets/star_rating_bar.dart';
import '../widgets/verification_badge.dart';
import 'artisan_product_detail_screen.dart';

class ArtisanBusinessDetailScreen extends StatefulWidget {
  final int listingId;
  final ArtisanService? artisanService;
  final SecureStorageService? storageService;
  final DateTime Function()? now;

  const ArtisanBusinessDetailScreen({
    super.key,
    required this.listingId,
    this.artisanService,
    this.storageService,
    this.now,
  });

  @override
  State<ArtisanBusinessDetailScreen> createState() =>
      _ArtisanBusinessDetailScreenState();
}

class _ArtisanBusinessDetailScreenState
    extends State<ArtisanBusinessDetailScreen> {
  late final ArtisanService _artisanService;
  late final SecureStorageService _storageService;

  ArtisanListingResponse? _listing;
  List<ArtisanBusinessHourModel> _publishedBusinessHours = [];
  List<ShowcaseItemSummary> _products = [];
  bool _isSavedToWishlist = false;
  List<ArtisanPromotionModel> _promotions = [];
  ArtisanReviewSummaryModel? _reviewSummary;
  List<ArtisanReviewModel> _reviews = [];
  List<ArtisanSlotModel> _availableSlots = [];
  String? _selectedSlotDate;
  int? _selectedSlotId;
  int _visitorCount = 1;
  bool _isBookingAppointment = false;
  String? _appointmentConfirmationMsg;
  int? _currentUserId;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _artisanService =
        widget.artisanService ??
        (ArtisanDemoService.isDemoMode
            ? ArtisanDemoService.instance
            : ArtisanService());
    _storageService = widget.storageService ?? SecureStorageService();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = await _storageService.getUser();
      _currentUserId = user != null ? int.tryParse(user.id) : null;

      final isDemo = ArtisanDemoService.isDemoMode;
      final futures = await Future.wait([
        _artisanService.getListingDetails(widget.listingId),
        _artisanService
            .getListingShowcaseItems(widget.listingId, pageSize: 20)
            .catchError(
              (_) => const ShowcaseItemPagination(
                items: [],
                total: 0,
                page: 1,
                pageSize: 20,
                totalPages: 0,
              ),
            ),
        _artisanService
            .checkWishlistStatus(widget.listingId)
            .catchError(
              (_) =>
                  const ArtisanWishlistCheckModel(listingId: 0, isSaved: false),
            ),
        if (isDemo) ...[
          _artisanService
              .getActivePromotions(listingId: widget.listingId)
              .catchError(
                (_) => const ArtisanPromotionPaginationModel(
                  items: [],
                  total: 0,
                  page: 1,
                  pageSize: 10,
                  totalPages: 0,
                ),
              ),
        ],
          _artisanService
              .getListingReviewSummary(widget.listingId)
              .catchError(
                (_) => ArtisanReviewSummaryModel(
                  listingId: widget.listingId,
                  listingTitle: '',
                  averageRating: 0.0,
                  totalReviews: 0,
                  ratingBreakdown: {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0},
                  verifiedReviewsCount: 0,
                ),
              ),
          _artisanService
              .getListingReviews(widget.listingId, pageSize: 10)
              .catchError(
                (_) => const ArtisanReviewPaginationModel(
                  items: [],
                  total: 0,
                  page: 1,
                  pageSize: 10,
                  totalPages: 0,
                  averageRating: 0.0,
                  totalReviews: 0,
                ),
              ),
        if (!isDemo)
          _artisanService
              .getAvailableSlots(widget.listingId)
              .catchError((_) => <ArtisanSlotModel>[]),
      ]);

      if (mounted) {
        final listing = futures[0] as ArtisanListingResponse;
        setState(() {
          _listing = listing;
          _publishedBusinessHours = [];
          final prodPagination = futures[1] as ShowcaseItemPagination;
          _products = prodPagination.items;
          final wishlistCheck = futures[2] as ArtisanWishlistCheckModel;
          _isSavedToWishlist = wishlistCheck.isSaved;
          if (isDemo && futures.length >= 6) {
            final promoPagination =
                futures[3] as ArtisanPromotionPaginationModel;
            _promotions = promoPagination.items;
            _reviewSummary = futures[4] as ArtisanReviewSummaryModel;
            final reviewPagination = futures[5] as ArtisanReviewPaginationModel;
            _reviews = reviewPagination.items;
            _availableSlots = [];
          } else {
            _promotions = [];
            _reviewSummary = futures.length > 3 ? futures[3] as ArtisanReviewSummaryModel : null;
            _reviews = futures.length > 4 ? (futures[4] as ArtisanReviewPaginationModel).items : [];
            _availableSlots = futures.length > 5 ? futures[5] as List<ArtisanSlotModel> : [];
            if (_availableSlots.isNotEmpty) {
              _selectedSlotDate = _availableSlots.first.slotDate;
              _selectedSlotId = _availableSlots.first.id;
            }
          }
          _isLoading = false;
        });
        if (!isDemo) _loadPublishedBusinessHours(listing);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadPublishedBusinessHours(
    ArtisanListingResponse listing,
  ) async {
    try {
      final hours = await _artisanService.getListingBusinessHours(listing.id);
      if (mounted && identical(_listing, listing) && hours.isNotEmpty) {
        setState(() => _publishedBusinessHours = hours);
      }
    } catch (_) {
      // Keep the schedule already supplied by the listing detail.
    }
  }

  Future<void> _toggleWishlist() async {
    final hasToken = await _storageService.hasToken();
    if (!hasToken) {
      if (!mounted) return;
      _showLoginRequiredDialog('save workshops to your wishlist');
      return;
    }

    final currentlySaved = _isSavedToWishlist;
    setState(() {
      _isSavedToWishlist = !currentlySaved;
    });

    try {
      if (currentlySaved) {
        await _artisanService.removeFromWishlist(widget.listingId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Removed workshop from wishlist.'),
              backgroundColor: AppTheme.primaryNavy,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        await _artisanService.addToWishlist(widget.listingId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Saved workshop to your wishlist!'),
              backgroundColor: AppTheme.successGreen,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSavedToWishlist = currentlySaved;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiError ? e.message : 'Wishlist update failed.',
            ),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    }
  }

  void _showLoginRequiredDialog(String actionDescription) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Login Required',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryNavy,
          ),
        ),
        content: Text(
          'Please sign in to your CeylonGo traveler account to $actionDescription.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pushNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentOrange,
              foregroundColor: AppTheme.backgroundWhite,
            ),
            child: const Text('Sign In'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleWriteReview() async {
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: 'submit a review for this workshop',
      storageService: _storageService,
    );
    if (!authed || !mounted) return;

    try {
      final completedReservations = await _artisanService.getMyReservations(
        status: 'completed',
      );
      final eligible = completedReservations
          .where((r) => r.artisanListingId == widget.listingId)
          .toList();

      if (eligible.isEmpty) {
        if (!mounted) return;
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppTheme.backgroundWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: AppTheme.accentOrange,
                ),
                SizedBox(width: 8),
                Text(
                  'Verified Review Policy',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            content: const Text(
              'Reviews require a completed in-store reservation pickup. Once you collect your reserved handcrafted item from this workshop, you can share your verified review here.',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Understood'),
              ),
            ],
          ),
        );
        return;
      }

      if (mounted) {
        _openReviewSubmissionModal(eligible.first);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is ApiError
                  ? e.message
                  : 'Unable to verify review eligibility.',
            ),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    }
  }

  void _openReviewSubmissionModal(ArtisanReservationModel reservation) {
    double selectedRating = 5.0;
    final titleController = TextEditingController();
    final commentController = TextEditingController();
    bool isSubmitting = false;
    String? modalError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Write a Review',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Verified in-store pickup booking #${reservation.id}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: Column(
                        children: [
                          StarRatingBar(
                            rating: selectedRating,
                            size: 32,
                            isInteractive: true,
                            onRatingChanged: (val) {
                              setModalState(() {
                                selectedRating = val;
                              });
                            },
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${selectedRating.toStringAsFixed(1)} Stars',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: titleController,
                      maxLength: 150,
                      decoration: const InputDecoration(
                        labelText: 'Headline (Optional)',
                        hintText:
                            'e.g. Masterful woodcarving and hospitable family',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        labelText: 'Detailed Feedback (Optional)',
                        hintText: 'Share your experience at the workshop...',
                      ),
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        modalError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.errorRed,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                setModalState(() {
                                  isSubmitting = true;
                                  modalError = null;
                                });

                                try {
                                  final payload = ArtisanReviewCreatePayload(
                                    reservationId: reservation.id,
                                    rating: selectedRating,
                                    title: titleController.text.trim().isEmpty
                                        ? null
                                        : titleController.text.trim(),
                                    comment:
                                        commentController.text.trim().isEmpty
                                        ? null
                                        : commentController.text.trim(),
                                  );

                                  await _artisanService.createReview(
                                    widget.listingId,
                                    payload,
                                  );

                                  if (context.mounted) {
                                    Navigator.pop(ctx);
                                    _loadDetails();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Your verified review has been published.',
                                        ),
                                        backgroundColor: AppTheme.successGreen,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setModalState(() {
                                    modalError = e is ApiError
                                        ? e.message
                                        : e.toString();
                                    isSubmitting = false;
                                  });
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentOrange,
                          foregroundColor: Colors.white,
                        ),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Submit Review',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundLight,
        appBar: AppBar(title: const Text('Artisan Workshop')),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.accentOrange),
        ),
      );
    }

    if (_errorMessage != null || _listing == null) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundLight,
        appBar: AppBar(title: const Text('Artisan Workshop')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: AppTheme.errorRed,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Failed to Load Details',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _errorMessage ?? 'Listing not found.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _loadDetails,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryNavy,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final listing = _listing!;
    final officialCover = listing.fullCoverImageUrl;
    final coverUrl = officialCover.isNotEmpty
        ? officialCover
        : listing.images
            .map((image) => image.fullImageUrl)
            .firstWhere((url) => url.isNotEmpty, orElse: () => '');
    final phone = listing.phone?.trim();
    final whatsappNumber = listing.whatsappNumber?.trim();
    final whatsappLink =
        ArtisanLauncherService.normalizeWebsiteUrl(listing.whatsappLink) ??
        ArtisanLauncherService.buildWhatsAppUrl(whatsappNumber);
    final email = listing.email?.trim();
    final websiteUrl = ArtisanLauncherService.normalizeWebsiteUrl(
      listing.websiteUrl,
    );
    final hasPhone = phone != null && phone.isNotEmpty;
    final hasWhatsApp = whatsappLink != null;
    final hasEmail = email != null && email.isNotEmpty;
    final hasWebsite = websiteUrl != null;
    final hasContactDetails = hasPhone || hasWhatsApp || hasEmail || hasWebsite;
    final socialLinks = <String, String>{};
    for (final entry in listing.socialLinks.entries) {
      final url = ArtisanLauncherService.normalizeWebsiteUrl(entry.value);
      if (url != null) socialLinks[entry.key] = url;
    }
    final storyFields = {
      'Description': listing.description?.trim(),
      'Business Background': listing.businessBackground?.trim(),
      'Artisan Information': listing.artisanInformation?.trim(),
    };
    final businessHours = _publishedBusinessHours.isEmpty
        ? listing.businessHours
        : _publishedBusinessHours;
    final groupedHours = groupArtisanOpeningHours(businessHours);
    final openStatus = evaluateArtisanOpenStatus(
      businessHours,
      (widget.now ?? DateTime.now)(),
    );
    final openingHoursText = listing.openingHours?.trim();
    final galleryImages = [
      if (coverUrl.isNotEmpty &&
          !listing.images.any((image) => image.fullImageUrl == coverUrl))
        ArtisanGalleryImage(url: coverUrl, caption: listing.title),
      for (final image in listing.images)
        ArtisanGalleryImage(url: image.fullImageUrl, caption: image.caption),
    ];
    final coverGalleryIndex = galleryImages.indexWhere(
      (image) => image.url == coverUrl,
    );

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: CustomScrollView(
        slivers: [
          // 1. Workshop Cover Image
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: AppTheme.primaryNavy,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                key: const Key('wishlist_toggle_btn'),
                icon: Icon(
                  _isSavedToWishlist ? Icons.favorite : Icons.favorite_border,
                  color: _isSavedToWishlist ? AppTheme.errorRed : Colors.white,
                ),
                tooltip: _isSavedToWishlist
                    ? 'Remove from Wishlist'
                    : 'Add to Wishlist',
                onPressed: _toggleWishlist,
              ),
              IconButton(
                icon: const Icon(Icons.share, color: Colors.white),
                tooltip: 'Share',
                onPressed: () {
                  final shareUrl = ArtisanLauncherService.buildPublicShareUrl(
                    'business',
                    listing.id,
                  );
                  ArtisanLauncherService.showShareModal(
                    context,
                    title: listing.title,
                    shareUrl: shareUrl,
                  );
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: GestureDetector(
                key: const Key('artisan_cover_image_tap'),
                behavior: HitTestBehavior.opaque,
                onTap: galleryImages.isEmpty
                    ? null
                    : () => ArtisanGalleryViewer.open(
                        context,
                        images: galleryImages,
                        initialIndex: coverGalleryIndex >= 0
                            ? coverGalleryIndex
                            : 0,
                        title: listing.title,
                      ),
                child: CeylonGoNetworkImage(
                  imageUrl: coverUrl,
                  fit: BoxFit.cover,
                  fallbackIcon: Icons.image_outlined,
                  accentColor: AppTheme.primaryNavy,
                  fallbackLabel: 'No image available',
                ),
              ),
            ),
          ),

          // Body Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 2. Artisan Name & Provider Context
                  Text(
                    listing.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                      height: 1.2,
                    ),
                  ),
                  if (listing.providerBusinessName != null &&
                      listing.providerBusinessName!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Operated by ${listing.providerBusinessName}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),

                  // 3. Category and Verification Information
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primarySubtle,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          listing.craftCategory,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                      if (listing.isVerified)
                        VerificationBadge(isVerified: listing.isVerified),
                      if (listing.isFeatured) const FeaturedBadge(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F1FF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          listing.visitMode == 'appointment'
                              ? 'Appointment Based'
                              : listing.visitMode == 'both'
                                  ? 'Appointment & Walk-in'
                                  : 'Walk-in Available',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                      if (listing.businessType case final type?
                          when type.trim().isNotEmpty)
                        Text(type),
                      if (listing.averageRating case final rating?
                          when listing.totalReviews > 0)
                        Text('★ ${rating.toStringAsFixed(1)} (${listing.totalReviews})'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildVisitAndAppointmentSection(listing),
                  const SizedBox(height: 16),

                  // 4. Contact Information
                  if (email == 'demo.artisan.${listing.id}@example.com')
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Academic demonstration contact and hours',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  _buildContactSection(
                    listing: listing,
                    phone: hasPhone ? phone : null,
                    whatsappNumber:
                        (whatsappNumber != null && whatsappNumber.isNotEmpty)
                        ? whatsappNumber
                        : null,
                    whatsappLink:
                        (whatsappLink != null && whatsappLink.isNotEmpty)
                        ? whatsappLink
                        : null,
                    email: hasEmail ? email : null,
                    websiteUrl: websiteUrl,
                    hasContactDetails: hasContactDetails,
                    socialLinks: socialLinks,
                  ),
                  const SizedBox(height: 14),

                  // 5. Opening Hours
                  _buildOpeningHoursSection(
                    groupedHours: groupedHours,
                    openStatus: openStatus,
                    openingHoursText:
                        (openingHoursText != null &&
                            openingHoursText.isNotEmpty)
                        ? openingHoursText
                        : null,
                  ),
                  const SizedBox(height: 14),

                  // 6. Workshop Location and Directions
                  _buildLocationSection(listing),
                  const SizedBox(height: 16),

                  // 7. Artisan Story & Craftsmanship
                  if (storyFields.values.any((value) => value?.isNotEmpty == true)) ...[
                    const Text(
                      'Artisan Story & Craftsmanship',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final field in storyFields.entries)
                      if (field.value case final value? when value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (field.key != 'Description')
                                Text(field.key, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(
                                value,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.textSecondary,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 16),
                  ],

                  // Active Promotions Section (Demo only)
                  if (_promotions.isNotEmpty) ...[
                    const Text(
                      'Special Offers & Discounts',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._promotions.map(
                      (p) => PromotionBannerCard(promotion: p),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 8. Workshop Gallery
                  if (listing.images.isNotEmpty) ...[
                    const Text(
                      'Workshop Gallery',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 110,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: galleryImages.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final img = galleryImages[index];
                          return GestureDetector(
                            key: Key('artisan_gallery_item_$index'),
                            onTap: () => ArtisanGalleryViewer.open(
                              context,
                              images: galleryImages,
                              initialIndex: index,
                              title: listing.title,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 140,
                                child: CeylonGoNetworkImage(
                                  imageUrl: img.url,
                                  fallbackIcon: Icons.image,
                                  accentColor: AppTheme.primaryNavy,
                                  fallbackLabel: 'No image available',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  if (_products.isNotEmpty) ...[
                    Text(
                      'Products & Experiences (${_products.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),

          // Products Grid
          if (_products.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.72,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final prod = _products[index];
                  return ArtisanProductCard(
                    product: prod,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ArtisanProductDetailScreen(
                            productId: prod.id,
                            artisanService: _artisanService,
                          ),
                        ),
                      );
                    },
                  );
                }, childCount: _products.length),
              ),
            ),

          // Reviews & Ratings Section (Demo preview only; excluded from Academic MVP)
          if (ArtisanDemoService.isDemoMode)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Divider(height: 32, color: AppTheme.borderSlate),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Traveler Reviews & Ratings',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                        ElevatedButton.icon(
                          key: const Key('write_review_btn'),
                          onPressed: _handleWriteReview,
                          icon: const Icon(
                            Icons.rate_review_outlined,
                            size: 16,
                          ),
                          label: const Text('Write Review'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentOrange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Aggregated Review Metrics
                    if (_reviewSummary != null)
                      ReviewBreakdownWidget(summary: _reviewSummary!),

                    const SizedBox(height: 16),

                    // Reviews List
                    if (_reviews.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundWhite,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderSlate),
                        ),
                        child: const Center(
                          child: Text(
                            'No traveler reviews submitted yet. Complete an in-store pickup to be the first to review!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ),
                      )
                    else
                      ..._reviews.map((r) => _buildReviewCard(r)),
                  ],
                ),
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  Widget _buildContactSection({
    required ArtisanListingResponse listing,
    required String? phone,
    required String? whatsappNumber,
    required String? whatsappLink,
    required String? email,
    required String? websiteUrl,
    required bool hasContactDetails,
    required Map<String, String> socialLinks,
  }) {
    final hasWhatsApp = whatsappLink != null;

    return Card(
      key: const Key('artisan_contact_section'),
      elevation: 0,
      color: AppTheme.backgroundWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.borderSlate),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.contact_phone_outlined,
                  size: 18,
                  color: AppTheme.accentOrange,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Contact Information',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                ),
                if (hasContactDetails) ...[
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    key: const Key('artisan_contact_seller_btn'),
                    onPressed: () {
                      ArtisanLauncherService.showContactModal(
                        context,
                        title: listing.title,
                        phone: phone,
                        whatsappNumber: whatsappNumber,
                        whatsappLink: whatsappLink,
                        email: email,
                        websiteUrl: websiteUrl,
                      );
                    },
                    icon: const Icon(Icons.contact_phone, size: 14),
                    label: const Text('Contact Seller'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentOrange,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            if (!hasContactDetails && socialLinks.isEmpty)
              const Text(
                'Contact details unavailable',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              )
            else ...[
              if (phone != null)
                _buildContactRow(
                  key: const Key('artisan_contact_phone_row'),
                  icon: Icons.phone_outlined,
                  value: phone,
                  copyLabel: 'Phone number',
                  onTap: () =>
                      ArtisanLauncherService.launchPhoneCall(context, phone),
                ),
              if (whatsappNumber != null && whatsappNumber != phone)
                _buildContactRow(
                  key: const Key('artisan_contact_whatsapp_row'),
                  icon: Icons.chat_outlined,
                  value: whatsappNumber,
                  copyLabel: 'WhatsApp number',
                  onTap: () => ArtisanLauncherService.launchWhatsApp(
                    context,
                    phone: whatsappNumber,
                    whatsappLink: whatsappLink,
                  ),
                ),
              if (email != null)
                _buildContactRow(
                  key: const Key('artisan_contact_email_row'),
                  icon: Icons.email_outlined,
                  value: email,
                  copyLabel: 'Email address',
                  onTap: () => ArtisanLauncherService.launchEmail(
                    context,
                    email,
                    subject: 'Inquiry: ${listing.title}',
                  ),
                ),
              if (websiteUrl != null)
                _buildContactRow(
                  key: const Key('artisan_contact_website_row'),
                  icon: Icons.language,
                  value: websiteUrl,
                  copyLabel: 'Website link',
                  onTap: () =>
                      ArtisanLauncherService.launchWebsite(context, websiteUrl),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (phone != null)
                    OutlinedButton.icon(
                      key: const Key('artisan_call_action'),
                      onPressed: () =>
                          ArtisanLauncherService.launchPhoneCall(context, phone),
                      icon: const Icon(Icons.call, size: 15),
                      label: const Text('Call'),
                      style: _compactContactActionStyle(),
                    ),
                  if (hasWhatsApp)
                    OutlinedButton.icon(
                      key: const Key('artisan_whatsapp_action'),
                      onPressed: () => ArtisanLauncherService.launchWhatsApp(
                        context,
                        phone: whatsappNumber,
                        whatsappLink: whatsappLink,
                      ),
                      icon: const Icon(Icons.chat, size: 15),
                      label: const Text('WhatsApp'),
                      style: _compactContactActionStyle(
                        foreground: const Color(0xFF15803D),
                        border: const Color(0xFF86EFAC),
                      ),
                    ),
                  if (email != null)
                    OutlinedButton.icon(
                      key: const Key('artisan_email_action'),
                      onPressed: () => ArtisanLauncherService.launchEmail(
                        context,
                        email,
                        subject: 'Inquiry: ${listing.title}',
                      ),
                      icon: const Icon(Icons.email, size: 15),
                      label: const Text('Email'),
                      style: _compactContactActionStyle(),
                    ),
                  if (websiteUrl != null)
                    OutlinedButton.icon(
                      key: const Key('artisan_website_action'),
                      onPressed: () => ArtisanLauncherService.launchWebsite(
                        context,
                        websiteUrl,
                      ),
                      icon: const Icon(Icons.open_in_new, size: 15),
                      label: const Text('Website'),
                      style: _compactContactActionStyle(),
                    ),
                ],
              ),
            ],
            for (final entry in socialLinks.entries)
              _buildContactRow(
                key: Key('artisan_social_${entry.key}'),
                icon: Icons.link,
                value: entry.key[0].toUpperCase() + entry.key.substring(1),
                copyValue: entry.value,
                copyLabel: 'Social link',
                onTap: () => ArtisanLauncherService.launchWebsite(context, entry.value),
              ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _compactContactActionStyle({
    Color foreground = AppTheme.primaryNavy,
    Color border = AppTheme.borderSlate,
  }) {
    return OutlinedButton.styleFrom(
      foregroundColor: foreground,
      side: BorderSide(color: border),
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: Size.zero,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    );
  }

  Widget _buildContactRow({
    Key? key,
    required IconData icon,
    required String value,
    String? copyValue,
    required String copyLabel,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(6),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: AppTheme.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.primaryNavy,
                          decoration: TextDecoration.underline,
                          decorationColor: AppTheme.borderSlate,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 16, color: AppTheme.textMuted),
            tooltip: 'Copy $copyLabel',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => ArtisanLauncherService.copyToClipboard(
              context,
              copyValue ?? value,
              copyLabel,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationSection(ArtisanListingResponse listing) {
    final hasValidCoords = ArtisanLauncherService.hasValidCoordinates(
      listing.latitude,
      listing.longitude,
    );
    final formattedAddress = ArtisanLauncherService.formatWorkshopAddress(
      address: listing.address,
      city: listing.city,
      district: listing.district,
    );

    void openDirections() {
      ArtisanLauncherService.launchDirections(
        context,
        title: listing.title,
        latitude: listing.latitude,
        longitude: listing.longitude,
        address: listing.address,
        city: listing.city,
        district: listing.district,
      );
    }

    return Card(
      key: const Key('artisan_location_section'),
      elevation: 0,
      color: AppTheme.backgroundWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.borderSlate),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.location_on, size: 18, color: AppTheme.accentOrange),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Workshop Location',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            InkWell(
              key: const Key('artisan_location_tap_area'),
              borderRadius: BorderRadius.circular(8),
              onTap: openDirections,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (listing.address != null && listing.address!.isNotEmpty)
                      Text(
                        listing.address!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    Text(
                      '${listing.city}, ${listing.district} District, Sri Lanka',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (hasValidCoords) ...[
                      const SizedBox(height: 4),
                      Text(
                        'GPS: ${listing.latitude!.toStringAsFixed(4)}, ${listing.longitude!.toStringAsFixed(4)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (hasValidCoords) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  key: const Key('artisan_directions_btn'),
                  onPressed: openDirections,
                  icon: const Icon(Icons.directions, size: 18),
                  label: const Text('Get Directions'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryNavy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (formattedAddress.isNotEmpty)
                  OutlinedButton.icon(
                    key: const Key('artisan_copy_address_btn'),
                    onPressed: () => ArtisanLauncherService.copyToClipboard(
                      context,
                      formattedAddress,
                      'Workshop address',
                    ),
                    icon: const Icon(Icons.copy, size: 14),
                    label: const Text('Copy Address'),
                    style: _compactContactActionStyle(),
                  ),
                if (hasValidCoords)
                  OutlinedButton.icon(
                    key: const Key('artisan_copy_coords_btn'),
                    onPressed: () => ArtisanLauncherService.copyToClipboard(
                      context,
                      ArtisanLauncherService.formatCoordinates(
                        listing.latitude!,
                        listing.longitude!,
                      ),
                      'Coordinates',
                    ),
                    icon: const Icon(Icons.my_location, size: 14),
                    label: const Text('Copy Coordinates'),
                    style: _compactContactActionStyle(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOpeningHoursSection({
    required List<GroupedOpeningHoursRow> groupedHours,
    required ArtisanOpenStatus? openStatus,
    required String? openingHoursText,
  }) {
    return Card(
      key: const Key('artisan_opening_hours_section'),
      elevation: 0,
      color: AppTheme.backgroundWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.borderSlate),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.access_time,
                  size: 18,
                  color: AppTheme.accentOrange,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Opening Hours',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                ),
                if (openStatus != null)
                  Container(
                    key: const Key('artisan_open_status_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: openStatus.isOpen
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      openStatus.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: openStatus.isOpen
                            ? const Color(0xFF15803D)
                            : AppTheme.errorRed,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (openingHoursText != null)
              Text(
                openingHoursText,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textPrimary,
                ),
              ),
            if (groupedHours.isNotEmpty) ...[
              if (openingHoursText != null) const SizedBox(height: 6),
              ...groupedHours.map(
                (row) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Text(
                          row.dayLabel,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 6,
                        child: Text(
                          row.hoursLabel,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: row.isClosed
                                ? AppTheme.errorRed
                                : AppTheme.successGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else if (openingHoursText == null)
              const Text(
                'Opening hours not provided',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCard(ArtisanReviewModel r) {
    final dateStr =
        '${r.createdAt.year}-${r.createdAt.month.toString().padLeft(2, '0')}-${r.createdAt.day.toString().padLeft(2, '0')}';
    final isAuthor = _currentUserId != null && _currentUserId == r.userId;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSlate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: AppTheme.primarySubtle,
                    child: Text(
                      (r.userName != null && r.userName!.isNotEmpty)
                          ? r.userName![0].toUpperCase()
                          : 'T',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    r.userName ?? 'Verified Traveler',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryNavy,
                    ),
                  ),
                  if (r.isVerifiedBooking) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.verified,
                      size: 14,
                      color: AppTheme.successGreen,
                    ),
                  ],
                ],
              ),
              Text(
                dateStr,
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          StarRatingBar(rating: r.rating, size: 14),
          if (r.title != null && r.title!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              r.title!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryNavy,
              ),
            ),
          ],
          if (r.comment != null && r.comment!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              r.comment!,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          if (isAuthor) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _handleDeleteReview(r.id),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 14,
                    color: AppTheme.errorRed,
                  ),
                  label: const Text(
                    'Delete',
                    style: TextStyle(fontSize: 11, color: AppTheme.errorRed),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleDeleteReview(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Review',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to permanently delete this review?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await _artisanService.deleteReview(id);
        _loadDetails();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Review deleted successfully.'),
              backgroundColor: AppTheme.primaryNavy,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                e is ApiError ? e.message : 'Failed to delete review.',
              ),
              backgroundColor: AppTheme.errorRed,
            ),
          );
        }
      }
    }
  }
  Widget _buildVisitAndAppointmentSection(ArtisanListingResponse listing) {
    final hoursText = (listing.openingDays != null &&
            listing.openingDays!.isNotEmpty &&
            listing.openingTime != null &&
            listing.closingTime != null)
        ? '${listing.openingDays!.join(', ')} · ${listing.openingTime} - ${listing.closingTime}'
        : (listing.openingHours != null && listing.openingHours!.trim().isNotEmpty)
            ? listing.openingHours!.trim()
            : 'Opening Hours Not Provided';

    final supportsAppointments =
        listing.visitMode == 'appointment' || listing.visitMode == 'both';
    final dates = _availableSlots.map((s) => s.slotDate).toSet().toList()..sort();
    final daySlots = _selectedSlotDate == null
        ? <ArtisanSlotModel>[]
        : _availableSlots.where((s) => s.slotDate == _selectedSlotDate && s.remainingVisitors > 0).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Opening Hours: $hoursText',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryNavy),
          ),
          if (listing.visitorInstructions != null && listing.visitorInstructions!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              listing.visitorInstructions!,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
          if (listing.visitMode == 'walk_in') ...[
            const SizedBox(height: 8),
            const Text(
              'Walk-ins Welcome · Visit directly during opening hours (No appointment needed).',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0066FF)),
            ),
          ],
          if (supportsAppointments) ...[
            const SizedBox(height: 10),
            const Text(
              'Book a Free Visit (LKR 0)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.primaryNavy),
            ),
            if (_appointmentConfirmationMsg != null) ...[
              const SizedBox(height: 6),
              Text(
                _appointmentConfirmationMsg!,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF065F46)),
              ),
            ],
            if (dates.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'No upcoming appointment slots available right now.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              )
            else ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedSlotDate,
                decoration: const InputDecoration(
                  labelText: 'Select Date',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: dates
                    .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                    .toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedSlotDate = val;
                    final first = _availableSlots.where((s) => s.slotDate == val).toList();
                    _selectedSlotId = first.isNotEmpty ? first.first.id : null;
                  });
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: daySlots.map((s) {
                  final selected = s.id == _selectedSlotId;
                  return ChoiceChip(
                    label: Text('${s.startTime}-${s.endTime} (${s.remainingVisitors} left)'),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedSlotId = s.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Visitors:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _visitorCount > 1 ? () => setState(() => _visitorCount--) : null,
                  ),
                  Text('$_visitorCount', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => setState(() => _visitorCount++),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: (_isBookingAppointment || _selectedSlotId == null)
                        ? null
                        : () => _bookFreeAppointment(listing.id),
                    child: Text(_isBookingAppointment ? 'Booking...' : 'Book a Visit'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _bookFreeAppointment(int listingId) async {
    final token = await _storageService.getToken();
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      final ok = await TravelerAuthGate.requireLogin(
        context,
        actionDescription: 'book a free artisan appointment',
        storageService: _storageService,
      );
      if (!ok) return;
    }
    if (_selectedSlotId == null) return;
    setState(() => _isBookingAppointment = true);
    try {
      final res = await _artisanService.bookAppointment(
        listingId: listingId,
        slotId: _selectedSlotId!,
        visitorCount: _visitorCount,
      );
      if (!mounted) return;
      setState(() {
        _isBookingAppointment = false;
        _appointmentConfirmationMsg =
            'Confirmed! Ref: ${res['booking_reference'] ?? res['id']} · Status: ${res['status']}';
      });
      final refreshed = await _artisanService.getAvailableSlots(listingId);
      if (mounted) {
        setState(() => _availableSlots = refreshed);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBookingAppointment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }
}
