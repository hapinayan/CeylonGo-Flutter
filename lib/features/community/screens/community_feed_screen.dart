import 'package:flutter/material.dart';

import '../../../core/constants/api_constants.dart';
import 'package:flutter/services.dart';

import '../../../core/services/secure_storage_service.dart';
import '../../auth/models/api_error.dart';
import '../../auth/services/auth_service.dart';
import '../../auth/widgets/traveler_auth_gate.dart';
import '../../home/widgets/home_bottom_navigation_bar.dart';
import '../models/community_api_models.dart';
import '../models/community_post_model.dart';
import '../services/community_api_service.dart';
import '../services/community_demo_service.dart';
import '../services/community_photo_picker.dart';
import '../widgets/community_comments_sheet.dart';
import '../widgets/community_notifications_sheet.dart';
import '../widgets/community_post_card.dart';
import '../widgets/community_share_dialog.dart';
import '../widgets/create_community_post_sheet.dart';
import '../widgets/trending_hashtags_bar.dart';
import 'community_author_profile_screen.dart';
import 'community_search_screen.dart';

/// CeylonGo Travel Community & Social Feed Screen
/// Primary mobile community interface matching the approved reference design.
/// Features:
/// 1. White Header with CeylonGo branding, Community heading, Search, Notifications, Profile avatar
/// 2. Three Feed Tabs: For You, Following, Saved with royal blue pill selector
/// 3. Scrollable Trending Hashtags Bar (#Jaffna, #Ella, #TravelSriLanka, etc.)
/// 4. Rich Community Post Cards with offline likes, comments, bookmarks, and sharing
/// 5. Floating Royal-Blue Compose Button for creating demo posts
/// 6. Reused HomeBottomNavigationBar with Community tab (index 3) active
class CommunityFeedScreen extends StatefulWidget {
  final AuthService? authService;
  final SecureStorageService? storageService;
  final CommunityApiService? apiService;
  final CommunityPhotoPicker? photoPicker;
  final String? realAuthToken;
  final bool showBottomNav;
  final bool enablePublicGuestFeed;

