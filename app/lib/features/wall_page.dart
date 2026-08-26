import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_db.dart';
import '../core/models.dart';
import '../core/quiz.dart';
import '../core/state.dart';
import 'capture_page.dart';
import 'quiz_calendar_page.dart';
import 'quiz_history_page.dart';
import 'quiz_page.dart';
import 'result_page.dart';
import 'settings_page.dart';

/// 贴纸墙：按日期分组的贴纸网格。
class WallPage extends ConsumerStatefulWidget {
  const WallPage({super.key});

  static String dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(d.year, d.month, d.day);
    final diff = today.difference(that).inDays;
    if (diff == 0) return '今天';
    if (diff == 1) return '昨天';
    // 注意：不要用 intl DateFormat('M月d日 EEEE', 'zh_CN')——
    // 中文 locale 数据未初始化时会抛异常，release 版直接白屏（历史事故）。
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return '${that.month}月${that.day}日 周${weekdays[that.weekday - 1]}';
  }

  @override
  ConsumerState<WallPage> createState() => _WallPageState();
}

class _WallPageState extends ConsumerState<WallPage> {
  bool _dailyChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeDailyQuiz());
  }

  /// 每日测验提醒：每天 20:00 后、当天未完成测验且未提示过 → 弹一次半屏弹窗。
  /// 全程 try/catch：提醒逻辑绝不允许影响贴纸墙主界面。
  Future<void> _maybeDailyQuiz() async {
    if (_dailyChecked) return;
    _dailyChecked = true;
    try {
      final now = DateTime.now();
      final words = ref.read(wordsProvider);
      final promptDate =
          await AppDb.instance.getSetting('last_quiz_prompt_date');
      final daily = await queryDailyRecords();
      final todayKey = quizDateKey(now);
      final completedToday = daily.any((r) => r.date == todayKey);
      final count = int.tryParse(
              await AppDb.instance.getSetting('quiz_count') ?? '5') ??
          5;

      if (!isDailyQuizDue(
        now: now,
        completedToday: completedToday,
        promptedToday: promptDate == todayKey,
        wordCount: words.length,
      )) {
        return;
      }
      // 当天只提示一次
      await AppDb.instance.setSetting('last_quiz_prompt_date', todayKey);
      if (!mounted) return;
      final start =
          await showDailyQuizSheet(context, words: words, count: count);
      if (start == true && mounted) {
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => QuizPage(words: words, count: count),
        ));
      }
    } catch (_) {
      // 提醒失败不影响主界面
    }
  }

  Future<int> _quizCount() async {
    return int.tryParse(
            await AppDb.instance.getSetting('quiz_count') ?? '5') ??
        5;
  }

  Future<void> _startQuiz() async {
    final words = ref.read(wordsProvider);
    if (words.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('贴纸墙的单词还不够，先去拍几张吧 📸')));
      return;
    }
    final count = await _quizCount();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => QuizPage(words: words, count: count),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(wordsProvider);

    // 按日期分组（保持插入序）
    final groups = <DateTime, List<WordEntry>>{};
    for (final w in words) {
      final d = DateTime(
          w.createdAt.year, w.createdAt.month, w.createdAt.day);
      groups.putIfAbsent(d, () => []).add(w);
    }
    final days = groups.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的贴纸墙',
            style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: '单词测验',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: _startQuiz,
          ),
          IconButton(
            tooltip: '测验成绩日历',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const QuizCalendarPage())),
          ),
          IconButton(
            tooltip: '测验记录',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const QuizHistoryPage())),
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const SettingsPage())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CapturePage()));
          ref.read(wordsProvider.notifier).refresh();
        },
        icon: const Icon(Icons.camera_alt),
        label: const Text('拍一张'),
      ),
      body: words.isEmpty
          ? const _EmptyWall()
          : CustomScrollView(
              slivers: [
                for (final day in days) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Row(
                        children: [
                          Text(WallPage.dayLabel(day),
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(width: 8),
                          Text('${groups[day]!.length} 个',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.78,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final w = groups[day]![i];
                          return _StickerCard(entry: w);
                        },
                        childCount: groups[day]!.length,
                      ),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ],
            ),
    );
  }
}

class _EmptyWall extends StatelessWidget {
  const _EmptyWall();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🖼️', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          const Text('贴纸墙还是空的',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('去拍下你身边的第一个物体吧',
              style: TextStyle(color: Colors.grey.shade600)),
        ],
      ),
    );
  }
}

class _StickerCard extends ConsumerWidget {
  final WordEntry entry;

  const _StickerCard({required this.entry});

  void _showDetail(BuildContext context, WidgetRef ref) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ResultPage(
        photoPath: entry.photoPath,
        stickerPath: entry.stickerPath,
        outcome: RecognizeOutcome(
          RecognitionResult(
            english: entry.english,
            phonetic: entry.phonetic,
            translations: entry.translations,
            example: entry.example,
            confidence: entry.confidence,
            modelUsed: entry.modelUsed,
            isMock: entry.isMock,
          ),
          null,
        ),
        viewOnly: true,
      ),
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => _showDetail(context, ref),
      onLongPress: () => _confirmDelete(context, ref),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Expanded(
                child: Image.file(
                  File(entry.stickerPath),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Image.file(
                    File(entry.photoPath),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.image_outlined, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      entry.english,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (entry.isMock)
                    Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Text('·',
                          style: TextStyle(
                              fontSize: 11, color: Colors.amber.shade800)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这张贴纸？'),
        content: Text('「${entry.english}」将从贴纸墙移除'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(wordsProvider.notifier).remove(entry);
    }
  }
}
