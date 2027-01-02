import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/shimmer_widgets.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_models.dart';
import '../auth/auth_provider.dart';
import '../games/games_hub_screen.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_screen.dart';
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
  final _searchCtrl = TextEditingController();
  final List<PostModel> _posts = [];
  final List<PostModel> _searchPool = [];
  final List<AppUser> _searchUsers = [];
  List<StoryGroup> _stories = [];
  int _unreadNotifs = 0;

  bool _isSearching = false;
  bool _loadingSearchPool = false;
  bool _loadingSearchUsers = false;
  String _searchQuery = '';
  Timer? _searchDebounce;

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
    _searchDebounce?.cancel();
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchSearchUsers(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      if (mounted) {
        setState(() {
          _searchUsers.clear();
          _loadingSearchUsers = false;
        });
      }
      return;
    }
    setState(() => _loadingSearchUsers = true);
    try {
      final res = await ApiClient.dio.get(
        '/users?search=${Uri.encodeQueryComponent(q)}&limit=15',
      );
      final data = res.data as Map<String, dynamic>;
      final users = ((data['users'] as List?) ?? const [])
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();
      if (mounted && _searchQuery.trim() == q) {
        setState(() {
          _searchUsers
            ..clear()
            ..addAll(users);
          _loadingSearchUsers = false;
        });
      }
    } catch (_) {
      if (mounted && _searchQuery.trim() == q) {
        setState(() => _loadingSearchUsers = false);
      }
    }
  }

  void _onSearchChanged(String val) {
    setState(() => _searchQuery = val);
    _searchDebounce?.cancel();
    if (val.trim().isEmpty) {
      setState(() {
        _searchUsers.clear();
        _loadingSearchUsers = false;
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      _fetchSearchUsers(val);
    });
  }

  Future<void> _openSearch() async {
    setState(() => _isSearching = true);
    if (_searchPool.isEmpty && !_loadingSearchPool) {
      setState(() => _loadingSearchPool = true);
      try {
        final res = await ApiClient.dio.get('/posts/feed?page=1&limit=40');
        final data = res.data as Map<String, dynamic>;
        final items = ((data['posts'] as List?) ?? const [])
            .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (mounted) {
          setState(() {
            _searchPool
              ..clear()
              ..addAll(items);
            _loadingSearchPool = false;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _loadingSearchPool = false);
      }
    }
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    setState(() {
      _isSearching = false;
      _searchQuery = '';
      _searchUsers.clear();
      _loadingSearchUsers = false;
    });
  }

  List<PostModel> get _filteredSearchPosts {
    final q = _searchQuery.trim().toLowerCase();
    final map = <String, PostModel>{};
    for (final p in _posts) {
      map[p.id] = p;
    }
    for (final p in _searchPool) {
      map.putIfAbsent(p.id, () => p);
    }
    final all = map.values.toList();
    if (q.isEmpty) return all;
    return all.where((p) {
      final contentMatch = p.content.toLowerCase().contains(q);
      final authorMatch = p.user.fullName.toLowerCase().contains(q);
      return contentMatch || authorMatch;
    }).toList();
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

    final searchResults = _filteredSearchPosts;

    return Scaffold(
      appBar: _isSearching
          ? AppBar(
              leading: IconButton(
                onPressed: _closeSearch,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              titleSpacing: 0,
              title: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: _onSearchChanged,
                  onSubmitted: _fetchSearchUsers,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: 'Search people or chirps...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 19),
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchCtrl.clear();
                              setState(() {
                                _searchQuery = '';
                                _searchUsers.clear();
                                _loadingSearchUsers = false;
                              });
                            },
                          )
                        : null,
                  ),
                ),
              ),
            )
          : AppBar(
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
                  tooltip: 'Games',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const GamesHubScreen(),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.sports_esports_outlined,
                    color: Color(0xFF1877F2),
                  ),
                ),
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                    _loadUnreadNotifs();
                  },
                  icon: Badge(
                    isLabelVisible: _unreadNotifs > 0,
                    label: Text(_unreadNotifs > 9 ? '9+' : '$_unreadNotifs'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                ),
                IconButton(
                  tooltip: 'Search posts',
                  onPressed: _openSearch,
                  icon: const Icon(Icons.search_rounded),
                ),
                const SizedBox(width: 4),
              ],
            ),
      body: _isSearching
          ? _buildUnifiedSearchBody(user, searchResults)
          : RefreshIndicator(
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

  Widget _buildUnifiedSearchBody(AppUser user, List<PostModel> searchResults) {
    final trimmed = _searchQuery.trim();
    final isBusy = _loadingSearchUsers || (_loadingSearchPool && searchResults.isEmpty);

    if (trimmed.isNotEmpty &&
        !isBusy &&
        _searchUsers.isEmpty &&
        searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 48,
                color: Theme.of(context).hintColor.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 10),
              Text(
                'No people or chirps found for "$trimmed"',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Theme.of(context).hintColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (_loadingSearchUsers)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.3),
              ),
            ),
          )
        else if (_searchUsers.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Text(
              'People (${_searchUsers.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          ..._searchUsers.map((u) {
            final statusLabel = switch (u.status) {
              'friends' => 'Mitra',
              'request_sent' => 'Requested',
              'request_received' => 'Respond',
              _ => 'View Profile',
            };
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Theme.of(context).dividerColor,
                  width: 0.7,
                ),
              ),
              child: ListTile(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfileScreen(userId: u.id),
                  ),
                ),
                leading: VaaknowAvatar(
                  url: u.avatar,
                  gender: u.gender,
                  size: 46,
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        u.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    if (u.showVerified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 15),
                    ],
                  ],
                ),
                subtitle: Text(
                  u.location.isNotEmpty
                      ? u.location
                      : (u.education.isNotEmpty ? u.education : statusLabel),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).hintColor,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).hintColor,
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
        ],
        if (_loadingSearchPool && searchResults.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (searchResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              trimmed.isEmpty ? 'Recent Chirps' : 'Chirps (${searchResults.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          ...searchResults.map(
            (post) => PostCard(
              post: post,
              currentUser: user,
              onLike: () => _toggleLike(post),
              onCommentAdded: () {
                final idx = _posts.indexWhere((p) => p.id == post.id);
                if (idx != -1) {
                  setState(() {
                    _posts[idx] = _posts[idx].copyWith(
                      commentsCount: _posts[idx].commentsCount + 1,
                    );
                  });
                }
              },
              onDeleted: (id) => setState(() {
                _posts.removeWhere((p) => p.id == id);
                _searchPool.removeWhere((p) => p.id == id);
              }),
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
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}
