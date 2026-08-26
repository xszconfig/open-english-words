import 'dart:math';

import 'app_db.dart';
import 'models.dart';

/// 题型
enum QuizType {
  /// 看图猜词：贴纸图 → 选英文单词
  imageToWord,

  /// 听音辨义：听发音 → 选中文意思
  listenToMeaning,

  /// 词义匹配：看英文单词 → 选中文意思
  wordToMeaning,
}

/// 一道测验题
class QuizQuestion {
  final QuizType type;
  final WordEntry word;
  final List<String> options;
  final int correctIndex;

  QuizQuestion({
    required this.type,
    required this.word,
    required this.options,
    required this.correctIndex,
  });

  /// 题干：文本型题目显示的文字（imageToWord 为空，用贴纸图）
  String? get promptText => switch (type) {
        QuizType.wordToMeaning => word.english,
        QuizType.listenToMeaning => word.english,
        QuizType.imageToWord => null,
      };

  /// 正确选项文本
  String get correctOption => options[correctIndex];
}

/// 一次测验记录
class QuizRecord {
  final int? id;
  final int score;
  final int total;
  final DateTime createdAt;

  const QuizRecord({
    this.id,
    required this.score,
    required this.total,
    required this.createdAt,
  });

  double get percent => total <= 0 ? 0 : score / total * 100;

  factory QuizRecord.fromMap(Map<String, dynamic> m) => QuizRecord(
        id: m['id'] as int?,
        score: m['score'] as int,
        total: m['total'] as int,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  /// 与上一次成绩相比的变化（百分点，正=提升）；无上次时返回 null
  static double? improvementPercent(QuizRecord? prev, QuizRecord current) {
    if (prev == null || prev.total <= 0) return null;
    return current.percent - prev.percent;
  }
}

/// 成绩三档（红黄绿）
enum QuizGrade { red, yellow, green }

/// 正确率分档：绿=≥80%（最好）、黄=50%~79%（中等）、红=<50%（最差）
QuizGrade quizGradeOf(double percent) {
  if (percent >= 80) return QuizGrade.green;
  if (percent >= 50) return QuizGrade.yellow;
  return QuizGrade.red;
}

String quizGradeLabel(QuizGrade g) => switch (g) {
      QuizGrade.green => '优',
      QuizGrade.yellow => '良',
      QuizGrade.red => '待加油',
    };

/// 日期键 YYYY-MM-DD
String quizDateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 每天的（最好）测验成绩
class DailyQuizRecord {
  final String date;
  final int bestScore;
  final int bestTotal;
  final DateTime updatedAt;

  const DailyQuizRecord({
    required this.date,
    required this.bestScore,
    required this.bestTotal,
    required this.updatedAt,
  });

  double get percent => bestTotal <= 0 ? 0 : bestScore / bestTotal * 100;
  QuizGrade get grade => quizGradeOf(percent);
  DateTime get dateTime => DateTime.parse('${date}T00:00:00');

