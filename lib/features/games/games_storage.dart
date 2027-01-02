import '../../core/network/api_client.dart';

class GamesStats {
  final int wordChainBest;
  final int wordChainBestLevel;
  final int wordChainUnlockedLevel;
  final Map<int, int> wordChainStars;

  final int unscrambleBest;
  final int unscrambleBestLevel;
  final int unscrambleUnlockedLevel;
  final Map<int, int> unscrambleStars;

  final int totalXp;

  const GamesStats({
    this.wordChainBest = 0,
    this.wordChainBestLevel = 1,
    this.wordChainUnlockedLevel = 1,
    this.wordChainStars = const {},
    this.unscrambleBest = 0,
    this.unscrambleBestLevel = 1,
    this.unscrambleUnlockedLevel = 1,
    this.unscrambleStars = const {},
    this.totalXp = 0,
  });

  int get playerRankLevel => (totalXp ~/ 250) + 1;

  int totalStarsFor({required bool isUnscramble}) {
    final map = isUnscramble ? unscrambleStars : wordChainStars;
    return map.values.fold<int>(0, (sum, s) => sum + s);
  }

  static Map<int, int> _parseStars(dynamic raw) {
    final out = <int, int>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        final level = int.tryParse(k.toString()) ?? 0;
        final stars = (v is num) ? v.toInt() : int.tryParse(v.toString()) ?? 0;
        if (level > 0 && stars > 0) out[level] = stars;
      });
    }
    return out;
  }

  factory GamesStats.fromJson(Map<String, dynamic> json) {
    final wc = json['wordChain'] is Map<String, dynamic>
        ? json['wordChain'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final un = json['unscramble'] is Map<String, dynamic>
        ? json['unscramble'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return GamesStats(
      wordChainBest: (wc['bestScore'] as num?)?.toInt() ?? 0,
      wordChainBestLevel: (wc['bestLevel'] as num?)?.toInt() ?? 1,
      wordChainUnlockedLevel: (wc['unlockedLevel'] as num?)?.toInt() ?? 1,
      wordChainStars: _parseStars(wc['stars']),
      unscrambleBest: (un['bestScore'] as num?)?.toInt() ?? 0,
      unscrambleBestLevel: (un['bestLevel'] as num?)?.toInt() ?? 1,
      unscrambleUnlockedLevel: (un['unlockedLevel'] as num?)?.toInt() ?? 1,
      unscrambleStars: _parseStars(un['stars']),
      totalXp: (json['totalXp'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persists all game levels, stars, best scores, and XP directly in MongoDB
/// (per authenticated Vaaknow user account — syncs across every device!).
class GamesStorage {
  GamesStorage._();

  static GamesStats _cached = const GamesStats();

  static void resetCache() {
    _cached = const GamesStats();
  }

  static Future<GamesStats> load() async {
    try {
      final res = await ApiClient.dio.get('/games/progress');
      if (res.data is Map<String, dynamic>) {
        _cached = GamesStats.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {
      // Keep last known in-memory state if momentarily offline
    }
    return _cached;
  }

  static Future<GamesStats> recordWordChain({
    required int score,
    required int level,
    required int xpEarned,
  }) async {
    try {
      final res = await ApiClient.dio.post('/games/progress', data: {
        'game': 'wordChain',
        'score': score,
        'level': level,
        'xpEarned': xpEarned,
      });
      if (res.data is Map<String, dynamic>) {
        _cached = GamesStats.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return _cached;
  }

  static Future<GamesStats> completeWordChainLevel({
    required int level,
    required int stars,
    required int score,
    required int xpEarned,
  }) async {
    try {
      final res = await ApiClient.dio.post('/games/progress', data: {
        'game': 'wordChain',
        'levelCompleted': level,
        'level': level,
        'stars': stars,
        'score': score,
        'xpEarned': xpEarned,
      });
      if (res.data is Map<String, dynamic>) {
        _cached = GamesStats.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return _cached;
  }

  static Future<GamesStats> recordUnscramble({
    required int score,
    required int level,
    required int xpEarned,
  }) async {
    try {
      final res = await ApiClient.dio.post('/games/progress', data: {
        'game': 'unscramble',
        'score': score,
        'level': level,
        'xpEarned': xpEarned,
      });
      if (res.data is Map<String, dynamic>) {
        _cached = GamesStats.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return _cached;
  }

  static Future<GamesStats> completeUnscrambleLevel({
    required int level,
    required int stars,
    required int score,
    required int xpEarned,
  }) async {
    try {
      final res = await ApiClient.dio.post('/games/progress', data: {
        'game': 'unscramble',
        'levelCompleted': level,
        'level': level,
        'stars': stars,
        'score': score,
        'xpEarned': xpEarned,
      });
      if (res.data is Map<String, dynamic>) {
        _cached = GamesStats.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return _cached;
  }
}
