import 'package:flutter/material.dart';

import '../core/quiz.dart';

/// 测验记录页：每天的（最好）成绩、红黄绿档位、与上次对比的提升情况。
class QuizHistoryPage extends StatefulWidget {
  const QuizHistoryPage({super.key});

  @override
  State<QuizHistoryPage> createState() => _QuizHistoryPageState();
}

class _QuizHistoryPageState extends State<QuizHistoryPage> {
  List<DailyQuizRecord>? _records;
  Map<String, int> _attempts = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await queryDailyRecords();
    final all = await queryQuizRecords();
    final attempts = <String, int>{};
    for (final r in all) {
      final k = quizDateKey(r.createdAt);
      attempts[k] = (attempts[k] ?? 0) + 1;
    }
    if (!mounted) return;
    setState(() {
      _records = records;
      _attempts = attempts;
    });
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    if (records == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('测验记录')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final days = records.length;
    final best = records.isEmpty
        ? 0.0
        : records.map((r) => r.percent).reduce((a, b) => a > b ? a : b);
    final avg = records.isEmpty
        ? 0.0
        : records.map((r) => r.percent).reduce((a, b) => a + b) / records.length;

    return Scaffold(
      appBar: AppBar(title: const Text('测验记录')),
      body: records.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('📝', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 12),
                  const Text('还没有测验记录',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text('去贴纸墙拍几个单词，来一场测验吧',
                      style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _Stat('测验天数', '$days'),
                        _Stat('最好正确率', '${best.toStringAsFixed(0)}%'),
                        _Stat('平均正确率', '${avg.toStringAsFixed(0)}%'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < records.length; i++)
                  _DailyTile(
                    record: records[i],
                    prev: i + 1 < records.length ? records[i + 1] : null,
                    attempts: _attempts[records[i].date] ?? 1,
                  ),
              ],
            ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style:
                const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ],
    );
  }
}

Color _gradeColor(QuizGrade g) => switch (g) {
      QuizGrade.green => const Color(0xFF43A047),
      QuizGrade.yellow => const Color(0xFFF9A825),
      QuizGrade.red => const Color(0xFFE53935),
    };

class _DailyTile extends StatelessWidget {
  final DailyQuizRecord record;
  final DailyQuizRecord? prev;
  final int attempts;

  const _DailyTile(
      {required this.record, required this.prev, required this.attempts});

  @override
  Widget build(BuildContext context) {
    final delta = prev == null || prev!.bestTotal <= 0
        ? null
        : record.percent - prev!.percent;
    final grade = record.grade;
    final emoji = switch (grade) {
      QuizGrade.green => '🏆',
      QuizGrade.yellow => '😊',
      QuizGrade.red => '💪',
    };
    // 8月26日（周二）
    final d = record.dateTime;
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final label =
        '${d.month}月${d.day}日（周${weekdays[d.weekday - 1]}）';

    return Card(
      child: ListTile(
        leading: Text(emoji, style: const TextStyle(fontSize: 28)),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${record.bestScore} / ${record.bestTotal} 题'
            '${attempts > 1 ? ' · 当天测 $attempts 次' : ''}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                  color: _gradeColor(grade), shape: BoxShape.circle),
            ),
            Text('${record.percent.toStringAsFixed(0)}%',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(width: 8),
            if (delta != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: delta >= 0
                      ? Colors.green.withValues(alpha: 0.15)
                      : Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  delta >= 0
                      ? '↑${delta.toStringAsFixed(0)}%'
                      : '↓${(-delta).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: delta >= 0
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                  ),
                ),
              )
            else
              Text('首次',
                  style:
                      TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ],
        ),
      ),
    );
  }
}
