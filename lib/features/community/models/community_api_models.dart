// Strongly typed models and client-side media validation for CeylonGo
// Travel Community FastAPI endpoints (`/api/v1/community/*`).

import 'dart:typed_data';

import '../../../core/constants/api_constants.dart';
import 'community_author_model.dart';
import 'community_comment_model.dart';
import 'community_post_model.dart';

class CommunityMediaValidationException implements Exception {
  final String message;
  const CommunityMediaValidationException(this.message);

  @override
  String toString() => message;
}

/// Validates community photos against verified backend limits:
/// - Max 10 photos per post (`DEFAULT_MAX_PHOTOS_PER_POST`)
/// - Max 5 MB per photo (`DEFAULT_MAX_MEDIA_BYTES`)
/// - Allowed formats: JPEG, PNG, WEBP (verified by extension/MIME + magic bytes)
class CommunityMediaValidator {
  static const int maxPhotosPerPost = ApiConstants.academicMvp ? 6 : 10;
  static const int maxFileBytes = 5 * 1024 * 1024;
  static const Set<String> allowedExtensions = {'.jpg', '.jpeg', '.png', '.webp'};
  static const Set<String> allowedMimeTypes = {
    'image/jpeg',
    'image/jpg',
    'image/png',
    'image/webp',
  };

  /// Validates bytes, extension/MIME, and magic-byte image signature.
  /// Returns canonical `(extension, mimeType)`.
  static ({String extension, String mimeType}) validate({
    required Uint8List bytes,
    required String filename,
    String? mimeType,
  }) {
    if (bytes.isEmpty) {
      throw const CommunityMediaValidationException(
        'Selected image file is empty.',
      );
    }
    if (bytes.length > maxFileBytes) {
      throw const CommunityMediaValidationException(
        'Image exceeds the 5 MB maximum upload size.',
      );
    }

    final detected = detectImageSignature(bytes);
    if (detected == null) {
      throw const CommunityMediaValidationException(
        'Unsupported or corrupted image. Use a valid JPEG, PNG, or WEBP photo.',
      );
    }

    final cleanName = filename.trim().toLowerCase();
    final dotIndex = cleanName.lastIndexOf('.');
    if (dotIndex != -1) {
      final ext = cleanName.substring(dotIndex);
      if (!allowedExtensions.contains(ext)) {
        throw const CommunityMediaValidationException(
          'Unsupported file extension. Use JPG, PNG, or WEBP.',
        );
      }
    }

    if (mimeType != null && mimeType.trim().isNotEmpty) {
      final normMime = mimeType.trim().toLowerCase();
      if (!allowedMimeTypes.contains(normMime)) {
        throw const CommunityMediaValidationException(
          'Unsupported image MIME type. Use JPEG, PNG, or WEBP.',
        );
      }
    }

    return detected;
  }

  /// Checks JPEG (`FF D8 FF`), PNG (`89 50 4E 47 0D 0A 1A 0A`),
  /// and WEBP (`RIFF....WEBP`) magic bytes without decompressing pixels.
  static ({String extension, String mimeType})? detectImageSignature(
    Uint8List bytes,
  ) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (extension: '.jpg', mimeType: 'image/jpeg');
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return (extension: '.png', mimeType: 'image/png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      // P
      return (extension: '.webp', mimeType: 'image/webp');
    }
    return null;
  }
}

/// Represents a gallery photo selected for upload (and its server-confirmed state).
class SelectedCommunityPhoto {
  final Uint8List bytes;
  final String safeFilename;
  final String mimeType;
  final CommunityApiMedia? uploadedMedia;
  final String? uploadError;

  const SelectedCommunityPhoto({
    required this.bytes,
    required this.safeFilename,
    required this.mimeType,
    this.uploadedMedia,
    this.uploadError,
  });

  bool get isUploaded => uploadedMedia != null;

