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
    return CeylonGoNetworkImage(
      imageUrl: rentalImageForDisplay(listingId, urls),
      fallbackIcon: vehicleType == 'bicycle'
          ? Icons.directions_bike_rounded
          : Icons.two_wheeler_rounded,
      iconSize: 42,
      fallbackLabel: 'No image available',
    );
  }
}
