import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../../bcs/views/bcs_format.dart';
import '../data/attempt_analysis.dart';
import '../widgets/review_question_card.dart';

/// ফলাফল বিশ্লেষণ: one exam attempt or practice session. How many were
/// marked, right, wrong and blank, what negative marking cost and in which
/// subjects, then every question with the learner's answer.
class AttemptAnalysisScreen extends ConsumerStatefulWidget {
  final bool exam;
  final int id;

  const AttemptAnalysisScreen({
    required this.exam,
    required this.id,
    super.key,
  });

  @override
  ConsumerState<AttemptAnalysisScreen> createState() =>
      _AttemptAnalysisScreenState();
}

enum _Filter { wrong, skipped, correct, all }

class _AttemptAnalysisScreenState extends ConsumerState<AttemptAnalysisScreen> {
  _Filter _filter = _Filter.wrong;
  String? _subject;
  final _questionsKey = GlobalKey();

  AnalysisTarget get _target => (exam: widget.exam, id: widget.id);

  void _showSubject(String key) {
    setState(() {
      _subject = key;
      _filter = _Filter.all;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _questionsKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(attemptAnalysisProvider(_target));
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: DsHeader(title: 'ফলাফল বিশ্লেষণ', subtitle: async.value?.title),
      body: async.when(
        skipLoadingOnReload: true,
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.brand),
        ),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'বিশ্লেষণ লোড করা যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করো।',
                  textAlign: TextAlign.center,
                  style: dsText(15, color: AppColors.ink2, height: 1.5),
                ),
                const SizedBox(height: 16),
                DsSmallButton(
                  label: 'আবার চেষ্টা',
                  onPressed: () =>
                      ref.invalidate(attemptAnalysisProvider(_target)),
                ),
              ],
            ),
          ),
        ),
        data: _body,
      ),
    );
  }

  Widget _body(AttemptAnalysis a) {
    final questions = a.questions.where((q) {
      if (_subject != null && q.subjectKey != _subject) return false;
      return switch (_filter) {
        _Filter.wrong => q.status == AnalysisStatus.wrong,
        _Filter.skipped =>
          q.status == AnalysisStatus.skipped ||
              q.status == AnalysisStatus.noKey,
        _Filter.correct => q.status == AnalysisStatus.correct,
        _Filter.all => true,
      };
    }).toList();
    final subjectName = _subject == null
        ? null
        : a.subjects.where((s) => s.key == _subject).firstOrNull?.name;

    final head = <Widget>[
      _ScoreCard(analysis: a),
      _NegativeCard(analysis: a),
      if (a.subjects.length > 1 ||
          (a.subjects.length == 1 && a.subjects.first.name != 'অন্যান্য'))
        _SubjectsCard(
          analysis: a,
          selected: _subject,
          onSelect: a.answersAvailable ? _showSubject : null,
        ),
      if (a.isExam && a.examId != null) _ExamActions(analysis: a),
      if (!a.answersAvailable)
        DsCard(
          color: AppColors.warmSoft,
          borderColor: AppColors.accentSoft,
          child: Text(
            a.answersAvailableAt == null
                ? 'পরীক্ষার সময় শেষ হলে প্রশ্নগুলো আর সঠিক উত্তর দেখা যাবে।'
                : 'পরীক্ষার সময় এখনো চলছে। ${bnDate(a.answersAvailableAt!)}, '
                      '${bnTime(a.answersAvailableAt!)}-এর পর প্রশ্নগুলো আর সঠিক উত্তর দেখা যাবে।',
            style: dsText(14, color: AppColors.warmInk, height: 1.5),
          ),
        )
      else if (a.questions.isNotEmpty) ...[
        Padding(
          key: _questionsKey,
          padding: const EdgeInsets.only(top: 6),
          child: SectionLabel(
            'প্রশ্নগুলো',
            trailing: subjectName == null ? null : 'বিষয়: $subjectName',
          ),
        ),
        _FilterBar(
          analysis: a,
          filter: _filter,
          subjectName: subjectName,
          onFilter: (f) => setState(() => _filter = f),
          onClearSubject: () => setState(() => _subject = null),
        ),
        if (questions.isEmpty)
          DsCard(
            child: Text(switch (_filter) {
              _Filter.wrong => 'এখানে কোনো ভুল নেই।',
              _Filter.skipped => 'এখানে কোনো প্রশ্ন ফাঁকা নেই।',
              _Filter.correct => 'এখানে কোনো সঠিক উত্তর নেই।',
              _Filter.all => 'কোনো প্রশ্ন নেই।',
            }, style: dsText(14, color: AppColors.muted)),
          ),
      ],
    ];

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(attemptAnalysisProvider(_target)),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        itemCount: head.length + questions.length,
        itemBuilder: (context, i) {
          if (i < head.length) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: head[i],
            );
          }
          final q = questions[i - head.length];
          return ReviewQuestionCard(
            question: q.question,
            index: (q.questionNo ?? (a.questions.indexOf(q) + 1)) - 1,
            selectedKey: q.selectedKey,
            showSelection: true,
          );
        },
      ),
    );
  }
}

