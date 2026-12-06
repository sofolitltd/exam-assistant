import 'package:exam_assistant/features/vocab/data/vocab_models.dart';
import 'package:flutter_test/flutter_test.dart';

VocabCard _card({bool isNew = false, int box = 0}) => VocabCard.fromJson({
  'id': 'dearth',
  'deck': 'en-word',
  'word': 'Dearth',
  'meaningBn': 'অভাব',
  'isNew': isNew,
  'box': box,
  'quiz': {
    'kind': 'bcs',
    'prompt': "Which word means the opposite of 'dearth'?",
    'options': ['lack', 'abundance', 'poverty', 'shortage'],
    'answerIndex': 1,
    'source': 'bcs-40-pre:Q47',
  },
});

void main() {
  test('formatBcsRef writes the paper and number in Bangla', () {
    expect(formatBcsRef('bcs-36-pre:Q66'), '৩৬তম BCS, প্রশ্ন ৬৬');
    expect(
      formatBcsRef('bcs-48-special-health-pre:Q62'),
      '৪৮তম বিশেষ BCS, প্রশ্ন ৬২',
    );
    expect(formatBcsRef('something else'), 'something else');
  });

  test('bcsEditionsLabel lists editions once, in order', () {
    expect(
      bcsEditionsLabel(['bcs-43-pre:Q125', 'bcs-40-pre:Q13']),
      '৪০ ও ৪৩তম BCS',
    );
    expect(bcsEditionsLabel(['bcs-36-pre:Q66']), '৩৬তম BCS');
    expect(bcsEditionsLabel([]), '');
  });

  test('vocabNextLabel follows the server Leitner steps', () {
    expect(vocabNextLabel(_card(isNew: true), true), '৩ দিন পর');
    expect(vocabNextLabel(_card(isNew: true), false), 'কাল আবার');
    expect(vocabNextLabel(_card(box: 2), true), '১৫ দিন পর');
    expect(vocabNextLabel(_card(box: 4), true), 'আয়ত্ত হলো');
  });

  test('VocabCard.fromJson reads the quiz and fills missing fields', () {
    final card = _card();
    expect(card.quiz.isBcs, isTrue);
    expect(card.quiz.options[card.quiz.answerIndex], 'abundance');
    expect(card.synonyms, isEmpty);
    expect(card.hasDeepLayer, isFalse);
  });

  test('vocabClockLabel names the part of the day in Bangla', () {
    expect(vocabClockLabel(21, 0), 'রাত ৯টা');
    expect(vocabClockLabel(21, 30), 'রাত ৯:৩০');
    expect(vocabClockLabel(7, 5), 'সকাল ৭:০৫');
    expect(vocabClockLabel(13, 0), 'দুপুর ১টা');
    expect(vocabClockLabel(0, 0), 'রাত ১২টা');
  });

  test('VocabSummary reads the week and knows when today counts', () {
    final s = VocabSummary.fromJson({
      'due': 2,
      'learning': 3,
      'mastered': 0,
      'newAvailable': 5,
      'weeklyGoal': 5,
      'dayMinAnswers': 3,
      'todayAnswers': 3,
      'daysDone': 5,
      'week': [
        for (var i = 0; i < 7; i++)
          {
            'date': '2026-12-${(5 + i).toString().padLeft(2, '0')}',
            'answers': 3,
            'done': true,
            'isToday': i == 2,
          },
      ],
    });
    expect(s.week, hasLength(7));
    expect(s.week.first.shortName, 'শনি');
    expect(s.week.last.shortName, 'শুক্র');
    expect(s.doneToday, isTrue);
    expect(s.goalReached, isTrue);
    expect(VocabSummary.fromJson({'todayAnswers': 2}).doneToday, isFalse);
  });
}
