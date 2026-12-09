import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/review_models.dart';
import '../services/reviews_service.dart';

class ListingReviewsSection extends StatefulWidget {
  final int listingId;
  final ReviewsService? service;

  const ListingReviewsSection({
    super.key,
    required this.listingId,
    this.service,
  });

  @override
  State<ListingReviewsSection> createState() => _ListingReviewsSectionState();
}

class _ListingReviewsSectionState extends State<ListingReviewsSection> {
  late final ReviewsService _service;
  ListingRatingSummary? _summary;
  List<PublicReviewItem> _items = [];
  int _page = 1;
  int _pages = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ReviewsService();
    _load(1, replace: true);
  }

  Future<void> _load(int page, {required bool replace}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _service.getListingReviews(
        widget.listingId,
        page: page,
      );
      if (!mounted) return;
      setState(() {
        _summary = res.summary;
        _page = res.page;
        _pages = res.pages;
        _items = replace ? res.items : [..._items, ...res.items];
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load reviews.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Ratings & Reviews',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryNavy,
                ),
              ),
              if (_summary?.averageRating != null && _summary!.totalReviews > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '★ ${_summary!.averageRating!.toStringAsFixed(1)} (${_summary!.totalReviews})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryNavy,
                      fontSize: 13,
                    ),
                  ),
                )
              else if (_summary != null)
                Text(
                  'New',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading && _items.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null && _items.isEmpty)
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(_error!, style: const TextStyle(color: Colors.red)),
                TextButton(
                  onPressed: () => _load(1, replace: true),
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (_summary == null || _summary!.totalReviews == 0)
            Text(
              'No reviews yet.',
              style: TextStyle(color: Colors.grey.shade600),
            )
          else ...[
            ..._items.map(
              (r) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                r.reviewerName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (r.verifiedBooking) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Verified Booking',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.green.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          '★ ${r.rating}',
                          style: const TextStyle(
                            color: Colors.amber,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.createdAt.toLocal().toString().substring(0, 10),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (r.comment != null && r.comment!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(r.comment!, style: const TextStyle(fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ),
            if (_page < _pages)
              Center(
                child: OutlinedButton(
                  onPressed: _loading
                      ? null
                      : () => _load(_page + 1, replace: false),
                  child: Text(_loading ? 'Loading...' : 'Show More Reviews'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
