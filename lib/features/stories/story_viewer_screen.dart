import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import 'story_models.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<StoryGroup> groups;
  final int initialGroupIndex;
  final String currentUserId;

  const StoryViewerScreen({
    super.key,
    required this.groups,
    required this.initialGroupIndex,
    required this.currentUserId,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  late int _groupIndex;
  int _storyIndex = 0;
  double _progress = 0;
  bool _paused = false;
  Timer? _timer;
  final Set<String> _viewedIds = {};
  final Set<String> _likedIds = {};

  StoryGroup get _currentGroup => widget.groups[_groupIndex];
  StoryItem get _currentStory => _currentGroup.stories[_storyIndex];
  bool get _isOwn => _currentGroup.user.id == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _groupIndex = widget.initialGroupIndex;
    _startStory();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startStory() {
    _timer?.cancel();
    setState(() => _progress = 0);

    final story = _currentStory;
    if (!_isOwn && !_viewedIds.contains(story.id)) {
      _viewedIds.add(story.id);
      ApiClient.dio.put('/stories/${story.id}/view').ignore();
    }

    const tick = Duration(milliseconds: 50);
    const step = 50 / 5000;
    _timer = Timer.periodic(tick, (_) {
      if (_paused || !mounted) return;
      final next = _progress + step;
      if (next >= 1.0) {
        _next();
      } else {
        setState(() => _progress = next);
      }
    });
  }

  void _next() {
    if (_storyIndex < _currentGroup.stories.length - 1) {
      setState(() => _storyIndex++);
      _startStory();
    } else if (_groupIndex < widget.groups.length - 1) {
      setState(() {
        _groupIndex++;
        _storyIndex = 0;
      });
      _startStory();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  void _prev() {
    if (_storyIndex > 0) {
      setState(() => _storyIndex--);
      _startStory();
    } else if (_groupIndex > 0) {
      setState(() {
        _groupIndex--;
        _storyIndex = _currentGroup.stories.length - 1;
      });
      _startStory();
    }
  }

  Future<void> _like() async {
    final storyId = _currentStory.id;
    if (_isOwn || _likedIds.contains(storyId)) return;
    setState(() => _likedIds.add(storyId));
    try {
      await ApiClient.dio.put('/stories/$storyId/like');
    } catch (_) {}
  }

  Future<void> _deleteStory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Story?'),
        content: const Text('This story will be permanently removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiClient.dio.delete('/stories/${_currentStory.id}');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  Future<void> _showStats() async {
    setState(() => _paused = true);
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => FutureBuilder(
        future: ApiClient.dio.get('/stories/${_currentStory.id}/stats'),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
          }
          final data = snap.data!.data as Map<String, dynamic>;
          final viewers = (data['viewers'] as List?) ?? const [];
          final likes = (data['likes'] as List?) ?? const [];
          return DefaultTabController(
            length: 2,
            child: SizedBox(
              height: 360,
              child: Column(
                children: [
                  TabBar(
                    tabs: [
                      Tab(text: 'Viewers (${viewers.length})'),
                      Tab(text: 'Likes (${likes.length})'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _userList(viewers),
                        _userList(likes),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() => _paused = false);
  }

  Widget _userList(List raw) {
    if (raw.isEmpty) {
      return const Center(child: Text('No activity yet.'));
    }
    return ListView.builder(
      itemCount: raw.length,
      itemBuilder: (_, i) {
        final u = raw[i] as Map<String, dynamic>;
        return ListTile(
          leading: VaaknowAvatar(url: u['avatar']?.toString(), gender: u['gender']?.toString(), size: 40),
          title: Text('${u['firstName'] ?? ''} ${u['lastName'] ?? ''}'.trim()),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final story = _currentStory;
    final hasLiked = _likedIds.contains(story.id) || story.likes.contains(widget.currentUserId);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onLongPressStart: (_) => setState(() => _paused = true),
        onLongPressEnd: (_) => setState(() => _paused = false),
        onTapUp: (details) {
          final width = MediaQuery.of(context).size.width;
          if (details.globalPosition.dx < width * 0.3) {
            _prev();
          } else {
            _next();
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            story.image.startsWith('http')
                ? CachedNetworkImage(
                    imageUrl: story.image,
                    fit: BoxFit.contain,
                    placeholder: (_, _) => const Center(child: CircularProgressIndicator(color: Colors.white)),
                    errorWidget: (_, _, _) => const Center(child: Icon(Icons.broken_image, color: Colors.white54, size: 48)),
                  )
                : const Center(child: Icon(Icons.image_not_supported, color: Colors.white54, size: 48)),
            // Top gradient + progress + header
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 10, left: 12, right: 12, bottom: 20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: List.generate(_currentGroup.stories.length, (i) {
                        final value = i < _storyIndex
                            ? 1.0
                            : i == _storyIndex
                                ? _progress
                                : 0.0;
                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            height: 3,
                            child: LinearProgressIndicator(
                              value: value,
                              backgroundColor: Colors.white30,
                              valueColor: const AlwaysStoppedAnimation(Colors.white),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        VaaknowAvatar(
                          url: _currentGroup.user.avatar,
                          gender: _currentGroup.user.gender,
                          size: 36,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isOwn ? 'Your Story' : _currentGroup.user.fullName,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              Text(
                                FormatUtils.relativeTime(story.createdAt),
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        if (_isOwn)
                          IconButton(
                            onPressed: _deleteStory,
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Bottom actions
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(context).padding.bottom + 16,
              child: _isOwn
                  ? GestureDetector(
                      onTap: _showStats,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.remove_red_eye_rounded, color: Colors.white, size: 18),
                            const SizedBox(width: 6),
                            Text('${story.viewers.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 16),
                            const Icon(Icons.favorite_rounded, color: Colors.redAccent, size: 18),
                            const SizedBox(width: 6),
                            Text('${story.likes.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    )
                  : Align(
                      alignment: Alignment.centerRight,
                      child: IconButton.filled(
                        onPressed: _like,
                        style: IconButton.styleFrom(backgroundColor: Colors.black45),
                        icon: Icon(
                          hasLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: hasLiked ? Colors.redAccent : Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
