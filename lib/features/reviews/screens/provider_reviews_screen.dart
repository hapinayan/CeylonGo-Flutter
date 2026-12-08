import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/review_models.dart';
import '../services/reviews_service.dart';

class ProviderReviewsScreen extends StatefulWidget {
  final ReviewsService? service;

  const ProviderReviewsScreen({super.key, this.service});

  @override
  State<ProviderReviewsScreen> createState() => _ProviderReviewsScreenState();
}

class _ProviderReviewsScreenState extends State<ProviderReviewsScreen> {
  late final ReviewsService _service;
  bool _loading = true;
  String? _error;
  ProviderReviewsResponse? _data;
  String _category = '';
  int? _rating;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ReviewsService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _service.getProviderReviews(
        category: _category.isEmpty ? null : _category,
        rating: _rating,
      );
      if (!mounted) return;
      setState(() {
        _data = res;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load service reviews.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _data?.summary;
    final items = _data?.items ?? const <ProviderReviewItem>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Reviews'),
        backgroundColor: AppTheme.primaryNavy,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          if (summary != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.blue.shade50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        summary.totalReviews > 0 && summary.averageRating != null
                            ? '★ ${summary.averageRating!.toStringAsFixed(1)}'
                            : 'New',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryNavy,
                        ),
                      ),
                      const Text('Average Rating', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        '${summary.totalReviews}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryNavy,
                        ),
                      ),
                      const Text('Published Reviews', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('All')),
                      DropdownMenuItem(value: 'homestay', child: Text('Homestay')),
                      DropdownMenuItem(value: 'adventure', child: Text('Adventure')),
                      DropdownMenuItem(value: 'guide', child: Text('Tour Guide')),
                      DropdownMenuItem(value: 'bike', child: Text('Motorbike')),
                      DropdownMenuItem(value: 'bicycle', child: Text('Bicycle')),
                    ],
                    onChanged: (v) {
                      _category = v ?? '';
                      _load();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _rating,
                    decoration: const InputDecoration(
                      labelText: 'Rating',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('All Stars')),
                      DropdownMenuItem(value: 5, child: Text('5 Stars')),
                      DropdownMenuItem(value: 4, child: Text('4 Stars')),
                      DropdownMenuItem(value: 3, child: Text('3 Stars')),
                      DropdownMenuItem(value: 2, child: Text('2 Stars')),
                      DropdownMenuItem(value: 1, child: Text('1 Star')),
                    ],
                    onChanged: (v) {
                      _rating = v;
                      _load();
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: TextButton(onPressed: _load, child: Text('$_error Retry')),
                      )
                    : items.isEmpty
                        ? const Center(child: Text('No reviews yet.'))
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: items.length,
                              itemBuilder: (context, i) {
                                final r = items[i];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                r.listingTitle,
                                                style: const TextStyle(fontWeight: FontWeight.bold),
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
                                          '${r.reviewerName} • ${r.createdAt.toLocal().toString().substring(0, 10)}',
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                        ),
                                        if (r.comment != null && r.comment!.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(r.comment!),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
