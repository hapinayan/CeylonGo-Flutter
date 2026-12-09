import 'package:flutter/material.dart';

import '../../../core/widgets/ceylongo_network_image.dart';

class ArtisanGalleryImage {
  final String url;
  final String? caption;

  const ArtisanGalleryImage({required this.url, this.caption});
}

/// Full-screen swipeable, pinch-to-zoom, double-tap-to-zoom image viewer
/// for Artisan workshop cover and gallery images.
class ArtisanGalleryViewer extends StatefulWidget {
  final List<ArtisanGalleryImage> images;
  final int initialIndex;
  final String? title;

  const ArtisanGalleryViewer({
    super.key,
    required this.images,
    this.initialIndex = 0,
    this.title,
  });

  static Future<void> open(
    BuildContext context, {
    required List<ArtisanGalleryImage> images,
    int initialIndex = 0,
    String? title,
  }) {
    if (images.isEmpty) return Future.value();
    final safeIndex = initialIndex.clamp(0, images.length - 1);
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ArtisanGalleryViewer(
          images: images,
          initialIndex: safeIndex,
          title: title,
        ),
      ),
    );
  }

  @override
  State<ArtisanGalleryViewer> createState() => _ArtisanGalleryViewerState();
}

class _ArtisanGalleryViewerState extends State<ArtisanGalleryViewer> {
  late final PageController _pageController;
  late int _currentIndex;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.images.length;
    final currentCaption = widget.images[_currentIndex].caption?.trim();

    return Scaffold(
      key: const Key('artisan_gallery_viewer'),
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              key: const Key('gallery_viewer_page_view'),
              controller: _pageController,
              physics: _isZoomed
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: total,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                  _isZoomed = false;
                });
              },
              itemBuilder: (context, index) {
                final item = widget.images[index];
                return _ZoomableGalleryPage(
                  key: ValueKey('gallery_page_$index'),
                  image: item,
                  onZoomChanged: (zoomed) {
                    if (_isZoomed != zoomed && mounted) {
                      setState(() => _isZoomed = zoomed);
                    }
                  },
                );
              },
            ),

            // Top bar with Close button and image counter (when multiple images exist)
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Row(
                children: [
                  Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      key: const Key('gallery_viewer_close_btn'),
                      icon: const Icon(Icons.close, color: Colors.white),
                      tooltip: 'Close image viewer',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const Spacer(),
                  if (total > 1)
                    Container(
                      key: const Key('gallery_viewer_counter'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / $total',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Optional caption bar at bottom
            if (currentCaption != null && currentCaption.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    currentCaption,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ZoomableGalleryPage extends StatefulWidget {
  final ArtisanGalleryImage image;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomableGalleryPage({
    super.key,
    required this.image,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomableGalleryPage> createState() => _ZoomableGalleryPageState();
}

class _ZoomableGalleryPageState extends State<_ZoomableGalleryPage> {
  final TransformationController _controller = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    final currentScale = _controller.value.getMaxScaleOnAxis();
    if (currentScale > 1.05) {
      _controller.value = Matrix4.identity();
      widget.onZoomChanged(false);
      return;
    }

    const targetScale = 2.5;
    final pos = _doubleTapDetails?.localPosition;
    if (pos != null) {
      _controller.value = Matrix4.identity()
        ..translateByDouble(
          -pos.dx * (targetScale - 1),
          -pos.dy * (targetScale - 1),
          0,
          1,
        )
        ..scaleByDouble(targetScale, targetScale, 1, 1);
    } else {
      _controller.value = Matrix4.identity()
        ..scaleByDouble(targetScale, targetScale, 1, 1);
    }
    widget.onZoomChanged(true);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('gallery_viewer_zoom_gesture'),
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: Center(
        child: InteractiveViewer(
          key: const Key('gallery_viewer_interactive'),
          transformationController: _controller,
          minScale: 1.0,
          maxScale: 4.0,
          onInteractionEnd: (_) {
            final zoomed = _controller.value.getMaxScaleOnAxis() > 1.05;
            widget.onZoomChanged(zoomed);
          },
          child: SizedBox.expand(
            child: CeylonGoNetworkImage(
              imageUrl: widget.image.url,
              fit: BoxFit.contain,
              fallbackIcon: Icons.image_outlined,
              accentColor: Colors.white70,
              iconSize: 40,
              fallbackLabel: 'No image available',
            ),
          ),
        ),
      ),
    );
  }
}
