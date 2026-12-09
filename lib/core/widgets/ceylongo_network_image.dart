import 'package:flutter/material.dart';

import '../constants/api_constants.dart';

/// Shared network image widget for CeylonGo listing and destination cards.
/// Ensures cards never render blank spaces by providing:
/// 1. A subtle gradient + CircularProgressIndicator while loading.
/// 2. A themed gradient + icon fallback if loading fails or URL is empty.
class CeylonGoNetworkImage extends StatelessWidget {
  final String imageUrl;
  final IconData fallbackIcon;
  final Color accentColor;
  final double iconSize;
  final BoxFit fit;
  final String? fallbackLabel;

  const CeylonGoNetworkImage({
    super.key,
    required this.imageUrl,
    this.fallbackIcon = Icons.image_outlined,
    this.accentColor = const Color(0xFF0A4DF5),
    this.iconSize = 28,
    this.fit = BoxFit.cover,
    this.fallbackLabel,
  });

  Widget _buildFallback({bool isLoading = false}) {
    if (!isLoading && fallbackLabel != null) {
      return ColoredBox(
        color: const Color(0xFFF1F5F9),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                fallbackIcon,
                size: iconSize,
                color: const Color(0xFF475569),
              ),
              const SizedBox(height: 8),
              Text(
                fallbackLabel!,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF475569), fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accentColor.withAlpha(24), accentColor.withAlpha(48)],
        ),
      ),
      child: Center(
        child: isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accentColor,
                ),
              )
            : Icon(fallbackIcon, color: accentColor, size: iconSize),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = ApiConstants.resolveMediaUrl(imageUrl);
    if (url.isEmpty) {
      return _buildFallback();
    }

    return Image.network(
      url,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return _buildFallback(isLoading: true);
      },
      errorBuilder: (context, error, stackTrace) => _buildFallback(),
    );
  }
}
