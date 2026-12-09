import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'destination.dart';
import 'destination_photos.dart';

class DestinationCover extends StatelessWidget {
  final Destination destination;

  const DestinationCover({super.key, required this.destination});

  @override
  Widget build(BuildContext context) {
    final photo = destinationPhotos[destination.name];
    if (photo == null) return const _UnavailablePhoto();

    return Image.asset(
      photo.asset,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: photo.subject,
      errorBuilder: (_, _, _) => const _UnavailablePhoto(),
    );
  }
}

class _UnavailablePhoto extends StatelessWidget {
  const _UnavailablePhoto();

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Destination photo unavailable',
    child: const ColoredBox(
      color: AppTheme.primaryNavy,
      child: Center(
        child: Icon(Icons.landscape_outlined, color: Colors.white, size: 38),
      ),
    ),
  );
}