  const CommunityFeedScreen({
    super.key,
    this.authService,
    this.storageService,
    this.apiService,
    this.photoPicker,
    this.realAuthToken,
    this.showBottomNav = true,
    this.enablePublicGuestFeed = false,
  });

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen>
    with SingleTickerProviderStateMixin {
  final _demoService = CommunityDemoService();
  late final AnimationController _entranceController;

  String? _feedSearch;
  int _feedRequestVersion = 0;
  int _selectedTabIndex = 0; // 0: For You, 1: Following, 2: Saved
  String _selectedHashtag = '#All';
  double _composeScale = 1.0;

  late final CommunityApiService _apiService;
  String? _activeAuthToken;
  int? _currentUserId;
  bool _isLoadingRealFeed = false;
  String? _realFeedError;
  List<CommunityPostModel> _realPosts = const [];
  final Set<String> _pendingLikeIds = <String>{};
  final Set<String> _pendingSaveIds = <String>{};

  bool get _isRealMode {
    final t = _activeAuthToken?.trim();
    return t != null && t.isNotEmpty && !t.startsWith('demo-');
  }

  bool get _usesApiFeed => _isRealMode || widget.enablePublicGuestFeed;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? CommunityApiService();
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    final initialToken = widget.realAuthToken?.trim();
    if (initialToken != null &&
        initialToken.isNotEmpty &&
        !initialToken.startsWith('demo-')) {
      _activeAuthToken = initialToken;
      _loadRealFeed();
    } else if (widget.storageService != null) {
      _resolveStoredTravelerSession();
    } else if (widget.enablePublicGuestFeed) {
      _loadRealFeed();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (MediaQuery.of(context).disableAnimations) {
          _entranceController.value = 1.0;
        } else {
          _entranceController.forward();
        }
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _resolveStoredTravelerSession() async {
    try {
      final token = await widget.storageService!.getToken();
      final user = await widget.storageService!.getUser();
      if (!mounted) return;
      if (token != null &&
          token.trim().isNotEmpty &&
          !token.startsWith('demo-') &&
          user?.role != 'provider') {
        setState(() {
          _activeAuthToken = token.trim();
          _currentUserId = int.tryParse(user?.id ?? '');
        });
        await _loadRealFeed();
      } else if (widget.enablePublicGuestFeed) {
        await _loadRealFeed();
      }
    } catch (_) {
      if (widget.enablePublicGuestFeed && mounted) {
        await _loadRealFeed();
      }
    }
  }

  Future<void> _loadRealFeed() async {
    if (!_usesApiFeed) return;
    final requestVersion = ++_feedRequestVersion;
    if (_selectedTabIndex == 2 && !_isRealMode) {
      setState(() {
        _isLoadingRealFeed = false;
        _realFeedError = null;
        _realPosts = const [];
      });
      return;
    }
    setState(() {
      _isLoadingRealFeed = true;
      _realFeedError = null;
    });
    try {
      final res = _selectedTabIndex == 2
          ? await _apiService.getSavedPosts(authToken: _activeAuthToken!)
          : await _apiService.getFeed(
              authToken: _activeAuthToken,
              followingOnly: _selectedTabIndex == 1,
              search: _feedSearch,
              hashtag: _selectedHashtag,
            );
      if (!mounted || requestVersion != _feedRequestVersion) return;
      setState(() {
        _isLoadingRealFeed = false;
        _realPosts = res.items.map(mapCommunityApiPost).toList();
      });
    } on ApiError catch (e) {
      if (!mounted || requestVersion != _feedRequestVersion) return;
      setState(() {
        _isLoadingRealFeed = false;
        _realFeedError = e.message;
      });
    } catch (_) {
      if (!mounted || requestVersion != _feedRequestVersion) return;
      setState(() {
        _isLoadingRealFeed = false;
        _realFeedError = 'Unable to load community feed right now.';
      });
    }
  }

  Future<void> _expireSession(String? token) async {
    if (token == null) return;
    try {
      await (widget.storageService ?? SecureStorageService()).clearIfTokenMatches(token);
    } catch (_) {
      // Clear the in-memory session even if storage is unavailable.
    }
    if (!mounted || _activeAuthToken != token) return;
    setState(() {
      _activeAuthToken = null;
      _currentUserId = null;
      if (_selectedTabIndex != 0) {
        _selectedTabIndex = 0;
        _realPosts = [];
      }
    });
  }

  Future<bool> _ensureTravelerSignedIn(String actionDescription) async {
    if (_isRealMode) return true;
    final authed = await TravelerAuthGate.requireLogin(
      context,
      actionDescription: actionDescription,
      storageService: widget.storageService,
    );
    if (!authed || !mounted) return false;
    await _resolveStoredTravelerSession();
    return _isRealMode;
  }

  Future<void> _toggleRealLike(CommunityPostModel post) async {
    if (!await _ensureTravelerSignedIn('like community posts')) return;
    if (!mounted) return;
    final postId = int.tryParse(post.id);
    if (postId == null || _pendingLikeIds.contains(post.id)) return;

    final token = _activeAuthToken!;
    final wasLiked = post.isLikedByDemoUser;
    final optimisticCount = (post.likesCount + (wasLiked ? -1 : 1))
        .clamp(0, 1 << 30)
        .toInt();

    setState(() {
      _pendingLikeIds.add(post.id);
      _replaceRealPost(
        post.copyWith(
          isLikedByDemoUser: !wasLiked,
          likesCount: optimisticCount,
        ),
      );
    });

    try {
      final res = wasLiked
          ? await _apiService.unlikePost(
              authToken: token,
              postId: postId,
            )
          : await _apiService.likePost(
              authToken: token,
              postId: postId,
            );
      if (!mounted) return;
      setState(() {
        _replaceRealPost(
          post.copyWith(
            isLikedByDemoUser: res.liked,
            likesCount: res.likesCount,
          ),
        );
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _replaceRealPost(post));
      if (e.statusCode == 401) await _expireSession(token);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _replaceRealPost(post));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to update like right now. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _pendingLikeIds.remove(post.id));
      }
    }
  }

