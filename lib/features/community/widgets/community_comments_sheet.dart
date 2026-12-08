import '../../../core/constants/api_constants.dart';
import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/community_api_models.dart';
import '../models/community_comment_model.dart';
import '../services/community_api_service.dart';
import '../services/community_demo_service.dart';

/// Community Comments Bottom Sheet
/// Displays discussion threads, supports replying, adding new comments,
/// and deleting comments authored by the current traveler.
class CommunityCommentsSheet extends StatefulWidget {
  final String postId;
  final List<CommunityCommentModel> initialComments;
  final ValueChanged<int> onCommentsCountChanged;
  final bool usesApiFeed;
  final CommunityApiService? apiService;
  final String? authToken;
  final int? currentUserId;
  final SecureStorageService? storageService;

  const CommunityCommentsSheet({
    super.key,
    required this.postId,
    required this.initialComments,
    required this.onCommentsCountChanged,
    this.usesApiFeed = false,
    this.apiService,
    this.authToken,
    this.currentUserId,
    this.storageService,
  });

  @override
  State<CommunityCommentsSheet> createState() => _CommunityCommentsSheetState();
}

class _CommunityCommentsSheetState extends State<CommunityCommentsSheet> {
  final _commentController = TextEditingController();
  final _focusNode = FocusNode();
  final _demoService = CommunityDemoService();

  late final CommunityApiService _apiService;
  late List<CommunityCommentModel> _comments;
  CommunityCommentModel? _replyingTo;
  String? _activeAuthToken;
  int? _currentUserId;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _totalCommentsCount = 0;

