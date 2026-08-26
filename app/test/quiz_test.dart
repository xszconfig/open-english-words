import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/models.dart';
import 'package:openenglish_words/core/quiz.dart';

List<WordEntry> _words(int n) => List.generate(n, (i) => WordEntry(
      id: i,
      english: 'word$i',
      phonetic: '',
      translations: {'zh': '词$i', 'ja': '語$i'},
      example: const {},
      photoPath: '/p/$i.jpg',
      stickerPath: '/s/$i.png',
      confidence: 0.9,
      modelUsed: '',
      isMock: false,
      createdAt: DateTime(2026, 8, 26, 10, i),
    ));

void main() {
  test('isWeeklyQuizDue：单词不足不弹', () {
    expect(
      isWeeklyQuizDue(
          lastPromptAtIso: null, now: DateTime(2026, 8, 26), wordCount: 4),
      isFalse,
    );
  });

  test('isWeeklyQuizDue：首次/超过 7 天弹出，7 天内不弹', () {
    final now = DateTime(2026, 8, 26);
    expect(
      isWeeklyQuizDue(
          lastPromptAtIso: null, now: now, wordCount: 10),
      isTrue,
    );
    expect(
      isWeeklyQuizDue(
          lastPromptAtIso: '2026-08-10T10:00:00', now: now, wordCount: 10),
      isTrue,
    );
    expect(
      isWeeklyQuizDue(
          lastPromptAtIso: '2026-08-25T10:00:00', now: now, wordCount: 10),
      isFalse,
    );
  });

  test('generateQuizQuestions：题数=min(count,词数)，固定随机源可复现', () {
    final q1 = generateQuizQuestions(_words(8), count: 5, rand: Random(42));
    final q2 = generateQuizQuestions(_words(8), count: 5, rand: Random(42));
    expect(q1.length, 5);
    expect(q1.map((q) => q.word.english).toList(),
        q2.map((q) => q.word.english).toList());
  });

  test('generateQuizQuestions：词不够时取全部', () {
    final qs = generateQuizQuestions(_words(3), count: 5);
    expect(qs.length, 3);
  });

  test('generateQuizQuestions：每题 4 个选项、恰好一个正确、无重复', () {
    final qs = generateQuizQuestions(_words(10), count: 10, rand: Random(7));
    for (final q in qs) {
      expect(q.options.length, 4);
      expect(q.options.toSet().length, 4, reason: '选项不得重复');
      expect(q.correctIndex >= 0 && q.correctIndex < 4, isTrue);
      switch (q.type) {
        case QuizType.imageToWord:
          expect(q.correctOption, q.word.english);
        case QuizType.listenToMeaning:
        case QuizType.wordToMeaning:
          expect(q.correctOption, translationOf(q.word));
      }
    }
  });

  test('QuizRecord：百分比与提升计算', () {
    final prev = QuizRecord(score: 3, total: 5, createdAt: DateTime(2026, 8, 20));
    final cur = QuizRecord(score: 4, total: 5, createdAt: DateTime(2026, 8, 26));
    expect(cur.percent, 80);
    expect(QuizRecord.improvementPercent(prev, cur), 20);
    expect(QuizRecord.improvementPercent(null, cur), isNull);
  });
}
