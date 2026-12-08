import 'package:flutter/material.dart';

import '../../../core/widgets/ceylongo_network_image.dart';
import '../models/discovery_models.dart';

class RentalListingImage extends StatelessWidget {
  final int listingId;
  final String vehicleType;
  final Iterable<String> urls;

  const RentalListingImage({
    super.key,
    required this.listingId,
    required this.vehicleType,
    required this.urls,
  });

  @override
  Widget build(BuildContext context) {
    final path = urls.where((url) {
      if (url.trim().isEmpty || isRentalQaPhoto(listingId, url)) return false;
      final path = Uri.tryParse(url)?.path;
      return listingId != 182 ||
          (path != '/api/listings/182/photos/180' &&
              path != '/api/v1/listings/182/photos/180');
    }).firstOrNull;
    return CeylonGoNetworkImage(
      imageUrl: path ?? '',
      fallbackIcon: vehicleType == 'bicycle'
          ? Icons.directions_bike_rounded
          : Icons.two_wheeler_rounded,
      iconSize: 42,
      fallbackLabel: 'No image available',
    );
  }
}
