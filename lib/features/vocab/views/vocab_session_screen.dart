import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../controllers/vocab_providers.dart';
import '../data/vocab_models.dart';
import '../widgets/vocab_today_card.dart';

enum _Phase { learn, quiz, done }

const _badges = ['ক', 'খ', 'গ', 'ঘ', 'ঙ', 'চ'];

/// শব্দভান্ডার: one daily session. New words are learned first, one card at
/// a time (the root, story and BCS trap open on request). Then a short test
/// mixes the new words with the reviews that are due, and each answer moves
/// the word through the Leitner boxes on the server. The quiz carries its
/// answer, so feedback is instant; an answer that fails to send is kept and
/// can be sent again at the end. With [deck] the session holds only that
/// deck's words (picked from the library); empty means the daily session.
class VocabSessionScreen extends ConsumerStatefulWidget {
  final String deck;

  const VocabSessionScreen({this.deck = '', super.key});

  @override
  ConsumerState<VocabSessionScreen> createState() => _VocabSessionScreenState();
}

class _VocabSessionScreenState extends ConsumerState<VocabSessionScreen> {
  _Phase? _phase;
  List<VocabCard> _learn = const [];
  List<VocabCard> _quiz = const [];
  int _learnIndex = 0;
  bool _deep = false;
  int _quizIndex = 0;
  int? _picked;
  final Map<String, bool> _results = {};
  final List<({String wordId, bool correct})> _unsent = [];
  final List<Future<void>> _inflight = [];
  bool _sending = false;
  // The learner's own memory hooks saved in this session, by word id.
  final Map<String, String> _own = {};
  // Counts after the last answer arrived, for the result page.
  VocabSummary? _after;
  ProviderContainer? _container;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    if (_results.isNotEmpty) {
      _container?.invalidate(vocabSummaryProvider);
      _container?.invalidate(vocabWordsProvider);
    }
    super.dispose();
  }

  void _start(VocabSession session) {
    _learn = session.newCards;
    // Reviews and today's new words mixed, so the test is real recall and
    // not the order the cards were just read in.
    _quiz = [...session.cards]..shuffle();
    _phase = _learn.isEmpty ? _Phase.quiz : _Phase.learn;
  }

  Future<void> _send(List<({String wordId, bool correct})> answers) async {
    try {
      await ref.read(vocabApiServiceProvider).answer(answers);
    } catch (_) {
      if (!mounted) return;
      setState(() => _unsent.addAll(answers));
    }
  }

  Future<void> _resend() async {
    if (_unsent.isEmpty || _sending) return;
    final batch = [..._unsent];
    setState(() {
      _unsent.clear();
      _sending = true;
    });
    await _send(batch);
    if (mounted) setState(() => _sending = false);
  }

  void _pick(VocabCard card, int index) {
    if (_picked != null) return;
    final correct = index == card.quiz.answerIndex;
    setState(() {
      _picked = index;
      _results[card.id] = correct;
    });
    _inflight.add(_send([(wordId: card.id, correct: correct)]));
  }

  void _nextQuestion() {
    setState(() {
      _picked = null;
      if (_quizIndex + 1 < _quiz.length) {
        _quizIndex++;
      } else {
        _phase = _Phase.done;
      }
    });
    if (_phase == _Phase.done) _finish();
  }

  /// Once every answer has reached the server: fresh counts for the week,
  /// the reminder plan rebuilt (today is done, so no reminder tonight), and,
  /// the first time only, the notification permission asked for, at the
  /// moment the app promises to remind.
  Future<void> _finish() async {
    await Future.wait(_inflight);
    try {
      final summary = await ref.read(vocabApiServiceProvider).getSummary();
      if (!mounted) return;
      setState(() => _after = summary);
      final prefs = await VocabReminderPrefs.load();
      if (!prefs.enabled) return;
      final service = ref.read(vocabNotificationServiceProvider);
      if (!await VocabReminderPrefs.permissionAsked()) {
        await VocabReminderPrefs.markPermissionAsked();
        await service.requestPermission();
      }
      await service.reschedule(summary, prefs: prefs);
    } catch (_) {
      // The result page still shows; the week appears when counts load.
    }
  }

  Future<void> _saveOwn(VocabCard card, String text) async {
    await ref.read(vocabApiServiceProvider).setOwnMnemonic(card.id, text);
    if (mounted) setState(() => _own[card.id] = text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vocabSessionProvider(widget.deck));
    final loaded = async.value;
    if (loaded != null && _phase == null) _start(loaded);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: DsHeader(
        title: widget.deck.isEmpty
            ? 'শব্দভান্ডার'
            : vocabDeckLabel(widget.deck),
        subtitle:
            _subtitle() ??
            (widget.deck.isEmpty ? null : 'শুধু এই সংগ্রহের শব্দ'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'আজকের শব্দ আনা যায়নি',
                style: dsText(15, weight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              DsButton(
                label: 'আবার চেষ্টা করো',
                onPressed: () =>
                    ref.invalidate(vocabSessionProvider(widget.deck)),
              ),
            ],
          ),
        ),
        data: (session) {
          if (session.cards.isEmpty) return _nothingToday(session.summary);
          return switch (_phase!) {
            _Phase.learn => _learnView(),
            _Phase.quiz => _quizView(),
            _Phase.done => _doneView(),
          };
        },
      ),
    );
  }

  String? _subtitle() => switch (_phase) {
    _Phase.learn => 'নতুন শব্দ ${bn(_learnIndex + 1)}/${bn(_learn.length)}',
    _Phase.quiz => 'মিনি টেস্ট ${bn(_quizIndex + 1)}/${bn(_quiz.length)}',
    _ => null,
  };

  // ---- learn -------------------------------------------------------------

  Widget _learnView() {
    final card = _learn[_learnIndex];
    final last = _learnIndex + 1 >= _learn.length;
    return Column(
      children: [
        DsBar(value: (_learnIndex + 1) / _learn.length, height: 4),
        Expanded(
          child: DsPage(
            children: [
              VocabWordCard(
                card: card,
                deep: _deep,
                onDeep: () => setState(() => _deep = true),
              ),
            ],
          ),
        ),
        _BottomBar(
          child: DsButton(
            label: last ? 'মিনি টেস্টে যাও' : 'পরের শব্দ',
            onPressed: () => setState(() {
              _deep = false;
              if (last) {
                _phase = _Phase.quiz;
              } else {
                _learnIndex++;
              }
            }),
          ),
        ),
      ],
    );
  }

  // ---- quiz --------------------------------------------------------------

  OptionState _optionState(VocabQuiz quiz, int index) {
    if (_picked == null) return OptionState.idle;
    if (index == quiz.answerIndex) return OptionState.correct;
    if (index == _picked) return OptionState.wrong;
    return OptionState.dimmed;
  }

  Widget _quizView() {
    final card = _quiz[_quizIndex];
    final quiz = card.quiz;
    final answered = _picked != null;
    final correct = _results[card.id] ?? false;
    return Column(
      children: [
        DsBar(value: (_quizIndex + 1) / _quiz.length, height: 4),
        Expanded(
          child: DsPage(
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  NeutralPill(card.isNew ? 'আজকের নতুন' : 'রিভিউ'),
                  if (quiz.isBcs && quiz.source != null)
                    _Tag(
                      'আসল প্রশ্ন: ${formatBcsRef(quiz.source!)}',
                      warm: true,
                    ),
                ],
              ),
              Text(
                quiz.isBcs ? quiz.prompt : '‘${quiz.prompt}’ এর অর্থ কী?',
                style: dsText(18, weight: FontWeight.w600, height: 1.45),
              ),
              for (var i = 0; i < quiz.options.length; i++)
                OptionTile(
                  badge: _badges[i % _badges.length],
                  label: quiz.options[i],
                  state: _optionState(quiz, i),
                  onTap: () => _pick(card, i),
                ),
              if (answered)
                _Feedback(
                  card: card,
                  correct: correct,
                  ownMnemonic: _own[card.id] ?? card.ownMnemonic,
                  onSaveOwn: (text) => _saveOwn(card, text),
                ),
            ],
          ),
        ),
        _BottomBar(
          child: DsButton(
            label: _quizIndex + 1 < _quiz.length ? 'পরের প্রশ্ন' : 'ফলাফল দেখো',
            onPressed: answered ? _nextQuestion : null,
          ),
        ),
      ],
    );
  }

  // ---- done --------------------------------------------------------------

  Widget _doneView() {
    final right = _results.values.where((v) => v).length;
    return DsPage(
      children: [
        const SizedBox(height: 8),
        Text('আজকের সেশন শেষ', style: dsText(22, weight: FontWeight.w700)),
        Text(
          'টেস্টে ${bn(right)}/${bn(_results.length)}টি ঠিক। যেটা ভুল হয়েছে সেটা '
          'কাল আবার আসবে; যেটা ঠিক হয়েছে সেটা আসবে আরও পরে, ভুলে যাওয়ার '
          'ঠিক আগে।',
          style: dsText(14, color: AppColors.ink2, height: 1.55),
        ),
        DsCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final card in _quiz)
                if (_results.containsKey(card.id))
                  _ResultRow(card: card, correct: _results[card.id]!),
            ],
          ),
        ),
        if (_after != null && _after!.week.length == 7)
          DsCard(child: VocabWeekRow(summary: _after!)),
        if (_after != null)
          FutureBuilder<VocabReminderPrefs>(
            future: VocabReminderPrefs.load(),
            builder: (context, snap) {
              final prefs = snap.data;
              if (prefs == null || !prefs.enabled) {
                return const SizedBox.shrink();
              }
              return Text(
                'কাল ${vocabClockLabel(prefs.hour, prefs.minute)}য় মনে করিয়ে দেব।',
                style: dsText(13, color: AppColors.warmInk, height: 1.5),
              );
            },
          ),
        if (_unsent.isNotEmpty)
          DsCard(
            color: AppColors.warmSoft,
            borderColor: AppColors.accentSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${bn(_unsent.length)}টি উত্তর সার্ভারে পাঠানো যায়নি।',
                  style: dsText(13, color: AppColors.warmInk),
                ),
                const SizedBox(height: 8),
                DsButton.secondary(
                  label: _sending ? 'পাঠানো হচ্ছে…' : 'আবার পাঠাও',
                  onPressed: _sending ? null : _resend,
                ),
              ],
            ),
          ),
        DsButton(label: 'শেষ করো', onPressed: () => context.pop()),
        DsButton.secondary(
          label: 'সব শব্দ দেখো',
          onPressed: () => context.pushReplacement(_libraryPath()),
        ),
      ],
    );
  }

  String _libraryPath() =>
      widget.deck.isEmpty ? '/vocab/words' : '/vocab/words?deck=${widget.deck}';

  Widget _nothingToday(VocabSummary summary) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.deck.isEmpty
                  ? 'আজ কোনো শব্দ বাকি নেই'
                  : 'এই সংগ্রহে এখন কোনো শব্দ বাকি নেই',
              style: dsText(18, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              summary.mastered > 0
                  ? '${bn(summary.mastered)}টি শব্দ আয়ত্তে। পরের রিভিউ সময়মতো আসবে।'
                  : 'পরের রিভিউ সময়মতো আসবে।',
              textAlign: TextAlign.center,
              style: dsText(14, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            DsButton(label: 'ফিরে যাও', onPressed: () => context.pop()),
            const SizedBox(height: 8),
            DsButton.secondary(
              label: 'সব শব্দ দেখো',
              onPressed: () => context.pushReplacement(_libraryPath()),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- pieces ---------------------------------------------------------------

class _BottomBar extends StatelessWidget {
  final Widget child;

  const _BottomBar({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      // Full width: DsButton otherwise shrinks to its label here.
      child: SafeArea(
        top: false,
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final bool warm;

  const _Tag(this.text, {this.warm = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: warm ? AppColors.accentSoft : AppColors.brandSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: dsText(
          12,
          weight: FontWeight.w600,
          color: warm ? AppColors.warmInk : AppColors.brandInk2,
        ),
      ),
    );
  }
}

/// A titled block on a word card.
class _Block extends StatelessWidget {
  final String title;
  final List<String> lines;
  final Color background;
  final Color titleColor;
  final Color? border;

  const _Block({
    required this.title,
    required this.lines,
    this.background = AppColors.paper,
    this.titleColor = AppColors.muted,
    this.border = AppColors.line,
  });

  @override
  Widget build(BuildContext context) {
    final shown = lines.where((l) => l.trim().isNotEmpty).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: dsText(11, weight: FontWeight.w700, color: titleColor),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            Text(shown[i], style: dsText(14, height: 1.55)),
          ],
        ],
      ),
    );
  }
}

/// The card a new word is learned from (also the library's word page). Layer 1 (meaning, picture, memory
/// hook, example) shows at once; layer 2 (root, story) and layer 3 (look-
/// alike words, the BCS trap) open on request, or by themselves for a word
/// that keeps being missed.
class VocabWordCard extends StatelessWidget {
  final VocabCard card;
  final bool deep;
  final VoidCallback onDeep;

  const VocabWordCard({
    required this.card,
    required this.deep,
    required this.onDeep,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final editions = bcsEditionsLabel(card.bcsRefs);
    final open = deep || card.stubborn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (editions.isNotEmpty) _Tag('BCS-এ এসেছে: $editions', warm: true),
            _Tag(card.deckLabel),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          card.word,
          style: dsText(30, weight: FontWeight.w700, height: 1.2),
        ),
        if (card.pos.isNotEmpty || card.pronBn.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              [
                if (card.pos.isNotEmpty) card.pos,
                if (card.pronBn.isNotEmpty) 'উচ্চারণ: ${card.pronBn}',
              ].join(' · '),
              style: dsText(13, color: AppColors.muted),
            ),
          ),
        const SizedBox(height: 10),
        Text(
          card.meaningBn,
          style: dsText(
            19,
            weight: FontWeight.w600,
            color: AppColors.brandStrong,
            height: 1.4,
          ),
        ),
        if (card.meaningEn.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              card.meaningEn,
              style: dsText(13, color: AppColors.ink2),
            ),
          ),
        const SizedBox(height: 12),
        _Scene(card: card),
        const SizedBox(height: 10),
        _Block(
          title: 'মনে রাখার কৌশল',
          lines: [card.mnemonicBn],
          background: AppColors.brandSoft,
          titleColor: AppColors.brandInk2,
          border: null,
        ),
        if (card.exampleEn.isNotEmpty || card.exampleBn.isNotEmpty) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (card.exampleEn.isNotEmpty)
                  Text(
                    card.exampleEn,
                    style: dsText(
                      14,
                      height: 1.55,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                if (card.exampleBn.isNotEmpty)
                  Text(
                    card.exampleBn,
                    style: dsText(13, color: AppColors.muted, height: 1.5),
                  ),
              ],
            ),
          ),
        ],
        if (card.synonyms.isNotEmpty || card.antonyms.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Block(
            title: 'সমার্থক · বিপরীত',
            lines: [
              if (card.synonyms.isNotEmpty) '= ${card.synonyms.join(', ')}',
              if (card.antonyms.isNotEmpty) '≠ ${card.antonyms.join(', ')}',
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (card.hasDeepLayer && !open)
          DsButton.secondary(
            label: 'আরো গভীরে: root, গল্প, ফাঁদ',
            onPressed: onDeep,
          ),
        if (card.hasDeepLayer && open) _DeepLayer(card: card),
      ],
    );
  }
}

