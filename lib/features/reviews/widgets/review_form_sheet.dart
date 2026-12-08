import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/models/api_error.dart';
import '../models/review_models.dart';
import '../services/reviews_service.dart';

class ReviewFormSheet extends StatefulWidget {
  final int bookingId;
  final String serviceName;
  final String? bookingReference;
  final TravelerReviewItem? existingReview;
  final ReviewsService? service;

  const ReviewFormSheet({
    super.key,
    required this.bookingId,
    required this.serviceName,
    this.bookingReference,
    this.existingReview,
    this.service,
  });

  @override
  State<ReviewFormSheet> createState() => _ReviewFormSheetState();
}

class _ReviewFormSheetState extends State<ReviewFormSheet> {
  late final ReviewsService _service;
  late final TextEditingController _commentController;
  int _rating = 0;
  bool _submitting = false;
  String? _error;

  static const _labels = {
    1: '1 Star — Very Poor',
    2: '2 Stars — Poor',
    3: '3 Stars — Average',
    4: '4 Stars — Good',
    5: '5 Stars — Excellent',
  };

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ReviewsService();
    _rating = widget.existingReview?.rating ?? 0;
    _commentController = TextEditingController(
      text: widget.existingReview?.comment ?? '',
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_rating < 1 || _rating > 5) {
      setState(() => _error = 'Please select a star rating from 1 to 5.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final existing = widget.existingReview;
      final saved = existing != null
          ? await _service.updateReview(existing.id, _rating, _commentController.text)
          : await _service.createBookingReview(
              widget.bookingId,
              _rating,
              _commentController.text,
            );
      if (!mounted) return;
      Navigator.pop(context, saved);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Could not submit review. Please try again.';
      });
    }
  }

  Future<void> _withdraw() async {
    final existing = widget.existingReview;
    if (existing == null || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final updated = await _service.withdrawReview(existing.id);
      if (!mounted) return;
      Navigator.pop(context, updated);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Could not withdraw review right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existingReview != null ? 'Your Review' : 'Rate & Review',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryNavy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.serviceName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (widget.bookingReference != null)
              Text(
                widget.bookingReference!,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final star = i + 1;
                return IconButton(
                  iconSize: 36,
                  onPressed: _submitting ? null : () => setState(() => _rating = star),
                  icon: Icon(
                    star <= _rating ? Icons.star : Icons.star_border,
                    color: star <= _rating ? Colors.amber : Colors.grey.shade400,
                  ),
                );
              }),
            ),
            Center(
              child: Text(
                _labels[_rating] ?? 'Select 1 to 5 stars',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryNavy,
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _commentController,
              maxLength: 500,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Written Feedback (Optional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ],
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryNavy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                _submitting
                    ? 'Saving...'
                    : (widget.existingReview != null ? 'Update Review' : 'Submit Review'),
              ),
            ),
            if (widget.existingReview != null &&
                widget.existingReview!.status == 'published') ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _submitting ? null : _withdraw,
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Withdraw Review'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
