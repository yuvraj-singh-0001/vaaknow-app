import 'dart:math';

/// Curated student-friendly English vocabulary bank for both Vaaknow games:
/// 1. Word Chain Battle (bot words grouped A–Z + fast validation set)
/// 2. Unscramble Words (progressive Easy → Medium → Hard → Master tiers)
class WordBank {
  WordBank._();

  static final Random _rng = Random();

  static const Map<String, List<String>> wordsByLetter = {
    'A': ['APPLE', 'ANT', 'ARROW', 'ACTOR', 'ANGEL', 'ALARM', 'APRIL', 'ATLAS', 'AMBER', 'ARTIST', 'ANIMAL', 'ACTION', 'ASTRONAUT', 'ADVENTURE'],
    'B': ['BALL', 'BOOK', 'BIRD', 'BLUE', 'BOAT', 'BREAD', 'BRAIN', 'BEACH', 'BRIDGE', 'BRIGHT', 'BUTTER', 'BANANA', 'BALLOON', 'BUTTERFLY'],
    'C': ['CAT', 'CAKE', 'CLOUD', 'CLOCK', 'CHAIR', 'CROWN', 'COLOR', 'CANDLE', 'CASTLE', 'CAMERA', 'CIRCLE', 'COMPASS', 'CALENDAR', 'CHOCOLATE'],
    'D': ['DOG', 'DOOR', 'DESK', 'DREAM', 'DANCE', 'DRINK', 'DIARY', 'DOCTOR', 'DRAGON', 'DESERT', 'DOLLAR', 'DOLPHIN', 'DIAMOND', 'DISCOVERY'],
    'E': ['EGG', 'EAR', 'EARTH', 'EAGLE', 'ENERGY', 'ENGINE', 'EMPIRE', 'ELEPHANT', 'ENVELOPE', 'ELECTRIC', 'EVENING', 'EXPLORER', 'EDUCATION'],
    'F': ['FISH', 'FLAG', 'FROG', 'FLAME', 'FIELD', 'FRUIT', 'FLOWER', 'FOREST', 'FRIEND', 'FUTURE', 'FLIGHT', 'FOUNTAIN', 'FESTIVAL', 'FOOTBALL'],
    'G': ['GOLD', 'GOAT', 'GAME', 'GIFT', 'GRAPE', 'GLASS', 'GRASS', 'GARDEN', 'GUITAR', 'GALAXY', 'GOLDEN', 'GIRAFFE', 'GRAVITY', 'GEOMETRY'],
    'H': ['HOME', 'HAND', 'HAT', 'HILL', 'HEART', 'HOUSE', 'HONEY', 'HORSE', 'HARBOR', 'HAMMER', 'HEALTH', 'HISTORY', 'HARMONY', 'HORIZON'],
    'I': ['ICE', 'INK', 'IRON', 'IDEA', 'ISLAND', 'INSECT', 'INVENT', 'INDIGO', 'IMPACT', 'IGLOO', 'IMAGINE', 'ICEBERG', 'INSPIRE', 'INTERNET'],
    'J': ['JAM', 'JAR', 'JET', 'JUMP', 'JUICE', 'JOKER', 'JEWEL', 'JUNGLE', 'JACKET', 'JIGSAW', 'JOURNEY', 'JUSTICE', 'JELLYFISH'],
    'K': ['KEY', 'KITE', 'KING', 'KIND', 'KNEE', 'KOALA', 'KNIGHT', 'KITCHEN', 'KETTLE', 'KINGDOM', 'KANGAROO', 'KNOWLEDGE', 'KEYBOARD'],
    'L': ['LEAF', 'LION', 'LAMP', 'LAKE', 'LIGHT', 'LEMON', 'LAUGH', 'LADDER', 'LETTER', 'LESSON', 'LIBRARY', 'LANTERN', 'LIGHTNING'],
    'M': ['MOON', 'MILK', 'MAP', 'MIND', 'MUSIC', 'MAGIC', 'MANGO', 'MIRROR', 'MARKET', 'MONKEY', 'MELODY', 'MORNING', 'MOUNTAIN', 'MYSTERY'],
    'N': ['NEST', 'NOSE', 'NET', 'NOTE', 'NIGHT', 'NORTH', 'NURSE', 'NATURE', 'NUMBER', 'NOODLE', 'NEBULA', 'NETWORK', 'NOTEBOOK', 'NEIGHBOR'],
    'O': ['OWL', 'OIL', 'OPEN', 'ORANGE', 'OCEAN', 'OLIVE', 'ORBIT', 'OFFICE', 'OXYGEN', 'ORCHID', 'ORCHESTRA', 'ORIGAMI', 'OCTOPUS'],
    'P': ['PEN', 'PLAY', 'PEAR', 'PARK', 'PAPER', 'PIANO', 'PLANT', 'PLANET', 'PENCIL', 'PUZZLE', 'PIRATE', 'PICTURE', 'PENGUIN', 'PYRAMID'],
    'Q': ['QUIZ', 'QUEEN', 'QUICK', 'QUIET', 'QUILT', 'QUARTZ', 'QUIVER', 'QUALITY', 'QUARTER', 'QUESTION'],
    'R': ['RAIN', 'RING', 'ROAD', 'ROSE', 'RIVER', 'ROBOT', 'RADIO', 'ROCKET', 'RABBIT', 'RAINBOW', 'READING', 'RESPECT', 'RHYTHM'],
    'S': ['SUN', 'STAR', 'SHIP', 'SEED', 'SMILE', 'STONE', 'SMART', 'SCHOOL', 'SILVER', 'SUMMER', 'SCIENCE', 'SOLDIER', 'SUNSET', 'STARFISH'],
    'T': ['TREE', 'TIME', 'TOY', 'TRAIN', 'TIGER', 'TABLE', 'TOWER', 'TRAVEL', 'TEMPLE', 'TICKET', 'TURTLE', 'TREASURE', 'TELESCOPE', 'THUNDER'],
    'U': ['UNIT', 'UPON', 'URGE', 'UNION', 'UNCLE', 'UNIQUE', 'UNITED', 'UMBRELLA', 'UNIVERSE', 'UPGRADE', 'UTILITY'],
    'V': ['VAN', 'VASE', 'VEST', 'VOICE', 'VIDEO', 'VALUE', 'VALLEY', 'VIOLIN', 'VICTORY', 'VILLAGE', 'VOLCANO', 'VOYAGE', 'VITAMIN'],
    'W': ['WAVE', 'WIND', 'WING', 'WALL', 'WATER', 'WORLD', 'WHEEL', 'WINTER', 'WINDOW', 'WONDER', 'WIZARD', 'WEATHER', 'WATERFALL', 'WHISPER'],
    'X': ['XRAY', 'XENON', 'XYLOPHONE'],
    'Y': ['YAK', 'YARN', 'YEAR', 'YAWN', 'YOUNG', 'YACHT', 'YELLOW', 'YOGURT', 'YOUTH', 'YELLOWISH'],
    'Z': ['ZOO', 'ZERO', 'ZONE', 'ZEST', 'ZEBRA', 'ZIPPER', 'ZIGZAG', 'ZENITH', 'ZODIAC'],
  };

