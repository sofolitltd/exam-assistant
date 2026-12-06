import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../controllers/vocab_providers.dart';
import '../data/vocab_models.dart';
import 'vocab_session_screen.dart';

/// The state filter on the library.
enum _Show { all, fresh, learning, mastered }

/// শব্দভান্ডার library: every published word, picked by deck (English শব্দ,
/// Idioms, বাংলা বাগধারা ...), by where the learner stands with it, or by
/// search. A word opens its full card; reading changes nothing. With a deck
/// picked, the bottom button starts a session of only that deck.
class VocabLibraryScreen extends ConsumerStatefulWidget {
  final String initialDeck;

  const VocabLibraryScreen({this.initialDeck = '', super.key});

  @override
  ConsumerState<VocabLibraryScreen> createState() => _VocabLibraryScreenState();
}

class _VocabLibraryScreenState extends ConsumerState<VocabLibraryScreen> {
  late String _deck = widget.initialDeck;
  _Show _show = _Show.all;
  String _query = '';

  /// On the picked deck's chip, to scroll it into view when the library
  /// opens on a deck that sits off screen.
  final _pickedChip = GlobalKey();
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vocabWordsProvider);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: DsHeader(
        title: 'সব শব্দ',
        subtitle: _headerLine(async.value),
        bordered: false,
        trailing: IconButton(
          tooltip: 'শব্দভান্ডারের সেটিংস',
          onPressed: () => context.push('/vocab/settings'),
          icon: const Icon(
            LucideIcons.settings2,
            size: 20,
            color: AppColors.subtle,
          ),
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'শব্দগুলো আনা যায়নি',
                style: dsText(15, weight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              DsButton(
                label: 'আবার চেষ্টা করো',
                onPressed: () => ref.invalidate(vocabWordsProvider),
              ),
            ],
          ),
        ),
        data: _page,
      ),
    );
  }

  String? _headerLine(List<VocabWord>? words) {
    if (words == null) return null;
    final learning = words
        .where((w) => w.state == VocabWordState.learning)
        .length;
    final mastered = words
        .where((w) => w.state == VocabWordState.mastered)
        .length;
    return [
      '${bn(words.length)}টি শব্দ',
      if (learning > 0) 'শিখছ ${bn(learning)}',
      if (mastered > 0) 'আয়ত্তে ${bn(mastered)}',
    ].join(' · ');
  }

  Widget _page(List<VocabWord> words) {
    final decks = [
      for (final d in vocabDeckOrder)
        if (words.any((w) => w.card.deck == d)) d,
    ];
    final deck = decks.contains(_deck) ? _deck : '';
    if (!_revealed && deck.isNotEmpty) {
      _revealed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = _pickedChip.currentContext;
        if (chip != null) Scrollable.ensureVisible(chip, alignment: 0.5);
      });
    }
    final inDeck = [
      for (final w in words)
        if (deck.isEmpty || w.card.deck == deck) w,
    ];
    final q = _query.toLowerCase();
    final shown = [
      for (final w in inDeck)
        if (_keeps(w, _show) && (q.isEmpty || _matches(w, q))) w,
    ];
    final groups = <(String, List<VocabWord>)>[
      if (deck.isNotEmpty)
        (deck, shown)
      else
        for (final d in decks)
          (d, shown.where((w) => w.card.deck == d).toList()),
    ].where((g) => g.$2.isNotEmpty).toList();

    return Column(
      children: [
        Container(
          color: AppColors.paper,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SearchField(onChanged: (v) => setState(() => _query = v.trim())),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, d) in ['', ...decks].indexed) ...[
                      if (i > 0) const SizedBox(width: 6),
                      DsChip(
                        key: deck == d ? _pickedChip : null,
                        label:
                            '${d.isEmpty ? 'সব' : vocabDeckLabel(d)} '
                            '${bn(d.isEmpty ? words.length : words.where((w) => w.card.deck == d).length)}',
                        selected: deck == d,
                        height: 34,
                        onTap: () => setState(() => _deck = d),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              DsSegmented<_Show>(
                items: const [
                  (_Show.all, 'সব', null),
                  (_Show.fresh, 'নতুন', null),
                  (_Show.learning, 'শিখছি', null),
                  (_Show.mastered, 'আয়ত্তে', null),
                ],
                value: _show,
                onChanged: (v) => setState(() => _show = v),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.line),
        Expanded(
          child: DsPage(
            children: [
              if (deck.isNotEmpty) _DeckProgress(words: inDeck),
              if (shown.isEmpty)
                DsCard(
                  child: Text(
                    q.isEmpty
                        ? 'এই ফিল্টারে কোনো শব্দ নেই।'
                        : 'এই খোঁজে কোনো শব্দ পাওয়া যায়নি।',
                    style: dsText(14, color: AppColors.muted),
                  ),
                )
              else
                for (final (d, list) in groups) ...[
                  if (deck.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${vocabDeckLabel(d)} · ${bn(list.length)}',
                        style: dsText(
                          13,
                          weight: FontWeight.w700,
                          color: AppColors.ink2,
                        ),
                      ),
                    ),
                  DsListCard(
                    children: [
                      for (final w in list)
                        _WordRow(
                          word: w,
                          onTap: () => context.push(
                            '/vocab/words/${Uri.encodeComponent(w.card.id)}'
                            '${deck.isEmpty ? '' : '?deck=$deck'}',
                          ),
                        ),
                    ],
                  ),
                ],
            ],
          ),
        ),
        _StudyBar(deck: deck, words: inDeck),
      ],
    );
  }

  static bool _keeps(VocabWord w, _Show show) => switch (show) {
    _Show.all => true,
    _Show.fresh => w.state == VocabWordState.fresh,
    _Show.learning => w.state == VocabWordState.learning,
    _Show.mastered => w.state == VocabWordState.mastered,
  };

  static bool _matches(VocabWord w, String q) =>
      w.card.word.toLowerCase().contains(q) ||
      w.card.meaningBn.toLowerCase().contains(q) ||
      w.card.meaningEn.toLowerCase().contains(q) ||
      w.card.synonyms.any((s) => s.toLowerCase().contains(q));
}

