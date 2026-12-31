import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_widgets.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../auth/auth_provider.dart';
import '../notifications/notifications_screen.dart';
import '../stories/stories_strip.dart';
import '../stories/story_models.dart';
import 'create_post_screen.dart';
import 'post_card.dart';
import 'post_models.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final _scrollCtrl = ScrollController();
  final List<PostModel> _posts = [];
  List<StoryGroup> _stories = [];
  int _unreadNotifs = 0;

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _refreshAll();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 320) {
      if (_hasMore && !_loadingMore && !_loading) {
        _loadFeedPage(_page + 1, replace: false);
      }
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _loadFeedPage(1, replace: true),
      _loadStories(),
      _loadUnreadNotifs(),
    ]);
  }

  Future<void> _loadFeedPage(int page, {required bool replace}) async {
    if (!replace) setState(() => _loadingMore = true);
    try {
      final res = await ApiClient.dio.get('/posts/feed?page=$page&limit=5');
      final data = res.data as Map<String, dynamic>;
      final items = ((data['posts'] as List?) ?? const [])
          .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
          .toList();

      if (!mounted) return;
      setState(() {
        if (replace) {
          _posts
            ..clear()
            ..addAll(items);
        } else {
          final existing = _posts.map((p) => p.id).toSet();
          _posts.addAll(items.where((p) => !existing.contains(p.id)));
        }
        _page = page;
        _hasMore = data['hasMore'] == true;
        _error = null;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (replace && _posts.isEmpty) _error = ApiClient.extractError(e);
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _loadStories() async {
    try {
      final res = await ApiClient.dio.get('/stories/feed');
      final raw = ((res.data as Map<String, dynamic>)['storyGroups'] as List?) ?? const [];
      if (mounted) {
        setState(() {
          _stories = raw.map((e) => StoryGroup.fromJson(e as Map<String, dynamic>)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadUnreadNotifs() async {
    try {
      final res = await ApiClient.dio.get('/notifications');
      if (mounted) {
        setState(() {
          _unreadNotifs = ((res.data as Map<String, dynamic>)['unreadCount'] as num?)?.toInt() ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleLike(PostModel post) async {
    final idx = _posts.indexWhere((p) => p.id == post.id);
    if (idx == -1) return;

    final prev = _posts[idx];
    final nextLiked = !prev.hasLiked;
    setState(() {
      _posts[idx] = prev.copyWith(
        hasLiked: nextLiked,
        likesCount: nextLiked ? prev.likesCount + 1 : (prev.likesCount - 1).clamp(0, 9999999),
      );
    });

    try {
      final res = await ApiClient.dio.put('/posts/${post.id}/like');
      final data = res.data as Map<String, dynamic>;
      if (mounted) {
        final newIdx = _posts.indexWhere((p) => p.id == post.id);
        if (newIdx != -1) {
          setState(() {
            _posts[newIdx] = _posts[newIdx].copyWith(
              hasLiked: data['hasLiked'] == true,
              likesCount: (data['likesCount'] as num?)?.toInt() ?? _posts[newIdx].likesCount,
            );
          });
        }
      }
    } catch (_) {
      if (mounted) {
        final revertIdx = _posts.indexWhere((p) => p.id == post.id);
        if (revertIdx != -1) setState(() => _posts[revertIdx] = prev);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/app_icon.png', height: 30, width: 30),
            const SizedBox(width: 8),
            RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
                children: [
                  TextSpan(
                    text: 'Vaak',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : const Color(0xFF1A2F4F),
                    ),
                  ),
                  const TextSpan(
                    text: 'now.',
                    style: TextStyle(color: Color(0xFFF59E0B)),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
              _loadUnreadNotifs();
            },
            icon: Badge(
              isLabelVisible: _unreadNotifs > 0,
              label: Text(_unreadNotifs > 9 ? '9+' : '$_unreadNotifs'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        color: AppColors.primary,
        child: CustomScrollView(
          controller: _scrollCtrl,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: StoriesStrip(
                currentUser: user,
                groups: _stories,
                onRefresh: _loadStories,
              ),
            ),
            if (!user.isParent)
              SliverToBoxAdapter(
                child: GestureDetector(
                  onTap: () async {
                    final created = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(builder: (_) => CreatePostScreen(currentUser: user)),
                    );
                    if (created == true) _loadFeedPage(1, replace: true);
                  },
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Theme.of(context).dividerColor, width: 0.7),
                    ),
                    child: Row(
                      children: [
                        VaaknowAvatar(url: user.avatar, gender: user.gender, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Text(
                              "What's chirping, ${user.firstName}?",
                              style: TextStyle(color: Theme.of(context).hintColor, fontSize: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.photo_library_rounded, color: Colors.green),
                      ],
                    ),
                  ),
                ),
              ),
            if (_loading)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, _) => const ShimmerPostCard(),
                  childCount: 3,
                ),
              )
            else if (_error != null && _posts.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _refreshAll, child: const Text('Retry')),
                    ],
                  ),
                ),
              )
            else if (_posts.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No chirps yet. Add some Birdies to see their posts!')),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    final post = _posts[i];
                    return PostCard(
                      post: post,
                      currentUser: user,
                      onLike: () => _toggleLike(post),
                      onCommentAdded: () {
                        final idx = _posts.indexWhere((p) => p.id == post.id);
                        if (idx != -1) {
                          setState(() {
                            _posts[idx] = _posts[idx].copyWith(commentsCount: _posts[idx].commentsCount + 1);
                          });
                        }
                      },
                      onDeleted: (id) => setState(() => _posts.removeWhere((p) => p.id == id)),
                      onEdited: (id, content) {
                        final idx = _posts.indexWhere((p) => p.id == id);
                        if (idx != -1) {
                          setState(() {
                            _posts[idx] = _posts[idx].copyWith(
                              content: content,
                              editedAt: DateTime.now().toIso8601String(),
                            );
                          });
                        }
                      },
                    );
                  },
                  childCount: _posts.length,
                ),
              ),
            if (_loadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}