  /// All curated words flattened into a fast O(1) lookup set.
  static final Set<String> knownWords = {
    for (final list in wordsByLetter.values) ...list,
    // Extra common words kids frequently type
    'ANTELOPE', 'APRON', 'AUNT', 'BEAR', 'BELL', 'BIKE', 'BLUEBERRY', 'BOY', 'BUS',
    'CAMP', 'CAR', 'CARD', 'CORN', 'COW', 'CUP', 'DEER', 'DOLL', 'DRUM', 'DUCK',
    'ELBOW', 'ELEVEN', 'ELK', 'END', 'EYE', 'FACE', 'FAN', 'FARM', 'FAST', 'FIRE',
    'FOOD', 'FOOT', 'FOX', 'FUN', 'GATE', 'GIRL', 'GLUE', 'GOOD', 'GREEN', 'GROW',
    'HAIR', 'HAPPY', 'HERO', 'HORN', 'HOT', 'ICE', 'IDEA', 'ITEM', 'JAZZ', 'JOY',
    'KID', 'KICK', 'KITE', 'KNOT', 'LAND', 'LANE', 'LAST', 'LATE', 'LEAD', 'LIFE',
    'LINE', 'LOCK', 'LOOK', 'LOVE', 'LUCK', 'MASK', 'MATH', 'MEAL', 'MILE', 'MINT',
    'NAME', 'NEAR', 'NEAT', 'NEWS', 'NICE', 'NINE', 'NOON', 'NOVA', 'OAR', 'OAT',
    'ONE', 'ONTO', 'OVAL', 'OVEN', 'OVER', 'PAGE', 'PAIR', 'PATH', 'PEAK', 'PET',
    'POND', 'POOL', 'POST', 'PURE', 'RACE', 'READ', 'REAL', 'RED', 'RICE', 'RIDE',
    'ROCK', 'ROOM', 'ROOT', 'RUN', 'SAFE', 'SAIL', 'SALT', 'SAND', 'SEA', 'SHOP',
    'SHOW', 'SING', 'SKY', 'SNOW', 'SOAP', 'SONG', 'SOUP', 'SPIN', 'SPOT', 'STOP',
    'SWAP', 'SWIM', 'TAIL', 'TALK', 'TALL', 'TASK', 'TEAM', 'TENT', 'TEST', 'TEXT',
    'TIDE', 'TINY', 'TOAD', 'TOWN', 'TRUE', 'TUNE', 'TURN', 'TYPE', 'USE', 'VIEW',
    'VOTE', 'WALK', 'WARM', 'WASH', 'WEEK', 'WEST', 'WOLF', 'WOOD', 'WORD', 'WORK',
    'YARD', 'YOGA', 'YOUR', 'ZOOM',
  };