String _signed(double v) =>
    v > 0 ? '+${bnScore(v)}' : (v < 0 ? '−${bnScore(-v)}' : bn(0));

String _pct(double v) => '${bn((v * 100).round())}%';

/// Score, the right/wrong/blank split and the six key counts.
class _ScoreCard extends StatelessWidget {
  final AttemptAnalysis analysis;

  const _ScoreCard({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final t = a.totals;
    final skipped = t.skipped;
    final total = t.questions ?? t.answered;
    final when = '${bnDate(a.takenAt)}, ${bnTime(a.takenAt)}';
    final kind = a.isExam
        ? (a.attemptNo <= 1
              ? 'প্রথম চেষ্টা · মেধাতালিকায় গেছে'
              : '${bn(a.attemptNo)}য় চেষ্টা · শুধু নিজের হিসাব')
        : 'অনুশীলন';
    return DsCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$kind · $when', style: dsText(12, color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                bnScore(t.score),
                style: dsText(
                  34,
                  weight: FontWeight.w700,
                  color: t.score < 0 ? AppColors.danger : AppColors.ink,
                  height: 1.1,
                ),
              ),
              if (t.maxScore != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 5),
                  child: Text(
                    '/ ${bnScore(t.maxScore!)}',
                    style: dsText(16, color: AppColors.muted),
                  ),
                ),
              const Spacer(),
              if (!a.isExam)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    'পরীক্ষা হলে',
                    style: dsText(12, color: AppColors.muted),
                  ),
                ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 12),
            _SplitBar(
              correct: t.correct,
              wrong: t.wrong,
              skipped: skipped ?? 0,
            ),
          ],
          const SizedBox(height: 12),
          DsGrid(
            columns: 3,
            gap: 8,
            children: [
              StatBox(
                label: 'দাগানো',
                value: t.questions == null
                    ? bn(t.answered)
                    : '${bn(t.answered)}/${bn(t.questions!)}',
              ),
              StatBox(
                label: 'ঠিক',
                value: bn(t.correct),
                valueColor: AppColors.success,
                background: AppColors.successSoft,
              ),
              StatBox(
                label: 'ভুল',
                value: bn(t.wrong),
                valueColor: AppColors.danger,
                background: AppColors.dangerSoft,
              ),
              StatBox(
                label: 'ফাঁকা',
                value: skipped == null ? '—' : bn(skipped),
              ),
              StatBox(
                label: 'ঠিকে পেলে',
                value: _signed(t.marksGained),
                valueColor: AppColors.successInk,
              ),
              StatBox(
                label: 'নেগেটিভে গেল',
                value: t.marksLost == 0 ? bn(0) : '−${bnScore(t.marksLost)}',
                valueColor: t.marksLost > 0 ? AppColors.danger : AppColors.ink,
              ),
            ],
          ),
          if (t.noKey > 0) ...[
            const SizedBox(height: 10),
            Text(
              '${bn(t.noKey)}টি প্রশ্নের সঠিক উত্তর বিতর্কিত বা বাতিল, তাই ফাঁকা ধরা হয়েছে (নম্বর যোগও হয়নি, কাটাও যায়নি)।',
              style: dsText(12, color: AppColors.muted, height: 1.5),
            ),
          ],
          if (t.timedAnswers > 0) ...[
            const SizedBox(height: 10),
            Text(
              'গড়ে প্রতি প্রশ্নে ${bn((t.timeSpentMs / t.timedAnswers / 1000).round())} সেকেন্ড '
              '(${bn(t.timedAnswers)}টি প্রশ্নে মাপা হয়েছে)',
              style: dsText(12, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// One bar split into right (green), wrong (red) and blank (grey).
class _SplitBar extends StatelessWidget {
  final int correct;
  final int wrong;
  final int skipped;

  const _SplitBar({
    required this.correct,
    required this.wrong,
    required this.skipped,
  });

  @override
  Widget build(BuildContext context) {
    final parts = [
      (correct, AppColors.success, 'ঠিক'),
      (wrong, AppColors.danger, 'ভুল'),
      (skipped, AppColors.lineStrong, 'ফাঁকা'),
    ].where((p) => p.$1 > 0).toList();
    if (parts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 10,
            child: Row(
              children: [
                for (final p in parts)
                  Expanded(
                    flex: p.$1,
                    child: Container(color: p.$2),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          children: [
            for (final p in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: p.$2,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${p.$3} ${bn(p.$1)}',
                    style: dsText(12, color: AppColors.ink2),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// What negative marking cost, and whether marking paid off.
class _NegativeCard extends StatelessWidget {
  final AttemptAnalysis analysis;

  const _NegativeCard({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final t = a.totals;
    final n = a.negativeMark;
    if (n <= 0) {
      return DsCard(
        child: Text(
          'এই পরীক্ষায় নেগেটিভ মার্কিং নেই, তাই না জানলেও দাগানো লাভজনক।',
          style: dsText(14, color: AppColors.ink2, height: 1.5),
        ),
      );
    }
    final String verdict;
    final Color verdictColor;
    if (t.answered == 0) {
      verdict = 'কোনো প্রশ্ন দাগানো হয়নি।';
      verdictColor = AppColors.muted;
    } else if (t.wrong == 0) {
      verdict = 'একটাও ভুল নেই, নেগেটিভে কিছু কাটেনি।';
      verdictColor = AppColors.successInk;
    } else if (t.accuracy < t.breakEven) {
      verdict =
          'তোমার নির্ভুলতা লাভের সীমার নিচে। এমন অবস্থায় অনিশ্চিত প্রশ্ন ফাঁকা রাখলে নম্বর বেশি থাকত।';
      verdictColor = AppColors.danger;
    } else if (t.accuracy < t.breakEven + 0.15) {
      verdict =
          'দাগানোয় সামান্য লাভ হয়েছে। আন্দাজে দাগানো কমালে নেগেটিভ আরও কমবে।';
      verdictColor = AppColors.warmInk;
    } else {
      verdict = 'দাগানো লাভজনক ছিল। ভুলগুলো ঠিক করলেই নম্বর বাড়বে।';
      verdictColor = AppColors.successInk;
    }
    return DsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('নেগেটিভ মার্কিং', style: dsText(15, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            'ভুল ${bn(t.wrong)}টি × ${bnScore(n)} = ${bnScore(t.marksLost)} নম্বর কাটা '
            '${a.isExam ? 'গেছে' : 'যেত'}।'
            '${t.marksLost > 0 ? ' নেগেটিভ না থাকলে ${bnScore(t.marksGained)} পেতে।' : ''}',
            style: dsText(14, color: AppColors.ink2, height: 1.5),
          ),
          if (a.negativeAssumed) ...[
            const SizedBox(height: 4),
            Text(
              'অনুশীলনে নম্বর কাটে না; বিসিএসের নিয়মে (প্রতি ভুলে ${bnScore(n)}) হিসাব দেখানো হলো।',
              style: dsText(12, color: AppColors.muted, height: 1.5),
            ),
          ],
          if (t.answered > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'নির্ভুলতা ${_pct(t.accuracy)}',
                    style: dsText(13, weight: FontWeight.w600),
                  ),
                ),
                Text(
                  'লাভের সীমা ${_pct(t.breakEven)}',
                  style: dsText(12, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, box) => Stack(
                clipBehavior: Clip.none,
                children: [
                  DsBar(
                    value: t.accuracy,
                    height: 8,
                    color: t.accuracy < t.breakEven
                        ? AppColors.danger
                        : AppColors.success,
                  ),
                  Positioned(
                    left: (box.maxWidth * t.breakEven).clamp(
                      0,
                      box.maxWidth - 2,
                    ),
                    top: -3,
                    child: Container(
                      width: 2,
                      height: 14,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(verdict, style: dsText(13, color: verdictColor, height: 1.5)),
          ],
          const SizedBox(height: 8),
          InkWell(
            onTap: () => context.push('/strategy'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'সব পরীক্ষা মিলিয়ে বিষয়ভিত্তিক কৌশল দেখো →',
                style: dsText(
                  13,
                  weight: FontWeight.w600,
                  color: AppColors.brand,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Per subject, the subject where negative marking hurt most first.
class _SubjectsCard extends StatelessWidget {
  final AttemptAnalysis analysis;
  final String? selected;
  final ValueChanged<String>? onSelect;

  const _SubjectsCard({
    required this.analysis,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SectionLabel(
            'বিষয়ভিত্তিক · বেশি কাটা আগে',
            trailing: onSelect == null ? null : 'ট্যাপ করলে প্রশ্ন',
          ),
        ),
        DsCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final s in a.subjects)
                InkWell(
                  onTap: onSelect == null ? null : () => onSelect!(s.key),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                    decoration: BoxDecoration(
                      color: s.key == selected ? AppColors.brandSoft : null,
                      border: const Border(
                        bottom: BorderSide(color: AppColors.lineSoft),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: dsText(14, weight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              _signed(s.score),
                              style: dsText(14, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        DsBar(
                          value: s.answered == 0 ? 0 : s.accuracy,
                          color:
                              s.answered > 0 && s.accuracy < a.totals.breakEven
                              ? AppColors.danger
                              : AppColors.success,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${bn(s.questions)} প্রশ্ন · ঠিক ${bn(s.correct)} · '
                                'ভুল ${bn(s.wrong)}'
                                '${a.isExam ? ' · ফাঁকা ${bn(s.skipped)}' : ''}',
                                style: dsText(12, color: AppColors.muted),
                              ),
                            ),
                            if (s.marksLost > 0)
                              Text(
                                'নেগেটিভ −${bnScore(s.marksLost)}',
                                style: dsText(
                                  12,
                                  weight: FontWeight.w600,
                                  color: AppColors.danger,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExamActions extends StatelessWidget {
  final AttemptAnalysis analysis;

  const _ExamActions({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final examId = Uri.encodeComponent(analysis.examId!);
    final title = Uri.encodeQueryComponent(analysis.title);
    return Row(
      children: [
        Expanded(
          child: DsButton.secondary(
            label: 'মেধাতালিকা',
            height: 44,
            fontSize: 14,
            onPressed: () =>
                context.push('/exam/$examId/leaderboard?title=$title'),
          ),
        ),
        if (analysis.answersAvailable && analysis.totals.wrong > 0) ...[
          const SizedBox(width: 8),
          Expanded(
            child: DsButton(
              label: 'ভুলগুলো আবার দাও',
              height: 44,
              fontSize: 14,
              onPressed: () => context.push(
                '/practice/mistakes?examId=$examId&title=$title',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  final AttemptAnalysis analysis;
  final _Filter filter;
  final String? subjectName;
  final ValueChanged<_Filter> onFilter;
  final VoidCallback onClearSubject;

  const _FilterBar({
    required this.analysis,
    required this.filter,
    required this.subjectName,
    required this.onFilter,
    required this.onClearSubject,
  });

  @override
  Widget build(BuildContext context) {
    int count(bool Function(AnalysisQuestion) test) =>
        analysis.questions.where(test).length;
    final wrong = count((q) => q.status == AnalysisStatus.wrong);
    final skipped = count(
      (q) =>
          q.status == AnalysisStatus.skipped ||
          q.status == AnalysisStatus.noKey,
    );
    final correct = count((q) => q.status == AnalysisStatus.correct);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        DsChip(
          label: 'ভুল ${bn(wrong)}',
          selected: filter == _Filter.wrong,
          onTap: () => onFilter(_Filter.wrong),
        ),
        if (skipped > 0)
          DsChip(
            label: 'ফাঁকা ${bn(skipped)}',
            selected: filter == _Filter.skipped,
            onTap: () => onFilter(_Filter.skipped),
          ),
        DsChip(
          label: 'ঠিক ${bn(correct)}',
          selected: filter == _Filter.correct,
          onTap: () => onFilter(_Filter.correct),
        ),
        DsChip(
          label: 'সব ${bn(analysis.questions.length)}',
          selected: filter == _Filter.all,
          onTap: () => onFilter(_Filter.all),
        ),
        if (subjectName != null)
          DsChip(
            label: '$subjectName ✕',
            selected: true,
            onTap: onClearSubject,
          ),
      ],
    );
  }
}
