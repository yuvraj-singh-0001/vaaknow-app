import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'games_storage.dart';
import 'unscramble_game_screen.dart';
import 'word_chain_game_screen.dart';

enum GameType { wordChain, unscramble }

/// Animated winding adventure Level Roadmap inspired by Duolingo / Candy Crush.
/// Saves & displays exact player progress (unlocked level + earned stars per level).
/// Tapping any unlocked node launches directly into that level!
class LevelMapScreen extends StatefulWidget {
  final GameType gameType;
  const LevelMapScreen({super.key, required this.gameType});

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen>
    with TickerProviderStateMixin {
  static const int _totalLevels = 30;
  static const double _rowHeight = 104.0;
  static const double _nodeSize = 68.0;

  final ScrollController _scrollCtrl = ScrollController();
  late final AnimationController _pulseCtrl;
  late final AnimationController _pathCtrl;
  late final AnimationController _unlockPopCtrl;

  GamesStats _stats = const GamesStats();
  int _lastSeenUnlocked = 1;
  int? _justUnlockedLevel;
  bool _loaded = false;

  bool get _isUnscramble => widget.gameType == GameType.unscramble;
  int get _unlockedLevel => _isUnscramble
      ? _stats.unscrambleUnlockedLevel.clamp(1, _totalLevels)
      : _stats.wordChainUnlockedLevel.clamp(1, _totalLevels);
  Map<int, int> get _starsMap =>
      _isUnscramble ? _stats.unscrambleStars : _stats.wordChainStars;

  Color get _primary =>
      _isUnscramble ? const Color(0xFF9333EA) : const Color(0xFF1877F2);
  Color get _accent =>
      _isUnscramble ? const Color(0xFFEC4899) : const Color(0xFF38BDF8);
  String get _title =>
      _isUnscramble ? 'Unscramble Words' : 'Word Chain Battle';
  String get _bannerImage => _isUnscramble
      ? 'assets/images/game_unscramble.jpg'
      : 'assets/images/game_word_chain.jpg';

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _unlockPopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _loadProgress(autoScroll: true);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _pulseCtrl.dispose();
    _pathCtrl.dispose();
    _unlockPopCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProgress({
    bool autoScroll = false,
    bool detectNewUnlock = false,
  }) async {
    final prevUnlocked = _lastSeenUnlocked;
    final loaded = await GamesStorage.load();
    if (!mounted) return;
    final newUnlocked = _isUnscramble
        ? loaded.unscrambleUnlockedLevel.clamp(1, _totalLevels)
        : loaded.wordChainUnlockedLevel.clamp(1, _totalLevels);

    final unlockedNow = detectNewUnlock && newUnlocked > prevUnlocked;

    setState(() {
      _stats = loaded;
      _loaded = true;
      _lastSeenUnlocked = newUnlocked;
      _justUnlockedLevel = unlockedNow ? newUnlocked : null;
    });
    _pathCtrl.forward(from: 0);

    if (unlockedNow) {
      HapticFeedback.mediumImpact();
      _unlockPopCtrl.forward(from: 0).then((_) {
        if (mounted) {
          setState(() => _justUnlockedLevel = null);
        }
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF16A34A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Row(
            children: [
              const Icon(Icons.lock_open_rounded, color: Colors.white, size: 19),
              const SizedBox(width: 8),
              Text(
                'Level $newUnlocked Unlocked!',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 2200),
        ),
      );
    }

    if (autoScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollCtrl.hasClients) return;
        final targetY = ((_unlockedLevel - 1) * _rowHeight - 160)
            .clamp(0.0, _scrollCtrl.position.maxScrollExtent);
        _scrollCtrl.animateTo(
          targetY,
          duration: const Duration(milliseconds: 620),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  Future<void> _openLevel(int level) async {
    if (level > _unlockedLevel) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1A2F4F),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            'Complete Level ${level - 1} to unlock Level $level!',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          duration: const Duration(milliseconds: 1600),
        ),
      );
      return;
    }

    HapticFeedback.selectionClick();
    final screen = _isUnscramble
        ? UnscrambleGameScreen(initialLevel: level)
        : WordChainGameScreen(initialLevel: level);

    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 340),
        pageBuilder: (_, animation, _) => screen,
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                ),
              ),
              child: child,
            ),
          );
        },
      ),
    );

    if (mounted) _loadProgress(autoScroll: true, detectNewUnlock: true);
  }

  /// Computes horizontal center (0.0 → 1.0 fraction) along a smooth S-wave road.
  double _nodeXFraction(int index) {
    // 0 -> center, 1 -> right, 2 -> center, 3 -> left, repeat!
    final wave = math.sin(index * math.pi / 2);
    return 0.5 + (wave * 0.28);
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final mapHeight = (_totalLevels * _rowHeight) + 120;
    final totalStars = _stats.totalStarsFor(isUnscramble: _isUnscramble);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final nodeCenters = List<Offset>.generate(_totalLevels, (i) {
      final x = screenW * _nodeXFraction(i);
      final y = 64.0 + (i * _rowHeight);
      return Offset(x, y);
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F7FD),
        body: Stack(
          children: [
            CustomScrollView(
              controller: _scrollCtrl,
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Rich curved illustrated game header
                SliverToBoxAdapter(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _isUnscramble
                            ? const [Color(0xFF5B21B6), Color(0xFFDB2777)]
                            : const [Color(0xFF0F2B5B), Color(0xFF1877F2)],
                      ),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(28),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _primary.withValues(alpha: 0.28),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Opacity(
                            opacity: 0.26,
                            child: Image.asset(_bannerImage, fit: BoxFit.cover),
                          ),
                        ),
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 16, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                      icon: const Icon(
                                        Icons.arrow_back_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        _title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 21,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.4,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.26),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            color: Color(0xFFFBBF24),
                                            size: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$totalStars',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      _headerStatChip(
                                        'Unlocked',
                                        'Lvl $_unlockedLevel / $_totalLevels',
                                      ),
                                      const SizedBox(width: 10),
                                      _headerStatChip(
                                        'Best Score',
                                        '${_isUnscramble ? _stats.unscrambleBest : _stats.wordChainBest}',
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Winding animated level roadmap
                SliverToBoxAdapter(
                  child: !_loaded
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 120),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : SizedBox(
                          width: screenW,
                          height: mapHeight,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Curved golden/blue ribbon road connecting all 30 nodes
                              Positioned.fill(
                                child: AnimatedBuilder(
                                  animation: _pathCtrl,
                                  builder: (context, _) {
                                    return CustomPaint(
                                      painter: _WindingRoadPainter(
                                        centers: nodeCenters,
                                        unlockedIndex: _unlockedLevel - 1,
                                        revealProgress: CurvedAnimation(
                                          parent: _pathCtrl,
                                          curve: Curves.easeOutCubic,
                                        ).value,
                                        activeStart: const Color(0xFFF59E0B),
                                        activeEnd: const Color(0xFF10B981),
                                      ),
                                    );
                                  },
                                ),
                              ),

                              // Individual interactive level nodes
                              ...List.generate(_totalLevels, (i) {
                                final level = i + 1;
                                final center = nodeCenters[i];
                                final isCompleted = level < _unlockedLevel;
                                final isCurrent = level == _unlockedLevel;
                                final isLocked = level > _unlockedLevel;
                                final stars = _starsMap[level] ?? 0;

                                return Positioned(
                                  left: center.dx - 46,
                                  top: center.dy - (_nodeSize / 2) - 24,
                                  width: 92,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Floating "PLAY" badge above current unlocked level
                                      SizedBox(
                                        height: 24,
                                        child: isCurrent
                                            ? AnimatedBuilder(
                                                animation: _pulseCtrl,
                                                builder: (context, child) {
                                                  return Transform.translate(
                                                    offset: Offset(
                                                      0,
                                                      -3.0 * _pulseCtrl.value,
                                                    ),
                                                    child: child,
                                                  );
                                                },
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFF132B4C),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: _primary
                                                            .withValues(
                                                                alpha: 0.3),
                                                        blurRadius: 8,
                                                        offset:
                                                            const Offset(0, 3),
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Text(
                                                    'PLAY',
                                                    style: TextStyle(
                                                      color: Color(0xFFFDE68A),
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: 0.8,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),

                                      // Node circle
                                      GestureDetector(
                                        onTap: () => _openLevel(level),
                                        child: _buildNode(
                                          level: level,
                                          isCompleted: isCompleted,
                                          isCurrent: isCurrent,
                                          isLocked: isLocked,
                                        ),
                                      ),

                                      // Tiny star row under completed levels
                                      if (isCompleted)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: List.generate(3, (s) {
                                              final earned = s < stars;
                                              return Icon(
                                                Icons.star_rounded,
                                                size: 13,
                                                color: earned
                                                    ? const Color(0xFFF59E0B)
                                                    : const Color(0xFFCBD5E1),
                                              );
                                            }),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 92)),
              ],
            ),

            // Sticky bottom Continue CTA
            Positioned(
              left: 18,
              right: 18,
              bottom: (bottomPad > 0 ? bottomPad : 12) + 6,
              child: Container(
                height: 54,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_primary, _accent],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: _primary.withValues(alpha: 0.36),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () => _openLevel(_unlockedLevel),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                  label: Text(
                    'Continue Level $_unlockedLevel',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerStatChip(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNode({
    required int level,
    required bool isCompleted,
    required bool isCurrent,
    required bool isLocked,
  }) {
    final bgColors = isCompleted
        ? const [Color(0xFF22C55E), Color(0xFF16A34A)]
        : isCurrent
            ? [_accent, _primary]
            : const [Color(0xFFE2E8F0), Color(0xFFCBD5E1)];

    final bevelColor = isCompleted
        ? const Color(0xFF15803D)
        : isCurrent
            ? const Color(0xFF1E40AF)
            : const Color(0xFF94A3B8);

    final nodeCore = Container(
      width: _nodeSize,
      height: _nodeSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bgColors,
        ),
        border: Border.all(
          color: isLocked ? const Color(0xFFE2E8F0) : Colors.white,
          width: isCurrent ? 3.5 : 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: bevelColor,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: (isCurrent ? _primary : bevelColor).withValues(alpha: 0.25),
            blurRadius: isCurrent ? 18 : 10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: isLocked
          ? const Icon(
              Icons.lock_rounded,
              color: Color(0xFF64748B),
              size: 24,
            )
          : isCompleted
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$level',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                      ),
                    ),
                    const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ],
                )
              : Text(
                  '$level',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
    );

    if (!isCurrent) return nodeCore;

    if (_justUnlockedLevel == level) {
      return AnimatedBuilder(
        animation: _unlockPopCtrl,
        builder: (context, child) {
          final t = _unlockPopCtrl.value;
          // First 35%: lock shakes & breaks open; after 35%: new level pops open with golden ring!
          final showingLock = t < 0.35;
          final burstT = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
          final popScale = showingLock
              ? 1.0
              : Curves.elasticOut.transform(burstT).clamp(0.6, 1.25);
          final shakeX = showingLock ? math.sin(t * 48) * 5.0 : 0.0;

          return Stack(
            alignment: Alignment.center,
            children: [
              if (!showingLock)
                Container(
                  width: _nodeSize + (34 * burstT),
                  height: _nodeSize + (34 * burstT),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFBBF24).withValues(
                        alpha: (1.0 - burstT).clamp(0.0, 1.0),
                      ),
                      width: 4.0 * (1.0 - burstT),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(shakeX, 0),
                child: Transform.scale(
                  scale: popScale,
                  child: showingLock
                      ? Container(
                          width: _nodeSize,
                          height: _nodeSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFCBD5E1),
                            border: Border.all(
                              color: const Color(0xFFFBBF24),
                              width: 2.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.lock_open_rounded,
                            color: Color(0xFF132B4C),
                            size: 28,
                          ),
                        )
                      : child,
                ),
              ),
            ],
          );
        },
        child: nodeCore,
      );
    }

    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (context, child) {
        final s = 1.0 + (0.07 * _pulseCtrl.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: _nodeSize + (20 * _pulseCtrl.value),
              height: _nodeSize + (20 * _pulseCtrl.value),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _primary.withValues(
                  alpha: 0.22 * (1.0 - _pulseCtrl.value),
                ),
              ),
            ),
            Transform.scale(scale: s, child: child),
          ],
        );
      },
      child: nodeCore,
    );
  }
}

