import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/settings/app_settings.dart';
import '../../../core/utils/bangla_digits.dart';
import '../data/vocab_models.dart';

/// শব্দভান্ডারের local reminders. Built to form a habit without nagging:
///
/// * One reminder a day at the learner's time, scheduled one day at a time
///   for the next [_days] days. Every time the app opens (or a session
///   ends) the plan is rebuilt, so a day whose session is already done gets
///   no reminder.
/// * From the third day without opening the app, the text turns into a
///   gentle way back ("a few reviews to restart"), and after [_days] days
///   it stops altogether.
/// * When reviews are piling up, one extra midday reminder, never more
///   than one a day.
class VocabNotificationService {
  static const _dailyBaseId = 9100; // 9100..9113
  static const _backlogId = 9120;
  static const _days = 14;
  static const _backlogAt = 10;
  static const _backlogHour = 13;
  static const _comebackFromDay = 3;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> _init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final androidGranted = await android?.requestNotificationsPermission();
    final iosGranted = await ios?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    return (androidGranted ?? true) && (iosGranted ?? true);
  }

  Future<void> cancelAll() async {
    await _init();
    for (var i = 0; i < _days; i++) {
      await _plugin.cancel(id: _dailyBaseId + i);
    }
    await _plugin.cancel(id: _backlogId);
  }

  /// Replaces the whole plan from the latest [summary]. Safe to call often.
  Future<void> reschedule(
    VocabSummary summary, {
    VocabReminderPrefs? prefs,
  }) async {
    final on = prefs ?? await VocabReminderPrefs.load();
    await cancelAll();
    if (!on.enabled || summary.isEmpty) return;

    final now = tz.TZDateTime.now(tz.local);
    for (var day = 0; day < _days; day++) {
      if (day == 0 && summary.doneToday) continue;
      // Bangladesh has no daylight saving, so adding whole days is exact.
      final at = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        on.hour,
        on.minute,
      ).add(Duration(days: day));
      if (!at.isAfter(now)) continue;
      final text = _dailyText(day, summary);
      await _schedule(_dailyBaseId + day, at, text.$1, text.$2);
    }

    if (summary.due >= _backlogAt && !summary.doneToday) {
      final at = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        _backlogHour,
      );
      // Only before the daily reminder, so the two never pile up together.
      final daily = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        on.hour,
        on.minute,
      );
      if (at.isAfter(now) && at.isBefore(daily)) {
        await _schedule(
          _backlogId,
          at,
          '${bn(summary.due)}টি শব্দ অপেক্ষা করছে',
          'রিভিউ জমে যাচ্ছে। এখন কয়েক মিনিট দিলেই ভুলে যাওয়ার আগে ঝালাই হয়ে যাবে।',
        );
      }
    }
  }

  (String, String) _dailyText(int day, VocabSummary s) {
    if (day >= _comebackFromDay) {
      return (
        'শব্দভান্ডার তোমার অপেক্ষায়',
        'কয়েক দিন আসা হয়নি, সমস্যা নেই। অল্প কয়েকটা রিভিউ দিয়েই আবার শুরু করো।',
      );
    }
    if (day == 0) {
      final parts = [
        if (s.due > 0) '${bn(s.due)}টি রিভিউ',
        if (s.newAvailable > 0) 'নতুন শব্দ',
      ];
      return (
        'আজকের শব্দ',
        parts.isEmpty
            ? 'আজকের সেশনটা কয়েক মিনিটের।'
            : 'আজ ${parts.join(' আর ')} বাকি। কয়েক মিনিটের কাজ।',
      );
    }
    final left = s.weeklyGoal - s.daysDone;
    return (
      'আজকের শব্দ',
      left > 0
          ? 'কয়েক মিনিটের রিভিউ। এই সপ্তাহের লক্ষ্যে আর ${bn(left)} দিন বাকি।'
          : 'কয়েক মিনিটের রিভিউ, যাতে শেখা শব্দগুলো ভুলে না যাও।',
    );
  }

  Future<void> _schedule(
    int id,
    tz.TZDateTime at,
    String title,
    String body,
  ) async {
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'vocab_reminders',
          'শব্দভান্ডার',
          channelDescription: 'Daily vocabulary review reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
