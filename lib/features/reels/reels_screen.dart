import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/report_sheet.dart';
import '../../core/widgets/vaaknow_avatar.dart';
import '../../core/widgets/verified_badge.dart';
import '../auth/auth_provider.dart';
import '../feed/comments_sheet.dart';
import '../feed/post_models.dart';

class ReelsScreen extends ConsumerStatefulWidget {
  final bool isVisible;
  const ReelsScreen({super.key, required this.isVisible});

  @override
  ConsumerState<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends ConsumerState<ReelsScreen> {
  final _pageCtrl = PageController();
  final List<PostModel> _reels = [];
  int _activeIndex = 0;
  int _page = 1;
  bool _loading = true;
  bool _hasMore = true;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _loadReels(1, replace: true);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  bool _isPlayableVideoUrl(String url) {
    final trimmed = url.trim().toLowerCase();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) return false;
    // Skip webpage links (not direct video streams)
    if (trimmed.contains('youtube.com/') || trimmed.contains('youtu.be/')) return false;
    if (trimmed.contains('w3school')) return false;
    if (trimmed.contains('cloudfront.net/vaaknow/reels/')) return true;
    return RegExp(r'\.(mp4|mov|webm|mkv|m3u8)(\?.*)?$').hasMatch(trimmed);
  }

