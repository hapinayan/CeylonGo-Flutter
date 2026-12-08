import '../../../core/constants/api_constants.dart';
import '../../categories/services/discovery_service.dart';
import '../../map/models/map_models.dart';
import '../../map/services/map_api_service.dart';
import '../models/recommendation_models.dart';
import 'recommendation_engine.dart';

/// Fetches real, approved/public backend listings via verified read-only
/// FastAPI map markers
/// and applies deterministic client-side interest ranking.
///
/// Never invents fallback listings when the backend fails.
class RecommendationApiService {
  final MapApiService _mapApiService;
  final RecommendationEngine _engine;
  final DiscoveryService _discovery;

  RecommendationApiService({
    MapApiService? mapApiService,
    RecommendationEngine? engine,
    DiscoveryService? discoveryService,
  }) : _mapApiService = mapApiService ?? MapApiService(),
       _engine = engine ?? const RecommendationEngine(),
       _discovery = discoveryService ?? DiscoveryService();

  Future<RecommendationResultSet> fetchRecommendations({
    required TravelerPreferences preferences,
    int page = 1,
    int pageSize = 50,
  }) async {
    final district = preferences.preferredDistrict?.trim();
    final interests = preferences.selectedInterests;

    // If exactly 1 interest with 1 backend category is chosen and no district search
    // is needed, query that category directly for sharper pagination.
    String? singleCategory;
    if (interests.length == 1 &&
        interests.first.backendCategories.length == 1) {
      final category = interests.first.backendCategories.first;
      if (MapApiService.categories.any((item) => item.id == category)) {
        singleCategory = category;
      }
    }

    final MapPageResponse response;
    if (district != null && district.length >= 2) {
      response = await _mapApiService.searchLocations(
        query: district,
        category: singleCategory,
        page: page,
        pageSize: pageSize,
      );
    } else {
      response = await _mapApiService.getLocations(
        bounds: MapBounds.sriLanka,
        category: singleCategory,
        page: page,
        pageSize: pageSize,
      );
    }

    var candidates = response.items;
    var unavailableActivityDetails = 0;
    if (ApiConstants.academicMvp && interests.contains(TravelerInterest.natureEco)) {
      // Map markers expose the top-level category. The activity detail supplies
      // the subtype used for Nature & Eco matching.
      candidates = await Future.wait([
        for (final item in candidates)
          if (item.category == 'adventure')
            () async {
              try {
                final activity = await _discovery.getActivityDetail(item.listingId);
                return item.withActivityCategory(activity.category);
              } catch (_) {
                unavailableActivityDetails++;
                return item;
              }
            }()
          else
            Future.value(item),
      ]);
    }
    return _engine.rank(
      candidates: candidates,
      preferences: preferences,
      skippedInvalidCount: response.skippedInvalidCount,
      unavailableActivityDetails: unavailableActivityDetails,
      hasMore: response.hasMore,
    );
  }
}