class _SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const _SearchField({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final none = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    );
    return SizedBox(
      height: 42,
      child: TextField(
        onChanged: onChanged,
        style: dsText(14),
        decoration: InputDecoration(
          hintText: 'শব্দ বা অর্থ খোঁজো',
          hintStyle: dsText(14, color: AppColors.muted),
          prefixIcon: const Icon(LucideIcons.search, size: 18),
          filled: true,
          fillColor: AppColors.sunken,
          contentPadding: EdgeInsets.zero,
          border: none,
          enabledBorder: none,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.brand),
          ),
        ),
      ),
    );
  }
}

/// A picked deck's progress: mastered, learning and new as one bar.
class _DeckProgress extends StatelessWidget {
  final List<VocabWord> words;

  const _DeckProgress({required this.words});

  @override
  Widget build(BuildContext context) {
    int count(VocabWordState s) => words.where((w) => w.state == s).length;
    final mastered = count(VocabWordState.mastered);
    final learning = count(VocabWordState.learning);
    final fresh = count(VocabWordState.fresh);
    final total = words.length;
    Widget part(int n, Color color) => n == 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: n,
            child: Container(height: 8, color: color),
          );
    return DsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: total == 0
                ? Container(height: 8, color: AppColors.sunken)
                : Row(
                    children: [
                      part(mastered, AppColors.success),
                      part(learning, AppColors.brand),
                      part(fresh, AppColors.lineStrong),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            'আয়ত্তে ${bn(mastered)} · শিখছ ${bn(learning)} · '
            'নতুন ${bn(fresh)}',
            style: dsText(12.5, color: AppColors.ink2),
          ),
        ],
      ),
    );
  }
}

class _WordRow extends StatelessWidget {
  final VocabWord word;
  final VoidCallback onTap;

