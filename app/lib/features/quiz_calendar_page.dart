import 'package:flutter/material.dart';

import '../core/quiz.dart';

/// 测验成绩日历：月视图，每天按成绩档位红/黄/绿标识，点击看详情。
class QuizCalendarPage extends StatefulWidget {
  const QuizCalendarPage({super.key});

  @override
  State<QuizCalendarPage> createState() => _QuizCalendarPageState();
}

class _QuizCalendarPageState extends State<QuizCalendarPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, DailyQuizRecord> _byDate = {};
  DailyQuizRecord? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await queryDailyRecords();
    if (!mounted) return;
    setState(() {
      _byDate = {for (final r in records) r.date: r};
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = quizDateKey(DateTime.now());
    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    // 周日起始的空格数（DateTime.weekday: 周一=1 … 周日=7）
    final leading = firstDay.weekday % 7;

    // 当月统计
    var monthCount = 0;
    var monthBest = 0.0;
    for (final r in _byDate.values) {
      if (r.dateTime.year == _month.year && r.dateTime.month == _month.month) {
        monthCount++;
        if (r.percent > monthBest) monthBest = r.percent;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('测验成绩日历')),
      body: Column(
        children: [
          // 月份切换
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _changeMonth(-1)),
              Text('${_month.year}年${_month.month}月',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _changeMonth(1)),
            ],
          ),
          // 图例
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _legend(QuizGrade.green, '优（≥80%）'),
                const SizedBox(width: 16),
                _legend(QuizGrade.yellow, '良（50~79%）'),
                const SizedBox(width: 16),
                _legend(QuizGrade.red, '待加油（<50%）'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 周标签
          Row(
            children: [
              for (final w in ['日', '一', '二', '三', '四', '五', '六'])
                Expanded(
                    child: Center(
                        child: Text(w,
                            style: const TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                                fontWeight: FontWeight.w600)))),
            ],
          ),
          const SizedBox(height: 4),
          // 日期网格
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.05,
              children: [
                for (var i = 0; i < leading; i++) const SizedBox(),
                for (var d = 1; d <= daysInMonth; d++)
                  _dayCell(d, today),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 当月统计
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text('本月测验 $monthCount 天',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    monthBest > 0
                        ? '本月最好 ${monthBest.toStringAsFixed(0)}%'
                        : '本月暂无记录',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          // 选中日期详情
          if (_selected != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                '${_selected!.date}：${_selected!.bestScore}/${_selected!.bestTotal} 题'
                '（${_selected!.percent.toStringAsFixed(0)}% · ${quizGradeLabel(_selected!.grade)}）',
                style: TextStyle(
                    fontSize: 14,
                    color: _gradeColor(_selected!.grade),
                    fontWeight: FontWeight.w600),
              ),
            ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _legend(QuizGrade g, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
              color: _gradeColor(g), shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _dayCell(int day, String todayKey) {
    final key =
        '${_month.year}-${_month.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
    final record = _byDate[key];
    final isToday = key == todayKey;
    final isSelected = _selected?.date == key;

    return GestureDetector(
      onTap: record == null
          ? null
          : () => setState(() => _selected = record),
      child: Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: record == null
              ? Colors.transparent
              : _gradeColor(record.grade).withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
          border: isToday
              ? Border.all(color: Colors.orange, width: 2)
              : isSelected
                  ? Border.all(color: Colors.blueGrey, width: 2)
                  : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$day',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                )),
            if (record != null)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                    color: _gradeColor(record.grade), shape: BoxShape.circle),
              ),
          ],
        ),
      ),
    );
  }

  Color _gradeColor(QuizGrade g) => switch (g) {
        QuizGrade.green => const Color(0xFF43A047),
        QuizGrade.yellow => const Color(0xFFF9A825),
        QuizGrade.red => const Color(0xFFE53935),
      };
}
