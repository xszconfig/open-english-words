import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openenglish_words/core/app_db.dart';
import 'package:openenglish_words/core/models.dart';
import 'package:openenglish_words/core/quiz.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tmp;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('words_db_test');
    AppDb.testBaseDir = tmp.path;
  });

  tearDown(() async {
    await AppDb.instance.resetForTest();
    await tmp.delete(recursive: true);
  });

  test('插入并查询词条', () async {
    final db = AppDb.instance;
    final id = await db.insertWord(WordEntry(
      english: 'banana',
      phonetic: '/bəˈnænoʊ/',
      translations: const {'zh': '香蕉', 'ja': 'バナナ'},
      example: const {'en': 'I eat a banana.', 'zh': '我吃一根香蕉。'},
      photoPath: '${tmp.path}/photos/p.jpg',
      stickerPath: '${tmp.path}/stickers/s.png',
      confidence: 0.96,
      modelUsed: 'mock',
      isMock: true,
      createdAt: DateTime.now(),
    ));
    expect(id, greaterThan(0));

    final all = await db.queryWords();
    expect(all, hasLength(1));
    expect(all.first.english, 'banana');
    expect(all.first.translations['ja'], 'バナナ');
    expect(all.first.isMock, isTrue);

    final today = await db.queryWords(dayOffset: 0);
    expect(today, hasLength(1));
    final yesterday = await db.queryWords(dayOffset: -1);
    expect(yesterday, isEmpty);

    await db.deleteWord(all.first.id!, all.first);
    expect(await db.queryWords(), isEmpty);
  });

  test('设置读写', () async {
    final db = AppDb.instance;
    await db.setSetting('glm_model', 'glm-4.5v');
    await db.setSetting('glm_model', 'glm-4v-flash'); // 覆盖
    expect(await db.getSetting('glm_model'), 'glm-4v-flash');
    expect(await db.getSetting('langs'), isNull);
  });

  test('每日最好成绩：多次测验只保留最高分', () async {
    // 第一次 3/5 = 60%
    await upsertDailyBest(score: 3, total: 5);
    var daily = await queryDailyRecords();
    expect(daily.single.bestScore, 3);

    // 第二次 4/5 = 80% → 覆盖
    await upsertDailyBest(score: 4, total: 5);
    daily = await queryDailyRecords();
    expect(daily.single.bestScore, 4);

    // 第三次 2/5 = 40% → 不覆盖
    await upsertDailyBest(score: 2, total: 5);
    daily = await queryDailyRecords();
    expect(daily.single.bestScore, 4);
    expect(daily.single.bestTotal, 5);
    expect(daily.single.grade, QuizGrade.green);
  });

  test('测验次数按天统计', () async {
    await insertQuizRecord(score: 3, total: 5);
    await insertQuizRecord(score: 4, total: 5);
    final key = quizDateKey(DateTime.now());
    expect(await countQuizRecordsOn(key), 2);
  });
}