class _DeepLayer extends StatelessWidget {
  final VocabCard card;

  const _DeepLayer({required this.card});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Block(
          title: 'Root ও শব্দ-পরিবার',
          lines: [card.root, card.rootFamily],
        ),
        const SizedBox(height: 10),
        _Block(title: 'ছোট গল্প', lines: [card.storyBn]),
        const SizedBox(height: 10),
        _Block(
          title: 'গুলিয়ে যায় · BCS-এর ফাঁদ',
          lines: [card.confusables, card.bcsTrap],
          background: AppColors.accentSoft,
          titleColor: AppColors.warmInk,
          border: null,
        ),
      ],
    );
  }
}

/// The picture for the word (full width, 3:2, the shape the illustrations
/// are drawn in) with the scene under it; without a picture, the scene to
/// imagine beside a placeholder.
class _Scene extends StatelessWidget {
  final VocabCard card;

  const _Scene({required this.card});

  @override
  Widget build(BuildContext context) {
    if (card.imageUrl.isEmpty && card.sceneBn.isEmpty) {
      return const SizedBox.shrink();
    }
    final caption = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          card.imageUrl.isEmpty ? 'দৃশ্যটা কল্পনা করো' : 'ছবিটা মনে রাখো',
          style: dsText(11, weight: FontWeight.w700, color: AppColors.muted),
        ),
        if (card.sceneBn.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            card.sceneBn,
            style: dsText(13, color: AppColors.ink2, height: 1.5),
          ),
        ],
      ],
    );
    if (card.imageUrl.isNotEmpty) {
      return DsCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: 3 / 2,
                child: Image.network(
                  card.imageUrl,
                  fit: BoxFit.contain,
                  semanticLabel: card.sceneBn,
                  errorBuilder: (_, _, _) => const _ImagePlaceholder(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            caption,
          ],
        ),
      );
    }
    return DsCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(10)),
            child: SizedBox(width: 72, height: 72, child: _ImagePlaceholder()),
          ),
          const SizedBox(width: 12),
          Expanded(child: caption),
        ],
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.sunken,
      child: Center(
        child: Icon(LucideIcons.image, color: AppColors.subtle, size: 26),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  final VocabCard card;
  final bool correct;
  final String ownMnemonic;
  final Future<void> Function(String text) onSaveOwn;

  const _Feedback({
    required this.card,
    required this.correct,
    required this.ownMnemonic,
    required this.onSaveOwn,
  });

  @override
  Widget build(BuildContext context) {
    final ink = correct ? AppColors.successInk : AppColors.warmInk;
    return DsCard(
      color: correct ? AppColors.successSoft : AppColors.accentSoft,
      borderColor: correct ? AppColors.successSoft : AppColors.accentSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            correct ? 'ঠিক!' : 'হয়নি, তবে এটাই শেখার মুহূর্ত',
            style: dsText(15, weight: FontWeight.w700, color: ink),
          ),
          const SizedBox(height: 6),
          Text(
            '${card.word}: ${card.meaningBn}',
            style: dsText(14, weight: FontWeight.w600, height: 1.5),
          ),
          if (ownMnemonic.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'তোমার কৌশল: $ownMnemonic',
              style: dsText(13, weight: FontWeight.w600, height: 1.55),
            ),
          ],
          if (card.mnemonicBn.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(card.mnemonicBn, style: dsText(13, height: 1.55)),
          ],
          if (!correct && card.bcsTrap.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              card.bcsTrap,
              style: dsText(13, color: AppColors.warmInk, height: 1.55),
            ),
          ],
          if (!correct && card.stubborn) ...[
            const SizedBox(height: 8),
            Text(
              'এই শব্দটা বারবার ভুল হচ্ছে। root আর গল্পটা আরেকবার দেখে নিজের '
              'একটা কৌশল ভাবো; নিজে বানানো কৌশল সবচেয়ে বেশি মনে থাকে।',
              style: dsText(
                13,
                weight: FontWeight.w600,
                color: ink,
                height: 1.55,
              ),
            ),
            if (card.storyBn.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(card.storyBn, style: dsText(13, height: 1.55)),
            ],
            const SizedBox(height: 10),
            _OwnMnemonicEditor(
              key: ValueKey('own-${card.id}'),
              initial: ownMnemonic,
              onSave: onSaveOwn,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            correct
                ? 'পরের বার আসবে ${vocabNextLabel(card, true)}।'
                : 'কাল আবার আসবে।',
            style: dsText(12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final VocabCard card;
  final bool correct;

  const _ResultRow({required this.card, required this.correct});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
      ),
      child: Row(
        children: [
          Icon(
            correct ? LucideIcons.check : LucideIcons.x,
            size: 18,
            color: correct ? AppColors.success : AppColors.danger,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(card.word, style: dsText(15, weight: FontWeight.w600)),
                Text(
                  card.meaningBn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dsText(12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _Tag(vocabNextLabel(card, correct)),
        ],
      ),
    );
  }
}

/// Where the learner writes their own hook for a word they keep missing.
/// A hook you make yourself is remembered better than one you are given
/// (the generation effect).
class _OwnMnemonicEditor extends StatefulWidget {
  final String initial;
  final Future<void> Function(String text) onSave;

  const _OwnMnemonicEditor({
    required this.initial,
    required this.onSave,
    super.key,
  });

  @override
  State<_OwnMnemonicEditor> createState() => _OwnMnemonicEditorState();
}

class _OwnMnemonicEditorState extends State<_OwnMnemonicEditor> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );
  bool _saving = false;
  String? _message;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await widget.onSave(_text.text);
      if (mounted) {
        setState(() => _message = 'সেভ হয়েছে। পরের বার এটাই আগে দেখাবে।');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'সেভ করা যায়নি। আবার চেষ্টা করো।');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _text,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          style: dsText(14, height: 1.5),
          decoration: InputDecoration(
            labelText: 'তোমার নিজের কৌশল',
            hintText: 'যেমন: শব্দটা শুনে যে ছবি বা ঘটনা মনে পড়ে',
            filled: true,
            fillColor: AppColors.paper,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        DsButton.secondary(
          label: _saving ? 'সেভ হচ্ছে…' : 'কৌশলটা সেভ করো',
          onPressed: _saving ? null : _save,
        ),
        if (_message != null) ...[
          const SizedBox(height: 6),
          Text(_message!, style: dsText(12, color: AppColors.muted)),
        ],
      ],
    );
  }
}
