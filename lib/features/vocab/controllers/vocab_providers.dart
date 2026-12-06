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

/// Built once per visit to the session screen. The key is a deck, or ''
/// for the daily session across every deck.
final vocabSessionProvider = FutureProvider.autoDispose
    .family<VocabSession, String>((ref, deck) {
      return ref.read(vocabApiServiceProvider).getSession(deck: deck);
    });

/// The library: every published word with the learner's state.
final vocabWordsProvider = FutureProvider.autoDispose<List<VocabWord>>((ref) {
  return ref.read(vocabApiServiceProvider).getWords();
});

final vocabNotificationServiceProvider = Provider<VocabNotificationService>(
  (ref) => VocabNotificationService(),
);
