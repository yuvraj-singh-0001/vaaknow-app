import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'games_storage.dart';
import 'word_bank.dart';

class _ChainEntry {
  final String word;
  final bool isUser;
  const _ChainEntry({required this.word, required this.isUser});
}

class WordChainGameScreen extends StatefulWidget {
  final int initialLevel;
  const WordChainGameScreen({super.key, this.initialLevel = 1});

  @override
  State<WordChainGameScreen> createState() => _WordChainGameScreenState();
}

class _WordChainGameScreenState extends State<WordChainGameScreen>
    with TickerProviderStateMixin {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _chainScroll = ScrollController();

  final Set<String> _usedWords = {};
  final List<_ChainEntry> _history = [];

  late final AnimationController _timerCtrl;
  late final AnimationController _shakeCtrl;
  late final AnimationController _wordPopCtrl;
  late final AnimationController _levelBannerCtrl;

  String _currentBotWord = 'APPLE';
  int _level = 1;
  int _score = 0;
  int _bestScore = 0;
  int _combo = 0;
  int _wordsByUser = 0;
  int _remainingSeconds = 10;
  int _roundDurationSeconds = 10;
  int _wordsInCurrentLevel = 0;
  bool _gameOver = false;
  bool _levelComplete = false;
  bool _botThinking = false;
  bool _newBest = false;
  int _earnedStars = 3;
  String? _feedback;
  Color _feedbackColor = const Color(0xFFEF4444);
  String? _levelUpText;

  Timer? _tickTimer;

  String get _targetLetter => _currentBotWord[_currentBotWord.length - 1];

  int get _minWordLength => _level >= 6 ? 4 : 3;

  int _durationForLevel(int level) {
    if (level <= 2) return 10;
    if (level <= 4) return 9;
    if (level <= 6) return 8;
    return 7;
  }

  @override
  void initState() {
    super.initState();
    _timerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _wordPopCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _levelBannerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _startNewGame();
    _loadBestScoreAsync();
  }

  Future<void> _loadBestScoreAsync() async {
    final stats = await GamesStorage.load();
    if (!mounted) return;
    setState(() => _bestScore = stats.wordChainBest);
  }

  void _startNewGame({int? levelOverride}) {
    _tickTimer?.cancel();
    _usedWords.clear();
    _history.clear();
    _ctrl.clear();

    final startLvl = levelOverride ?? widget.initialLevel;
    final firstWord = WordBank.pickBotWord(used: _usedWords, level: startLvl);
    _usedWords.add(firstWord);
    _history.add(_ChainEntry(word: firstWord, isUser: false));

    setState(() {
      _currentBotWord = firstWord;
      _level = startLvl;
      _wordsInCurrentLevel = 0;
      _score = 0;
      _combo = 0;
      _wordsByUser = 0;
      _gameOver = false;
      _levelComplete = false;
      _botThinking = false;
      _newBest = false;
      _feedback = null;
      _levelUpText = null;
    });

    _wordPopCtrl.forward(from: 0);
    _startTurnTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_gameOver) _focusNode.requestFocus();
    });
  }

  void _startNextLevel() {
    final nextLvl = (_level + 1).clamp(1, 30);
    _tickTimer?.cancel();
    _ctrl.clear();
    final freshBot = WordBank.pickBotWord(used: _usedWords, level: nextLvl);
    _usedWords.add(freshBot);
    _history.add(_ChainEntry(word: freshBot, isUser: false));

    setState(() {
      _level = nextLvl;
      _wordsInCurrentLevel = 0;
      _currentBotWord = freshBot;
      _levelComplete = false;
      _botThinking = false;
      _feedback = null;
    });
    _wordPopCtrl.forward(from: 0);
    _scrollChainToEnd();
    _startTurnTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_gameOver && !_levelComplete) _focusNode.requestFocus();
    });
  }

  void _startTurnTimer() {
    _tickTimer?.cancel();
    _roundDurationSeconds = _durationForLevel(_level);
    _remainingSeconds = _roundDurationSeconds;

    _timerCtrl
      ..duration = Duration(seconds: _roundDurationSeconds)
      ..forward(from: 0);

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _gameOver || _botThinking) return;
      final next = _remainingSeconds - 1;
      if (next <= 0) {
        setState(() => _remainingSeconds = 0);
        _triggerGameOver("Time's up!");
      } else {
        setState(() => _remainingSeconds = next);
        if (next <= 3) HapticFeedback.selectionClick();
      }
    });
  }

  void _showFeedback(String msg, Color color) {
    setState(() {
      _feedback = msg;
      _feedbackColor = color;
    });
  }

  Future<void> _submitWord() async {
    if (_gameOver || _botThinking) return;
    final raw = _ctrl.text.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
    if (raw.isEmpty) {
      _shakeCtrl.forward(from: 0);
      _showFeedback('Type a word starting with "$_targetLetter"!', const Color(0xFFF59E0B));
      return;
    }

    if (!raw.startsWith(_targetLetter)) {
      HapticFeedback.lightImpact();
      _shakeCtrl.forward(from: 0);
      _showFeedback('Must start with "$_targetLetter"!', const Color(0xFFEF4444));
      return;
    }

    if (raw.length < _minWordLength) {
      HapticFeedback.lightImpact();
      _shakeCtrl.forward(from: 0);
      _showFeedback('Use at least $_minWordLength letters!', const Color(0xFFEF4444));
      return;
    }

    if (_usedWords.contains(raw)) {
      HapticFeedback.lightImpact();
      _shakeCtrl.forward(from: 0);
      _showFeedback('"$raw" was already used!', const Color(0xFFF59E0B));
      return;
    }

    if (!WordBank.isReasonableEnglishWord(raw, _minWordLength)) {
      HapticFeedback.lightImpact();
      _shakeCtrl.forward(from: 0);
      _showFeedback('Enter a real English word!', const Color(0xFFEF4444));
      return;
    }

    // Accepted!
    _tickTimer?.cancel();
    _timerCtrl.stop();
    HapticFeedback.mediumImpact();

    final timeBonus = _remainingSeconds * 5;
    final newCombo = _combo + 1;
    final gained =
        50 + (raw.length * 6) + timeBonus + (newCombo >= 2 ? newCombo * 10 : 0);
    final newWordsCount = _wordsByUser + 1;
    final newWordsInLevel = _wordsInCurrentLevel + 1;
    final completedLevelNow = newWordsInLevel >= 3;

    _usedWords.add(raw);
    _history.add(_ChainEntry(word: raw, isUser: true));
    _ctrl.clear();

    final updatedScore = _score + gained;

    setState(() {
      _score = updatedScore;
      _combo = newCombo;
      _wordsByUser = newWordsCount;
      _wordsInCurrentLevel = newWordsInLevel;
      _botThinking = !completedLevelNow;
      _feedback =
          '+$gained pts${newCombo >= 2 ? "  •  ${newCombo}x Streak!" : ""}';
      _feedbackColor = const Color(0xFF22C55E);
    });
    _scrollChainToEnd();

    if (completedLevelNow) {
      _focusNode.unfocus();
      final stars = _remainingSeconds >= 5
          ? 3
          : (_remainingSeconds >= 2 ? 2 : 1);
      final xp = (gained ~/ 4).clamp(15, 70);
      await GamesStorage.completeWordChainLevel(
        level: _level,
        stars: stars,
        score: updatedScore,
        xpEarned: xp,
      );
      if (!mounted || _gameOver) return;
      setState(() {
        _earnedStars = stars;
        if (updatedScore > _bestScore) _bestScore = updatedScore;
        _levelComplete = true;
      });
      return;
    }

    // Brief playful bot reply pause
    await Future.delayed(const Duration(milliseconds: 620));
    if (!mounted || _gameOver || _levelComplete) return;

    final botNext = WordBank.pickBotWord(
      startingWith: raw[raw.length - 1],
      used: _usedWords,
      level: _level,
    );
    _usedWords.add(botNext);
    _history.add(_ChainEntry(word: botNext, isUser: false));

    setState(() {
      _currentBotWord = botNext;
      _botThinking = false;
    });
    _wordPopCtrl.forward(from: 0);
    _scrollChainToEnd();
    _startTurnTimer();
  }

  void _scrollChainToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chainScroll.hasClients) {
        _chainScroll.animateTo(
          _chainScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _triggerGameOver(String reason) async {
    if (_gameOver) return;
    _tickTimer?.cancel();
    _timerCtrl.stop();
    _focusNode.unfocus();
    HapticFeedback.heavyImpact();

    final xp = (_score ~/ 8).clamp(5, 250);
    final isNewBest = _score > _bestScore;

    await GamesStorage.recordWordChain(
      score: _score,
      level: _level,
      xpEarned: xp,
    );

    if (!mounted) return;
    setState(() {
      _gameOver = true;
      _feedback = reason;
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
    _wordPopCtrl.dispose();
    _levelBannerCtrl.dispose();
    _ctrl.dispose();
    _focusNode.dispose();
    _chainScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDanger = _remainingSeconds <= 3;
    final isWarn = _remainingSeconds <= 5 && !isDanger;
    final ringColor = isDanger
        ? const Color(0xFFEF4444)
        : isWarn
            ? const Color(0xFFF59E0B)
            : const Color(0xFF38BDF8);

    return Scaffold(
      backgroundColor: const Color(0xFF0A1628),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A1628),
              Color(0xFF0F254A),
              Color(0xFF102A54),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // Top HUD Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E5BE8).withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            'Level $_level',
                            style: const TextStyle(
                              color: Color(0xFF7DD3FC),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (_combo >= 2) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFFBBF24).withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              '${_combo}x',
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '$_score',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                height: 1.0,
                              ),
                            ),
                            Text(
                              'BEST $_bestScore',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Scrollable Main Playfield
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          const SizedBox(height: 10),

                          // Circular Animated Countdown Ring
                          SizedBox(
                            width: 96,
                            height: 96,
                            child: AnimatedBuilder(
                              animation: _timerCtrl,
                              builder: (context, _) {
                                final progress = (1.0 - _timerCtrl.value).clamp(0.0, 1.0);
                                return CustomPaint(
                                  painter: _CountdownRingPainter(
                                    progress: progress,
                                    color: ringColor,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$_remainingSeconds',
                                      style: TextStyle(
                                        color: ringColor,
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Bot Word Showcase Card
                          ScaleTransition(
                            scale: Tween<double>(begin: 0.90, end: 1.0).animate(
                              CurvedAnimation(
                                parent: _wordPopCtrl,
                                curve: Curves.easeOutBack,
                              ),
                            ),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF1877F2)
                                        .withValues(alpha: 0.22),
                                    blurRadius: 32,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.smart_toy_rounded,
                                        color: Color(0xFF7DD3FC),
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _botThinking
                                            ? 'THINKING...'
                                            : 'BOT WORD',
                                        style: const TextStyle(
                                          color: Color(0xFF7DD3FC),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: const TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2.5,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: _currentBotWord.substring(
                                            0,
                                            _currentBotWord.length - 1,
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                        TextSpan(
                                          text: _targetLetter,
                                          style: const TextStyle(
                                            color: Color(0xFFFBBF24),
                                            decoration:
                                                TextDecoration.underline,
                                            decorationColor: Color(0xFFFBBF24),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'Start with "$_targetLetter"  •  Min $_minWordLength letters',
                                      style: const TextStyle(
                                        color: Color(0xFFFDE68A),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Feedback line
                          SizedBox(
                            height: 22,
                            child: _feedback != null
                                ? Text(
                                    _feedback!,
                                    style: TextStyle(
                                      color: _feedbackColor,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          const SizedBox(height: 10),

                          // Shakeable Word Input Box + GO Button
                          AnimatedBuilder(
                            animation: _shakeCtrl,
                            builder: (context, child) {
                              final dx = math.sin(_shakeCtrl.value * math.pi * 4) *
                                  7.0 *
                                  (1 - _shakeCtrl.value);
                              return Transform.translate(
                                offset: Offset(dx, 0),
                                child: child,
                              );
                            },
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _ctrl,
                                    focusNode: _focusNode,
                                    enabled: !_gameOver && !_botThinking,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    textInputAction: TextInputAction.send,
                                    onSubmitted: (_) => _submitWord(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.5,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Word starting with $_targetLetter...',
                                      hintStyle: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.4),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0,
                                      ),
                                      filled: true,
                                      fillColor:
                                          Colors.white.withValues(alpha: 0.10),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 16,
                                      ),
                                      prefixIcon: Container(
                                        margin: const EdgeInsets.all(8),
                                        width: 34,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF59E0B),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          _targetLetter,
                                          style: const TextStyle(
                                            color: Color(0xFF0A1628),
                                            fontSize: 17,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: Colors.white
                                              .withValues(alpha: 0.22),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(
                                          color: Colors.white
                                              .withValues(alpha: 0.22),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: const BorderSide(
                                          color: Color(0xFFFBBF24),
                                          width: 1.8,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  height: 56,
                                  child: FilledButton(
                                    onPressed:
                                        (_gameOver || _botThinking)
                                            ? null
                                            : _submitWord,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF1877F2),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),

                          // Live Battle Chain Strip
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'WORD CHAIN (${_history.length})',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 38,
                            child: ListView.separated(
                              controller: _chainScroll,
                              scrollDirection: Axis.horizontal,
                              itemCount: _history.length,
                              separatorBuilder: (_, _) => Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                                child: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: Colors.white.withValues(alpha: 0.4),
                                ),
                              ),
                              itemBuilder: (_, i) {
                                final e = _history[i];
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: e.isUser
                                        ? const Color(0xFF22C55E)
                                            .withValues(alpha: 0.22)
                                        : const Color(0xFF38BDF8)
                                            .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: e.isUser
                                          ? const Color(0xFF4ADE80)
                                              .withValues(alpha: 0.5)
                                          : const Color(0xFF7DD3FC)
                                              .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    e.word,
                                    style: TextStyle(
                                      color: e.isUser
                                          ? const Color(0xFF86EFAC)
                                          : Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Level Up Animated Banner
              if (_levelUpText != null)
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _levelBannerCtrl,
                    builder: (context, _) {
                      final t = _levelBannerCtrl.value;
                      if (t <= 0 || t >= 1) return const SizedBox.shrink();
                      final opacity = t < 0.2
                          ? t / 0.2
                          : t > 0.75
                              ? (1 - t) / 0.25
                              : 1.0;
                      return Align(
                        alignment: const Alignment(0, -0.55),
                        child: Opacity(
                          opacity: opacity.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: 0.9 + (0.1 * opacity),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFF59E0B),
                                    Color(0xFFEC4899),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.45),
                                    blurRadius: 18,
                                  ),
                                ],
                              ),
                              child: Text(
                                _levelUpText!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

              // Level Complete Overlay
              if (_levelComplete) _buildLevelCompleteOverlay(),

              // Game Over Overlay
              if (_gameOver) _buildGameOverOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLevelCompleteOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        decoration: BoxDecoration(
          color: const Color(0xFF0F203D),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0xFF4ADE80).withValues(alpha: 0.45),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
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
                        ? const Color(0xFFFBBF24)
                        : Colors.white.withValues(alpha: 0.2),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
            Text(
              'Level $_level Complete!',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '3 words chained in Level $_level!',
              style: const TextStyle(
                color: Color(0xFF86EFAC),
                fontSize: 13.8,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _statBox('Score', '$_score', const Color(0xFF38BDF8)),
                const SizedBox(width: 8),
                _statBox('Best', '$_bestScore', const Color(0xFFFBBF24)),
                const SizedBox(width: 8),
                _statBox(
                  'Next',
                  'L${(_level + 1).clamp(1, 30)}',
                  const Color(0xFF4ADE80),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _startNextLevel,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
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
              child: Text(
                'Level Map',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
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
      color: Colors.black.withValues(alpha: 0.65),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        decoration: BoxDecoration(
          color: const Color(0xFF0F203D),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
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
                color: (_newBest
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFFEF4444))
                    .withValues(alpha: 0.18),
              ),
              child: Icon(
                _newBest
                    ? Icons.emoji_events_rounded
                    : Icons.timer_off_rounded,
                color: _newBest
                    ? const Color(0xFFFBBF24)
                    : const Color(0xFFF87171),
                size: 40,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _newBest ? 'New Best Score!' : 'Game Over',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _feedback ?? "Time's up!",
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _statBox('Score', '$_score', const Color(0xFF38BDF8)),
                const SizedBox(width: 8),
                _statBox('Level', '$_level', const Color(0xFFFBBF24)),
                const SizedBox(width: 8),
                _statBox('Words', '$_wordsByUser', const Color(0xFF4ADE80)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '+$xp XP earned  •  Best: $_bestScore',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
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
                  backgroundColor: const Color(0xFF1877F2),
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
              child: Text(
                'Back to Games',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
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
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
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
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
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

class _CountdownRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  const _CountdownRingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 6;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = Colors.white.withValues(alpha: 0.12);

    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