  /// Picks a bot word starting with [letter] (avoiding [used] words and
  /// scaling word length slightly with [level]).
  static String pickBotWord({
    String? startingWith,
    required Set<String> used,
    required int level,
  }) {
    final candidates = startingWith != null
        ? (wordsByLetter[startingWith.toUpperCase()] ?? const <String>[])
        : wordsByLetter.values.expand((e) => e).toList();

    final unused = candidates.where((w) => !used.contains(w)).toList();
    if (unused.isEmpty) {
      // Fallback: pick any fresh word
      final allFresh = wordsByLetter.values
          .expand((e) => e)
          .where((w) => !used.contains(w))
          .toList();
      if (allFresh.isEmpty) return 'SPARK';
      return allFresh[_rng.nextInt(allFresh.length)];
    }

    // Mildly prefer longer words on higher levels
    final preferred = level >= 5
        ? unused.where((w) => w.length >= 6).toList()
        : level >= 3
            ? unused.where((w) => w.length >= 5).toList()
            : unused.where((w) => w.length <= 6).toList();

    final pool = preferred.isNotEmpty ? preferred : unused;
    return pool[_rng.nextInt(pool.length)];
  }

  /// Checks whether a student's typed word is fair & valid:
  /// - Either in our curated dictionary, OR
  /// - Looks like a genuine English word (only A–Z, meets minLength, contains a vowel,
  ///   no triple identical letters like "AAA" or "XXX").
  static bool isReasonableEnglishWord(String word, int minLength) {
    final w = word.trim().toUpperCase();
    if (w.length < minLength) return false;
    if (!RegExp(r'^[A-Z]+$').hasMatch(w)) return false;
    if (knownWords.contains(w)) return true;
    // Heuristic for real words outside our starter list (e.g. "MANGOES", "CRICKET", "VIJAY")
    if (!RegExp(r'[AEIOUY]').hasMatch(w)) return false;
    if (RegExp(r'(.)\1\1').hasMatch(w)) return false;
    if (w.length >= 3) return true;
    return false;
  }

