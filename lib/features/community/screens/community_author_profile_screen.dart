import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/community_api_models.dart';
import '../models/community_author_model.dart';
import '../models/community_post_model.dart';
import '../services/community_api_service.dart';
import '../services/community_demo_service.dart';
import '../widgets/community_comments_sheet.dart';
import '../widgets/community_post_card.dart';

/// Community Author Profile Screen
/// Displays the public community profile of a traveler or verified provider
/// with their bio, followers, follow action, and authored travel posts.
class CommunityAuthorProfileScreen extends StatefulWidget {
  final String authorId;
  final bool usesApiFeed;
  final CommunityApiService? apiService;
  final String? authToken;
  final int? currentUserId;
  final SecureStorageService? storageService;

  const CommunityAuthorProfileScreen({
    super.key,
    required this.authorId,
    this.usesApiFeed = false,
    this.apiService,
    this.authToken,
    this.currentUserId,
    this.storageService,
  });

  @override
  State<CommunityAuthorProfileScreen> createState() => _CommunityAuthorProfileScreenState();
}

class _CommunityAuthorProfileScreenState extends State<CommunityAuthorProfileScreen> {
  final _demoService = CommunityDemoService();
  late final CommunityApiService _apiService;
  CommunityAuthorModel? _author;
  List<CommunityPostModel> _authorPosts = const [];
  String? _activeAuthToken;
  int? _currentUserId;
  bool _isLoading = false;
  bool _isTogglingFollow = false;
  String? _errorMessage;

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
    _loadAuthorData();
  }

  Future<void> _loadAuthorData() async {
    if (!widget.usesApiFeed) {
      setState(() {
        _author = _demoService.getAuthor(widget.authorId);
        _authorPosts = _demoService.getPostsByAuthor(widget.authorId);
      });
      return;
    }

    final userId = int.tryParse(widget.authorId);
    if (userId == null) {
      setState(() {
        _errorMessage = 'Invalid author profile ID.';
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await _apiService.getPublicProfile(
        userId: userId,
        authToken: _activeAuthToken,
      );
      if (!mounted) return;
      final parts = profile.fullName
          .trim()
          .split(' ')
          .where((p) => p.isNotEmpty)
          .toList();
      final initials = parts.length >= 2
          ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
          : (profile.fullName.isNotEmpty
              ? profile.fullName[0].toUpperCase()
              : 'T');
      setState(() {
        _isLoading = false;
        _author = CommunityAuthorModel(
          id: profile.id.toString(),
          name: profile.fullName,
          handle: profile.fullName.toLowerCase().replaceAll(RegExp(r'\s+'), '_'),
          initials: initials,
          isVerifiedProvider: profile.isVerifiedProvider,
          providerBadgeLabel: profile.businessName,
          bio: profile.businessName ?? '',
          location: profile.district ?? 'Sri Lanka',
          followersCount: profile.followersCount,
          followingCount: profile.followingCount,
          postCount: profile.postsCount,
          isFollowedByDemoUser: profile.isFollowing,
        );
        _authorPosts = profile.posts.items.map(mapCommunityApiPost).toList();
      });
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
        _errorMessage = 'Unable to load author profile right now.';
      });
    }
  }

  Future<bool> _ensureAuth(String action) async {
    if (_hasRealAuth) return true;
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: action,
      storageService: widget.storageService,
    );
    if (!authed || !mounted) return false;
    if (widget.storageService != null) {
      final token = await widget.storageService!.getToken();
      final user = await widget.storageService!.getUser();
      if (!mounted) return false;
      setState(() {
        _activeAuthToken = token?.trim();
        _currentUserId = int.tryParse(user?.id ?? '');
      });
    }
    return _hasRealAuth;
  }

  Future<void> _onToggleFollow() async {
    if (_author == null) return;
    if (!widget.usesApiFeed) {
      _demoService.toggleFollow(_author!.id);
      _loadAuthorData();
      return;
    }

    if (_isTogglingFollow) return;
    if (!await _ensureAuth('follow travelers in Community')) return;
    final userId = int.tryParse(_author!.id);
    if (userId == null) return;

    final wasFollowing = _author!.isFollowedByDemoUser;
    setState(() => _isTogglingFollow = true);

    try {
      final res = wasFollowing
          ? await _apiService.unfollowUser(
              authToken: _activeAuthToken!,
              userId: userId,
            )
          : await _apiService.followUser(
              authToken: _activeAuthToken!,
              userId: userId,
            );
      if (!mounted || _author == null) return;
      setState(() {
        _author = _author!.copyWith(
          isFollowedByDemoUser: res.following,
          followersCount: res.followersCount,
          followingCount: res.followingCount,
        );
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isTogglingFollow = false);
      }
    }
  }

  Future<void> _togglePostLike(CommunityPostModel post) async {
    if (!widget.usesApiFeed) {
      _demoService.toggleLike(post.id);
      _loadAuthorData();
      return;
    }
    if (!await _ensureAuth('like community posts')) return;
    final postId = int.tryParse(post.id);
    if (postId == null) return;
    try {
      final res = post.isLikedByDemoUser
          ? await _apiService.unlikePost(
              authToken: _activeAuthToken!,
              postId: postId,
            )
          : await _apiService.likePost(
              authToken: _activeAuthToken!,
              postId: postId,
            );
      if (!mounted) return;
      setState(() {
        _authorPosts = _authorPosts
            .map(
              (p) => p.id == post.id
                  ? p.copyWith(
                      isLikedByDemoUser: res.liked,
                      likesCount: res.likesCount,
                    )
                  : p,
            )
            .toList();
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _togglePostSave(CommunityPostModel post) async {
    if (!widget.usesApiFeed) {
      _demoService.toggleSave(post.id);
      _loadAuthorData();
      return;
    }
    if (!await _ensureAuth('save community posts')) return;
    final postId = int.tryParse(post.id);
    if (postId == null) return;
    try {
      final res = post.isSavedByDemoUser
          ? await _apiService.unsavePost(
              authToken: _activeAuthToken!,
              postId: postId,
            )
          : await _apiService.savePost(
              authToken: _activeAuthToken!,
              postId: postId,
            );
      if (!mounted) return;
      setState(() {
        _authorPosts = _authorPosts
            .map(
              (p) => p.id == post.id
                  ? p.copyWith(isSavedByDemoUser: res.saved)
                  : p,
            )
            .toList();
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _openComments(CommunityPostModel post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommunityCommentsSheet(
        postId: post.id,
        initialComments: post.comments,
        usesApiFeed: widget.usesApiFeed,
        apiService: widget.usesApiFeed ? _apiService : null,
        authToken: _activeAuthToken,
        currentUserId: _currentUserId,
        storageService: widget.storageService,
        onCommentsCountChanged: (count) {
          if (!mounted) return;
          setState(() {
            _authorPosts = _authorPosts
                .map(
                  (p) => p.id == post.id ? p.copyWith(commentsCount: count) : p,
                )
                .toList();
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Author Profile')),
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF073B91)),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(title: const Text('Author Profile')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _loadAuthorData,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_author == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Author Profile')),
        body: const Center(child: Text('Author not found')),
      );
    }

    final author = _author!;
    final isCurrentUser = widget.usesApiFeed
        ? (_currentUserId != null && author.id == _currentUserId.toString())
        : author.id == CommunityDemoService.currentUserId;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          key: const Key('author_profile_back_btn'),
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF082B5C)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          author.name,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            fontSize: 16.5,
            color: Color(0xFF082B5C),
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            const SizedBox(height: 12),

            // Profile Header Card
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                children: [
                  // Avatar
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFEEF4FF),
                      border: Border.all(color: const Color(0xFFBFDBFE), width: 2.5),
                    ),
                    child: Center(
                      child: Text(
                        author.initials,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF073B91),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Name & Handle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        author.name,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF082B5C),
                        ),
                      ),
                      if (author.isVerifiedProvider) ...[
                        const SizedBox(width: 5),
                        const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF073B91)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    author.handle,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: Color(0xFF64748B),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Location
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF073B91)),
                      const SizedBox(width: 4),
                      Text(
                        author.location,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: Color(0xFF334155),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Bio
                  Text(
                    author.bio,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: Color(0xFF475569),
                      height: 1.35,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Statistics Row (Posts, Followers, Following)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildStatColumn('Posts', '${_authorPosts.length}'),
                      Container(height: 28, width: 1, color: const Color(0xFFE2E8F0)),
                      _buildStatColumn('Followers', '${author.followersCount}'),
                      Container(height: 28, width: 1, color: const Color(0xFFE2E8F0)),
                      _buildStatColumn('Following', '${author.followingCount}'),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Follow / Following Action Button
                  if (!isCurrentUser)
                    SizedBox(
                      width: double.infinity,
                      height: 42,
                      child: ElevatedButton(
                        key: const Key('author_follow_toggle_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: author.isFollowedByDemoUser
                              ? const Color(0xFFF1F5F9)
                              : const Color(0xFF073B91),
                          foregroundColor: author.isFollowedByDemoUser
                              ? const Color(0xFF082B5C)
                              : Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _onToggleFollow,
                        child: Text(
                          author.isFollowedByDemoUser ? 'Following' : 'Follow',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 14),

            // Posts Heading
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Row(
                children: [
                  const Icon(Icons.grid_view_rounded, size: 18, color: Color(0xFF073B91)),
                  const SizedBox(width: 8),
                  Text(
                    'Posts (${_authorPosts.length})',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF082B5C),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Author Posts List
            if (_authorPosts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40.0),
                child: Center(
                  child: Text(
                    'No posts shared yet.',
                    style: TextStyle(fontFamily: 'Inter', color: Color(0xFF94A3B8)),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _authorPosts.length,
                itemBuilder: (context, index) {
                  final post = _authorPosts[index];
                  return CommunityPostCard(
                    post: post,
                    onLike: () => _togglePostLike(post),
                    onSave: () => _togglePostSave(post),
                    onComment: () => _openComments(post),
                    onShare: () {},
                    onAuthorTap: () {},
                    onMoreOptions: () {},
                    onWorkshopTap: () => Navigator.pushNamed(context, '/artisan'),
                  );
                },
              ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFF082B5C),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

