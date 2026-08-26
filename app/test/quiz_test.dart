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
  group('isDailyQuizDue', () {
    final at8 = DateTime(2026, 8, 26, 20, 0);
    final before8 = DateTime(2026, 8, 26, 19, 59);

    test('20:00 后、未完成、未提示、词够 → 到期', () {
      expect(
        isDailyQuizDue(
            now: at8,
            completedToday: false,
            promptedToday: false,
            wordCount: 5),
        isTrue,
      );
    });

    test('20:00 前不提醒', () {
      expect(
        isDailyQuizDue(
            now: before8,
            completedToday: false,
            promptedToday: false,
            wordCount: 5),
        isFalse,
      );
    });

    test('当天已完成 / 已提示 → 不再提醒（当天仅一次）', () {
      expect(
        isDailyQuizDue(
            now: at8, completedToday: true, promptedToday: false, wordCount: 5),
        isFalse,
      );
      expect(
        isDailyQuizDue(
            now: at8, completedToday: false, promptedToday: true, wordCount: 5),
        isFalse,
      );
    });

    test('单词不足不提醒', () {
      expect(
        isDailyQuizDue(
            now: at8,
            completedToday: false,
            promptedToday: false,
            wordCount: 4),
        isFalse,
      );
    });
  });

  group('quizGradeOf（红黄绿三档）', () {
    test('边界值', () {
      expect(quizGradeOf(80), QuizGrade.green);
      expect(quizGradeOf(100), QuizGrade.green);
      expect(quizGradeOf(50), QuizGrade.yellow);
      expect(quizGradeOf(79.9), QuizGrade.yellow);
      expect(quizGradeOf(49.9), QuizGrade.red);
      expect(quizGradeOf(0), QuizGrade.red);
    });
  });

  test('quizDateKey 格式', () {
    expect(quizDateKey(DateTime(2026, 8, 5)), '2026-08-05');
  });

  group('generateQuizQuestions', () {
    test('题数=min(count,词数)，固定随机源可复现', () {
      final q1 = generateQuizQuestions(_words(8), count: 5, rand: Random(42));
      final q2 = generateQuizQuestions(_words(8), count: 5, rand: Random(42));
      expect(q1.length, 5);
      expect(q1.map((q) => q.word.english).toList(),
          q2.map((q) => q.word.english).toList());
    });

    test('词不够时取全部', () {
      final qs = generateQuizQuestions(_words(3), count: 5);
      expect(qs.length, 3);
    });

    test('每题 4 个选项、恰好一个正确、无重复', () {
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
  });

  group('DailyQuizRecord', () {
    test('百分比与档位', () {
      expect(
          DailyQuizRecord(
                  date: '2026-08-26',
                  bestScore: 4,
                  bestTotal: 5,
                  updatedAt: DateTime(2026, 8, 26))
              .percent,
          80);
      expect(
          DailyQuizRecord(
                  date: '2026-08-26',
                  bestScore: 4,
                  bestTotal: 5,
                  updatedAt: DateTime(2026, 8, 26))
              .grade,
          QuizGrade.green);
    });

    test('与上一次的提升计算', () {
      final prev = DailyQuizRecord(
          date: '2026-08-25',
          bestScore: 3,
          bestTotal: 5,
          updatedAt: DateTime(2026, 8, 25));
      final cur = DailyQuizRecord(
          date: '2026-08-26',
          bestScore: 4,
          bestTotal: 5,
          updatedAt: DateTime(2026, 8, 26));
      expect(cur.percent - prev.percent, 20);
    });
  });
}
