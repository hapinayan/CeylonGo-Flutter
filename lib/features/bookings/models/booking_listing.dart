class BookingListing {
  final String? title;
  final String? category;
  final String? imageUrl;
  final Map<int, String> unitLabels;

  const BookingListing({
    this.title,
    this.category,
    this.imageUrl,
    this.unitLabels = const {},
  });

  factory BookingListing.fromJson(Map<String, dynamic> json) {
    final photos = json['media'];
    final units = json['units'];
    final media = photos is List
        ? photos.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    media.sort((a, b) {
      final first = int.tryParse('${a['sort_order']}') ?? 0;
      final second = int.tryParse('${b['sort_order']}') ?? 0;
      return first.compareTo(second);
    });
    return BookingListing(
      title: _nonEmpty(json['title']),
      category: _nonEmpty(json['category']),
      imageUrl: media
          .map((photo) => _nonEmpty(photo['image_url']))
          .whereType<String>()
          .firstOrNull,
      unitLabels: {
        if (units is List)
          for (final unit in units.whereType<Map<String, dynamic>>())
            if (unit['id'] is int)
              if (_nonEmpty(unit['label']) case final String label)
                unit['id'] as int: label,
      },
    );
  }

  static String? _nonEmpty(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
}