  const _WordRow({required this.word, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final card = word.card;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: card.word,
                      style: dsText(15, weight: FontWeight.w700),
                      children: [
                        if (card.pos.isNotEmpty)
                          TextSpan(
                            text: '  ${card.pos}',
                            style: dsText(11.5, color: AppColors.subtle),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    card.meaningBn,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: dsText(13, color: AppColors.ink2, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            VocabStatePill(word: word),
            const SizedBox(width: 2),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

/// নতুন / শিখছ / রিভিউ বাকি / আয়ত্তে.
class VocabStatePill extends StatelessWidget {
  final VocabWord word;

  const VocabStatePill({required this.word, super.key});

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = word.isDue(DateTime.now())
        ? ('রিভিউ বাকি', AppColors.warmInk, AppColors.accentSoft)
        : switch (word.state) {
            VocabWordState.fresh => ('নতুন', AppColors.ink2, AppColors.sunken),
            VocabWordState.learning => (
              'শিখছ',
              AppColors.brandInk2,
              AppColors.brandSoft,
            ),
            VocabWordState.mastered => (
              'আয়ত্তে',
              AppColors.successInk,
              AppColors.successSoft,
            ),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: dsText(11, weight: FontWeight.w600, color: fg),
      ),
    );
  }
}

/// Starts a session: of the picked deck, or the daily one when no deck is
/// picked. Says what is waiting, or that nothing is.
class _StudyBar extends StatelessWidget {
  final String deck;
  final List<VocabWord> words;

  const _StudyBar({required this.deck, required this.words});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final due = words.where((w) => w.isDue(now)).length;
    final fresh = words.where((w) => w.state == VocabWordState.fresh).length;
    final waiting = [
      if (due > 0) 'রিভিউ ${bn(due)}',
      if (fresh > 0) 'নতুন ${bn(fresh)}',
    ].join(' · ');
    final label = due == 0 && fresh == 0
        ? (deck.isEmpty
              ? 'আজ শেখার কিছু বাকি নেই'
              : 'এই সংগ্রহে এখন কিছু বাকি নেই')
        : deck.isEmpty
        ? 'আজকের সেশন শুরু করো'
        : 'এই সংগ্রহ থেকে শেখো';
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.paper,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DsButton(
              label: label,
              height: 48,
              onPressed: due == 0 && fresh == 0
                  ? null
                  : () => context.push(
                      deck.isEmpty ? '/vocab' : '/vocab?deck=$deck',
                    ),
            ),
            if (waiting.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'অপেক্ষায়: $waiting',
                textAlign: TextAlign.center,
                style: dsText(11.5, color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One word's full card, from the library. Swipe sideways for the next
/// word of the same deck (or of every deck when opened without one).
/// Reading here changes nothing; only a session's test moves a word.
class VocabWordScreen extends ConsumerStatefulWidget {
  final String wordId;
  final String deck;

  const VocabWordScreen({required this.wordId, this.deck = '', super.key});

  @override
  ConsumerState<VocabWordScreen> createState() => _VocabWordScreenState();
}

class _VocabWordScreenState extends ConsumerState<VocabWordScreen> {
  PageController? _pages;
  int _index = 0;
  final Set<String> _deep = {};

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vocabWordsProvider);
    final words = [
      for (final w in async.value ?? const <VocabWord>[])
        if (widget.deck.isEmpty || w.card.deck == widget.deck) w,
    ];
    if (_pages == null && words.isNotEmpty) {
      _index = words.indexWhere((w) => w.card.id == widget.wordId);
      if (_index < 0) _index = 0;
      _pages = PageController(initialPage: _index);
    }
    final current = words.isEmpty ? null : words[_index];
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: DsHeader(
        title: current?.card.word ?? 'শব্দ',
        subtitle: words.length > 1
            ? '${bn(_index + 1)}/${bn(words.length)} · পাশে সোয়াইপ করো'
            : null,
      ),
      body: async.isLoading && words.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : words.isEmpty
          ? Center(
              child: Text(
                'শব্দটা পাওয়া যায়নি।',
                style: dsText(14, color: AppColors.muted),
              ),
            )
          : PageView.builder(
              controller: _pages,
              itemCount: words.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) {
                final w = words[i];
                return DsPage(
                  children: [
                    _StateLine(word: w),
                    VocabWordCard(
                      card: w.card,
                      deep: _deep.contains(w.card.id),
                      onDeep: () => setState(() => _deep.add(w.card.id)),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// Where the learner stands with the word, and when it comes back.
class _StateLine extends StatelessWidget {
  final VocabWord word;

  const _StateLine({required this.word});

  @override
  Widget build(BuildContext context) {
    final due = word.dueAt;
    final now = DateTime.now();
    final text = switch (word.state) {
      VocabWordState.fresh =>
        'এখনো শেখা হয়নি। সেশনে এলে টেস্ট দিয়ে শেখা শুরু হবে।',
      VocabWordState.mastered => 'আয়ত্তে চলে এসেছে।',
      VocabWordState.learning when word.isDue(now) => 'আজ রিভিউয়ের দিন।',
      VocabWordState.learning =>
        due == null
            ? 'শিখছ।'
            : 'শিখছ। পরের রিভিউ ${bn(due.day)} ${_months[due.month - 1]}।',
    };
    return Row(
      children: [
        VocabStatePill(word: word),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: dsText(12.5, color: AppColors.muted)),
        ),
      ],
    );
  }
}

const _months = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];
