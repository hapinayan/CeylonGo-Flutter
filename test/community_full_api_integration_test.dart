import 'package:ceylongo/core/constants/api_constants.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ceylongo/core/services/secure_storage_service.dart';
import 'package:ceylongo/core/theme/app_theme.dart';
import 'package:ceylongo/features/auth/models/api_error.dart';
import 'package:ceylongo/features/auth/models/user_model.dart';
import 'package:ceylongo/features/community/screens/community_author_profile_screen.dart';
import 'package:ceylongo/features/community/screens/community_feed_screen.dart';
import 'package:ceylongo/features/community/screens/community_search_screen.dart';
import 'package:ceylongo/features/community/services/community_api_service.dart';
import 'package:ceylongo/features/community/widgets/community_comments_sheet.dart';

class _TestMemoryStorage extends SecureStorageService {
  String? token;
  UserModel? user;

  _TestMemoryStorage({this.token, this.user});

  @override
  Future<String?> getToken() async => token;

  @override
  Future<UserModel?> getUser() async => user;
}

Map<String, dynamic> _sampleApiPost({
  int id = 101,
  int authorId = 7,
  String authorName = 'Nimal Silva',
  String content = 'Sunrise hike at Ella Rock!',
  int likesCount = 4,
  int commentsCount = 1,
  bool isLiked = false,
  bool isSaved = false,
}) {
  return {
    'id': id,
    'author_id': authorId,
    'content': content,
    'location_tag': 'Ella',
    'district': 'Badulla',
    'hashtags': ['Ella', 'SriLanka'],
    'likes_count': likesCount,
    'comments_count': commentsCount,
    'is_published': true,
    'is_liked': isLiked,
    'is_saved': isSaved,
    'created_at': '2026-11-28T06:00:00Z',
    'author': {
      'id': authorId,
      'full_name': authorName,
      'role': 'traveler',
      'is_verified_provider': false,
    },
    'media': [],
  };
}

