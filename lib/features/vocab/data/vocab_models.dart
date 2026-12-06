import '../../../core/utils/bangla_digits.dart';

/// One day of the weekly goal (Saturday..Friday, Bangladesh calendar).
class VocabDay {
  final DateTime date;
  final int answers;
  final bool done;
  final bool isToday;

  const VocabDay({
    required this.date,
    required this.answers,
    required this.done,
    required this.isToday,
  });

  static const _names = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহ', 'শুক্র', 'শনি', 'রবি'];

  String get shortName => _names[date.weekday - 1];

  factory VocabDay.fromJson(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    return VocabDay(
      date: DateTime.tryParse(m['date'] as String? ?? '') ?? DateTime(2000),
      answers: (m['answers'] as num?)?.toInt() ?? 0,
      done: m['done'] as bool? ?? false,
      isToday: m['isToday'] as bool? ?? false,
    );
  }
}

/// Counts for the শব্দভান্ডার home card, plus the weekly goal.
class VocabSummary {
  final int due;
  final int learning;
  final int mastered;
  final int newAvailable;
  final int weeklyGoal;
  final int newPerDay;
  final int dayMinAnswers;
  final int todayAnswers;
  final int daysDone;
  final List<VocabDay> week;

  const VocabSummary({
    required this.due,
    required this.learning,
    required this.mastered,
    required this.newAvailable,
    this.weeklyGoal = 5,
    this.newPerDay = 3,
    this.dayMinAnswers = 3,
    this.todayAnswers = 0,
    this.daysDone = 0,
    this.week = const [],
  });

  /// No published words at all: the feature stays hidden.
  bool get isEmpty => learning + mastered + newAvailable == 0;

  /// Today already counts toward the weekly goal.
  bool get doneToday => todayAnswers >= dayMinAnswers;

  bool get goalReached => daysDone >= weeklyGoal;

  factory VocabSummary.fromJson(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    int n(String key, [int fallback = 0]) =>
        (m[key] as num?)?.toInt() ?? fallback;
    return VocabSummary(
      due: n('due'),
      learning: n('learning'),
      mastered: n('mastered'),
      newAvailable: n('newAvailable'),
      weeklyGoal: n('weeklyGoal', 5),
      newPerDay: n('newPerDay', 3),
      dayMinAnswers: n('dayMinAnswers', 3),
      todayAnswers: n('todayAnswers'),
      daysDone: n('daysDone'),
      week: (m['week'] as List? ?? const []).map(VocabDay.fromJson).toList(),
    );
  }
}

/// `bcs`: a real past question. `meaning`: pick the word's meaning.
class VocabQuiz {
  final String kind;
  final String prompt;
  final List<String> options;
  final int answerIndex;
  final String? source;

  const VocabQuiz({
    required this.kind,
    required this.prompt,
    required this.options,
    required this.answerIndex,
    this.source,
  });

  bool get isBcs => kind == 'bcs';

  factory VocabQuiz.fromJson(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    return VocabQuiz(
      kind: m['kind'] as String? ?? 'meaning',
      prompt: m['prompt'] as String? ?? '',
      options: List<String>.from(m['options'] as List? ?? const []),
      answerIndex: (m['answerIndex'] as num?)?.toInt() ?? 0,
      source: m['source'] as String?,
    );
  }
}

class VocabCard {
  final String id;
  final String deck;
  final String word;
  final String pos;
  final String pronBn;
  final String meaningBn;
  final String meaningEn;
  final String exampleEn;
  final String exampleBn;
  final List<String> synonyms;
  final List<String> antonyms;
  final String confusables;
  final String root;
  final String rootFamily;
  final String mnemonicBn;
  final String sceneBn;
  final String storyBn;
  final List<String> bcsRefs;
  final String bcsTrap;
  final String imageUrl;
  final bool isNew;
  final int box;
  final int lapses;
  final bool stubborn;
  final String ownMnemonic;
  final VocabQuiz quiz;

  const VocabCard({
    required this.id,
    required this.deck,
    required this.word,
    required this.pos,
    required this.pronBn,
    required this.meaningBn,
    required this.meaningEn,
    required this.exampleEn,
    required this.exampleBn,
    required this.synonyms,
    required this.antonyms,
    required this.confusables,
    required this.root,
    required this.rootFamily,
    required this.mnemonicBn,
    required this.sceneBn,
    required this.storyBn,
    required this.bcsRefs,
    required this.bcsTrap,
    required this.imageUrl,
    required this.isNew,
    required this.box,
    required this.lapses,
    required this.stubborn,
    this.ownMnemonic = '',
    required this.quiz,
  });

  bool get hasDeepLayer =>
      root.isNotEmpty ||
      rootFamily.isNotEmpty ||
      storyBn.isNotEmpty ||
      confusables.isNotEmpty ||
      bcsTrap.isNotEmpty;

  String get deckLabel => vocabDeckLabel(deck);

