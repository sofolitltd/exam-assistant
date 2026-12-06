import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bangla_digits.dart';
import '../../../core/widgets/ds.dart';
import '../controllers/vocab_providers.dart';
import '../data/vocab_models.dart';
import '../widgets/vocab_today_card.dart';

/// শব্দভান্ডারের সেটিংস: the weekly goal and new words a day (saved on the
/// account), and the daily reminder (on this phone).
class VocabSettingsScreen extends ConsumerStatefulWidget {
  const VocabSettingsScreen({super.key});

  @override
  ConsumerState<VocabSettingsScreen> createState() =>
      _VocabSettingsScreenState();
}

class _VocabSettingsScreenState extends ConsumerState<VocabSettingsScreen> {
  bool _saving = false;
  String? _error;

  Future<void> _saveGoal(VocabSummary current, {int? goal, int? perDay}) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(vocabApiServiceProvider)
          .updateSettings(
            weeklyGoalDays: goal ?? current.weeklyGoal,
            newPerDay: perDay ?? current.newPerDay,
          );
      ref.invalidate(vocabSummaryProvider);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'সংরক্ষণ করা যায়নি। আবার চেষ্টা করো।');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setReminder(VocabReminderPrefs next) async {
    final service = ref.read(vocabNotificationServiceProvider);
    if (next.enabled) {
      final granted = await service.requestPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ফোনের সেটিংস থেকে এই অ্যাপের নোটিফিকেশন চালু করো'),
            ),
          );
        }
        return;
      }
    }
    await ref.read(vocabReminderPrefsProvider.notifier).set(next);
    final summary = ref.read(vocabSummaryProvider).value;
    if (summary != null) {
      await service.reschedule(summary, prefs: next);
    } else if (!next.enabled) {
      await service.cancelAll();
    }
  }

  Future<void> _pickTime(VocabReminderPrefs prefs) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: prefs.hour, minute: prefs.minute),
      helpText: 'কখন মনে করিয়ে দেব?',
    );
    if (picked == null) return;
    await _setReminder(
      prefs.copyWith(enabled: true, hour: picked.hour, minute: picked.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(vocabSummaryProvider).value;
    final prefs =
        ref.watch(vocabReminderPrefsProvider).value ??
        const VocabReminderPrefs();
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: const DsHeader(title: 'শব্দভান্ডারের সেটিংস'),
      body: DsPage(
        children: [
          if (summary != null && summary.week.length == 7)
            DsCard(child: VocabWeekRow(summary: summary)),
          const SectionLabel('সাপ্তাহিক লক্ষ্য'),
          Text(
            'সপ্তাহে কয় দিন শব্দভান্ডারে বসবে? দিনে অন্তত '
            '${bn(summary?.dayMinAnswers ?? 3)}টি শব্দের উত্তর দিলে দিনটা গোনা হয়। '
            'একদিন বাদ গেলেও কিছু ভাঙে না; হিসাবটা সপ্তাহের।',
            style: dsText(13, color: AppColors.muted, height: 1.5),
          ),
          if (summary != null)
            DsSegmented<int>(
              items: [
                for (final d in [3, 4, 5, 6, 7]) (d, '${bn(d)} দিন', null),
              ],
              value: summary.weeklyGoal.clamp(3, 7),
              onChanged: (d) {
                if (!_saving) _saveGoal(summary, goal: d);
              },
            ),
          const SectionLabel('প্রতিদিন নতুন শব্দ'),
          Text(
            'রিভিউ বেশি জমে গেলে অ্যাপ নিজেই নতুন শব্দ কমিয়ে দেয়, যাতে চাপ না বাড়ে।',
            style: dsText(13, color: AppColors.muted, height: 1.5),
          ),
          if (summary != null)
            DsSegmented<int>(
              items: [
                for (final n in [1, 2, 3, 4, 5]) (n, '${bn(n)}টি', null),
              ],
              value: summary.newPerDay.clamp(1, 5),
              onChanged: (n) {
                if (!_saving) _saveGoal(summary, perDay: n);
              },
            ),
          if (_error != null)
            Text(_error!, style: dsText(13, color: AppColors.danger)),
          const SectionLabel('রিমাইন্ডার'),
          DsListCard(
            radius: 16,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'রোজকার রিমাইন্ডার',
                            style: dsText(15, weight: FontWeight.w600),
                          ),
                          Text(
                            'আজকের সেশন হয়ে গেলে সেদিন আর আসবে না',
                            style: dsText(12, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: prefs.enabled,
                      activeThumbColor: AppColors.brand,
                      onChanged: (on) =>
                          _setReminder(prefs.copyWith(enabled: on)),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => _pickTime(prefs),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'সময়',
                          style: dsText(15, weight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        vocabClockLabel(prefs.hour, prefs.minute),
                        style: dsText(14, color: AppColors.brandStrong),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Text(
            'রিভিউ অনেক জমে গেলে দুপুরে একটা বাড়তি বার্তা আসে, দিনে একবারই। '
            'কয়েক দিন না এলে বার্তাটা নরম হয়ে যায়, আর দুই সপ্তাহ পর থেমে যায়।',
            style: dsText(12, color: AppColors.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
