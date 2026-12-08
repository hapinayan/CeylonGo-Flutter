/// CeylonGo API Configuration and Endpoints
/// Grounded in CeylonGo Academic MVP OpenAPI v1.1.0 (/api/v1)
class ApiConstants {
  static const bool academicMvp = bool.fromEnvironment(
    'ACADEMIC_MVP', defaultValue: true,
  );
  /// Base API URL configured via --dart-define=API_BASE_URL=...
  /// Defaults to http://10.0.2.2:8000 for Android emulator communicating with host PC backend.
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String defaultBaseUrl = 'http://10.0.2.2:8000';

  static String customBaseUrl = '';

  static String get baseUrl {
    if (customBaseUrl.isNotEmpty) {
      return customBaseUrl;
    }
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    return defaultBaseUrl;
  }

  static String get apiV1 => '$baseUrl/api/v1';

  /// Resolve relative backend paths (e.g. /api/v1/listings/1/photos/2) to full URLs.
  static String resolveMediaUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final uri = Uri.tryParse(path.trim());
    final base = Uri.tryParse(baseUrl);
    if (base == null || !base.hasAuthority || !const {'http', 'https'}.contains(base.scheme)) return '';
    if (uri == null) return '';
    final resolved = base.resolveUri(uri);
    if ((resolved.scheme != 'http' && resolved.scheme != 'https') ||
        resolved.host.isEmpty) {
      return '';
    }
    const localHosts = {'localhost', '127.0.0.1', '10.0.2.2', '::1'};
    if (localHosts.contains(resolved.host) && resolved.origin != base.origin) {
      return base.replace(
        path: resolved.path,
        query: resolved.hasQuery ? resolved.query : null,
        fragment: resolved.hasFragment ? resolved.fragment : null,
      ).toString();
    }
    return resolved.toString();
  }

  // Authentication & Traveler Account Endpoints
  static String get registerEndpoint => '$apiV1/auth/register';
  static String get verifyEmailEndpoint => '$apiV1/auth/verify-email';
  static String get resendEmailOtpEndpoint => '$apiV1/auth/resend-email-otp';
  static String get loginEndpoint => '$apiV1/auth/login';
  static String get logoutEndpoint => '$apiV1/auth/logout';
  static String get meEndpoint => '$apiV1/auth/me';
  static String get avatarEndpoint => '$apiV1/auth/me/avatar';
  static String get changePasswordEndpoint => '$apiV1/auth/change-password';
  static String get checkEmailEndpoint => '$apiV1/auth/check-email';
  static String get forgotPasswordEndpoint => '$apiV1/auth/forgot-password';
  static String get verifyResetTokenEndpoint =>
      '$apiV1/auth/verify-reset-token';
  static String get resetPasswordEndpoint => '$apiV1/auth/reset-password';

  static String userAvatarEndpoint(int userId) => '$apiV1/users/$userId/avatar';
  static String get travelerPreferencesEndpoint =>
      '$apiV1/traveler/preferences';
  static String get travelerNotificationSettingsEndpoint =>
      '$apiV1/traveler/settings/notifications';
  static String get notificationsEndpoint => '$apiV1/notifications';
  static String get notificationsUnreadCountEndpoint =>
      '$apiV1/notifications/unread-count';
  static String get notificationsReadAllEndpoint =>
      '$apiV1/notifications/read-all';
  static String notificationReadEndpoint(int id) =>
      '$apiV1/notifications/$id/read';

  // Discovery Endpoints
  static String get homestaysWishlistEndpoint => '$apiV1/homestays/wishlist';
  static String get activitiesEndpoint => '$apiV1/activities';
  static String get activitiesWishlistEndpoint => '$apiV1/activities/wishlist';
  static String get tourGuidesCategoriesEndpoint =>
      '$apiV1/tour-guides/categories';
  static String get tourGuidesWishlistEndpoint => '$apiV1/tour-guides/wishlist';
  static String get rentalCategoriesEndpoint =>
      '$apiV1/rental-vehicles/categories';
  static String get rentalValidateDatesEndpoint =>
      '$apiV1/rental-bookings/validate-dates';
  static String get rentalWishlistEndpoint => '$apiV1/rental-wishlist';

  // Bookings & Payments Endpoints
  static String get simulatedPaymentEndpoint => '$apiV1/payments/simulate';
  static String get atLocationPaymentEndpoint => '$apiV1/payments/at-location';

  // Community Endpoints
  static String get myCommunityPostsEndpoint => '$apiV1/community/posts/me';
  static String get savedCommunityPostsEndpoint => '$apiV1/community/saved';
  static String get communityReportsEndpoint => '$apiV1/community/reports';

  // AI Planner Endpoints
  static String get aiPlannerConversationsEndpoint =>
      '$apiV1/ai/planner/conversations';
  static String get aiPlannerTripsEndpoint => '$apiV1/ai/planner/trips';
  static String get aiPlannerBookingQuotesEndpoint =>
      '$apiV1/ai/planner/booking-quotes';
  static String get aiPlannerBookingsConfirmEndpoint =>
      '$apiV1/ai/planner/bookings/confirm';
  static String get itineraryGenerateEndpoint => '$apiV1/itinerary/generate';

  // Provider Endpoints
  static String get providerOtpSendEndpoint => '$apiV1/providers/otp/send';
  static String get providerOtpVerifyEndpoint => '$apiV1/providers/otp/verify';
  static String get providerDraftEndpoint =>
      '$apiV1/providers/registration/draft';
  static String get providerChangePasswordEndpoint =>
      '$apiV1/providers/change-password';
  static String get providerIdentityUploadEndpoint => providerIdentityEndpoint;
  static String get providerPersonalEndpoint =>
      '$apiV1/providers/registration/personal';
  static String get providerBusinessEndpoint =>
      '$apiV1/providers/registration/business';
  static String get providerIdentityEndpoint =>
      '$apiV1/providers/registration/identity';
  static String get providerSubmitEndpoint =>
      '$apiV1/providers/registration/submit';
  static String get providerPasswordSetupEndpoint =>
      '$apiV1/providers/password/setup';
  static String get providerLoginEndpoint => '$apiV1/providers/login';
  static String get providerLogoutEndpoint => '$apiV1/providers/logout';
  static String get providerMeEndpoint => '$apiV1/providers/me';
  static String get providerDashboardEndpoint => '$apiV1/provider/dashboard';
  static String get providerNotificationsEndpoint =>
      '$apiV1/providers/me/notifications';
  static String providerNotificationReadEndpoint(int id) =>
      '$apiV1/providers/me/notifications/$id/read';
  static String get providerNotificationsReadAllEndpoint =>
      '$apiV1/providers/me/notifications/read-all';
  static String get providerRegisterEndpoint => '$apiV1/providers/register';
  static String get providerListingsEndpoint => '$apiV1/provider/listings';
  static String get providerBookingsEndpoint => '$apiV1/provider/bookings';
  static String providerBookingDetailEndpoint(int bookingId) =>
      '$apiV1/provider/bookings/$bookingId';
  static String providerBookingActionEndpoint(int bookingId) =>
      '$apiV1/provider/bookings/$bookingId/action';
  static String get providerActivitiesEndpoint => '$apiV1/provider/activities';
  static String providerActivityDetailEndpoint(int activityId) =>
      '$apiV1/provider/activities/$activityId';
  static String providerActivitySubmitEndpoint(int activityId) =>
      '$apiV1/provider/activities/$activityId/submit';
  static String get providerRentalsVehiclesEndpoint =>
      '$apiV1/provider/rentals/vehicles';
  static String providerRentalsVehicleDetailEndpoint(int vehicleId) =>
      '$apiV1/provider/rentals/vehicles/$vehicleId';
  static String providerRentalsVehicleImagesEndpoint(int vehicleId) =>
      '$apiV1/provider/rentals/vehicles/$vehicleId/images';
  static String providerRentalsVehicleImageDeleteEndpoint(
    int vehicleId,
    int imageId,
  ) => '$apiV1/provider/rentals/vehicles/$vehicleId/images/$imageId';
  static String get providerArtisanListingsEndpoint =>
      '$apiV1/artisan-listings/me/listings';
  static String get providerArtisanListingCreateEndpoint =>
      '$apiV1/artisan-listings';
  static String providerArtisanListingDetailEndpoint(int listingId) =>
      '$apiV1/artisan-listings/$listingId';
  static String providerArtisanListingImagesEndpoint(int listingId) =>
      '$apiV1/artisan-listings/$listingId/images';
  static String providerArtisanListingImageDeleteEndpoint(
    int listingId,
    int imageId,
  ) => '$apiV1/artisan-listings/$listingId/images/$imageId';
  static String get providerTourGuideMeEndpoint =>
      '$apiV1/provider/tour-guides';
  static String get providerTourGuideImagesEndpoint =>
      '$apiV1/provider/tour-guides/images';
  static String providerTourGuideImageDeleteEndpoint(int imageId) =>
      '$apiV1/provider/tour-guides/images/$imageId';
  static String get providerReviewsEndpoint => '$apiV1/providers/me/reviews';
  static String get providerReviewsSummaryEndpoint =>
      '$apiV1/providers/me/reviews/summary';
  static String get providerTourGuideAvailabilityEndpoint =>
      '$apiV1/provider/tour-guides/availability';
  static String providerTourGuideAvailabilitySlotEndpoint(int slotId) =>
      '$apiV1/provider/tour-guides/availability/$slotId';
  static String providerRentalsVehicleBlocksEndpoint(int vehicleId) =>
      '$apiV1/provider/rentals/vehicles/$vehicleId/blocks';
  static String providerRentalsVehicleBlockDeleteEndpoint(
    int vehicleId,
    int blockId,
  ) => '$apiV1/provider/rentals/vehicles/$vehicleId/blocks/$blockId';
  // Weather Endpoints (FastAPI /api/v1/weather)
  static String get weatherLocationsEndpoint => '$apiV1/weather/locations';
  static String get weatherCurrentEndpoint => '$apiV1/weather/current';
  static String get weatherForecastEndpoint => '$apiV1/weather/forecast';

  // Interactive Map Endpoints (FastAPI /api/v1/map)
  static String get mapMarkersEndpoint => '$apiV1/map/markers';

  // Travel Community Endpoints (FastAPI /api/v1/community)
  static String get communityFeedEndpoint => '$apiV1/community/feed';
  static String get communitySearchEndpoint => '$apiV1/community/search';
  static String get communityTrendingHashtagsEndpoint =>
      '$apiV1/community/hashtags/trending';
  static String get communitySavedEndpoint => '$apiV1/community/saved';
  static String communityPostLikeEndpoint(int postId) =>
      '$apiV1/community/posts/$postId/like';
  static String communityPostSaveEndpoint(int postId) =>
      '$apiV1/community/posts/$postId/save';
  static String communityPostCommentsEndpoint(int postId) =>
      '$apiV1/community/posts/$postId/comments';
  static String communityCommentEndpoint(int commentId) =>
      '$apiV1/community/comments/$commentId';
  static String communityProfileEndpoint(int userId) =>
      '$apiV1/community/profiles/$userId';
  static String communityProfileFollowEndpoint(int userId) =>
      '$apiV1/community/profiles/$userId/follow';
  static String get communityPostsEndpoint => '$apiV1/community/posts';
  static String communityPostEndpoint(int postId) =>
      '$apiV1/community/posts/$postId';
  static String communityPostMediaEndpoint(int postId) =>
      '$apiV1/community/posts/$postId/media';
  static String communityPostMediaItemEndpoint(int postId, int mediaId) =>
      '$apiV1/community/posts/$postId/media/$mediaId';

  // Homestay Discovery & Booking Endpoints (FastAPI /api/v1/homestays, /api/v1/bookings)
  static String get homestaysEndpoint => '$apiV1/homestays';
  static String homestayDetailEndpoint(int homestayId) =>
      '$apiV1/homestays/$homestayId';
  static String homestayContactEndpoint(int homestayId) =>
      '$apiV1/homestays/$homestayId/contact';
  static String homestayAvailabilityEndpoint(int homestayId) =>
      '$apiV1/homestays/$homestayId/availability';
  static String homestayPricePreviewEndpoint(int homestayId) =>
      '$apiV1/homestays/$homestayId/price-preview';
  static String get bookingsEndpoint => '$apiV1/bookings';
  static String get myBookingsEndpoint => '$apiV1/bookings/my';
  static String cancelBookingEndpoint(int bookingId) =>
      '$apiV1/bookings/$bookingId/cancel';

  // Tour Guide Discovery & Booking Endpoints (Read-Only FastAPI contracts)
  static String get tourGuidesEndpoint => '$apiV1/tour-guides';
  static String get tourGuideCategoriesEndpoint =>
      '$apiV1/tour-guides/categories';
  static String tourGuideDetailEndpoint(int guideId) =>
      '$apiV1/tour-guides/$guideId';
  static String tourGuideAvailabilityEndpoint(int guideId) =>
      '$apiV1/tour-guides/$guideId/availability';
  static String tourGuidePricePreviewEndpoint(int guideId) =>
      '$apiV1/tour-guides/$guideId/price-preview';
  static String tourGuideContactEndpoint(int guideId) =>
      '$apiV1/tour-guides/$guideId/contact';
  static String tourGuideBookingsEndpoint(int guideId) =>
      '$apiV1/tour-guides/$guideId/bookings';
  static String get myTourGuideBookingsEndpoint =>
      '$apiV1/tour-guide-bookings/me';
  static String tourGuideBookingDetailEndpoint(int bookingId) =>
      '$apiV1/tour-guide-bookings/$bookingId';
  static String cancelTourGuideBookingEndpoint(int bookingId) =>
      '$apiV1/tour-guide-bookings/$bookingId/cancel';

  // Vehicle Rental Discovery & Booking Endpoints (Read-Only FastAPI contracts)
  static String get rentalVehiclesEndpoint => '$apiV1/rental-vehicles';
  static String get rentalVehicleCategoriesEndpoint =>
      '$apiV1/rental-vehicles/categories';
  static String rentalVehicleDetailEndpoint(int vehicleId) =>
      '$apiV1/rental-vehicles/$vehicleId';
  static String rentalVehicleLocationsEndpoint(int vehicleId) =>
      '$apiV1/rental-vehicles/$vehicleId/locations';
  static String rentalVehicleAvailabilityEndpoint(int vehicleId) =>
      '$apiV1/rental-vehicles/$vehicleId/availability';
  static String rentalVehicleQuoteEndpoint(int vehicleId) =>
      '$apiV1/rental-vehicles/$vehicleId/calculate-quote';
  static String rentalVehicleProviderContactEndpoint(int vehicleId) =>
      '$apiV1/rental-vehicles/$vehicleId/provider-contact';
  static String get rentalBookingValidateDatesEndpoint =>
      '$apiV1/rental-bookings/validate-dates';
  static String get rentalBookingsEndpoint => '$apiV1/rental-bookings';
  static String get myRentalBookingsEndpoint => '$apiV1/rental-bookings/me';
  static String get rentalEligibilityMeEndpoint =>
      '$apiV1/rental-eligibility/me';
  static String get rentalEligibilityLicenseEndpoint =>
      '$apiV1/rental-eligibility/license';
  static String cancelRentalBookingEndpoint(int bookingId) =>
      '$apiV1/rental-bookings/$bookingId/cancel';

  // Activity Slots & Bookings Endpoints (Read-Only FastAPI contracts)
  // Note: Public GET /api/v1/activities listing & detail endpoints do not exist in backend.
  static String activitySlotsEndpoint(int activityId) =>
      '$apiV1/activities/$activityId/slots';
  static String get activityBookingsEndpoint => '$apiV1/activity-bookings';
  static String get myActivityBookingsEndpoint => '$apiV1/activity-bookings/me';
  static String cancelActivityBookingEndpoint(int bookingId) =>
      '$apiV1/activity-bookings/$bookingId/cancel';

  // Eco-Tourism Discovery, Availability & Reservations (Read-Only FastAPI contracts)
  static String get ecoExperiencesEndpoint => '$apiV1/eco-experiences';
  static String get ecoCategoriesEndpoint =>
      '$apiV1/eco-experiences/categories';
  static String get ecoDistrictsEndpoint => '$apiV1/eco-experiences/districts';
  static String ecoExperienceDetailEndpoint(int experienceId) =>
      '$apiV1/eco-experiences/$experienceId';
  static String ecoExperienceAvailabilityEndpoint(int experienceId) =>
      '$apiV1/eco-experiences/$experienceId/availability';
  static String get ecoReservationsEndpoint => '$apiV1/eco-reservations';
  static String get myEcoReservationsEndpoint => '$apiV1/eco-reservations/me';
  static String cancelEcoReservationEndpoint(int bookingId) =>
      '$apiV1/eco-reservations/$bookingId/cancel';

  // Provider Financial & Settlement Endpoints (Read-Only FastAPI contracts)
  static String get providerWalletEndpoint => '$apiV1/provider/wallet';
  static String get providerWalletTransactionsEndpoint =>
      '$apiV1/provider/wallet/transactions';

  // Standard JSON Headers
  static const Map<String, String> defaultHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  static Map<String, String> authHeaders(String token) => {
    ...defaultHeaders,
    'Authorization': 'Bearer $token',
  };
}