  static const List<String> _unscrambleEasy = [
    'BOOK', 'STAR', 'BIRD', 'CAKE', 'HOME', 'TREE', 'MOON', 'RAIN', 'FISH', 'KITE',
    'HERO', 'PLAY', 'TEAM', 'SMILE', 'LIGHT', 'MUSIC', 'APPLE', 'WATER', 'CLOUD', 'DREAM',
  ];

  static const List<String> _unscrambleMedium = [
    'SCHOOL', 'FRIEND', 'PLANET', 'ROCKET', 'ORANGE', 'FLOWER', 'BRIDGE', 'CASTLE',
    'PENCIL', 'SILVER', 'GUITAR', 'MIRROR', 'FOREST', 'GARDEN', 'DRAGON', 'WINTER',
    'PUZZLE', 'NATURE', 'ANIMAL', 'DOCTOR', 'MARKET', 'TRAVEL', 'LETTER', 'LESSON',
  ];

  static const List<String> _unscrambleHard = [
    'LIBRARY', 'RAINBOW', 'SCIENCE', 'HISTORY', 'JOURNEY', 'DIAMOND', 'DOLPHIN', 'PENGUIN',
    'VOLCANO', 'VICTORY', 'COMPASS', 'LANTERN', 'BALLOON', 'CRYSTAL', 'PYRAMID', 'HARMONY',
    'NETWORK', 'WEATHER', 'STUDENT', 'TEACHER', 'PICTURE', 'MORNING', 'HOLIDAY', 'EXPLORE',
  ];

  static const List<String> _unscrambleMaster = [
    'ELEPHANT', 'BUTTERFLY', 'TELESCOPE', 'ADVENTURE', 'KNOWLEDGE', 'LIGHTNING',
    'WATERFALL', 'CHOCOLATE', 'UMBRELLA', 'ASTRONAUT', 'EDUCATION', 'DISCOVERY',
    'KANGAROO', 'SUNFLOWER', 'NOTEBOOK', 'KEYBOARD', 'MOUNTAIN', 'ORCHESTRA',
  ];

  /// Returns a fresh word scaled cleanly by level (1 → easy, 3 → medium, 5 → hard, 7+ → master).
  static String pickUnscrambleWord({
    required int level,
    required Set<String> used,
  }) {
    final tier = level <= 2
        ? _unscrambleEasy
        : level <= 4
            ? _unscrambleMedium
            : level <= 6
                ? _unscrambleHard
                : _unscrambleMaster;

    final fresh = tier.where((w) => !used.contains(w)).toList();
    if (fresh.isNotEmpty) {
      return fresh[_rng.nextInt(fresh.length)];
    }

    final allFresh = [
      ..._unscrambleEasy,
      ..._unscrambleMedium,
      ..._unscrambleHard,
      ..._unscrambleMaster,
    ].where((w) => !used.contains(w)).toList();

    if (allFresh.isNotEmpty) return allFresh[_rng.nextInt(allFresh.length)];
    return tier[_rng.nextInt(tier.length)];
  }

