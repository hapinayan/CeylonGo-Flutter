import 'package:flutter/material.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../models/community_api_models.dart';
import '../models/community_post_model.dart';
import '../services/community_api_service.dart';
import '../services/community_demo_service.dart';
import '../widgets/community_comments_sheet.dart';
import '../widgets/community_post_card.dart';
import '../widgets/community_share_dialog.dart';
import 'community_author_profile_screen.dart';

/// Community Search Screen
/// Supports both FastAPI-backed live search and local demo search.
class CommunitySearchScreen extends StatefulWidget {
  final bool usesApiFeed;
  final CommunityApiService? apiService;
  final String? authToken;
  final int? currentUserId;
  final SecureStorageService? storageService;

  const CommunitySearchScreen({
    super.key,
    this.usesApiFeed = false,
    this.apiService,
    this.authToken,
    this.currentUserId,
    this.storageService,
  });

  @override
  State<CommunitySearchScreen> createState() => _CommunitySearchScreenState();
}

class _CommunitySearchScreenState extends State<CommunitySearchScreen> {
  final _searchController = TextEditingController();
  final _demoService = CommunityDemoService();
  late final CommunityApiService _apiService;
  List<CommunityPostModel> _searchResults = [];
  List<CommunityPersonSearchResultModel> _peopleResults = const [];
  String _activeQuery = '';
  String? _activeAuthToken;
  int? _currentUserId;
  bool _isLoading = false;
  String? _errorMessage;

  static const List<String> _suggestedChips = [
    'Ella',
    'Galle',
    'Sigiriya',
    '#Artisan',
    '#Nature',
    '#BeachLife',
  ];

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
    if (!widget.usesApiFeed) {
      _performSearch('');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    if (!widget.usesApiFeed) {
      setState(() {
        _activeQuery = query;
        _searchResults = _demoService.getForYouPosts(searchQuery: query);
      });
      return;
    }

    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _activeQuery = '';
        _isLoading = false;
        _errorMessage = null;
        _searchResults = [];
        _peopleResults = const [];
      });
      return;
    }

    setState(() {
      _activeQuery = query;
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await _apiService.searchCommunity(
        query: trimmed,
        authToken: _activeAuthToken,
      );
      if (!mounted || _activeQuery != query) return;
      setState(() {
        _isLoading = false;
        _searchResults = res.posts.map(mapCommunityApiPost).toList();
        _peopleResults = res.people;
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
        _errorMessage = 'Unable to search community right now.';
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

  Future<void> _toggleLike(CommunityPostModel post) async {
    if (!widget.usesApiFeed) {
      _demoService.toggleLike(post.id);
      _performSearch(_activeQuery);
      return;
    }
    if (!await _ensureAuth('like community posts')) return;
    final postId = int.tryParse(post.id);
    if (postId == null) return;
    final wasLiked = post.isLikedByDemoUser;
    try {
      final res = wasLiked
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
        _searchResults = _searchResults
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

  Future<void> _toggleSave(CommunityPostModel post) async {
    if (!widget.usesApiFeed) {
      _demoService.toggleSave(post.id);
      _performSearch(_activeQuery);
      return;
    }
    if (!await _ensureAuth('save community posts')) return;
    final postId = int.tryParse(post.id);
    if (postId == null) return;
    final wasSaved = post.isSavedByDemoUser;
    try {
      final res = wasSaved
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
        _searchResults = _searchResults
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

  void _onOpenComments(CommunityPostModel post) {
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
          if (widget.usesApiFeed) {
            setState(() {
              _searchResults = _searchResults
                  .map(
                    (p) => p.id == post.id ? p.copyWith(commentsCount: count) : p,
                  )
                  .toList();
            });
          } else {
            _performSearch(_activeQuery);
          }
        },
      ),
    );
  }

  void _onOpenAuthorProfile(String authorId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityAuthorProfileScreen(
          authorId: authorId,
          usesApiFeed: widget.usesApiFeed,
          apiService: widget.usesApiFeed ? _apiService : null,
          authToken: _activeAuthToken,
          currentUserId: _currentUserId,
          storageService: widget.storageService,
        ),
      ),
    ).then((_) => _performSearch(_activeQuery));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          key: const Key('community_search_back_btn'),
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF082B5C)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Container(
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            key: const Key('community_search_input'),
            controller: _searchController,
            autofocus: true,
            onChanged: _performSearch,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF073B91), size: 20),
              suffixIcon: _activeQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF64748B)),
                      onPressed: () {
                        _searchController.clear();
                        _performSearch('');
                      },
                    )
                  : null,
              hintText: 'Search posts, places, or hashtags...',
              hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: Color(0xFF94A3B8)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Suggested search chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _suggestedChips.map((chip) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ActionChip(
                    key: Key('search_chip_${chip.replaceAll('#', '').toLowerCase()}'),
                    label: Text(chip, style: const TextStyle(fontSize: 12, color: Color(0xFF073B91))),
                    backgroundColor: const Color(0xFFEEF4FF),
                    onPressed: () {
                      _searchController.text = chip;
                      _performSearch(chip);
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Search results
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF073B91)),
                  )
                : _errorMessage != null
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
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => _performSearch(_activeQuery),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : widget.usesApiFeed && _activeQuery.trim().isEmpty
                        ? const Center(
                            child: Text(
                              'Search travelers, posts, places, or hashtags.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          )
                        : _searchResults.isEmpty && _peopleResults.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.search_off_rounded, size: 48, color: Color(0xFF94A3B8)),
                        const SizedBox(height: 12),
                        Text(
                          'No results found for "$_activeQuery"',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Try searching for Ella, Galle, Sigiriya, or #Artisan',
                          style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: _searchResults.length + (_peopleResults.isNotEmpty ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (_peopleResults.isNotEmpty && index == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'People',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF082B5C),
                                ),
                              ),
                              const SizedBox(height: 8),
                              ..._peopleResults.map(
                                (person) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFFEEF4FF),
                                    child: Text(
                                      person.fullName.isNotEmpty
                                          ? person.fullName[0].toUpperCase()
                                          : 'T',
                                      style: const TextStyle(
                                        color: Color(0xFF073B91),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(person.fullName),
                                  subtitle: Text(
                                    person.district ??
                                        person.businessName ??
                                        '${person.postsCount} posts',
                                  ),
                                  onTap: () => _onOpenAuthorProfile(
                                    person.id.toString(),
                                  ),
                                ),
                              ),
                              const Divider(height: 16),
                            ],
                          ),
                        );
                      }
                      final postIndex =
                          _peopleResults.isNotEmpty ? index - 1 : index;
                      final post = _searchResults[postIndex];
                      return CommunityPostCard(
                        post: post,
                        onLike: () => _toggleLike(post),
                        onSave: () => _toggleSave(post),
                        onComment: () => _onOpenComments(post),
                        onShare: () => CommunityShareDialog.show(context, post),
                        onAuthorTap: () => _onOpenAuthorProfile(post.author.id),
                        onMoreOptions: () {},
                        onWorkshopTap: () => Navigator.pushNamed(context, '/artisan'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

