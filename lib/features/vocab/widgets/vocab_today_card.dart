import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../controllers/vocab_providers.dart';
import '../data/vocab_models.dart';

/// "আজকের শব্দ" on home and on the অনুশীলন tab: reviews due, new words
/// left, the week against the weekly goal, and one tap into today's
/// session. Hidden while loading, offline, and while no word is published.
///
/// Whenever fresh counts arrive (app start, back from a session) the
/// reminder plan is rebuilt from them, so a finished day gets no reminder.
class VocabTodayCard extends ConsumerWidget {
  const VocabTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<VocabSummary>>(vocabSummaryProvider, (_, next) {
      final summary = next.value;
      if (summary != null) {
        ref.read(vocabNotificationServiceProvider).reschedule(summary);
      }
    });
    final summary = ref.watch(vocabSummaryProvider).value;
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    return _Card(summary: summary);
  }
}

class _Card extends StatelessWidget {
  final VocabSummary summary;

  const _Card({required this.summary});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final hasWork = s.due > 0 || s.newAvailable > 0;
    final headline = s.due > 0
        ? 'আজ ${bn(s.due)}টি শব্দের রিভিউ'
        : s.newAvailable > 0
        ? 'আজকের নতুন শব্দ'
        : 'আজ শব্দের কাজ শেষ';
    final detail = [
      if (s.newAvailable > 0) 'নতুন বাকি ${bn(s.newAvailable)}টি',
      if (s.learning > 0) 'শিখছ ${bn(s.learning)}টি',
      if (s.mastered > 0) 'আয়ত্তে ${bn(s.mastered)}টি',
    ].join(' · ');
    return DsCard(
      // With nothing left today, the card opens the library instead.
      onTap: () => context.push(hasWork ? '/vocab' : '/vocab/words'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconSquare(LucideIcons.bookA, filled: s.due > 0),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'শব্দভান্ডার',
                      style: dsText(
                        12,
                        weight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                    Text(headline, style: dsText(15, weight: FontWeight.w700)),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        style: dsText(12, color: AppColors.muted, height: 1.5),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'শব্দভান্ডারের সেটিংস',
                onPressed: () => context.push('/vocab/settings'),
                icon: const Icon(
                  LucideIcons.settings2,
                  size: 20,
                  color: AppColors.subtle,
                ),
              ),
            ],
          ),
          if (s.week.length == 7) ...[
            const SizedBox(height: 12),
            VocabWeekRow(summary: s),
          ],
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.lineSoft),
          InkWell(
            onTap: () => context.push('/vocab/words'),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.libraryBig,
                    size: 16,
                    color: AppColors.brand,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'সব শব্দ: নিজে বেছে পড়ো, Idioms, বাংলা…',
                      style: dsText(
                        13,
                        weight: FontWeight.w600,
                        color: AppColors.brand,
                      ),
                    ),
                  ),
                  const Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: AppColors.brand,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Saturday..Friday dots and the goal line. A day counts once it reaches
/// the server's minimum answers; there is no streak to break.
class VocabWeekRow extends StatelessWidget {
  final VocabSummary summary;

  const VocabWeekRow({required this.summary, super.key});

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.goalReached ? 'এই সপ্তাহের লক্ষ্য পূরণ হয়েছে' : 'এই সপ্তাহ',
                style: dsText(12, weight: FontWeight.w600),
              ),
            ),
            Text(
              'লক্ষ্য ${bn(s.weeklyGoal)} দিন · হয়েছে ${bn(s.daysDone)}',
              style: dsText(12, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final day in s.week)
              Expanded(
                child: Column(
                  children: [
                    _Dot(day: day),
                    const SizedBox(height: 3),
                    Text(
                      day.shortName,
                      style: dsText(
                        10,
                        color: day.isToday ? AppColors.ink : AppColors.muted,
                        weight: day.isToday ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  final VocabDay day;

  const _Dot({required this.day});

  @override
  Widget build(BuildContext context) {
    final color = day.done ? AppColors.brand : AppColors.paper;
    return Semantics(
      label: day.done ? '${day.shortName}: হয়েছে' : '${day.shortName}: হয়নি',
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: day.done
                ? AppColors.brand
                : day.isToday
                ? AppColors.brand
                : AppColors.lineStrong,
            width: day.isToday && !day.done ? 2 : 1,
          ),
        ),
        child: day.done
            ? const Icon(LucideIcons.check, size: 13, color: Colors.white)
            : null,
      ),
    );
  }
}
