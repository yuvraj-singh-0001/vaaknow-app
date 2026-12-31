import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

/// Plays the Vaaknow intro animation seamlessly full-screen on app launch
/// (zero controls, zero flicker, matched midnight #020812 background),
/// then rapidly reveals [child] with a smooth circular expansion bursting
/// from the bottom-right corner with a subtle cyan→amber edge glow.
class VideoSplashGate extends StatefulWidget {
  final Widget child;
  final bool isAppReady;
  final VoidCallback? onCompleted;

  const VideoSplashGate({
    super.key,
    required this.child,
    required this.isAppReady,
    this.onCompleted,
  });

  @override
  State<VideoSplashGate> createState() => _VideoSplashGateState();
}

enum _SplashPhase { playing, revealing, done }

class _VideoSplashGateState extends State<VideoSplashGate>
    with SingleTickerProviderStateMixin {
  static const Color _splashBg = Color(0xFF020812);
  static const String _videoAsset = 'assets/vaaknow-shalashvideo.mp4';

  final GlobalKey _childKey = GlobalKey();
  VideoPlayerController? _videoCtrl;
  late final AnimationController _revealCtrl;
  late final Animation<double> _revealCurve;

  _SplashPhase _phase = _SplashPhase.playing;
  bool _videoInitialized = false;
  bool _mountChildBehind = false;
  bool _videoFinished = false;
  Timer? _initTimeoutTimer;
  Timer? _playbackSafetyTimer;
  Timer? _premountTimer;

  @override
  void initState() {
    super.initState();

    // Borderless full-screen immersive splash so it feels 100% native
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _revealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _revealCurve = CurvedAnimation(
      parent: _revealCtrl,
      curve: Curves.easeInOutCubicEmphasized,
    );

    _revealCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _finishSplash();
      }
    });

    // If initializing the video somehow hangs on a broken device, don't trap the user.
    _initTimeoutTimer = Timer(const Duration(milliseconds: 4500), () {
      if (!_videoInitialized && mounted) {
        debugPrint('[VaaknowSplash] init timeout fallback');
        _markVideoFinished();
      }
    });

    // Delay mounting destination screen slightly so the splash video gets
    // 100% of CPU/GPU bandwidth for instant silky playback on cold start.
    _premountTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted && !_mountChildBehind) {
        setState(() => _mountChildBehind = true);
      }
    });

    _initVideo();
  }

  @override
  void didUpdateWidget(covariant VideoSplashGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAppReady && !oldWidget.isAppReady) {
      _maybeStartReveal();
    }
  }

  Future<void> _initVideo() async {
    try {
      final ctrl = VideoPlayerController.asset(
        _videoAsset,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _videoCtrl = ctrl;

      await ctrl.initialize();
      _initTimeoutTimer?.cancel();

      if (!mounted) {
        ctrl.dispose();
        return;
      }

      if (ctrl.value.hasError) {
        debugPrint('[VaaknowSplash] video error: ${ctrl.value.errorDescription}');
        _markVideoFinished();
        return;
      }

      await ctrl.setLooping(false);
      await ctrl.setVolume(0.0); // Silent native-feel intro

      final duration = ctrl.value.duration;
      debugPrint(
        '[VaaknowSplash] initialized size=${ctrl.value.size} duration=$duration',
      );

      ctrl.addListener(_onVideoTick);
      setState(() => _videoInitialized = true);
      await ctrl.play();

      // Safety timer starts AFTER playback starts so slow cold boots
      // never cut off the animation midway.
      final safeMs = (duration.inMilliseconds > 0
              ? duration.inMilliseconds
              : 6016) +
          1800;
      _playbackSafetyTimer = Timer(Duration(milliseconds: safeMs), () {
        debugPrint('[VaaknowSplash] playback safety timer fired');
        _markVideoFinished();
      });
    } catch (e) {
      _initTimeoutTimer?.cancel();
      debugPrint('[VaaknowSplash] init exception: $e');
      Timer(const Duration(milliseconds: 300), _markVideoFinished);
    }
  }

  void _onVideoTick() {
    final ctrl = _videoCtrl;
    if (ctrl == null || !ctrl.value.isInitialized || _videoFinished) return;

    if (ctrl.value.hasError) {
      debugPrint('[VaaknowSplash] playback error: ${ctrl.value.errorDescription}');
      _markVideoFinished();
      return;
    }

    final duration = ctrl.value.duration;
    final position = ctrl.value.position;

    if (duration > Duration.zero &&
        (ctrl.value.isCompleted ||
            position >= duration - const Duration(milliseconds: 100))) {
      debugPrint('[VaaknowSplash] completed at $position / $duration');
      _markVideoFinished();
    }
  }

  void _markVideoFinished() {
    if (_videoFinished || !mounted) return;
    _videoFinished = true;
    _initTimeoutTimer?.cancel();
    _playbackSafetyTimer?.cancel();
    _premountTimer?.cancel();
    _videoCtrl?.pause();
    if (!_mountChildBehind) {
      setState(() => _mountChildBehind = true);
    }
    _maybeStartReveal();
  }

  void _maybeStartReveal() {
    if (!mounted || _phase != _SplashPhase.playing) return;
    if (!_videoFinished || !widget.isAppReady) return;

    debugPrint('[VaaknowSplash] starting corner circular reveal');

    // Restore crisp edge-to-edge system bars right as the next page expands
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    setState(() {
      _mountChildBehind = true;
      _phase = _SplashPhase.revealing;
    });
    _revealCtrl.forward(from: 0);
  }

  void _finishSplash() {
    debugPrint('[VaaknowSplash] done');
    _videoCtrl?.removeListener(_onVideoTick);
    final oldCtrl = _videoCtrl;
    _videoCtrl = null;
    oldCtrl?.dispose();

    setState(() => _phase = _SplashPhase.done);
    widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _initTimeoutTimer?.cancel();
    _playbackSafetyTimer?.cancel();
    _premountTimer?.cancel();
    _videoCtrl?.removeListener(_onVideoTick);
    _videoCtrl?.dispose();
    _revealCtrl.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Widget _buildSplashVideoLayer() {
    final ctrl = _videoCtrl;
    if (ctrl == null || !_videoInitialized) {
      return const ColoredBox(color: _splashBg);
    }

    final size = ctrl.value.size;
    final hasValidSize = size.width > 0 && size.height > 0;

    return ColoredBox(
      color: _splashBg,
      child: IgnorePointer(
        child: hasValidSize
            ? FittedBox(
                fit: BoxFit.cover,
                alignment: Alignment.center,
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: VideoPlayer(ctrl),
                ),
              )
            : SizedBox.expand(child: VideoPlayer(ctrl)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stableChild = KeyedSubtree(
      key: _childKey,
      child: widget.child,
    );

    if (_phase == _SplashPhase.done) {
      return stableChild;
    }

    // Keep ONE consistent widget tree across playing → revealing so the
    // VideoPlayer Texture and destination State never unmount or flash black.
    final videoLayer = _buildSplashVideoLayer();

    return AnimatedBuilder(
      animation: _revealCurve,
      builder: (context, child) {
        final isRevealing = _phase == _SplashPhase.revealing;
        final t = isRevealing ? _revealCurve.value.clamp(0.0, 1.0) : 0.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Base layer: seamless intro video (gently zooms out as next page sweeps in)
            Transform.scale(
              scale: 1.0 + (0.05 * t),
              child: videoLayer,
            ),

            // Same tree slot during warm-up (radius=0, invisible) and corner reveal
            // so FeedScreen / LoginScreen mounts ONCE and animates at 60/120fps.
            if (_mountChildBehind && widget.isAppReady)
              IgnorePointer(
                ignoring: !isRevealing,
                child: ClipPath(
                  clipper: _CornerCircularRevealClipper(progress: t),
                  child: Transform.scale(
                    scale: 0.965 + (0.035 * t),
                    alignment: Alignment.center,
                    child: child,
                  ),
                ),
              ),

            // Matching Vaaknow cyan→amber glowing ring along the expanding edge
            if (isRevealing)
              IgnorePointer(
                child: CustomPaint(
                  painter: _RevealGlowRingPainter(progress: t),
                ),
              ),
          ],
        );
      },
      child: stableChild,
    );
  }
}

class _CornerCircularRevealClipper extends CustomClipper<Path> {
  final double progress;
  const _CornerCircularRevealClipper({required this.progress});

  @override
  Path getClip(Size size) {
    if (progress <= 0.001) return Path();
    final origin = Offset(size.width, size.height);
    final maxRadius =
        math.sqrt(size.width * size.width + size.height * size.height) * 1.05;
    final radius = maxRadius * progress;

    return Path()..addOval(Rect.fromCircle(center: origin, radius: radius));
  }

  @override
  bool shouldReclip(covariant _CornerCircularRevealClipper oldClipper) {
    return oldClipper.progress != progress;
  }
}

class _RevealGlowRingPainter extends CustomPainter {
  final double progress;
  const _RevealGlowRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.01 || progress >= 0.98) return;

    final origin = Offset(size.width, size.height);
    final maxRadius =
        math.sqrt(size.width * size.width + size.height * size.height) * 1.05;
    final radius = maxRadius * progress;

    final opacity = (1.0 - ((progress - 0.65).clamp(0.0, 0.35) / 0.35))
        .clamp(0.0, 1.0);

    final rect = Rect.fromCircle(center: origin, radius: radius);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0 * (1.0 - progress * 0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          const Color(0xFF1DA1F2).withValues(alpha: 0.75 * opacity),
          const Color(0xFFF59E0B).withValues(alpha: 0.65 * opacity),
        ],
      ).createShader(rect);

    final crispEdgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.white.withValues(alpha: 0.55 * opacity);

    canvas.drawCircle(origin, radius, glowPaint);
    canvas.drawCircle(origin, radius, crispEdgePaint);
  }

  @override
  bool shouldRepaint(covariant _RevealGlowRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
