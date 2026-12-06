import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/controllers/auth_controller.dart';
import '../../exam/data/models/question_model.dart';

int _int(Object? v) => (v as num? ?? 0).toInt();
double _num(Object? v) => (v as num? ?? 0).toDouble();

/// The counts of one sitting. [questions], [skipped] and [maxScore] are null
/// for an older practice session that never said how many it offered.
class AnalysisTotals {
  final int? questions;
  final int answered;
  final int correct;
  final int wrong;
  final int? skipped;
  final int noKey;
  final double marksGained;
  final double marksLost;
  final double score;
  final double? maxScore;
  final double accuracy;
  final double breakEven;
  final int timeSpentMs;
  final int timedAnswers;

  const AnalysisTotals({
    required this.questions,
    required this.answered,
    required this.correct,
    required this.wrong,
    required this.skipped,
    required this.noKey,
    required this.marksGained,
    required this.marksLost,
    required this.score,
    required this.maxScore,
    required this.accuracy,
    required this.breakEven,
    required this.timeSpentMs,
    required this.timedAnswers,
  });

  factory AnalysisTotals.fromJson(Map<String, dynamic> j) => AnalysisTotals(
    questions: (j['questions'] as num?)?.toInt(),
    answered: _int(j['answered']),
    correct: _int(j['correct']),
    wrong: _int(j['wrong']),
    skipped: (j['skipped'] as num?)?.toInt(),
    noKey: _int(j['noKey']),
    marksGained: _num(j['marksGained']),
    marksLost: _num(j['marksLost']),
    score: _num(j['score']),
    maxScore: (j['maxScore'] as num?)?.toDouble(),
    accuracy: _num(j['accuracy']),
    breakEven: _num(j['breakEven']),
    timeSpentMs: _int(j['timeSpentMs']),
    timedAnswers: _int(j['timedAnswers']),
  );
}

class AnalysisSubject {
  final int? subjectId;
  final String name;
  final int questions;
  final int answered;
  final int correct;
  final int wrong;
  final int skipped;
  final double marksLost;
  final double score;
  final double accuracy;

  const AnalysisSubject({
    required this.subjectId,
    required this.name,
    required this.questions,
    required this.answered,
    required this.correct,
    required this.wrong,
    required this.skipped,
    required this.marksLost,
    required this.score,
    required this.accuracy,
  });

  /// Identifies the subject for filtering the question list.
  String get key => subjectId?.toString() ?? name;

  factory AnalysisSubject.fromJson(Map<String, dynamic> j) => AnalysisSubject(
    subjectId: (j['subjectId'] as num?)?.toInt(),
    name: j['name'] as String? ?? '',
    questions: _int(j['questions']),
    answered: _int(j['answered']),
    correct: _int(j['correct']),
    wrong: _int(j['wrong']),
    skipped: _int(j['skipped']),
    marksLost: _num(j['marksLost']),
    score: _num(j['score']),
    accuracy: _num(j['accuracy']),
  );
}

enum AnalysisStatus { correct, wrong, skipped, noKey }

class AnalysisQuestion {
  final QuestionModel question;
  final int? questionNo;
  final String? selectedKey;
  final AnalysisStatus status;
  final int? subjectId;
  final int? timeSpentMs;

  const AnalysisQuestion({
    required this.question,
    required this.questionNo,
    required this.selectedKey,
    required this.status,
    required this.subjectId,
    required this.timeSpentMs,
  });

  String get subjectKey => subjectId?.toString() ?? question.subject;

  factory AnalysisQuestion.fromJson(Map<String, dynamic> j) => AnalysisQuestion(
    question: QuestionModel.fromMap(j, j['questionId'] as String? ?? ''),
    questionNo: (j['questionNo'] as num?)?.toInt(),
    selectedKey: j['selectedKey'] as String?,
    status: switch (j['status']) {
      'correct' => AnalysisStatus.correct,
      'wrong' => AnalysisStatus.wrong,
      'nokey' => AnalysisStatus.noKey,
      _ => AnalysisStatus.skipped,
    },
    subjectId: (j['subjectId'] as num?)?.toInt(),
    timeSpentMs: (j['timeSpentMs'] as num?)?.toInt(),
  );
}

/// One sitting, from `GET /v1/users/me/results/:id/analysis` (an exam
/// attempt) or `GET /v1/practice/sessions/:id/analysis` (practice).
class AttemptAnalysis {
  final bool isExam;
  final int id;
  final String? examId;
  final String title;
  final String source;
  final DateTime takenAt;
  final int attemptNo;
  final double negativeMark;
  final bool negativeAssumed;
  final AnalysisTotals totals;
  final List<AnalysisSubject> subjects;
  final bool answersAvailable;
  final DateTime? answersAvailableAt;
  final List<AnalysisQuestion> questions;

  const AttemptAnalysis({
    required this.isExam,
    required this.id,
    required this.examId,
    required this.title,
    required this.source,
    required this.takenAt,
    required this.attemptNo,
    required this.negativeMark,
    required this.negativeAssumed,
    required this.totals,
    required this.subjects,
    required this.answersAvailable,
    required this.answersAvailableAt,
    required this.questions,
  });

  factory AttemptAnalysis.fromJson(Map<String, dynamic> j) => AttemptAnalysis(
    isExam: j['kind'] == 'exam',
    id: _int(j['id']),
    examId: j['examId'] as String?,
    title: j['title'] as String? ?? '',
    source: j['source'] as String? ?? '',
    takenAt:
        DateTime.tryParse(j['takenAt'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    attemptNo: _int(j['attemptNo']),
    negativeMark: _num(j['negativeMark']),
    negativeAssumed: j['negativeAssumed'] as bool? ?? false,
    totals: AnalysisTotals.fromJson(
      Map<String, dynamic>.from(j['totals'] as Map? ?? const {}),
    ),
    subjects: [
      for (final s in j['subjects'] as List? ?? const [])
        AnalysisSubject.fromJson(Map<String, dynamic>.from(s as Map)),
    ],
    answersAvailable: j['answersAvailable'] as bool? ?? false,
    answersAvailableAt: DateTime.tryParse(
      j['answersAvailableAt'] as String? ?? '',
    )?.toLocal(),
    questions: [
      for (final q in j['questions'] as List? ?? const [])
        AnalysisQuestion.fromJson(Map<String, dynamic>.from(q as Map)),
    ],
  );
}

/// Which sitting to analyse.
typedef AnalysisTarget = ({bool exam, int id});

final attemptAnalysisProvider = FutureProvider.autoDispose
    .family<AttemptAnalysis, AnalysisTarget>((ref, target) async {
      final path = target.exam
          ? '/v1/users/me/results/${target.id}/analysis'
          : '/v1/practice/sessions/${target.id}/analysis';
      final json = await ref.read(accountApiServiceProvider).getApiJson(path);
      return AttemptAnalysis.fromJson(Map<String, dynamic>.from(json as Map));
    });

/// Route to the analysis of an exam attempt or a practice session.
String analysisPath({required bool exam, required int id}) =>
    '/analysis/${exam ? 'exam' : 'practice'}/$id';
