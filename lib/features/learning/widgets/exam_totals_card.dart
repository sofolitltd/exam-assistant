import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../../exam/data/models/exam_result_model.dart';

/// All the given exam attempts added up: marked, right, wrong, blank and
/// the marks negative marking took. A result's lost marks are its correct
/// count minus its score (score = correct − wrong × penalty).
class ExamTotalsCard extends StatelessWidget {
  final List<ExamResultModel> results;
  final String title;

  const ExamTotalsCard({
    required this.results,
    this.title = 'সব পরীক্ষা মিলিয়ে',
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) return const SizedBox.shrink();
    var correct = 0, wrong = 0, skipped = 0;
    var lost = 0.0;
    for (final r in results) {
      correct += r.correctCount;
      wrong += r.wrongCount;
      skipped += r.skippedCount;
      final l = r.correctCount - r.score;
      if (l > 0) lost += l;
    }
    final answered = correct + wrong;
    final accuracy = answered == 0 ? 0.0 : correct / answered;
    return DsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: dsText(15, weight: FontWeight.w700)),
              ),
              Text(
                '${bn(results.length)}টি পরীক্ষা',
                style: dsText(12, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DsGrid(
            columns: 3,
            gap: 8,
            children: [
              StatBox(label: 'দাগানো', value: bn(answered)),
              StatBox(
                label: 'ঠিক',
                value: bn(correct),
                valueColor: AppColors.success,
                background: AppColors.successSoft,
              ),
              StatBox(
                label: 'ভুল',
                value: bn(wrong),
                valueColor: AppColors.danger,
                background: AppColors.dangerSoft,
              ),
              StatBox(label: 'ফাঁকা', value: bn(skipped)),
              StatBox(
                label: 'নির্ভুলতা',
                value: '${bn((accuracy * 100).round())}%',
              ),
              StatBox(
                label: 'নেগেটিভে গেল',
                value: lost == 0 ? bn(0) : '−${bnScore(lost)}',
                valueColor: lost > 0 ? AppColors.danger : AppColors.ink,
              ),
            ],
          ),
          if (lost > 0) ...[
            const SizedBox(height: 10),
            Text(
              'গড়ে প্রতি পরীক্ষায় ${bnScore(lost / results.length)} নম্বর নেগেটিভে কাটা গেছে। '
              'কোন পরীক্ষায় কোথায় কাটল, দেখতে নিচের যেকোনো পরীক্ষায় ট্যাপ করো।',
              style: dsText(12, color: AppColors.muted, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }
}
