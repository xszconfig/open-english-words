import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/quiz.dart';

/// 测验记录页：历史成绩 + 与上次对比的提升情况。
class QuizHistoryPage extends StatefulWidget {
  const QuizHistoryPage({super.key});

  @override
  State<QuizHistoryPage> createState() => _QuizHistoryPageState();
}

class _QuizHistoryPageState extends State<QuizHistoryPage> {
  List<QuizRecord>? _records;
  int _totalQuizzes = 0;
  double _bestPercent = 0;
  double _avgPercent = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await queryQuizRecords();
    if (!mounted) return;
    setState(() {
      _records = records;
      _totalQuizzes = records.length;
      if (records.isNotEmpty) {
        _bestPercent =
            records.map((r) => r.percent).reduce((a, b) => a > b ? a : b);
        _avgPercent = records.map((r) => r.percent).reduce((a, b) => a + b) /
            records.length;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    return Scaffold(
      appBar: AppBar(title: const Text('测验记录')),
      body: records == null
          ? const Center(child: CircularProgressIndicator())
          : records.isEmpty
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
                    // 概览卡
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _Stat('测验次数', '$_totalQuizzes'),
                            _Stat('最高正确率', '${_bestPercent.toStringAsFixed(0)}%'),
                            _Stat('平均正确率', '${_avgPercent.toStringAsFixed(0)}%'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < records.length; i++)
                      _RecordTile(
                        record: records[i],
                        prev: i + 1 < records.length ? records[i + 1] : null,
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

class _RecordTile extends StatelessWidget {
  final QuizRecord record;
  final QuizRecord? prev;

  const _RecordTile({required this.record, this.prev});

  @override
  Widget build(BuildContext context) {
    final delta = QuizRecord.improvementPercent(prev, record);
    final date = DateFormat('M月d日 HH:mm', 'zh_CN').format(record.createdAt);
    final emoji = record.percent >= 80
        ? '🏆'
        : record.percent >= 60
            ? '😊'
            : '💪';

    return Card(
      child: ListTile(
        leading: Text(emoji, style: const TextStyle(fontSize: 28)),
        title: Text(
          '${record.score} / ${record.total} 题',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(date),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                  delta >= 0 ? '↑${delta.toStringAsFixed(0)}%' : '↓${(-delta).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: delta >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              )
            else
              Text('首次',
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade500)),
          ],
        ),
      ),
    );
  }
}