  Future<void> _loadReels(int page, {required bool replace}) async {
    try {
      final res = await ApiClient.dio.get('/posts/reels?page=$page&limit=10');
      final data = res.data as Map<String, dynamic>;
      final items = ((data['reels'] as List?) ?? const [])
          .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
          .where((r) => _isPlayableVideoUrl(r.video))
          .toList();

      if (!mounted) return;
      setState(() {
        if (replace) {
          _reels
            ..clear()
            ..addAll(items);
        } else {
          final existing = _reels.map((r) => r.id).toSet();
          _reels.addAll(items.where((r) => !existing.contains(r.id)));
        }
        _page = page;
        _hasMore = data['hasMore'] == true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleLike(int index) async {
    final prev = _reels[index];
    final nextLiked = !prev.hasLiked;
    setState(() {
      _reels[index] = prev.copyWith(
        hasLiked: nextLiked,
        likesCount: nextLiked ? prev.likesCount + 1 : (prev.likesCount - 1).clamp(0, 9999999),
      );
    });
    try {
      final res = await ApiClient.dio.put('/posts/${prev.id}/like');
      final data = res.data as Map<String, dynamic>;
      if (mounted && index < _reels.length && _reels[index].id == prev.id) {
        setState(() {
          _reels[index] = _reels[index].copyWith(
            hasLiked: data['hasLiked'] == true,
            likesCount: (data['likesCount'] as num?)?.toInt() ?? _reels[index].likesCount,
          );
        });
      }
    } catch (_) {
      if (mounted && index < _reels.length && _reels[index].id == prev.id) {
        setState(() => _reels[index] = prev);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    return Scaffold(
      backgroundColor: Colors.black,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _reels.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.video_library_outlined, color: Colors.white54, size: 54),
                      const SizedBox(height: 12),
                      const Text('No Reels Yet', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          setState(() => _loading = true);
                          _loadReels(1, replace: true);
                        },
                        child: const Text('Refresh'),
                      ),
                    ],
                  ),
                )
              : PageView.builder(
                  controller: _pageCtrl,
                  scrollDirection: Axis.vertical,
                  itemCount: _reels.length,
                  onPageChanged: (idx) {
                    setState(() => _activeIndex = idx);
                    if (idx >= _reels.length - 2 && _hasMore) {
                      _loadReels(_page + 1, replace: false);
                    }
                  },
                  itemBuilder: (_, idx) {
                    final reel = _reels[idx];
                    return _ReelItemView(
                      key: ValueKey(reel.id),
                      reel: reel,
                      shouldPlay: widget.isVisible && idx == _activeIndex,
                      muted: _muted,
                      canInteract: !(user?.isParent ?? false),
                      onToggleMute: () => setState(() => _muted = !_muted),
                      onLike: () => _toggleLike(idx),
                      onComment: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          showDragHandle: true,
                          builder: (_) => CommentsSheet(
                            postId: reel.id,
                            canComment: !(user?.isParent ?? false),
                            onCommentAdded: () {
                              if (mounted && idx < _reels.length) {
                                setState(() {
                                  _reels[idx] = _reels[idx].copyWith(commentsCount: _reels[idx].commentsCount + 1);
                                });
                              }
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}

class _ReelItemView extends StatefulWidget {
  final PostModel reel;
  final bool shouldPlay;
  final bool muted;
  final bool canInteract;
  final VoidCallback onToggleMute;
  final VoidCallback onLike;
  final VoidCallback onComment;

  const _ReelItemView({
    super.key,
    required this.reel,
    required this.shouldPlay,
    required this.muted,
    required this.canInteract,
    required this.onToggleMute,
    required this.onLike,
    required this.onComment,
  });

  @override
  State<_ReelItemView> createState() => _ReelItemViewState();
}

class _ReelItemViewState extends State<_ReelItemView> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void didUpdateWidget(covariant _ReelItemView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller != null && _initialized) {
      if (widget.muted != oldWidget.muted) {
        _controller!.setVolume(widget.muted ? 0 : 1);
      }
      if (widget.shouldPlay && !oldWidget.shouldPlay) {
        _controller!.play();
      } else if (!widget.shouldPlay && oldWidget.shouldPlay) {
        _controller!.pause();
      }
    }
  }

  Future<void> _initVideo() async {
    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.reel.video));
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(widget.muted ? 0 : 1);
      if (widget.shouldPlay) await ctrl.play();
      if (mounted) setState(() => _initialized = true);
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reel = widget.reel;
    return GestureDetector(
      onTap: widget.onToggleMute,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_initialized && _controller != null)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _controller!.value.size.width,
                height: _controller!.value.size.height,
                child: VideoPlayer(_controller!),
              ),
            )
          else if (_hasError)
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, color: Colors.white54, size: 42),
                  SizedBox(height: 8),
                  Text('Could not play this video', style: TextStyle(color: Colors.white70)),
                ],
              ),
            )
          else
            const Center(child: CircularProgressIndicator(color: Colors.white)),

          // Bottom gradient
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 220,
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
              ),
            ),
          ),

          // Mute pill
          Positioned(
            top: MediaQuery.of(context).padding.top + 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Text(widget.muted ? 'Muted' : 'Sound On', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),

          // Author & caption
          Positioned(
            left: 14,
            right: 84,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    VaaknowAvatar(url: reel.user.avatar, gender: reel.user.gender, size: 38),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        reel.user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                    if (reel.user.showVerified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 16),
                    ],
                  ],
                ),
                if (reel.content.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    reel.content,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35),
                  ),
                ],
              ],
            ),
          ),

          // Right action bar
          Positioned(
            right: 12,
            bottom: 28,
            child: Column(
              children: [
                _actionBtn(
                  icon: reel.hasLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: reel.hasLiked ? Colors.redAccent : Colors.white,
                  label: FormatUtils.formatCount(reel.likesCount),
                  onTap: widget.canInteract ? widget.onLike : null,
                ),
                const SizedBox(height: 18),
                _actionBtn(
                  icon: Icons.chat_bubble_outline_rounded,
                  color: Colors.white,
                  label: FormatUtils.formatCount(reel.commentsCount),
                  onTap: widget.onComment,
                ),
                const SizedBox(height: 18),
                _actionBtn(
                  icon: Icons.visibility_rounded,
                  color: Colors.white70,
                  label: FormatUtils.formatCount(reel.viewsCount),
                  onTap: null,
                ),
                const SizedBox(height: 18),
                _actionBtn(
                  icon: Icons.flag_outlined,
                  color: Colors.white70,
                  label: 'Report',
                  onTap: () => ReportSheet.show(
                    context,
                    targetType: 'reel',
                    targetId: reel.id,
                    title: 'Report Reel',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required Color color,
    required String label,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
