import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../artisan/services/artisan_service.dart';
import '../categories/models/discovery_models.dart';
import '../categories/services/discovery_service.dart';
import 'destination.dart';

enum DestinationCategory {
  homestays('Homestays'),
  activities('Activities'),
  guides('Local Guides'),
  rentals('Rentals'),
  artisans('Artisans');

  const DestinationCategory(this.label);
  final String label;
}

typedef DestinationListing = ({
  int id,
  String title,
  String district,
  String locality,
  String image,
});
typedef DestinationPage = ({List<DestinationListing> items, int? next});

class DestinationCatalog {
  final ApiClient _api;
  final DiscoveryService _discovery;
  final ArtisanService _artisans;

  DestinationCatalog({ApiClient? api, ArtisanService? artisans})
    : _api = api ?? ApiClient(),
      _discovery = DiscoveryService(apiClient: api),
      _artisans = artisans ?? ArtisanService();

  Future<DestinationPage> load(
    Destination destination,
    DestinationCategory category,
    int cursor,
  ) async {
    final district = destination.district;
    final locality = destination.locality;
    final DestinationPage page;
    switch (category) {
      case DestinationCategory.homestays:
        page = await _discovery.alternativeCatalog(
          endpoint: ApiConstants.homestaysEndpoint,
          district: district,
          locality: locality,
          cursor: cursor,
          stays: true,
          parse: (json) {
            final item = HomestayListingModel.fromJson(json);
            return (
              id: item.id,
              title: item.title,
              district: item.district,
              locality: item.locality,
              image: item.displayCoverImageUrl,
            );
          },
        );
      case DestinationCategory.activities:
        page = await _discovery.alternativeCatalog(
          endpoint: ApiConstants.activitiesEndpoint,
          district: district,
          locality: locality,
          cursor: cursor,
          parse: (json) {
            final item = ActivityListingModel.fromJson(json);
            return (
              id: item.id,
              title: item.title,
              district: item.district,
              locality: item.locality,
              image: item.displayCoverImageUrl,
            );
          },
        );
      case DestinationCategory.guides:
        page = await _discovery.alternativeCatalog(
          endpoint: ApiConstants.tourGuidesEndpoint,
          district: district,
          locality: locality,
          cursor: cursor,
          nestedListingId: true,
          parse: (json) {
            final item = TourGuideListingModel.fromJson(json);
            return (
              id: item.id,
              title: item.title,
              district: item.district,
              locality: item.locality,
              image: item.displayCoverImageUrl,
            );
          },
        );
      case DestinationCategory.rentals:
        final number = cursor == 0 ? 1 : cursor;
        final response = ApiClient.requireObject(
          await _api.get(
            ApiConstants.rentalVehiclesEndpoint,
            auth: false,
            queryParameters: {
              'district': district,
              'city': ?locality,
              'page': '$number',
              'limit': '20',
            },
          ),
        );
        final items = response['items'];
        final pages = response['pages'];
        if (items is! List || response['page'] != number || pages is! int) {
          throw const FormatException('Invalid rental catalog page');
        }
        page = (
          items: items.map((raw) {
            final item = RentalVehicleModel.fromJson(
              ApiClient.requireObject(raw),
            );
            return (
              id: item.id,
              title: item.vehicleName,
              district: item.district ?? '',
              locality: item.city ?? '',
              image: item.displayCoverImageUrl,
            );
          }).toList(),
          next: number < pages ? number + 1 : null,
        );
      case DestinationCategory.artisans:
        final number = cursor == 0 ? 1 : cursor;
        final response = await _artisans.getListings(
          district: district,
          search: locality,
          page: number,
        );
        if (response.page != number) {
          throw const FormatException('Invalid artisan catalog page');
        }
        page = (
          items: response.items
              .map(
                (item) => (
                  id: item.id,
                  title: item.title,
                  district: item.district,
                  locality: item.city,
                  image: item.fullCoverImageUrl,
                ),
              )
              .toList(),
          next: number < response.totalPages ? number + 1 : null,
        );
    }
    String normalize(String value) => value.trim().toLowerCase();
    return (
      items: page.items
          .where(
            (item) =>
                item.id > 0 &&
                item.title.trim().isNotEmpty &&
                normalize(item.district) == normalize(district) &&
                (locality == null ||
                    normalize(item.locality) == normalize(locality)),
          )
          .toList(),
      next: page.next,
    );
  }
}