class _WindingRoadPainter extends CustomPainter {
  final List<Offset> centers;
  final int unlockedIndex;
  final double revealProgress;
  final Color activeStart;
  final Color activeEnd;

  const _WindingRoadPainter({
    required this.centers,
    required this.unlockedIndex,
    required this.revealProgress,
    required this.activeStart,
    required this.activeEnd,
  });

  Path _buildSmoothPath(int lastIndex) {
    final path = Path();
    if (centers.isEmpty) return path;
    path.moveTo(centers[0].dx, centers[0].dy);
    for (var i = 0; i < lastIndex; i++) {
      final p0 = centers[i];
      final p1 = centers[i + 1];
      final midY = (p0.dy + p1.dy) / 2;
      path.cubicTo(p0.dx, midY, p1.dx, midY, p1.dx, p1.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    final fullPath = _buildSmoothPath(centers.length - 1);

    // Outer soft shadow ribbon
    final shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.35);

    // Base dashed/muted track
    final basePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE2E8F0);

    canvas.drawPath(fullPath, shadowPaint);
    canvas.drawPath(fullPath, basePaint);

    // Glowing golden-to-emerald completed progress ribbon
    if (unlockedIndex > 0) {
      final progressPath = _buildSmoothPath(unlockedIndex);
      final metrics = progressPath.computeMetrics().toList();
      if (metrics.isNotEmpty) {
        final metric = metrics.first;
        final drawn = metric.extractPath(0, metric.length * revealProgress);

        final activePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [activeEnd, activeStart],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

        canvas.drawPath(drawn, activePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WindingRoadPainter oldDelegate) {
    return oldDelegate.unlockedIndex != unlockedIndex ||
        oldDelegate.revealProgress != revealProgress;
  }
}