  SelectedCommunityPhoto copyWith({
    CommunityApiMedia? uploadedMedia,
    String? uploadError,
    bool clearError = false,
  }) {
    return SelectedCommunityPhoto(
      bytes: bytes,
      safeFilename: safeFilename,
      mimeType: mimeType,
      uploadedMedia: uploadedMedia ?? this.uploadedMedia,
      uploadError: clearError ? null : (uploadError ?? this.uploadError),
    );
  }
}

/// Resolves relative backend media paths (e.g. `/api/v1/uploads/community/...`)
/// against [ApiConstants.baseUrl] while leaving absolute `http(s)` URLs intact.
String resolveCommunityMediaUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return '';
  final parsed = Uri.tryParse(trimmed);
  if (parsed != null && parsed.hasScheme) {
    return trimmed;
  }
  final base = ApiConstants.baseUrl.replaceAll(RegExp(r'/$'), '');
  final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
  return '$base$path';
}

class CommunityApiMedia {
  final int id;
  final int postId;
  final String mediaType;
  final String mediaUrl;
  final int displayOrder;
  final DateTime? createdAt;

  const CommunityApiMedia({
    required this.id,
    required this.postId,
    required this.mediaType,
    required this.mediaUrl,
    required this.displayOrder,
    this.createdAt,
  });

  String get resolvedUrl => resolveCommunityMediaUrl(mediaUrl);

  factory CommunityApiMedia.fromJson(Map<String, dynamic> json) {
    return CommunityApiMedia(
      id: (json['id'] as num?)?.toInt() ?? 0,
      postId: (json['post_id'] as num?)?.toInt() ?? 0,
      mediaType: (json['media_type'] as String?) ?? 'image',
      mediaUrl: (json['image_url'] as String?) ?? (json['media_url'] as String?) ?? '',
      displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

class CommunityApiAuthor {
  final int id;
  final String fullName;
  final String role;
  final bool isVerifiedProvider;
  final String? businessName;

  const CommunityApiAuthor({
    required this.id,
    required this.fullName,
    required this.role,
    required this.isVerifiedProvider,
    this.businessName,
  });

  factory CommunityApiAuthor.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const CommunityApiAuthor(
        id: 0,
        fullName: 'CeylonGo Traveler',
        role: 'traveler',
        isVerifiedProvider: false,
      );
    }
    return CommunityApiAuthor(
      id: (json['id'] as num?)?.toInt() ?? 0,
      fullName: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? (json['full_name'] as String).trim()
          : 'CeylonGo Traveler',
      role: (json['author_type'] ?? json['role'])?.toString() ?? 'traveler',
      isVerifiedProvider: json['is_verified_provider'] == true,
      businessName: (json['provider_business_name'] ?? json['business_name'])?.toString(),
    );
  }
}

class CommunityApiPost {
  final int id;
  final int authorId;
  final CommunityApiAuthor author;
  final String content;
  final String? locationTag;
  final String? district;
  final int likesCount;
  final int commentsCount;
  final bool isPublished;
  final bool isPromotional;
  final bool isFeatured;
  final bool isLiked;
  final bool isSaved;
  final List<CommunityApiMedia> media;
  final List<String> hashtags;
  final DateTime? createdAt;

  const CommunityApiPost({
    required this.id,
    required this.authorId,
    required this.author,
    required this.content,
    this.locationTag,
    this.district,
    required this.likesCount,
    required this.commentsCount,
    required this.isPublished,
    required this.isPromotional,
    required this.isFeatured,
    required this.isLiked,
    required this.isSaved,
    required this.media,
    required this.hashtags,
    this.createdAt,
  });

  factory CommunityApiPost.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num?)?.toInt();
    if (id == null || id <= 0) {
      throw const FormatException('Missing valid community post ID.');
    }

