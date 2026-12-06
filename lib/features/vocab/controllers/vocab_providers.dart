import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/controllers/auth_controller.dart';
import '../data/vocab_api_service.dart';
import '../data/vocab_models.dart';
import '../services/vocab_notification_service.dart';

final vocabApiServiceProvider = Provider<VocabApiService>((ref) {
  return VocabApiService(ref.watch(accountApiServiceProvider));
});

final vocabSummaryProvider = FutureProvider.autoDispose<VocabSummary>((ref) {
  return ref.read(vocabApiServiceProvider).getSummary();
});

/// Built once per visit to the session screen.
final vocabSessionProvider = FutureProvider.autoDispose<VocabSession>((ref) {
  return ref.read(vocabApiServiceProvider).getSession();
});

final vocabNotificationServiceProvider = Provider<VocabNotificationService>(
  (ref) => VocabNotificationService(),
);