  factory VocabCard.fromJson(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    String s(String key) => m[key] as String? ?? '';
    List<String> l(String key) =>
        List<String>.from(m[key] as List? ?? const []);
    return VocabCard(
      id: s('id'),
      deck: s('deck'),
      word: s('word'),
      pos: s('pos'),
      pronBn: s('pronBn'),
      meaningBn: s('meaningBn'),
      meaningEn: s('meaningEn'),
      exampleEn: s('exampleEn'),
      exampleBn: s('exampleBn'),
      synonyms: l('synonyms'),
      antonyms: l('antonyms'),
      confusables: s('confusables'),
      root: s('root'),
      rootFamily: s('rootFamily'),
      mnemonicBn: s('mnemonicBn'),
      sceneBn: s('sceneBn'),
      storyBn: s('storyBn'),
      bcsRefs: l('bcsRefs'),
      bcsTrap: s('bcsTrap'),
      imageUrl: s('imageUrl'),
      isNew: m['isNew'] as bool? ?? false,
      box: (m['box'] as num?)?.toInt() ?? 0,
      lapses: (m['lapses'] as num?)?.toInt() ?? 0,
      stubborn: m['stubborn'] as bool? ?? false,
      ownMnemonic: s('ownMnemonic'),
      quiz: VocabQuiz.fromJson(m['quiz'] ?? const {}),
    );
  }
}

/// The decks in the order the library lists them (the server's order).
const vocabDeckOrder = [
  'en-word',
  'one-word',
  'idiom',
  'bn-word',
  'bn-idiom',
  'bn-group',
];

String vocabDeckLabel(String deck) => switch (deck) {
  'en-word' => 'English শব্দ',
  'one-word' => 'One-word substitution',
  'idiom' => 'Idioms & Phrases',
  'bn-word' => 'বাংলা শব্দ',
  'bn-idiom' => 'বাংলা বাগধারা',
  'bn-group' => 'বাংলা সমার্থক গুচ্ছ',
  _ => deck,
};

/// Where the learner stands with a word.
enum VocabWordState { fresh, learning, mastered }

/// A word in the library: its card (without a quiz) and the learner's
/// state. Reading it changes nothing on the server.
class VocabWord {
  final VocabCard card;
  final VocabWordState state;
  final DateTime? dueAt;

  const VocabWord({required this.card, required this.state, this.dueAt});

  /// A learning word whose review day has come.
  bool isDue(DateTime now) =>
      state == VocabWordState.learning && dueAt != null && !dueAt!.isAfter(now);

  factory VocabWord.fromJson(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    return VocabWord(
      card: VocabCard.fromJson(m),
      state: switch (m['state']) {
        'mastered' => VocabWordState.mastered,
        'learning' => VocabWordState.learning,
        _ => VocabWordState.fresh,
      },
      dueAt: DateTime.tryParse(m['dueAt'] as String? ?? '')?.toLocal(),
    );
  }
}

class VocabSession {
  final VocabSummary summary;
  final List<VocabCard> cards;

  const VocabSession({required this.summary, required this.cards});

  List<VocabCard> get newCards => cards.where((c) => c.isNew).toList();
  int get reviewCount => cards.where((c) => !c.isNew).length;

  factory VocabSession.fromJson(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    return VocabSession(
      summary: VocabSummary.fromJson(m['summary'] ?? const {}),
      cards: (m['cards'] as List? ?? const []).map(VocabCard.fromJson).toList(),
    );
  }
}

/// "bcs-36-pre:Q66" → "৩৬তম BCS, প্রশ্ন ৬৬"; special papers say বিশেষ.
/// Anything else is shown as it is.
String formatBcsRef(String ref) {
  final match = RegExp(r'^bcs-(\d+)(-special)?[a-z-]*:Q(\d+)$').firstMatch(ref);
  if (match == null) return ref;
  final special = match.group(2) != null ? ' বিশেষ' : '';
  return '${bn(match.group(1)!)}তম$special BCS, প্রশ্ন ${bn(match.group(3)!)}';
}

/// "৪০ ও ৪৩তম BCS" for the badge on a card: the editions only, in order.
String bcsEditionsLabel(List<String> refs) {
  final editions = <int>{};
  for (final ref in refs) {
    final match = RegExp(r'^bcs-(\d+)').firstMatch(ref);
    if (match != null) editions.add(int.parse(match.group(1)!));
  }
  if (editions.isEmpty) return '';
  final sorted = editions.toList()..sort();
  final parts = sorted.map((e) => bn(e)).toList();
  final joined = parts.length == 1
      ? parts.first
      : '${parts.sublist(0, parts.length - 1).join(', ')} ও ${parts.last}';
  return '$joinedতম BCS';
}

/// When a word comes back after this answer, from the same Leitner steps
/// as the server (1, 3, 7, 15, 30 days; box 5 is mastered).
String vocabNextLabel(VocabCard card, bool correct) {
  if (!correct) return 'কাল আবার';
  const days = [1, 3, 7, 15, 30];
  final next = card.isNew ? 1 : card.box + 1;
  if (next >= 5) return 'আয়ত্ত হলো';
  return '${bn(days[next])} দিন পর';
}

/// "রাত ৯:৩০" / "রাত ৯টা" for reminder times, in Bangla.
String vocabClockLabel(int hour, int minute) {
  final period = hour < 5
      ? 'রাত'
      : hour < 12
      ? 'সকাল'
      : hour < 15
      ? 'দুপুর'
      : hour < 18
      ? 'বিকাল'
      : hour < 20
      ? 'সন্ধ্যা'
      : 'রাত';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  if (minute == 0) return '$period ${bn(h)}টা';
  return '$period ${bn(h)}:${bn(minute.toString().padLeft(2, '0'))}';
}