    final rawMedia = json['media'];
    final mediaList = <CommunityApiMedia>[];
    if (rawMedia is List) {
      for (final item in rawMedia) {
        if (item is Map) {
          mediaList.add(
            CommunityApiMedia.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final rawTags = json['hashtags'];
    final tagsList = <String>[];
    if (rawTags is List) {
      for (final item in rawTags) {
        if (item is Map && item['tag'] is String) {
          final t = (item['tag'] as String).trim();
          if (t.isNotEmpty) tagsList.add(t.startsWith('#') ? t : '#$t');
        } else if (item is String && item.trim().isNotEmpty) {
          final t = item.trim();
          tagsList.add(t.startsWith('#') ? t : '#$t');
        }
      }
    }

    final rawAuthor = json['author'];
    return CommunityApiPost(
      id: id,
      authorId: (json['author_id'] as num?)?.toInt() ?? 0,
      author: CommunityApiAuthor.fromJson(
        rawAuthor is Map ? Map<String, dynamic>.from(rawAuthor) : null,
      ),
      content: ((json['body'] ?? json['content']) as String?) ?? '',
      locationTag: json['location_tag'] as String?,
      district: json['district'] as String?,
      likesCount: (json['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (json['comments_count'] as num?)?.toInt() ?? 0,
      isPublished: json['is_published'] != false,
      isPromotional: json['is_promotional'] == true,
      isFeatured: json['is_featured'] == true,
      isLiked: (json['viewer_has_liked'] ?? json['is_liked']) == true,
      isSaved: (json['viewer_has_saved'] ?? json['is_saved']) == true,
      media: mediaList,
      hashtags: tagsList,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

class CommunityApiFeedResponse {
  final List<CommunityApiPost> items;
  final int total;
  final int page;
  final int pageSize;
  final bool hasNext;

  const CommunityApiFeedResponse({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.hasNext,
  });

  factory CommunityApiFeedResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items in community feed response.');
    }
    final items = rawItems
        .whereType<Map>()
        .map((e) => CommunityApiPost.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return CommunityApiFeedResponse(
      items: items,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['page_size'] as num?)?.toInt() ?? 20,
      hasNext: json['has_next'] == true,
    );
  }
}

class CommunityLikeResponseModel {
  final int postId;
  final bool liked;
  final int likesCount;

  const CommunityLikeResponseModel({
    required this.postId,
    required this.liked,
    required this.likesCount,
  });

  factory CommunityLikeResponseModel.fromJson(Map<String, dynamic> json) {
    final postId = (json['post_id'] as num?)?.toInt();
    if (postId == null || postId <= 0) {
      throw const FormatException('Missing post_id in like response.');
    }
    return CommunityLikeResponseModel(
      postId: postId,
      liked: json['liked'] == true,
      likesCount: (json['likes_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class CommunitySaveResponseModel {
  final int postId;
  final bool saved;

  const CommunitySaveResponseModel({
    required this.postId,
    required this.saved,
  });

  factory CommunitySaveResponseModel.fromJson(Map<String, dynamic> json) {
    final postId = (json['post_id'] as num?)?.toInt();
    if (postId == null || postId <= 0) {
      throw const FormatException('Missing post_id in save response.');
    }
    return CommunitySaveResponseModel(
      postId: postId,
      saved: json['saved'] == true,
    );
  }
}

class CommunityApiCommentModel {
  final int id;
  final int postId;
  final int authorId;
  final CommunityApiAuthor author;
  final int? parentCommentId;
  final String content;
  final bool isRedacted;
  final int replyCount;
  final List<CommunityApiCommentModel> replies;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CommunityApiCommentModel({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.author,
    this.parentCommentId,
    required this.content,
    required this.isRedacted,
    required this.replyCount,
    required this.replies,
    this.createdAt,
    this.updatedAt,
  });

  factory CommunityApiCommentModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num?)?.toInt();
    if (id == null || id <= 0) {
      throw const FormatException('Missing comment ID in comment response.');
    }
    final rawReplies = json['replies'];
    final repliesList = <CommunityApiCommentModel>[];
    if (rawReplies is List) {
      for (final item in rawReplies) {
        if (item is Map) {
          repliesList.add(
            CommunityApiCommentModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    final rawAuthor = json['author'];
    return CommunityApiCommentModel(
      id: id,
      postId: (json['post_id'] as num?)?.toInt() ?? 0,
      authorId: (json['author_id'] as num?)?.toInt() ?? 0,
      author: CommunityApiAuthor.fromJson(
        rawAuthor is Map ? Map<String, dynamic>.from(rawAuthor) : null,
      ),
      parentCommentId: (json['parent_comment_id'] as num?)?.toInt(),
      content: ((json['body'] ?? json['content']) as String?) ?? '',
      isRedacted: json['is_redacted'] == true,
      replyCount: (json['reply_count'] as num?)?.toInt() ?? repliesList.length,
      replies: repliesList,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] is String
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }
}

class CommunityCommentListResponseModel {
  final int postId;
  final List<CommunityApiCommentModel> items;
  final int total;
  final int totalCommentsOnPost;
  final int page;
  final int pageSize;
  final int totalPages;
  final bool hasNext;
  final bool hasPrevious;

  const CommunityCommentListResponseModel({
    required this.postId,
    required this.items,
    required this.total,
    required this.totalCommentsOnPost,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    required this.hasNext,
    required this.hasPrevious,
  });

  factory CommunityCommentListResponseModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items in comments response.');
    }
    final items = rawItems
        .whereType<Map>()
        .map((e) => CommunityApiCommentModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return CommunityCommentListResponseModel(
      postId: (json['post_id'] as num?)?.toInt() ?? 0,
      items: items,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      totalCommentsOnPost:
          ((json['total_comments_on_post'] ?? json['total']) as num?)?.toInt() ?? items.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['page_size'] as num?)?.toInt() ?? 20,
      totalPages: (json['total_pages'] as num?)?.toInt() ?? 1,
      hasNext: json['has_next'] == true,
      hasPrevious: json['has_previous'] == true,
    );
  }
}

class CommunityCommentDeleteResponseModel {
  final bool deleted;
  final int commentId;
  final int postId;
  final int commentsCount;
  final String deletionMode;
  final String detail;

  const CommunityCommentDeleteResponseModel({
    required this.deleted,
    required this.commentId,
    required this.postId,
    required this.commentsCount,
    required this.deletionMode,
    required this.detail,
  });

  factory CommunityCommentDeleteResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return CommunityCommentDeleteResponseModel(
      deleted: json['deleted'] != false,
      commentId: (json['comment_id'] as num?)?.toInt() ?? 0,
      postId: (json['post_id'] as num?)?.toInt() ?? 0,
      commentsCount: (json['comments_count'] as num?)?.toInt() ?? 0,
      deletionMode: (json['deletion_mode'] as String?) ?? 'hard_deleted',
      detail: (json['detail'] as String?) ?? 'Comment deleted.',
    );
  }
}

class CommunityPersonSearchResultModel {
  final int id;
  final String fullName;
  final String role;
  final bool isVerifiedProvider;
  final String? businessName;
  final String? providerType;
  final String? district;
  final int postsCount;
  final int followersCount;
  final bool isFollowing;

  const CommunityPersonSearchResultModel({
    required this.id,
    required this.fullName,
    required this.role,
    required this.isVerifiedProvider,
    this.businessName,
    this.providerType,
    this.district,
    required this.postsCount,
    required this.followersCount,
    required this.isFollowing,
  });

  factory CommunityPersonSearchResultModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num?)?.toInt();
    if (id == null || id <= 0) {
      throw const FormatException('Missing valid user ID in person search result.');
    }
    return CommunityPersonSearchResultModel(
      id: id,
      fullName: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? (json['full_name'] as String).trim()
          : 'CeylonGo Traveler',
      role: (json['author_type'] ?? json['role'])?.toString() ?? 'traveler',
      isVerifiedProvider: json['is_verified_provider'] == true,
      businessName: (json['provider_business_name'] ?? json['business_name'])?.toString(),
      providerType: json['provider_type'] as String?,
      district: json['district'] as String?,
      postsCount: (json['posts_count'] as num?)?.toInt() ?? 0,
      followersCount: (json['followers_count'] as num?)?.toInt() ?? 0,
      isFollowing: json['is_following'] == true,
    );
  }
}

class CommunityHashtagModel {
  final String tag;
  final int usageCount;

  const CommunityHashtagModel({
    required this.tag,
    required this.usageCount,
  });

  factory CommunityHashtagModel.fromJson(Map<String, dynamic> json) {
    final rawTag = (json['tag'] as String?)?.trim() ?? '';
    final normalized = rawTag.isEmpty
        ? ''
        : (rawTag.startsWith('#') ? rawTag : '#$rawTag');
    return CommunityHashtagModel(
      tag: normalized,
      usageCount: (json['usage_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class CommunitySearchResponseModel {
  final String query;
  final String searchType;
  final int page;
  final int pageSize;
  final List<CommunityApiPost> posts;
  final int postsTotal;
  final List<CommunityPersonSearchResultModel> people;
  final int peopleTotal;
  final List<CommunityHashtagModel> hashtags;
  final int hashtagsTotal;

  const CommunitySearchResponseModel({
    required this.query,
    required this.searchType,
    required this.page,
    required this.pageSize,
    required this.posts,
    required this.postsTotal,
    required this.people,
    required this.peopleTotal,
    required this.hashtags,
    required this.hashtagsTotal,
  });

  factory CommunitySearchResponseModel.fromJson(Map<String, dynamic> json) {
    final rawPosts = json['posts'];
    final posts = rawPosts is List
        ? rawPosts
            .whereType<Map>()
            .map((e) => CommunityApiPost.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <CommunityApiPost>[];

    final rawPeople = json['people'];
    final people = rawPeople is List
        ? rawPeople
            .whereType<Map>()
            .map(
              (e) => CommunityPersonSearchResultModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : const <CommunityPersonSearchResultModel>[];

    final rawHashtags = json['hashtags'];
    final hashtags = rawHashtags is List
        ? rawHashtags
            .whereType<Map>()
            .map((e) => CommunityHashtagModel.fromJson(Map<String, dynamic>.from(e)))
            .where((h) => h.tag.isNotEmpty)
            .toList()
        : const <CommunityHashtagModel>[];

    return CommunitySearchResponseModel(
      query: (json['query'] as String?) ?? '',
      searchType: (json['search_type'] as String?) ?? 'all',
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['page_size'] as num?)?.toInt() ?? 20,
      posts: posts,
      postsTotal: (json['posts_total'] as num?)?.toInt() ?? posts.length,
      people: people,
      peopleTotal: (json['people_total'] as num?)?.toInt() ?? people.length,
      hashtags: hashtags,
      hashtagsTotal: (json['hashtags_total'] as num?)?.toInt() ?? hashtags.length,
    );
  }
}

class CommunityProfileResponseModel {
  final int id;
  final String fullName;
  final String role;
  final bool isVerifiedProvider;
  final String? businessName;
  final String? providerType;
  final String? district;
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final bool isFollowing;
  final DateTime? createdAt;
  final CommunityApiFeedResponse posts;

  const CommunityProfileResponseModel({
    required this.id,
    required this.fullName,
    required this.role,
    required this.isVerifiedProvider,
    this.businessName,
    this.providerType,
    this.district,
    required this.postsCount,
    required this.followersCount,
    required this.followingCount,
    required this.isFollowing,
    this.createdAt,
    required this.posts,
  });

  factory CommunityProfileResponseModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num?)?.toInt();
    if (id == null || id <= 0) {
      throw const FormatException('Missing valid user ID in profile response.');
    }
    final rawPosts = json['posts'];
    if (rawPosts is! Map) {
      throw const FormatException('Missing posts in profile response.');
    }
    return CommunityProfileResponseModel(
      id: id,
      fullName: (json['full_name'] as String?)?.trim().isNotEmpty == true
          ? (json['full_name'] as String).trim()
          : 'CeylonGo Traveler',
      role: (json['author_type'] ?? json['role'])?.toString() ?? 'traveler',
      isVerifiedProvider: json['is_verified_provider'] == true,
      businessName: (json['provider_business_name'] ?? json['business_name'])?.toString(),
      providerType: json['provider_type'] as String?,
      district: json['district'] as String?,
      postsCount: (json['posts_count'] as num?)?.toInt() ?? 0,
      followersCount: (json['followers_count'] as num?)?.toInt() ?? 0,
      followingCount: (json['following_count'] as num?)?.toInt() ?? 0,
      isFollowing: json['is_following'] == true,
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      posts: CommunityApiFeedResponse.fromJson(
        Map<String, dynamic>.from(rawPosts),
      ),
    );
  }
}

class CommunityFollowResponseModel {
  final int targetUserId;
  final bool following;
  final int followersCount;
  final int followingCount;

  const CommunityFollowResponseModel({
    required this.targetUserId,
    required this.following,
    required this.followersCount,
    required this.followingCount,
  });

  factory CommunityFollowResponseModel.fromJson(Map<String, dynamic> json) {
    final targetId = (json['target_user_id'] as num?)?.toInt();
    if (targetId == null || targetId <= 0) {
      throw const FormatException('Missing target_user_id in follow response.');
    }
    return CommunityFollowResponseModel(
      targetUserId: targetId,
      following: json['following'] == true,
      followersCount: (json['followers_count'] as num?)?.toInt() ?? 0,
      followingCount: (json['following_count'] as num?)?.toInt() ?? 0,
    );
  }
}

String _initialsFromName(String name) {
  final parts = name.trim().split(' ').where((p) => p.isNotEmpty).toList();
  if (parts.length >= 2) {
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
  return name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'T';
}

/// Maps a FastAPI [CommunityApiPost] into the UI [CommunityPostModel].
CommunityPostModel mapCommunityApiPost(CommunityApiPost post) {
  final name = post.author.fullName;
  return CommunityPostModel(
    id: post.id.toString(),
    author: CommunityAuthorModel(
      id: post.authorId.toString(),
      name: name,
      handle: name.toLowerCase().replaceAll(RegExp(r'\s+'), '_'),
      initials: _initialsFromName(name),
      isVerifiedProvider: post.author.isVerifiedProvider,
      providerBadgeLabel: post.author.businessName,
      bio: '',
      location: post.district ?? post.locationTag ?? 'Sri Lanka',
      followersCount: 0,
      followingCount: 0,
      postCount: 0,
    ),
    caption: post.content,
    hashtags: post.hashtags,
    location: post.locationTag ?? post.district ?? 'Sri Lanka',
    imageUrl: post.media.isNotEmpty ? post.media.first.resolvedUrl : null,
    createdAt: post.createdAt ?? DateTime.now(),
    likesCount: post.likesCount,
    commentsCount: post.commentsCount,
    isLikedByDemoUser: post.isLiked,
    isSavedByDemoUser: post.isSaved,
  );
}

/// Flattens threaded [CommunityApiCommentModel] items into UI [CommunityCommentModel] rows.
List<CommunityCommentModel> flattenCommunityApiComments(
  List<CommunityApiCommentModel> items,
) {
  final result = <CommunityCommentModel>[];

  void visit(
    CommunityApiCommentModel comment, {
    String? parentAuthorName,
  }) {
    result.add(
      CommunityCommentModel(
        id: comment.id.toString(),
        postId: comment.postId.toString(),
        authorId: comment.authorId.toString(),
        authorName: comment.author.fullName,
        authorInitials: _initialsFromName(comment.author.fullName),
        isVerified: comment.author.isVerifiedProvider,
        text: comment.content,
        createdAt: comment.createdAt ?? DateTime.now(),
        replyToCommentId: comment.parentCommentId?.toString(),
        replyToAuthorName: parentAuthorName,
      ),
    );
    for (final reply in comment.replies) {
      visit(reply, parentAuthorName: comment.author.fullName);
    }
  }

  for (final item in items) {
    visit(item);
  }
  return result;
}