  /// Student-friendly emoji + clue hints for Unscramble Words.
  static const Map<String, ({String emoji, String clue})> unscrambleClues = {
    'BOOK': (emoji: '📚', clue: 'Pages full of stories and knowledge'),
    'STAR': (emoji: '⭐', clue: 'Shines brightly in the night sky'),
    'BIRD': (emoji: '🐦', clue: 'A feathered friend that can fly'),
    'CAKE': (emoji: '🎂', clue: 'Sweet treat eaten on birthdays'),
    'HOME': (emoji: '🏠', clue: 'Where you live with your family'),
    'TREE': (emoji: '🌳', clue: 'Tall plant with leaves and a trunk'),
    'MOON': (emoji: '🌙', clue: 'Glows softly above us at night'),
    'RAIN': (emoji: '🌧️', clue: 'Water drops falling from clouds'),
    'FISH': (emoji: '🐟', clue: 'Swims underwater with fins'),
    'KITE': (emoji: '🪁', clue: 'Flies high in the wind on a string'),
    'HERO': (emoji: '🦸', clue: 'Someone brave who helps others'),
    'PLAY': (emoji: '🎮', clue: 'Have fun with games or friends'),
    'TEAM': (emoji: '🤝', clue: 'A group working together to win'),
    'SMILE': (emoji: '😊', clue: 'Shows on your face when you are happy'),
    'LIGHT': (emoji: '💡', clue: 'Helps us see in the dark'),
    'MUSIC': (emoji: '🎵', clue: 'Pleasant sounds and melodies'),
    'APPLE': (emoji: '🍎', clue: 'A crunchy red or green fruit'),
    'WATER': (emoji: '💧', clue: 'Clear drink that keeps us hydrated'),
    'CLOUD': (emoji: '☁️', clue: 'Fluffy white shape floating in the sky'),
    'DREAM': (emoji: '✨', clue: 'Stories you see while sleeping'),
    'SCHOOL': (emoji: '🏫', clue: 'A place where students go to learn'),
    'FRIEND': (emoji: '🤗', clue: 'Someone kind you enjoy being with'),
    'PLANET': (emoji: '🪐', clue: 'Orbits around a star in space'),
    'ROCKET': (emoji: '🚀', clue: 'Blasts off to travel into space'),
    'ORANGE': (emoji: '🍊', clue: 'A juicy citrus fruit and a color'),
    'FLOWER': (emoji: '🌸', clue: 'Colorful bloom that grows on plants'),
    'BRIDGE': (emoji: '🌉', clue: 'Helps people cross over a river'),
    'CASTLE': (emoji: '🏰', clue: 'A grand stone home for kings and queens'),
    'PENCIL': (emoji: '✏️', clue: 'Used for writing and sketching in class'),
    'SILVER': (emoji: '🥈', clue: 'Shiny greyish-white precious metal'),
    'GUITAR': (emoji: '🎸', clue: 'A musical instrument with six strings'),
    'MIRROR': (emoji: '🪞', clue: 'Shows your own reflection'),
    'FOREST': (emoji: '🌲', clue: 'A large area filled with trees'),
    'GARDEN': (emoji: '🌻', clue: 'A peaceful place to grow flowers'),
    'DRAGON': (emoji: '🐉', clue: 'A mythical fire-breathing creature'),
    'WINTER': (emoji: '❄️', clue: 'The coldest season of the year'),
    'PUZZLE': (emoji: '🧩', clue: 'A game where you fit pieces together'),
    'NATURE': (emoji: '🌿', clue: 'Trees, rivers, mountains, and wildlife'),
    'ANIMAL': (emoji: '🦁', clue: 'A living creature in the wild or home'),
    'DOCTOR': (emoji: '🩺', clue: 'Helps sick people feel better'),
    'MARKET': (emoji: '🛒', clue: 'Place where families buy fresh goods'),
    'TRAVEL': (emoji: '🧳', clue: 'Going on a trip to new places'),
    'LETTER': (emoji: '✉️', clue: 'A written message sent to someone'),
    'LESSON': (emoji: '📖', clue: 'Something new you learn in class'),
    'LIBRARY': (emoji: '🏛️', clue: 'Quiet place filled with many books'),
    'RAINBOW': (emoji: '🌈', clue: 'Seven colorful arcs after rain'),
    'SCIENCE': (emoji: '🔬', clue: 'Study of experiments and how things work'),
    'HISTORY': (emoji: '🏺', clue: 'Stories and events from the past'),
    'JOURNEY': (emoji: '🗺️', clue: 'A long exciting trip or voyage'),
    'DIAMOND': (emoji: '💎', clue: 'The hardest sparkling gemstone'),
    'DOLPHIN': (emoji: '🐬', clue: 'Smart friendly ocean mammal'),
    'PENGUIN': (emoji: '🐧', clue: 'A black-and-white bird that swims'),
    'VOLCANO': (emoji: '🌋', clue: 'A mountain that can erupt with lava'),
    'VICTORY': (emoji: '🏆', clue: 'Winning a tough match or challenge'),
    'COMPASS': (emoji: '🧭', clue: 'Tool that always points north'),
    'LANTERN': (emoji: '🏮', clue: 'A glowing portable lamp'),
    'BALLOON': (emoji: '🎈', clue: 'Colorful floating party decoration'),
    'CRYSTAL': (emoji: '🔮', clue: 'Clear mineral that sparkles in light'),
    'PYRAMID': (emoji: '🔺', clue: 'Ancient triangular monument in Egypt'),
    'HARMONY': (emoji: '🎶', clue: 'Working or sounding together peacefully'),
    'NETWORK': (emoji: '🌐', clue: 'Connected group of people or devices'),
    'WEATHER': (emoji: '⛅', clue: 'Sunny, rainy, or windy conditions outside'),
    'STUDENT': (emoji: '🎓', clue: 'A young learner going to school'),
    'TEACHER': (emoji: '👩‍🏫', clue: 'Guides and inspires students daily'),
    'PICTURE': (emoji: '🖼️', clue: 'A photo or drawing of a memory'),
    'MORNING': (emoji: '🌅', clue: 'Early part of the day when sun rises'),
    'HOLIDAY': (emoji: '🎉', clue: 'A special day off for celebration'),
    'EXPLORE': (emoji: '🔭', clue: 'Search and discover something new'),
    'ELEPHANT': (emoji: '🐘', clue: 'Largest land animal with a trunk'),
    'BUTTERFLY': (emoji: '🦋', clue: 'Colorful insect with delicate wings'),
    'TELESCOPE': (emoji: '🔭', clue: 'Instrument for viewing distant stars'),
    'ADVENTURE': (emoji: '🏕️', clue: 'An exciting, daring experience'),
    'KNOWLEDGE': (emoji: '🧠', clue: 'Facts and wisdom gained by learning'),
    'LIGHTNING': (emoji: '⚡', clue: 'Bright flash of electricity in a storm'),
    'WATERFALL': (emoji: '🏞️', clue: 'Water tumbling down from a high cliff'),
    'CHOCOLATE': (emoji: '🍫', clue: 'Sweet treat made from cocoa beans'),
    'UMBRELLA': (emoji: '☂️', clue: 'Keeps you dry when it rains'),
    'ASTRONAUT': (emoji: '🧑‍🚀', clue: 'Explorer who travels in outer space'),
    'EDUCATION': (emoji: '🎓', clue: 'Learning skills and wisdom at school'),
    'DISCOVERY': (emoji: '🔍', clue: 'Finding something for the first time'),
    'KANGAROO': (emoji: '🦘', clue: 'Jumping animal with a pouch'),
    'SUNFLOWER': (emoji: '🌻', clue: 'Tall yellow flower facing the sun'),
    'NOTEBOOK': (emoji: '📓', clue: 'Book of blank pages for class notes'),
    'KEYBOARD': (emoji: '⌨️', clue: 'Keys used to type on a computer'),
    'MOUNTAIN': (emoji: '⛰️', clue: 'Very tall natural rise of earth'),
    'ORCHESTRA': (emoji: '🎻', clue: 'Large group of musicians playing together'),
  };

  static ({String emoji, String clue}) clueFor(String word) {
    return unscrambleClues[word.toUpperCase()] ??
        (emoji: '🧩', clue: 'Arrange the letters to form the right word');
  }

  /// Shuffles letters cleanly and optionally adds [extraDistractors] decoy letters
  /// on higher levels so the puzzle feels fun and challenging!
  static List<String> scrambleWord(String word, {int extraDistractors = 0}) {
    final chars = word.split('');
    if (extraDistractors > 0) {
      const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
      final existing = chars.toSet();
      var added = 0;
      for (var tries = 0; tries < 25 && added < extraDistractors; tries++) {
        final pick = alphabet[_rng.nextInt(alphabet.length)];
        if (!existing.contains(pick)) {
          existing.add(pick);
          chars.add(pick);
          added++;
        }
      }
    }
    if (chars.length <= 1) return chars;
    for (var attempt = 0; attempt < 15; attempt++) {
      chars.shuffle(_rng);
      if (chars.join() != word) return chars;
    }
    final tmp = chars[0];
    chars[0] = chars[1];
    chars[1] = tmp;
    return chars;
  }
}
