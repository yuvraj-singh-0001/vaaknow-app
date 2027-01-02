import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'games_storage.dart';
import 'word_bank.dart';

class _TileTheme {
  final Color bg;
  final Color border;
  final Color shadow;
  final Color text;
  const _TileTheme({
    required this.bg,
    required this.border,
    required this.shadow,
    required this.text,
  });
}

class _LetterTile {
  final int id;
  final String char;
  final double angle; // Subtle playful tilt (-0.08 to +0.08 rad)
  final _TileTheme theme;
  const _LetterTile({
    required this.id,
    required this.char,
    required this.angle,
    required this.theme,
  });
}

/// Bright, modern, playful Unscramble Words game inspired by flagship EdTech UI:
/// - Floating circular blue-to-green timer overlapping the status pill bar
/// - White clue + real-time validated answer slots card (green ✓ / red !)
/// - Pastel tilted 3D-beveled letter tiles with soft faded used states
/// - Shuffle, Hint (-10 XP), and Vibration & Sound toggle
class UnscrambleGameScreen extends StatefulWidget {
  final int initialLevel;
  const UnscrambleGameScreen({super.key, this.initialLevel = 1});

  @override
  State<UnscrambleGameScreen> createState() => _UnscrambleGameScreenState();
}

class _UnscrambleGameScreenState extends State<UnscrambleGameScreen>
    with TickerProviderStateMixin {
  static const Color _navy = Color(0xFF132B4C);
  static const Color _primaryBlue = Color(0xFF1877F2);
  static const Color _green = Color(0xFF16A34A);
  static const Color _red = Color(0xFFDC2626);

  static const List<_TileTheme> _palette = [
    _TileTheme(
      bg: Color(0xFFDBEAFE),
      border: Color(0xFF93C5FD),
      shadow: Color(0xFF60A5FA),
      text: Color(0xFF1D4ED8),
    ),
    _TileTheme(
      bg: Color(0xFFFEF3C7),
      border: Color(0xFFFCD34D),
      shadow: Color(0xFFF59E0B),
      text: Color(0xFFB45309),
    ),
    _TileTheme(
      bg: Color(0xFFCCFBF1),
      border: Color(0xFF5EEAD4),
      shadow: Color(0xFF14B8A6),
      text: Color(0xFF0F766E),
    ),
    _TileTheme(
      bg: Color(0xFFFEE2E2),
      border: Color(0xFFFCA5A5),
      shadow: Color(0xFFF87171),
      text: Color(0xFFB91C1C),
    ),
    _TileTheme(
      bg: Color(0xFFF3E8FF),
      border: Color(0xFFD8B4FE),
      shadow: Color(0xFFC084FC),
      text: Color(0xFF7E22CE),
    ),
  ];

  final Set<String> _usedWords = {};
  final math.Random _rng = math.Random();

  late final AnimationController _timerCtrl;
  late final AnimationController _shakeCtrl;
  late final AnimationController _popCtrl;

  String _targetWord = 'SCHOOL';
  List<_LetterTile> _allTiles = [];
  Set<int> _usedTileIds = {};
  List<_LetterTile?> _placed = List<_LetterTile?>.filled(6, null);

  int _level = 1;
  int _score = 0;
  int _bestScore = 0;
  int _solvedCount = 0;
  int _remainingSeconds = 50;
  int _roundDuration = 50;
  bool _gameOver = false;
  bool _levelComplete = false;
  bool _isSolving = false;
  bool _newBest = false;
  int _earnedStars = 3;
  bool _hapticsOn = true;
  int? _hoverSlotIndex;

  Timer? _tickTimer;

  String get _modeLabel {
    if (_level <= 20) return 'Lvl 1–20: 50s Mode';
    if (_level <= 40) return 'Lvl 21–40: 40s Mode';
    return 'Lvl 41+: 30s Mode';
  }

  int _durationForLevel(int level) {
    if (level <= 20) return 50;
    if (level <= 40) return 40;
    return 30;
  }

  @override
  void initState() {
    super.initState();
    _timerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 50),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _popCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _startNewGame();
    _loadBestScoreAsync();
  }

  Future<void> _loadBestScoreAsync() async {
    final stats = await GamesStorage.load();
    if (!mounted) return;
    setState(() => _bestScore = stats.unscrambleBest);
  }

  void _startNewGame({int? levelOverride}) {
    _tickTimer?.cancel();
    _usedWords.clear();
    setState(() {
      _level = levelOverride ?? widget.initialLevel;
      _score = 0;
      _solvedCount = 0;
      _gameOver = false;
      _levelComplete = false;
      _isSolving = false;
      _newBest = false;
    });
    _loadNextWord();
  }

  void _startNextLevel() {
    _tickTimer?.cancel();
    setState(() {
      _level = (_level + 1).clamp(1, 30);
      _levelComplete = false;
      _isSolving = false;
    });
    _loadNextWord();
  }

  void _loadNextWord() {
    final word = WordBank.pickUnscrambleWord(level: _level, used: _usedWords);
    _usedWords.add(word);
    // Add 1–2 subtle distractor decoy letters on Level 2+ for extra fun!
    final distractors = _level <= 1 ? 0 : (_level <= 4 ? 1 : 2);
    final scrambled = WordBank.scrambleWord(word, extraDistractors: distractors);

    setState(() {
      _targetWord = word;
      _allTiles = List.generate(scrambled.length, (i) {
        final tilt = (_rng.nextDouble() * 0.14) - 0.07; // playful slight angle
        return _LetterTile(
          id: i,
          char: scrambled[i],
          angle: tilt,
          theme: _palette[i % _palette.length],
        );
      });
      _usedTileIds = {};
      _placed = List<_LetterTile?>.filled(word.length, null);
      _isSolving = false;
    });

    _popCtrl.forward(from: 0);
    _startRoundTimer();
  }

  void _startRoundTimer() {
    _tickTimer?.cancel();
    _roundDuration = _durationForLevel(_level);
    _remainingSeconds = _roundDuration;
    _timerCtrl
      ..duration = Duration(seconds: _roundDuration)
      ..forward(from: 0);

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _gameOver || _isSolving) return;
      final next = _remainingSeconds - 1;
      if (next <= 0) {
        setState(() => _remainingSeconds = 0);
        _triggerGameOver();
      } else {
        setState(() => _remainingSeconds = next);
        if (next <= 5 && _hapticsOn) HapticFeedback.selectionClick();
      }
    });
  }

  void _tapTile(_LetterTile tile) {
    if (_gameOver || _isSolving || _usedTileIds.contains(tile.id)) return;
    final emptySlot = _placed.indexOf(null);
    if (emptySlot == -1) return;
    _placeTileAtSlot(tile, emptySlot);
  }

  void _placeTileAtSlot(_LetterTile tile, int slotIndex) {
    if (_gameOver ||
        _isSolving ||
        slotIndex < 0 ||
        slotIndex >= _placed.length) {
      return;
    }

    final isCorrectLetter = tile.char == _targetWord[slotIndex];
    if (_hapticsOn) {
      if (isCorrectLetter) {
        HapticFeedback.selectionClick();
      } else {
        HapticFeedback.heavyImpact();
      }
    }

    setState(() {
      final prevSlot = _placed.indexWhere((t) => t?.id == tile.id);
      if (prevSlot != -1) _placed[prevSlot] = null;

      final displaced = _placed[slotIndex];
      if (displaced != null && displaced.id != tile.id) {
        _usedTileIds.remove(displaced.id);
      }

      _usedTileIds.add(tile.id);
      _placed[slotIndex] = tile;
      _hoverSlotIndex = null;
    });

    if (!isCorrectLetter) {
      _shakeCtrl.forward(from: 0);
      return;
    }

    final allRight = List.generate(
      _targetWord.length,
      (i) => _placed[i]?.char == _targetWord[i],
    ).every((ok) => ok);

    if (allRight) {
      _handleSolved();
    }
  }

  Widget _buildFloatingDragTile(_LetterTile tile) {
    return Transform.scale(
      scale: 1.12,
      child: Container(
        width: 62,
        height: 64,
        decoration: BoxDecoration(
          color: tile.theme.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: tile.theme.border, width: 2.0),
          boxShadow: [
            BoxShadow(
              color: tile.theme.shadow.withValues(alpha: 0.45),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          tile.char,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: tile.theme.text,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }

  void _tapPlacedSlot(int index) {
    if (_gameOver || _isSolving) return;
    final tile = _placed[index];
    if (tile == null) return;

    if (_hapticsOn) HapticFeedback.selectionClick();
    setState(() {
      _usedTileIds.remove(tile.id);
      _placed[index] = null;
    });
  }

  void _shuffleTiles() {
    if (_gameOver || _isSolving) return;
    if (_hapticsOn) HapticFeedback.selectionClick();
    setState(() {
      _allTiles = List<_LetterTile>.from(_allTiles)..shuffle(_rng);
    });
    _popCtrl.forward(from: 0.4);
  }

  void _useHint() {
    if (_gameOver || _isSolving) return;

    // Find first empty or incorrect slot
    int targetSlot = -1;
    for (var i = 0; i < _targetWord.length; i++) {
      if (_placed[i]?.char != _targetWord[i]) {
        targetSlot = i;
        break;
      }
    }
    if (targetSlot == -1) return;

    final neededChar = _targetWord[targetSlot];
    _LetterTile? found;

    // Prefer an unused matching tile first
    for (final t in _allTiles) {
      if (!_usedTileIds.contains(t.id) && t.char == neededChar) {
        found = t;
        break;
      }
    }
    // Otherwise swap from another misplaced slot
    if (found == null) {
      for (var j = 0; j < _placed.length; j++) {
        final cur = _placed[j];
        if (j != targetSlot && cur != null && cur.char == neededChar && cur.char != _targetWord[j]) {
          found = cur;
          _placed[j] = null;
          _usedTileIds.remove(cur.id);
          break;
        }
      }
    }

    if (found == null) return;
    if (_hapticsOn) HapticFeedback.lightImpact();

    setState(() {
      final displaced = _placed[targetSlot];
      if (displaced != null) _usedTileIds.remove(displaced.id);
      _placed[targetSlot] = found;
      _usedTileIds.add(found!.id);
      _score = (_score - 10).clamp(0, 9999999);
    });

    final allRight = List.generate(
      _targetWord.length,
      (i) => _placed[i]?.char == _targetWord[i],
    ).every((ok) => ok);
    if (allRight) {
      _handleSolved();
    }
  }

  Future<void> _handleSolved() async {
    _tickTimer?.cancel();
    _timerCtrl.stop();
    if (_hapticsOn) HapticFeedback.mediumImpact();

    final gained = 50 + (_targetWord.length * 8) + _remainingSeconds;
    final ratio = _remainingSeconds / (_roundDuration > 0 ? _roundDuration : 50);
    final stars = ratio >= 0.55 ? 3 : (ratio >= 0.25 ? 2 : 1);
    final xpEarned = (gained ~/ 5).clamp(10, 60);
    final nextScore = _score + gained;
    final completedLevel = _level;

    await GamesStorage.completeUnscrambleLevel(
      level: completedLevel,
      stars: stars,
      score: nextScore,
      xpEarned: xpEarned,
    );

    if (!mounted || _gameOver) return;
    setState(() {
      _isSolving = true;
      _score = nextScore;
      _solvedCount++;
      _earnedStars = stars;
      if (nextScore > _bestScore) _bestScore = nextScore;
    });

    await Future.delayed(const Duration(milliseconds: 520));
    if (!mounted || _gameOver) return;
    setState(() => _levelComplete = true);
  }

  Future<void> _triggerGameOver() async {
    if (_gameOver) return;
    _tickTimer?.cancel();
    _timerCtrl.stop();
    if (_hapticsOn) HapticFeedback.heavyImpact();

    final xp = (_score ~/ 8).clamp(5, 250);
    final isNewBest = _score > _bestScore;

    await GamesStorage.recordUnscramble(
      score: _score,
      level: _level,
      xpEarned: xp,
    );

    if (!mounted) return;
    setState(() {
      _gameOver = true;
      if (isNewBest) {
        _bestScore = _score;
        _newBest = true;
      }
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _timerCtrl.dispose();
    _shakeCtrl.dispose();
    _popCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clue = WordBank.clueFor(_targetWord);
    final screenW = MediaQuery.sizeOf(context).width;
    final n = _targetWord.length;
    final slotGap = n >= 8 ? 5.0 : 8.0;
    final slotSize =
        ((screenW - 76 - (slotGap * (n - 1))) / n).clamp(30.0, 48.0);

    final isDanger = _remainingSeconds <= 10;
    final timerColor = isDanger ? _red : const Color(0xFF16A34A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F8FD),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFFF5F8FD),
                Color(0xFFEEF3FA),
              ],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // Crisp Light Top Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 16, 6),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: _navy,
                              size: 24,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'Unscramble Words',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: _navy,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF3FF),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFFCCE1FF),
                              ),
                            ),
                            child: Text(
                              'Level $_level',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E5FAF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Status Bar with Overlapping Circular Blue→Green Timer
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: SizedBox(
                        height: 78,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // White pill background strip
                            Container(
                              height: 52,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFE4ECF5),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _navy.withValues(alpha: 0.06),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      _modeLabel,
                                      style: const TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF9E7),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFFFDE68A),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 16,
                                          color: Color(0xFFF59E0B),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$_score',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFB45309),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Elevated Center Circular Timer Ring
                            Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (isDanger
                                            ? _red
                                            : const Color(0xFF10B981))
                                        .withValues(alpha: 0.22),
                                    blurRadius: 16,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: AnimatedBuilder(
                                animation: _timerCtrl,
                                builder: (context, _) {
                                  final progress =
                                      (1.0 - _timerCtrl.value).clamp(0.0, 1.0);
                                  return CustomPaint(
                                    painter: _ModernArcTimerPainter(
                                      progress: progress,
                                      isDanger: isDanger,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.timer_outlined,
                                          size: 15,
                                          color: timerColor,
                                        ),
                                        Text(
                                          '${_remainingSeconds}s',
                                          style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w900,
                                            color: _navy,
                                            height: 1.05,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Main Hint + Answer Slots White Card
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFFE4ECF5),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _navy.withValues(alpha: 0.06),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // Soft icy-blue Clue Banner
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F6FF),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFDCEAFE),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    clue.emoji,
                                    style: const TextStyle(fontSize: 26),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: RichText(
                                      text: TextSpan(
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: Color(0xFF334155),
                                          height: 1.35,
                                        ),
                                        children: [
                                          const TextSpan(
                                            text: 'Hint: ',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: _navy,
                                            ),
                                          ),
                                          TextSpan(text: clue.clue),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => setState(
                                      () => _hapticsOn = !_hapticsOn,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(7),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                _navy.withValues(alpha: 0.08),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        _hapticsOn
                                            ? Icons.volume_up_rounded
                                            : Icons.volume_off_rounded,
                                        size: 16,
                                        color: _navy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Real-time validated answer slots (green ✓ / red !)
                            AnimatedBuilder(
                              animation: _shakeCtrl,
                              builder: (context, child) {
                                final dx =
                                    math.sin(_shakeCtrl.value * math.pi * 4) *
                                        6.0 *
                                        (1 - _shakeCtrl.value);
                                return Transform.translate(
                                  offset: Offset(dx, 0),
                                  child: child,
                                );
                              },
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(n, (i) {
                                  final tile =
                                      i < _placed.length ? _placed[i] : null;
                                  final filled = tile != null;
                                  final right =
                                      filled && tile.char == _targetWord[i];
                                  final wrong = filled && !right;
                                  final isHovered = _hoverSlotIndex == i;

                                  return DragTarget<_LetterTile>(
                                    onWillAcceptWithDetails: (_) {
                                      if (!_gameOver && !_isSolving) {
                                        if (_hoverSlotIndex != i) {
                                          setState(() => _hoverSlotIndex = i);
                                        }
                                        return true;
                                      }
                                      return false;
                                    },
                                    onLeave: (_) {
                                      if (_hoverSlotIndex == i) {
                                        setState(() => _hoverSlotIndex = null);
                                      }
                                    },
                                    onAcceptWithDetails: (details) {
                                      _placeTileAtSlot(details.data, i);
                                    },
                                    builder: (context, _, _) {
                                      final slotWidget = GestureDetector(
                                        onTap: () => _tapPlacedSlot(i),
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              width: slotSize,
                                              height: slotSize * 1.08,
                                              margin: EdgeInsets.only(
                                                right: i < n - 1 ? slotGap : 0,
                                              ),
                                              transform: isHovered
                                                  ? Matrix4.diagonal3Values(
                                                      1.08, 1.08, 1.0)
                                                  : Matrix4.identity(),
                                              transformAlignment:
                                                  Alignment.center,
                                              decoration: BoxDecoration(
                                                color: _isSolving
                                                    ? const Color(0xFFECFDF5)
                                                    : wrong
                                                        ? const Color(
                                                            0xFFFEF2F2)
                                                        : isHovered
                                                            ? const Color(
                                                                0xFFEFF6FF)
                                                            : right
                                                                ? Colors.white
                                                                : const Color(
                                                                    0xFFF8FAFC),
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                                border: Border.all(
                                                  color: _isSolving
                                                      ? _green
                                                      : wrong
                                                          ? _red
                                                          : (right || isHovered)
                                                              ? _primaryBlue
                                                              : const Color(
                                                                  0xFFCBD5E1),
                                                  width: (filled || isHovered)
                                                      ? 2.1
                                                      : 1.3,
                                                ),
                                                boxShadow: (filled || isHovered)
                                                    ? [
                                                        BoxShadow(
                                                          color: (wrong
                                                                  ? _red
                                                                  : _primaryBlue)
                                                              .withValues(
                                                            alpha: isHovered
                                                                ? 0.28
                                                                : 0.16,
                                                          ),
                                                          blurRadius: isHovered
                                                              ? 14
                                                              : 10,
                                                          offset: const Offset(
                                                              0, 3),
                                                        ),
                                                      ]
                                                    : const [],
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                tile?.char ?? '',
                                                style: TextStyle(
                                                  fontSize: slotSize * 0.50,
                                                  fontWeight: FontWeight.w900,
                                                  color: _isSolving
                                                      ? _green
                                                      : wrong
                                                          ? _red
                                                          : _navy,
                                                ),
                                              ),
                                            ),
                                            if (right || wrong)
                                              Positioned(
                                                right: (i < n - 1
                                                        ? slotGap
                                                        : 0) -
                                                    4,
                                                top: -6,
                                                child: Container(
                                                  width: 18,
                                                  height: 18,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        right ? _green : _red,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: Colors.white,
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                  child: Icon(
                                                    right
                                                        ? Icons.check_rounded
                                                        : Icons
                                                            .priority_high_rounded,
                                                    size: 11,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      );

                                      if (filled && !_isSolving && !_gameOver) {
                                        return Draggable<_LetterTile>(
                                          data: tile,
                                          feedback: Material(
                                            color: Colors.transparent,
                                            child:
                                                _buildFloatingDragTile(tile),
                                          ),
                                          childWhenDragging: Opacity(
                                            opacity: 0.35,
                                            child: slotWidget,
                                          ),
                                          child: slotWidget,
                                        );
                                      }
                                      return slotWidget;
                                    },
                                  );
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Playful Floating Pastel Letter Tiles Area
                    Expanded(
                      child: Center(
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.90, end: 1.0).animate(
                            CurvedAnimation(
                              parent: _popCtrl,
                              curve: Curves.easeOutBack,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Wrap(
                              spacing: 16,
                              runSpacing: 18,
                              alignment: WrapAlignment.center,
                              children: _allTiles.map((tile) {
                                final used = _usedTileIds.contains(tile.id);
                                final tileCard = Transform.rotate(
                                  angle: used ? 0 : tile.angle,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: 60,
                                    height: 62,
                                    decoration: BoxDecoration(
                                      color: used
                                          ? const Color(0xFFECEFF4)
                                          : tile.theme.bg,
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: used
                                            ? const Color(0xFFE2E8F0)
                                            : tile.theme.border,
                                        width: 1.5,
                                      ),
                                      boxShadow: used
                                          ? const []
                                          : [
                                              BoxShadow(
                                                color: tile.theme.shadow,
                                                offset: const Offset(0, 4),
                                              ),
                                              BoxShadow(
                                                color: tile.theme.shadow
                                                    .withValues(alpha: 0.25),
                                                blurRadius: 12,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      tile.char,
                                      style: TextStyle(
                                        fontSize: 27,
                                        fontWeight: FontWeight.w900,
                                        color: used
                                            ? const Color(0xFFA0AEC0)
                                            : tile.theme.text,
                                      ),
                                    ),
                                  ),
                                );

                                if (used) return tileCard;

                                return Draggable<_LetterTile>(
                                  data: tile,
                                  feedback: Material(
                                    color: Colors.transparent,
                                    child: _buildFloatingDragTile(tile),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: 0.28,
                                    child: tileCard,
                                  ),
                                  child: GestureDetector(
                                    onTap: () => _tapTile(tile),
                                    child: tileCard,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Bottom Action Buttons: Shuffle | Hint (-10 XP)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: FilledButton.tonalIcon(
                                onPressed: _shuffleTiles,
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFEAF0F7),
                                  foregroundColor: _navy,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(Icons.shuffle_rounded, size: 19),
                                label: const Text(
                                  'Shuffle',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: OutlinedButton.icon(
                                onPressed: _useHint,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFFBEB),
                                  foregroundColor: const Color(0xFFB45309),
                                  side: const BorderSide(
                                    color: Color(0xFFFCD34D),
                                    width: 1.3,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.lightbulb_outline_rounded,
                                  size: 19,
                                  color: Color(0xFFD97706),
                                ),
                                label: const Text(
                                  'Hint (-10 XP)',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Subtle Vibration & Sound toggle pill
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: GestureDetector(
                        onTap: () => setState(() => _hapticsOn = !_hapticsOn),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _hapticsOn
                                    ? 'Vibration & Sound ON'
                                    : 'Vibration & Sound OFF',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _hapticsOn
                                    ? Icons.vibration_rounded
                                    : Icons.volume_off_rounded,
                                size: 15,
                                color: _hapticsOn
                                    ? _primaryBlue
                                    : const Color(0xFF94A3B8),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (_levelComplete) _buildLevelCompleteOverlay(),
                if (_gameOver) _buildGameOverOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLevelCompleteOverlay() {
    final xp = ((50 + (_targetWord.length * 8) + _remainingSeconds) ~/ 5)
        .clamp(10, 60);
    return Container(
      color: const Color(0xFF0A192F).withValues(alpha: 0.56),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) {
                final earned = i < _earnedStars;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    Icons.star_rounded,
                    size: i == 1 ? 52 : 40,
                    color: earned
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFFE2E8F0),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            Text(
              'Level $_level Complete!',
              style: const TextStyle(
                color: _navy,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Word: $_targetWord  •  +$xp XP',
              style: const TextStyle(
                color: _green,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _statBox('Score', '$_score', _primaryBlue),
                const SizedBox(width: 8),
                _statBox('Best', '$_bestScore', const Color(0xFFD97706)),
                const SizedBox(width: 8),
                _statBox('Next', 'L${(_level + 1).clamp(1, 30)}', _green),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _startNextLevel,
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(
                  _level < 30 ? 'Play Level ${_level + 1}' : 'Play Again',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Level Map',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    final xp = (_score ~/ 8).clamp(5, 250);
    return Container(
      color: const Color(0xFF0A192F).withValues(alpha: 0.56),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _newBest
                    ? const Color(0xFFFEF3C7)
                    : const Color(0xFFFEE2E2),
              ),
              child: Icon(
                _newBest
                    ? Icons.emoji_events_rounded
                    : Icons.timer_off_rounded,
                color: _newBest ? const Color(0xFFD97706) : _red,
                size: 38,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _newBest ? 'New Best Score!' : "Time's Up!",
              style: const TextStyle(
                color: _navy,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Answer: $_targetWord',
                style: const TextStyle(
                  color: _primaryBlue,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _statBox('Score', '$_score', _primaryBlue),
                const SizedBox(width: 8),
                _statBox('Level', '$_level', const Color(0xFFD97706)),
                const SizedBox(width: 8),
                _statBox('Solved', '$_solvedCount', _green),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '+$xp XP earned  •  Best: $_bestScore',
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 12.8,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _startNewGame,
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.replay_rounded),
                label: const Text(
                  'Play Again',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Back to Games',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String label, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Text(
              val,
              style: TextStyle(
                color: color,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModernArcTimerPainter extends CustomPainter {
  final double progress;
  final bool isDanger;
  const _ModernArcTimerPainter({
    required this.progress,
    required this.isDanger,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 5;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..color = const Color(0xFFE2E8F0);

    final rect = Rect.fromCircle(center: center, radius: radius);
    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..shader = (isDanger
              ? const LinearGradient(
                  colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                )
              : const LinearGradient(
                  colors: [Color(0xFF1877F2), Color(0xFF16A34A)],
                ))
          .createShader(rect);

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ModernArcTimerPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDanger != isDanger;
  }
}