void main() {
  group('CommunityApiService Engagement, Search & Profile Tests', () {
    test('likePost & unlikePost call PUT and DELETE with Bearer token', () async {
      final calls = <String>[];
      final service = CommunityApiService(
        client: MockClient((req) async {
          calls.add('${req.method} ${req.url.path}');
          expect(req.headers['Authorization'], 'Bearer real-jwt');
          if (req.method == 'PUT' && req.url.path == '/api/v1/community/posts/101/like') {
            return http.Response(
              jsonEncode({'post_id': 101, 'liked': true, 'likes_count': 5}),
              200,
            );
          }
          if (req.method == 'DELETE' && req.url.path == '/api/v1/community/posts/101/like') {
            return http.Response(
              jsonEncode({'post_id': 101, 'liked': false, 'likes_count': 4}),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final liked = await service.likePost(authToken: 'real-jwt', postId: 101);
      expect(liked.postId, 101);
      expect(liked.liked, isTrue);
      expect(liked.likesCount, 5);

      final unliked = await service.unlikePost(authToken: 'real-jwt', postId: 101);
      expect(unliked.liked, isFalse);
      expect(unliked.likesCount, 4);
      expect(calls, [
        'PUT /api/v1/community/posts/101/like',
        'DELETE /api/v1/community/posts/101/like',
      ]);
    });

    test('savePost, unsavePost & getSavedPosts use /save and /saved endpoints', () async {
      final service = CommunityApiService(
        client: MockClient((req) async {
          expect(req.headers['Authorization'], 'Bearer real-jwt');
          if (req.method == 'PUT' && req.url.path == '/api/v1/community/posts/101/save') {
            return http.Response(jsonEncode({'post_id': 101, 'saved': true}), 200);
          }
          if (req.method == 'DELETE' && req.url.path == '/api/v1/community/posts/101/save') {
            return http.Response(jsonEncode({'post_id': 101, 'saved': false}), 200);
          }
          if (req.method == 'GET' && req.url.path == '/api/v1/community/saved') {
            return http.Response(
              jsonEncode({
                'items': [_sampleApiPost(isSaved: true)],
                'total': 1,
                'page': 1,
                'page_size': 20,
                'total_pages': 1,
                'has_next': false,
                'has_previous': false,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final saved = await service.savePost(authToken: 'real-jwt', postId: 101);
      expect(saved.saved, isTrue);

      final list = await service.getSavedPosts(authToken: 'real-jwt');
      expect(list.items, hasLength(1));
      expect(list.items.first.isSaved, isTrue);

      final unsaved = await service.unsavePost(authToken: 'real-jwt', postId: 101);
      expect(unsaved.saved, isFalse);
    });

    test('getPostComments, createComment & deleteComment parse threaded comments', () async {
      final service = CommunityApiService(
        client: MockClient((req) async {
          if (req.method == 'GET' && req.url.path == '/api/v1/community/posts/101/comments') {
            return http.Response(
              jsonEncode({
                'post_id': 101,
                'items': [
                  {
                    'id': 501,
                    'post_id': 101,
                    'author_id': 12,
                    'author': {'id': 12, 'full_name': 'Amaya Fernando'},
                    'parent_comment_id': null,
                    'content': 'Best trail in Badulla!',
                    'is_redacted': false,
                    'reply_count': 1,
                    'replies': [
                      {
                        'id': 502,
                        'post_id': 101,
                        'author_id': 7,
                        'author': {'id': 7, 'full_name': 'Nimal Silva'},
                        'parent_comment_id': 501,
                        'content': 'Agreed, go early!',
                        'is_redacted': false,
                        'reply_count': 0,
                        'replies': [],
                        'created_at': '2026-11-28T07:05:00Z',
                      },
                    ],
                    'created_at': '2026-11-28T07:00:00Z',
                  },
                ],
                'total': 1,
                'total_comments_on_post': 2,
                'page': 1,
                'page_size': 20,
                'total_pages': 1,
                'has_next': false,
                'has_previous': false,
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/api/v1/community/posts/101/comments') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['body'], 'Awesome view!');
            expect(body.containsKey('content'), isFalse);
            expect(body['parent_comment_id'], ApiConstants.academicMvp ? null : 501);
            return http.Response(
              jsonEncode({
                'id': 503,
                'post_id': 101,
                'author_id': 99,
                'author': {'id': 99, 'full_name': 'Kavindu Perera'},
                'parent_comment_id': ApiConstants.academicMvp ? null : 501,
                'content': 'Awesome view!',
                'is_redacted': false,
                'reply_count': 0,
                'replies': [],
                'created_at': '2026-11-28T08:00:00Z',
              }),
              201,
            );
          }
          if (req.method == 'DELETE' && req.url.path == '/api/v1/community/comments/503') {
            return http.Response(
              jsonEncode({
                'deleted': true,
                'comment_id': 503,
                'post_id': 101,
                'comments_count': 2,
                'deletion_mode': 'hard_deleted',
                'detail': 'Comment deleted.',
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final comments = await service.getPostComments(postId: 101);
      expect(comments.totalCommentsOnPost, 2);
      expect(comments.items.first.replies, hasLength(1));

      final created = await service.createComment(
        authToken: 'real-jwt',
        postId: 101,
        content: 'Awesome view!',
        parentCommentId: 501,
      );
      expect(created.id, 503);
      expect(created.parentCommentId, ApiConstants.academicMvp ? null : 501);

      final deleted = await service.deleteComment(
        authToken: 'real-jwt',
        commentId: 503,
      );
      expect(deleted.deleted, isTrue);
      expect(deleted.commentsCount, 2);
    });

    test('searchCommunity, getPublicProfile, followUser & unfollowUser parse responses', () async {
      final service = CommunityApiService(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/community/search') {
            expect(req.url.queryParameters['q'], 'Ella');
            return http.Response(
              jsonEncode({
                'query': 'Ella',
                'search_type': 'all',
                'page': 1,
                'page_size': 20,
                'posts': [_sampleApiPost()],
                'posts_total': 1,
                'people': [
                  {
                    'id': 7,
                    'full_name': 'Nimal Silva',
                    'role': 'traveler',
                    'is_verified_provider': false,
                    'district': 'Badulla',
                    'posts_count': 3,
                    'followers_count': 14,
                    'is_following': false,
                  },
                ],
                'people_total': 1,
                'hashtags': [
                  {'tag': 'ella', 'usage_count': 8},
                ],
                'hashtags_total': 1,
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/community/profiles/7') {
            return http.Response(
              jsonEncode({
                'id': 7,
                'full_name': 'Nimal Silva',
                'role': 'traveler',
                'is_verified_provider': false,
                'district': 'Badulla',
                'posts_count': 1,
                'followers_count': 14,
                'following_count': 5,
                'is_following': false,
                'created_at': '2026-10-01T10:00:00Z',
                'posts': {
                  'items': [_sampleApiPost()],
                  'total': 1,
                  'page': 1,
                  'page_size': 20,
                  'total_pages': 1,
                  'has_next': false,
                  'has_previous': false,
                },
              }),
              200,
            );
          }
          if (req.method == 'PUT' && req.url.path == '/api/v1/community/profiles/7/follow') {
            return http.Response(
              jsonEncode({
                'target_user_id': 7,
                'following': true,
                'followers_count': 15,
                'following_count': 5,
              }),
              200,
            );
          }
          if (req.method == 'DELETE' && req.url.path == '/api/v1/community/profiles/7/follow') {
            return http.Response(
              jsonEncode({
                'target_user_id': 7,
                'following': false,
                'followers_count': 14,
                'following_count': 5,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final search = await service.searchCommunity(query: 'Ella');
      expect(search.posts, hasLength(1));
      expect(search.people.first.fullName, 'Nimal Silva');
      expect(search.hashtags.first.tag, '#ella');

      final profile = await service.getPublicProfile(userId: 7);
      expect(profile.followersCount, 14);
      expect(profile.posts.items, hasLength(1));

      final followed = await service.followUser(authToken: 'real-jwt', userId: 7);
      expect(followed.following, isTrue);
      expect(followed.followersCount, 15);

      final unfollowed = await service.unfollowUser(authToken: 'real-jwt', userId: 7);
      expect(unfollowed.following, isFalse);
      expect(unfollowed.followersCount, 14);
    });

    test('demo token is rejected locally before write APIs', () async {
      final service = CommunityApiService(
        client: MockClient((_) async => throw StateError('Should not call network')),
      );
      await expectLater(
        () => service.likePost(authToken: 'demo-token', postId: 101),
        throwsA(isA<ApiError>().having((e) => e.statusCode, 'statusCode', 401)),
      );
    });
  });

  group('Community Widget Integration Tests', () {
    testWidgets('Authenticated feed Like, Save, rollback on failure, and Saved tab', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      bool failNextLike = false;
      final storage = _TestMemoryStorage(
        token: 'real-jwt',
        user: UserModel(
          id: '99',
          email: 'kavindu@test.com',
          fullName: 'Kavindu Perera',
          role: 'traveler',
        ),
      );

      final apiService = CommunityApiService(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/community/feed') {
            return http.Response(
              jsonEncode({
                'items': [_sampleApiPost(likesCount: 4, isLiked: false, isSaved: false)],
                'total': 1,
                'page': 1,
                'page_size': 20,
                'has_next': false,
              }),
              200,
            );
          }
          if (req.method == 'PUT' && req.url.path == '/api/v1/community/posts/101/like') {
            if (failNextLike) {
              return http.Response(jsonEncode({'detail': 'Rate limit exceeded'}), 429);
            }
            return http.Response(
              jsonEncode({'post_id': 101, 'liked': true, 'likes_count': 5}),
              200,
            );
          }
          if (req.method == 'PUT' && req.url.path == '/api/v1/community/posts/101/save') {
            return http.Response(
              jsonEncode({'post_id': 101, 'saved': true}),
              200,
            );
          }
          if (req.method == 'GET' && req.url.path == '/api/v1/community/saved') {
            return http.Response(
              jsonEncode({
                'items': [
                  _sampleApiPost(
                    id: 202,
                    content: 'Saved Galle Fort Sunset',
                    isSaved: true,
                  ),
                ],
                'total': 1,
                'page': 1,
                'page_size': 20,
                'has_next': false,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: CommunityFeedScreen(
            storageService: storage,
            apiService: apiService,
            enablePublicGuestFeed: true,
            showBottomNav: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sunrise hike at Ella Rock!'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      // Tap Like -> updates to 5
      await tester.tap(find.byKey(const Key('post_like_101')));
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);

      // Tap Save -> updates bookmark
      await tester.tap(find.byKey(const Key('post_save_101')));
      await tester.pumpAndSettle();

      // Switch to Saved tab -> loads /api/v1/community/saved
      await tester.tap(find.text('Saved'));
      await tester.pumpAndSettle();
      expect(find.text('Saved Galle Fort Sunset'), findsOneWidget);

      // Switch back to For You and verify rollback on Like failure
      failNextLike = true;
      await tester.tap(find.text('For You'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('post_like_101')));
      await tester.pumpAndSettle();
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Rate limit exceeded'), findsOneWidget);
    });

    testWidgets('CommunityCommentsSheet loads, creates, and deletes own comment via API', (
      WidgetTester tester,
    ) async {
      final comments = <Map<String, dynamic>>[
        {
          'id': 501,
          'post_id': 101,
          'author_id': 12,
          'author': {'id': 12, 'full_name': 'Amaya Fernando'},
          'parent_comment_id': null,
          'content': 'Best trail in Badulla!',
          'is_redacted': false,
          'reply_count': 0,
          'replies': [],
          'created_at': '2026-11-28T07:00:00Z',
        },
      ];
      int? latestCount;

      final apiService = CommunityApiService(
        client: MockClient((req) async {
          if (req.method == 'GET' && req.url.path == '/api/v1/community/posts/101/comments') {
            return http.Response(
              jsonEncode({
                'post_id': 101,
                'items': comments,
                'total': comments.length,
                'total_comments_on_post': comments.length,
                'page': 1,
                'page_size': 20,
                'total_pages': 1,
                'has_next': false,
                'has_previous': false,
              }),
              200,
            );
          }
          if (req.method == 'POST' && req.url.path == '/api/v1/community/posts/101/comments') {
            final newComment = {
              'id': 502,
              'post_id': 101,
              'author_id': 99,
              'author': {'id': 99, 'full_name': 'Kavindu Perera'},
              'parent_comment_id': null,
              'content': 'Count me in!',
              'is_redacted': false,
              'reply_count': 0,
              'replies': [],
              'created_at': '2026-11-28T08:00:00Z',
            };
            comments.add(newComment);
            return http.Response(jsonEncode(newComment), 201);
          }
          if (req.method == 'DELETE' && req.url.path == '/api/v1/community/comments/502') {
            comments.removeWhere((c) => c['id'] == 502);
            return http.Response(
              jsonEncode({
                'deleted': true,
                'comment_id': 502,
                'post_id': 101,
                'comments_count': comments.length,
                'deletion_mode': 'hard_deleted',
                'detail': 'Comment deleted.',
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CommunityCommentsSheet(
              postId: '101',
              initialComments: const [],
              usesApiFeed: true,
              apiService: apiService,
              authToken: 'real-jwt',
              currentUserId: 99,
              onCommentsCountChanged: (c) => latestCount = c,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Comments (1)'), findsOneWidget);
      expect(find.text('Best trail in Badulla!'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('comment_input_field')),
        'Count me in!',
      );
      await tester.tap(find.byKey(const Key('comment_send_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Comments (2)'), findsOneWidget);
      expect(find.text('Count me in!'), findsOneWidget);
      expect(latestCount, 2);

      // Delete own comment
      await tester.tap(find.byKey(const Key('comment_delete_502')));
      await tester.pumpAndSettle();

      expect(find.text('Comments (1)'), findsOneWidget);
      expect(find.text('Count me in!'), findsNothing);
      expect(latestCount, 1);
    });

    testWidgets('CommunitySearchScreen and CommunityAuthorProfileScreen work in API mode', (
      WidgetTester tester,
    ) async {
      final apiService = CommunityApiService(
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/community/search') {
            return http.Response(
              jsonEncode({
                'query': 'Ella',
                'search_type': 'all',
                'page': 1,
                'page_size': 20,
                'posts': [_sampleApiPost()],
                'posts_total': 1,
                'people': [
                  {
                    'id': 7,
                    'full_name': 'Nimal Silva',
                    'role': 'traveler',
                    'is_verified_provider': false,
                    'district': 'Badulla',
                    'posts_count': 1,
                    'followers_count': 14,
                    'is_following': false,
                  },
                ],
                'people_total': 1,
                'hashtags': [],
                'hashtags_total': 0,
              }),
              200,
            );
          }
          if (req.url.path == '/api/v1/community/profiles/7') {
            return http.Response(
              jsonEncode({
                'id': 7,
                'full_name': 'Nimal Silva',
                'role': 'traveler',
                'is_verified_provider': false,
                'district': 'Badulla',
                'posts_count': 1,
                'followers_count': 14,
                'following_count': 5,
                'is_following': false,
                'created_at': '2026-10-01T10:00:00Z',
                'posts': {
                  'items': [_sampleApiPost()],
                  'total': 1,
                  'page': 1,
                  'page_size': 20,
                  'total_pages': 1,
                  'has_next': false,
                  'has_previous': false,
                },
              }),
              200,
            );
          }
          if (req.method == 'PUT' && req.url.path == '/api/v1/community/profiles/7/follow') {
            return http.Response(
              jsonEncode({
                'target_user_id': 7,
                'following': true,
                'followers_count': 15,
                'following_count': 5,
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: CommunitySearchScreen(
            usesApiFeed: true,
            apiService: apiService,
            authToken: 'real-jwt',
            currentUserId: 99,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('search_chip_ella')));
      await tester.pumpAndSettle();

      expect(find.text('People'), findsOneWidget);
      expect(find.text('Nimal Silva'), findsWidgets);
      expect(find.text('Sunrise hike at Ella Rock!'), findsOneWidget);

      // Navigate to author profile and follow
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: CommunityAuthorProfileScreen(
            authorId: '7',
            usesApiFeed: true,
            apiService: apiService,
            authToken: 'real-jwt',
            currentUserId: 99,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('14'), findsOneWidget);
      expect(find.text('Follow'), findsOneWidget);

      await tester.tap(find.byKey(const Key('author_follow_toggle_btn')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('author_follow_toggle_btn')),
          matching: find.text('Following'),
        ),
        findsOneWidget,
      );
      expect(find.text('15'), findsOneWidget);
    });
  });
}

