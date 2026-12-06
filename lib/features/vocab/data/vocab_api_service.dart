import '../../auth/data/services/account_api_service.dart';
import 'vocab_models.dart';

class VocabApiService {
  final AccountApiService _api;

  VocabApiService(this._api);

  Future<VocabSummary> getSummary() async {
    return VocabSummary.fromJson(await _api.getApiJson('/v1/vocab/summary'));
  }

  /// Today's session: due reviews, then up to [newWords] new words (the
  /// learner's setting when null; the server brings only one when many
  /// reviews are waiting). With [deck], only that deck's words.
  Future<VocabSession> getSession({int? newWords, String? deck}) async {
    return VocabSession.fromJson(
      await _api.getApiJson(
        '/v1/vocab/session',
        query: {
          'new': ?newWords?.toString(),
          if (deck != null && deck.isNotEmpty) 'deck': deck,
        },
      ),
    );
  }

  /// Every published word with the learner's state, in deck order.
  Future<List<VocabWord>> getWords() async {
    final json = await _api.getApiJson('/v1/vocab/words');
    return ((json as Map)['words'] as List? ?? const [])
        .map(VocabWord.fromJson)
        .toList();
  }

  Future<VocabSummary> answer(
    List<({String wordId, bool correct})> answers,
  ) async {
    final json = await _api.postApiJson('/v1/vocab/answers', {
      'answers': [
        for (final a in answers) {'wordId': a.wordId, 'correct': a.correct},
      ],
    });
    return VocabSummary.fromJson((json as Map)['summary']);
  }

  Future<VocabSummary> updateSettings({
    required int weeklyGoalDays,
    required int newPerDay,
  }) async {
    return VocabSummary.fromJson(
      await _api.putApiJson('/v1/vocab/settings', {
        'weeklyGoalDays': weeklyGoalDays,
        'newPerDay': newPerDay,
      }),
    );
  }

  /// The learner's own memory hook for a word they have met; empty removes it.
  Future<void> setOwnMnemonic(String wordId, String mnemonic) async {
    await _api.putApiJson(
      '/v1/vocab/words/${Uri.encodeComponent(wordId)}/mnemonic',
      {'mnemonic': mnemonic},
    );
  }
}