  Future<void> _toggleRealSave(CommunityPostModel post) async {
    if (!await _ensureTravelerSignedIn('save community posts')) return;
    if (!mounted) return;
    final postId = int.tryParse(post.id);
    if (postId == null || _pendingSaveIds.contains(post.id)) return;

    final token = _activeAuthToken!;
    final wasSaved = post.isSavedByDemoUser;
    setState(() {
      _pendingSaveIds.add(post.id);
      _replaceRealPost(post.copyWith(isSavedByDemoUser: !wasSaved));
    });

    try {
      final res = wasSaved
          ? await _apiService.unsavePost(
              authToken: token,
              postId: postId,
            )
          : await _apiService.savePost(
              authToken: token,
              postId: postId,
            );
      if (!mounted) return;
      setState(() {
        if (_selectedTabIndex == 2 && !res.saved) {
          _realPosts = _realPosts.where((p) => p.id != post.id).toList();
        } else {
          _replaceRealPost(post.copyWith(isSavedByDemoUser: res.saved));
        }
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _replaceRealPost(post));
      if (e.statusCode == 401) await _expireSession(token);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _replaceRealPost(post));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to update bookmark right now. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _pendingSaveIds.remove(post.id));
      }
    }
  }

  void _replaceRealPost(CommunityPostModel updated) {
    _realPosts = _realPosts
        .map((p) => p.id == updated.id ? updated : p)
        .toList();
  }

  List<CommunityPostModel> _getCurrentFeedPosts() {
    if (_usesApiFeed) {
      return _realPosts;
    }
    switch (_selectedTabIndex) {
      case 0:
        return _demoService.getForYouPosts(hashtagFilter: _selectedHashtag);
      case 1:
        return _demoService.getFollowingPosts(hashtagFilter: _selectedHashtag);
      case 2:
        return _demoService.getSavedPosts(hashtagFilter: _selectedHashtag);
      default:
        return _demoService.getForYouPosts();
    }
  }

  Future<void> _onTabSelected(int index) async {
    if (_selectedTabIndex == index) return;
    if (_usesApiFeed && index == 1) return _showUnavailable('Following');
    if (_usesApiFeed && !_isRealMode && (index == 1 || index == 2)) {
      final authed = await TravelerAuthGate.requireLogin(
        context,
        actionDescription: index == 1
            ? 'view posts from people you follow'
            : 'view your saved community posts',
        storageService: widget.storageService,
      );
      if (!authed || !mounted) return;
      await _resolveStoredTravelerSession();
      if (!mounted) return;
    }
    setState(() {
      _selectedTabIndex = index;
      if (_usesApiFeed) _realPosts = const [];
    });
    if (_usesApiFeed) {
      await _loadRealFeed();
    }
  }

  void _onHashtagSelected(String tag) {
    setState(() {
      if (_selectedHashtag.toLowerCase() == tag.toLowerCase() &&
          tag != '#All') {
        _selectedHashtag = '#All';
      } else {
        _selectedHashtag = tag;
      }
    });
    if (_usesApiFeed) {
      _loadRealFeed();
    }
  }

  void _showUnavailable(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature is unavailable in this academic MVP.')),
    );
  }

  Future<void> _onOpenSearch() async {
    if (_usesApiFeed && ApiConstants.academicMvp) {
      var query = _feedSearch ?? '';
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Search community posts'),
          content: TextFormField(
            initialValue: query,
            autofocus: true,
            onChanged: (value) => query = value,
            onFieldSubmitted: (value) => Navigator.pop(context, value),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, ''),
                child: const Text('Clear')),
            TextButton(onPressed: () => Navigator.pop(context, query),
                child: const Text('Search')),
          ],
        ),
      );
      if (!mounted || result == null) return;
      setState(() {
        _feedSearch = result.trim();
        _selectedTabIndex = 0;
        _realPosts = const [];
      });
      await _loadRealFeed();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunitySearchScreen(
          usesApiFeed: _usesApiFeed,
          apiService: _usesApiFeed ? _apiService : null,
          authToken: _activeAuthToken,
          currentUserId: _currentUserId,
          storageService: widget.storageService,
        ),
      ),
    ).then((_) {
      if (!mounted) return;
      if (_usesApiFeed) {
        _loadRealFeed();
      } else {
        setState(() {});
      }
    });
  }

  void _onOpenNotifications() {
    if (_usesApiFeed) return _showUnavailable('Community notifications');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CommunityNotificationsSheet(),
    );
  }

  void _onOpenAuthorProfile(String authorId) {
    if (_usesApiFeed) return _showUnavailable('Community author profiles');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityAuthorProfileScreen(
          authorId: authorId,
          usesApiFeed: _usesApiFeed,
          apiService: _usesApiFeed ? _apiService : null,
          authToken: _activeAuthToken,
          currentUserId: _currentUserId,
          storageService: widget.storageService,
        ),
      ),
    ).then((_) {
      if (!mounted) return;
      if (_usesApiFeed) {
        _loadRealFeed();
      } else {
        setState(() {});
      }
    });
  }

  void _onOpenComments(CommunityPostModel post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommunityCommentsSheet(
        postId: post.id,
        initialComments: post.comments,
        usesApiFeed: _usesApiFeed,
        apiService: _usesApiFeed ? _apiService : null,
        authToken: _activeAuthToken,
        currentUserId: _currentUserId,
        storageService: widget.storageService,
        onCommentsCountChanged: (count) {
          if (!mounted) return;
          if (_usesApiFeed) {
            setState(() {
              _replaceRealPost(post.copyWith(commentsCount: count));
            });
          } else {
            setState(() {});
          }
        },
      ),
    );
  }

  Future<void> _onOpenCreatePost() async {
    if (widget.storageService != null && !_isRealMode) {
      final authed = await TravelerAuthGate.requireLogin(
        context,
        actionDescription: 'create community posts and upload photos',
        storageService: widget.storageService,
      );
      if (!authed || !mounted) return;
      await _resolveStoredTravelerSession();
      if (!mounted) return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateCommunityPostSheet(
        authToken: _activeAuthToken,
        apiService: _apiService,
        photoPicker: widget.photoPicker,
        onRealPostPublished: (_) {
          if (!mounted) return;
          setState(() {
            _feedSearch = null;
            _selectedTabIndex = 0;
            _selectedHashtag = '#All';
          });
          _loadRealFeed();
        },
        onPostPublished: () {
          setState(() {
            _selectedTabIndex =
                0; // Switch to For You feed to see new post immediately
            _selectedHashtag = '#All';
          });
        },
      ),
    );
  }

  void _onPostMoreOptions(CommunityPostModel post) {
    final isOwnPost = _usesApiFeed
        ? int.tryParse(post.author.id) == _currentUserId &&
              _currentUserId != null
        : post.author.id == CommunityDemoService.currentUserId;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 10),
            if (isOwnPost) ...[
              ListTile(
                key: const Key('menu_edit_post'),
                leading: const Icon(
                  Icons.edit_outlined,
                  color: Color(0xFF073B91),
                ),
                title: const Text(
                  'Edit Caption',
                  style: TextStyle(fontFamily: 'Inter'),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showEditCaptionDialog(post);
                },
              ),
              ListTile(
                key: const Key('menu_delete_post'),
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFDC2626),
                ),
                title: const Text(
                  'Delete Post',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Color(0xFFDC2626),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDeletePost(post);
                },
              ),
            ] else ...[
              if (!_usesApiFeed)
                ListTile(
                  key: const Key('menu_toggle_follow'),
                  leading: Icon(
                    _demoService.isFollowing(post.author.id)
                        ? Icons.person_remove_outlined
                        : Icons.person_add_alt_1_outlined,
                    color: const Color(0xFF073B91),
                  ),
                  title: Text(
                    _demoService.isFollowing(post.author.id)
                        ? 'Unfollow @${post.author.handle}'
                        : 'Follow @${post.author.handle}',
                    style: const TextStyle(fontFamily: 'Inter'),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _demoService.toggleFollow(post.author.id);
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _demoService.isFollowing(post.author.id)
                              ? 'Now following ${post.author.name}'
                              : 'Unfollowed ${post.author.name}',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ListTile(
                key: const Key('menu_report_post'),
                leading: const Icon(
                  Icons.flag_outlined,
                  color: Color(0xFFDC2626),
                ),
                title: const Text(
                  'Report Post',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Color(0xFFDC2626),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showReportDialog(post);
                },
              ),
              ListTile(
                key: const Key('menu_share_post'),
                leading: const Icon(
                  Icons.share_outlined,
                  color: Color(0xFF073B91),
                ),
                title: const Text(
                  'Share Post',
                  style: TextStyle(fontFamily: 'Inter'),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  CommunityShareDialog.show(context, post);
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  final Set<int> _pendingPostMutations = {};

  Future<void> _mutateLivePost(
    CommunityPostModel post,
    Future<void> Function(String token, int id) action,
  ) async {
    final id = int.tryParse(post.id);
    if (id == null || !_pendingPostMutations.add(id)) return;
    String? token;
    try {
      if (!await _ensureTravelerSignedIn('update Community') || !mounted) {
        return;
      }
      token = _activeAuthToken!;
      await action(token, id);
      if (mounted) await _loadRealFeed();
    } on ApiError catch (error) {
      if (error.statusCode == 401) await _expireSession(token);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this post. Try again.')),
        );
      }
    } finally {
      _pendingPostMutations.remove(id);
    }
  }

  void _showEditCaptionDialog(CommunityPostModel post) {
    final controller = TextEditingController(text: post.caption);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Edit Caption',
          style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Update your post caption...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF073B91),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              if (_usesApiFeed) {
                final caption = controller.text.trim();
                if (caption.isNotEmpty) {
                  _mutateLivePost(
                    post,
                    (token, id) => _apiService.updatePost(token, id, caption),
                  );
                }
                return;
              }
              _demoService.editPost(post.id, controller.text);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Post caption updated!'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmDeletePost(CommunityPostModel post) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Delete Post',
          style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to delete this travel post? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              if (_usesApiFeed) {
                _mutateLivePost(post, _apiService.deletePost);
                return;
              }
              _demoService.deletePost(post.id);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Post deleted from demo feed.'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showReportDialog(CommunityPostModel post) {
    final reasons = [
      'Spam or misleading',
      'Harassment or hate speech',
      'Inappropriate imagery',
      'False information',
    ];
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text(
          'Report Post',
          style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.bold),
        ),
        children: reasons
            .map(
              (r) => SimpleDialogOption(
                onPressed: () {
                  Navigator.pop(ctx);
                  if (_usesApiFeed) {
                    _mutateLivePost(
                      post,
                      (token, id) => _apiService.reportPost(token, id, r),
                    );
                    return;
                  }
                  _demoService.reportPost(post.id, r);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Thank you. This demo report has been recorded locally.',
                      ),
                      backgroundColor: Color(0xFF073B91),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Text(
                    r,
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13.5),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  void _onBottomNavSelected(int index) {
    if (index == 3) return; // Already on Community

    if (index == 0) {
      // Home
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (r) => false);
      }
    } else if (index == 1) {
      // Explore -> /artisan
      Navigator.pushReplacementNamed(context, '/artisan');
    } else if (index == 2) {
      // AI Planner -> /ai-planner
      Navigator.pushReplacementNamed(context, '/ai-planner');
    } else if (index == 4) {
      // Profile
      Navigator.pushReplacementNamed(context, '/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final posts = _getCurrentFeedPosts();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              // 1. White Community Header
              _buildHeader(context),

              const SizedBox(height: 10),

              if (_usesApiFeed && _selectedTabIndex == 0 && (_feedSearch?.isNotEmpty ?? false))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InputChip(
                    label: Text('Search: $_feedSearch'),
                    onDeleted: () {
                      setState(() {
                        _feedSearch = null;
                        _realPosts = const [];
                      });
                      _loadRealFeed();
                    },
                  ),
                ),
              // 2. Feed Navigation Tabs (For You, Following, Saved)
              _buildFeedTabs(),

              const SizedBox(height: 12),

              // 3. Trending Hashtags Bar
              if (!_usesApiFeed)
                TrendingHashtagsBar(
                  hashtags: CommunityDemoService.trendingHashtags,
                  selectedHashtag: _selectedHashtag,
                  onHashtagSelected: _onHashtagSelected,
                ),

              const SizedBox(height: 8),

              // 4. Community Posts Feed
              Expanded(
                child: _usesApiFeed && _isLoadingRealFeed && posts.isEmpty
                    ? const Center(
                        key: Key('community_real_loading'),
                        child: CircularProgressIndicator(
                          color: Color(0xFF073B91),
                        ),
                      )
                    : _usesApiFeed && _realFeedError != null && posts.isEmpty
                    ? Center(
                        key: const Key('community_real_error'),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _realFeedError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _loadRealFeed,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : posts.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: () async {
                          if (_usesApiFeed) {
                            await _loadRealFeed();
                          } else {
                            setState(() {});
                          }
                        },
                        color: const Color(0xFF073B91),
                        child: ListView.builder(
                          key: const Key('community_feed_list'),
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 80.0),
                          itemCount: posts.length,
                          itemBuilder: (context, index) {
                            final post = posts[index];
                            return CommunityPostCard(
                              post: post,
                              onLike: () async {
                                if (_usesApiFeed) {
                                  await _toggleRealLike(post);
                                  return;
                                }
                                _demoService.toggleLike(post.id);
                                setState(() {});
                              },
                              onSave: () async {
                                if (_usesApiFeed) {
                                  await _toggleRealSave(post);
                                  return;
                                }
                                _demoService.toggleSave(post.id);
                                setState(() {});
                              },
                              onComment: () => _onOpenComments(post),
                              onShare: () =>
                                  CommunityShareDialog.show(context, post),
                              onAuthorTap: _usesApiFeed ? null : () =>
                                  _onOpenAuthorProfile(post.author.id),
                              onMoreOptions: () => _onPostMoreOptions(post),
                              onWorkshopTap: () =>
                                  Navigator.pushNamed(context, '/artisan'),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),

        // 5. Floating Royal-Blue Compose Post Button
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: AnimatedScale(
            scale: _composeScale,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            child: GestureDetector(
              key: const Key('community_create_post_btn'),
              onTapDown: (_) => setState(() => _composeScale = 0.90),
              onTapUp: (_) => setState(() => _composeScale = 1.0),
              onTapCancel: () => setState(() => _composeScale = 1.0),
              onTap: _onOpenCreatePost,
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF073B91),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF073B91).withAlpha(80),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.edit_outlined,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ),

        // 6. Bottom Navigation Bar with Community tab highlighted (index 3)
        bottomNavigationBar: widget.showBottomNav
            ? HomeBottomNavigationBar(
                currentIndex: 3,
                onTabSelected: _onBottomNavSelected,
              )
            : null,
      ),
    );
  }

  /// White Community Header
  /// Left: CeylonGo brand text + divider + "Community" heading
  /// Right: Search, Notification bell with badge dot, and Profile avatar
  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          // Left: Brand + Community Title with auto scale-down for narrow viewports
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'CeylonGo',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF082B5C),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 18,
                    width: 1.5,
                    color: const Color(0xFFCBD5E1),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Community',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF073B91),
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Right Controls: Search, Notification bell, Avatar
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Search Icon Button
              IconButton(
                key: const Key('community_search_btn'),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: const EdgeInsets.all(6),
                icon: const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF082B5C),
                  size: 22,
                ),
                splashRadius: 20,
                onPressed: _onOpenSearch,
              ),

              // Notification Bell with Indicator Dot
              IconButton(
                key: const Key('community_notifications_btn'),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: const EdgeInsets.all(6),
                splashRadius: 20,
                icon: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      color: Color(0xFF082B5C),
                      size: 22,
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF073B91),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
                onPressed: _onOpenNotifications,
              ),

              const SizedBox(width: 4),

              // Circular Profile Avatar -> /profile
              GestureDetector(
                key: const Key('community_profile_avatar'),
                onTap: () => Navigator.pushNamed(context, '/profile'),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFEEF4FF),
                    border: Border.all(
                      color: const Color(0xFFBFDBFE),
                      width: 1.5,
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'DT',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF073B91),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Feed Navigation Tabs: For You, Following, Saved
  /// Selected tab styled as royal blue pill with white text
  Widget _buildFeedTabs() {
    final tabs = {0: 'For You', if (!_usesApiFeed) 1: 'Following', 2: 'Saved'};

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        height: 42,
        padding: const EdgeInsets.all(3.0),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: tabs.keys.map((index) {
            final isSelected = _selectedTabIndex == index;
            final keyName = index == 0
                ? 'tab_for_you'
                : index == 1
                ? 'tab_following'
                : 'tab_saved';

            return Expanded(
              child: GestureDetector(
                key: Key(keyName),
                onTap: () => _onTabSelected(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF073B91)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: const Color(0xFF073B91).withAlpha(40),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      tabs[index]!,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// Empty State for Following / Saved when filtered or empty
  Widget _buildEmptyState() {
    if (_usesApiFeed && _selectedTabIndex == 0 && (_feedSearch?.isNotEmpty ?? false)) {
      return const Center(child: Text('No posts match this search.'));
    }

    String title = 'No posts found';
    String description = 'Try selecting another hashtag or check back later.';
    IconData icon = Icons.feed_outlined;

    if (_selectedTabIndex == 1) {
      title = 'No posts from followed accounts';
      description = 'Follow Sri Lankan travelers or verified artisan workshops to see their stories here!';
      icon = Icons.people_outline_rounded;
    } else if (_selectedTabIndex == 2) {
      title = 'No saved posts yet';
      description = 'Tap the bookmark icon on any community post to save travel tips and recommendations!';
      icon = Icons.bookmark_border_rounded;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 54, color: const Color(0xFF94A3B8)),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF082B5C),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            if (_selectedHashtag != '#All') ...[
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => _onHashtagSelected('#All'),
                child: const Text('Clear Hashtag Filter'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