  bool get _hasRealAuth {
    final t = _activeAuthToken?.trim();
    return t != null && t.isNotEmpty && !t.startsWith('demo-');
  }

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? CommunityApiService();
    _activeAuthToken = widget.authToken;
    _currentUserId = widget.currentUserId;
    _comments = List.from(widget.initialComments);
    _totalCommentsCount = _comments.length;
    if (widget.usesApiFeed) {
      _loadRealComments();
    }
  }

  Future<void> _loadRealComments() async {
    final postId = int.tryParse(widget.postId);
    if (postId == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final res = await _apiService.getPostComments(
        postId: postId,
        authToken: _activeAuthToken,
      );
      if (!mounted) return;
      final mapped = flattenCommunityApiComments(res.items);
      setState(() {
        _isLoading = false;
        _comments = mapped;
        _totalCommentsCount = res.totalCommentsOnPost;
      });
      widget.onCommentsCountChanged(res.totalCommentsOnPost);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load comments right now.';
      });
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _onSendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isSubmitting) return;

    if (!widget.usesApiFeed) {
      final newComment = _demoService.addComment(
        postId: widget.postId,
        text: text,
        replyToCommentId: _replyingTo?.id,
      );

      setState(() {
        _comments.add(newComment);
        _totalCommentsCount = _comments.length;
        _commentController.clear();
        _replyingTo = null;
      });

      widget.onCommentsCountChanged(_comments.length);
      _focusNode.unfocus();
      return;
    }

    if (!_hasRealAuth) {
      final authed = await TravelerAuthGate.requireLogin(
        context,
        actionDescription: 'comment on community posts',
        storageService: widget.storageService,
      );
      if (!authed || !mounted) return;
      if (widget.storageService != null) {
        final token = await widget.storageService!.getToken();
        final user = await widget.storageService!.getUser();
        if (!mounted) return;
        setState(() {
          _activeAuthToken = token?.trim();
          _currentUserId = int.tryParse(user?.id ?? '');
        });
      }
      if (!_hasRealAuth) return;
    }

    final postId = int.tryParse(widget.postId);
    if (postId == null) return;

    setState(() => _isSubmitting = true);
    final token = _activeAuthToken!;
    try {
      await _apiService.createComment(
        authToken: token,
        postId: postId,
        content: text,
        parentCommentId: int.tryParse(_replyingTo?.id ?? ''),
      );
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        _replyingTo = null;
      });
      _focusNode.unfocus();
      await _loadRealComments();
    } on ApiError catch (e) {
      if (e.statusCode == 401) {
        try {
          await (widget.storageService ?? SecureStorageService()).clearIfTokenMatches(token);
        } catch (_) {
          // Expire the screen session even if secure storage is unavailable.
        }
        if (mounted && _activeAuthToken == token) {
          setState(() {
            _activeAuthToken = null;
            _currentUserId = null;
          });
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to post comment right now. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _onDeleteComment(String commentId) async {
    if (!widget.usesApiFeed) {
      final success = _demoService.deleteComment(widget.postId, commentId);
      if (success) {
        setState(() {
          _comments.removeWhere((c) => c.id == commentId);
          _totalCommentsCount = _comments.length;
        });
        widget.onCommentsCountChanged(_comments.length);
      }
      return;
    }

    if (!_hasRealAuth) return;
    final parsedId = int.tryParse(commentId);
    if (parsedId == null) return;

    try {
      await _apiService.deleteComment(
        authToken: _activeAuthToken!,
        commentId: parsedId,
      );
      if (!mounted) return;
      await _loadRealComments();
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to delete comment right now.'),
        ),
      );
    }
  }

  void _onStartReply(CommunityCommentModel comment) {
    setState(() {
      _replyingTo = comment;
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.72 + bottomInset,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle & Header
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Comments (${widget.usesApiFeed ? _totalCommentsCount : _comments.length})',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF082B5C),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // Comments List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF073B91)),
                  )
                : _errorMessage != null && _comments.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton(
                                onPressed: _loadRealComments,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _comments.isEmpty
                ? const Center(
                    child: Text(
                      'No comments yet. Start the conversation!',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16.0),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _comments.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final cmt = _comments[index];
                      final isOwnComment = widget.usesApiFeed
                          ? (_hasRealAuth &&
                              _currentUserId != null &&
                              cmt.authorId == _currentUserId.toString() &&
                              cmt.text != '[deleted]')
                          : cmt.authorId == CommunityDemoService.currentUserId;

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Avatar
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFEEF4FF),
                              border: Border.all(color: const Color(0xFFBFDBFE), width: 1.2),
                            ),
                            child: Center(
                              child: Text(
                                cmt.authorInitials,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF073B91),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Comment body
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      cmt.authorName,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF082B5C),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      cmt.timeAgo,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 11,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                                if (cmt.replyToAuthorName != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Replying to @${cmt.replyToAuthorName}',
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF073B91),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 3),
                                Text(
                                  cmt.text,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    color: Color(0xFF334155),
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 4),

                                Row(
                                  children: [
                                    if (!widget.usesApiFeed || !ApiConstants.academicMvp)
                                      GestureDetector(
                                      onTap: () => _onStartReply(cmt),
                                      child: const Text(
                                        'Reply',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF073B91),
                                        ),
                                      ),
                                    ),
                                    if (isOwnComment) ...[
                                      const SizedBox(width: 14),
                                      GestureDetector(
                                        key: Key('comment_delete_${cmt.id}'),
                                        onTap: () => _onDeleteComment(cmt.id),
                                        child: const Text(
                                          'Delete',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFFDC2626),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),

          // Replying indicator
          if (_replyingTo != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: const Color(0xFFF0F7FF),
              child: Row(
                children: [
                  const Icon(Icons.reply_rounded, size: 16, color: Color(0xFF073B91)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Replying to ${_replyingTo!.authorName}',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: Color(0xFF073B91),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _replyingTo = null),
                    child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),

          // Comment input bar
          Padding(
            padding: EdgeInsets.only(
              left: 14,
              right: 14,
              top: 8,
              bottom: bottomInset > 0 ? bottomInset + 8 : 16,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: TextField(
                      key: const Key('comment_input_field'),
                      controller: _commentController,
                      focusNode: _focusNode,
                      decoration: const InputDecoration(
                        hintText: 'Add a helpful comment or question...',
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: Color(0xFF94A3B8),
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const Key('comment_send_btn'),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF073B91),
                    foregroundColor: Colors.white,
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  onPressed: _isSubmitting ? null : _onSendComment,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