  factory DailyQuizRecord.fromMap(Map<String, dynamic> m) => DailyQuizRecord(
        date: m['date'] as String,
        bestScore: m['best_score'] as int,
        bestTotal: m['best_total'] as int,
        updatedAt: DateTime.parse(m['updated_at'] as String),
      );
}

/// 每日测验提醒是否到期（纯函数，便于测试）。
///
/// 规则：每天 [remindHour] 点（默认 20:00）后、当天尚未完成测验、
/// 当天尚未提示过、且单词足够时，提示一次。
bool isDailyQuizDue({
  required DateTime now,
  required bool completedToday,
  required bool promptedToday,
  required int wordCount,
  int minWords = 5,
  int remindHour = 20,
}) {
  if (wordCount < minWords) return false;
  if (completedToday || promptedToday) return false;
  return now.hour >= remindHour;
}

/// 每周测验是否到期（纯函数，便于测试）。
///
/// [lastPromptAtIso]：上次弹出/完成测验的时间（ISO8601，可为空）；
/// [now]：当前时间；[wordCount]：贴纸墙单词数；[minWords]：至少多少个词才测。
bool isWeeklyQuizDue({
  required String? lastPromptAtIso,
  required DateTime now,
  required int wordCount,
  int minWords = 5,
}) {
  if (wordCount < minWords) return false;
  if (lastPromptAtIso == null) return true;
  final last = DateTime.tryParse(lastPromptAtIso);
  if (last == null) return true;
  return now.difference(last).inDays >= 7;
}

/// 取词条的目标语言译文（优先中文，其次第一个可用译文）。
String translationOf(WordEntry w, [String prefer = 'zh']) {
  final t = w.translations;
  if (t[prefer] != null && t[prefer]!.isNotEmpty) return t[prefer]!;
  for (final v in t.values) {
    if (v.isNotEmpty) return v;
  }
  return w.english;
}

/// 生成一套测验题。
///
/// [words]：贴纸墙全部词条；[count]：题目数（5 或 10，词不够时取全部）；
/// [rand]：注入随机源便于测试。
List<QuizQuestion> generateQuizQuestions(
  List<WordEntry> words, {
  int count = 5,
  Random? rand,
}) {
  final r = rand ?? Random();
  if (words.isEmpty) return const [];
  final n = min(count, words.length);

  // 随机抽 n 个词（洗牌取前 n）
  final pool = [...words]..shuffle(r);
  final picked = pool.take(n).toList();

  final questions = <QuizQuestion>[];
  for (var i = 0; i < picked.length; i++) {
    final word = picked[i];
    final type = QuizType.values[i % QuizType.values.length];

    List<String> options;
    String correct;
    switch (type) {
      case QuizType.imageToWord:
        correct = word.english;
        options = _buildOptions(
          correct: correct,
          distractors: pool
              .where((w) => w.english != correct)
              .map((w) => w.english)
              .toList(),
          rand: r,
        );
      case QuizType.listenToMeaning:
      case QuizType.wordToMeaning:
        correct = translationOf(word);
        options = _buildOptions(
          correct: correct,
          distractors: pool
              .where((w) => translationOf(w) != correct)
              .map(translationOf)
              .toList(),
          rand: r,
        );
    }

    // 兜底：干扰项不足 3 个时用内置词表补齐
    final fill = type == QuizType.imageToWord
        ? const ['apple', 'book', 'cat', 'cup', 'ball', 'car', 'dog', 'pen']
        : const ['苹果', '书', '猫', '杯子', '球', '汽车', '狗', '笔'];
    while (options.length < 4) {
      final f = fill.firstWhere(
        (x) => x != correct && !options.contains(x),
        orElse: () => '${options.length}',
      );
      options.add(f);
    }
    options = options.sublist(0, 4);
    // 打乱选项顺序
    options.shuffle(r);

    questions.add(QuizQuestion(
      type: type,
      word: word,
      options: options,
      correctIndex: options.indexOf(correct),
    ));
  }
  return questions;
}

List<String> _buildOptions({
  required String correct,
  required List<String> distractors,
  required Random rand,
}) {
  final distinct = <String>[];
  for (final d in distractors) {
    if (d.isEmpty || d == correct || distinct.contains(d)) continue;
    distinct.add(d);
    if (distinct.length == 3) break;
  }
  return [correct, ...distinct];
}

// ---- 存储 ----

Future<int> insertQuizRecord({
  required int score,
  required int total,
}) async {
  final d = await AppDb.instance.db;
  return d.insert('quiz_records', {
    'score': score,
    'total': total,
    'created_at': DateTime.now().toIso8601String(),
  });
}

Future<List<QuizRecord>> queryQuizRecords() async {
  final d = await AppDb.instance.db;
  final rows = await d.query('quiz_records', orderBy: 'created_at DESC');
  return rows.map(QuizRecord.fromMap).toList();
}

/// 某一天的测验次数
Future<int> countQuizRecordsOn(String dateKey) async {
  final d = await AppDb.instance.db;
  final all = await d.query('quiz_records');
  return all.where((m) {
    final t = DateTime.parse(m['created_at'] as String);
    return quizDateKey(t) == dateKey;
  }).length;
}

/// 保存当天最好成绩：同一天可多次测验，只保留正确率最高的一次。
Future<void> upsertDailyBest({required int score, required int total}) async {
  final d = await AppDb.instance.db;
  final now = DateTime.now();
  final key = quizDateKey(now);
  final percent = total <= 0 ? 0.0 : score / total;

  final rows =
      await d.query('quiz_daily', where: 'date = ?', whereArgs: [key]);
  if (rows.isEmpty) {
    await d.insert('quiz_daily', {
      'date': key,
      'best_score': score,
      'best_total': total,
      'updated_at': now.toIso8601String(),
    });
    return;
  }
  final cur = DailyQuizRecord.fromMap(rows.first);
  final curFraction = cur.bestTotal <= 0 ? 0.0 : cur.bestScore / cur.bestTotal;
  if (percent > curFraction) {
    await d.update(
      'quiz_daily',
      {
        'best_score': score,
        'best_total': total,
        'updated_at': now.toIso8601String(),
      },
      where: 'date = ?',
      whereArgs: [key],
    );
  }
}

/// 每日最好成绩列表（按日期倒序）
Future<List<DailyQuizRecord>> queryDailyRecords() async {
  final d = await AppDb.instance.db;
  final rows = await d.query('quiz_daily', orderBy: 'date DESC');
  return rows.map(DailyQuizRecord.fromMap).toList();
}
