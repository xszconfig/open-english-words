import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/fireworks.dart';
import '../core/models.dart';
import '../core/quiz.dart';
import '../core/state.dart';
import '../core/trophy_spotlight.dart';

/// 单词测验页：从贴纸墙随机抽词，多种题型，猜对放烟花。
class QuizPage extends ConsumerStatefulWidget {
  final List<WordEntry> words;
  final int count;

  const QuizPage({super.key, required this.words, required this.count});

  @override
  ConsumerState<QuizPage> createState() => _QuizPageState();
}

enum _Phase { answering, fireworks, wrong, done }

class _QuizPageState extends ConsumerState<QuizPage> {
  late final List<QuizQuestion> _questions;
  int _index = 0;
  int _score = 0;
  int? _selected; // 答错的选项
  _Phase _phase = _Phase.answering;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _questions = generateQuizQuestions(widget.words, count: widget.count);
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakIfNeeded());
  }

  QuizQuestion get _q => _questions[_index];

  void _speakIfNeeded() {
    if (_phase == _Phase.answering &&
        _q.type == QuizType.listenToMeaning) {
      ref.read(ttsServiceProvider).speak(_q.word.english, 'en');
    }
  }

  void _answer(int i) {
    if (_phase != _Phase.answering) return;
    if (i == _q.correctIndex) {
      setState(() {
        _score++;
        _phase = _Phase.fireworks;
      });
    } else {
      setState(() {
        _selected = i;
        _phase = _Phase.wrong;
      });
      Future<void>.delayed(const Duration(milliseconds: 1700), () {
        if (mounted && _phase == _Phase.wrong) _next();
      });
    }
  }

  void _next() {
    if (_index + 1 >= _questions.length) {
      setState(() => _phase = _Phase.done);
      _saveRecord();
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _phase = _Phase.answering;
    });
    _speakIfNeeded();
  }

  Future<void> _saveRecord() async {
    if (_recorded) return;
    _recorded = true;
    await insertQuizRecord(score: _score, total: _questions.length);
    // 一天可多次测验：保存当天最好成绩
    await upsertDailyBest(score: _score, total: _questions.length);
  }

  Future<bool> _confirmExit() async {
    if (_phase == _Phase.done) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出测验？'),
        content: const Text('本次成绩不会被记录'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('继续答题')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('退出')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase == _Phase.done,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmExit()) {
          if (mounted) nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('单词测验 ${_index + 1}/${_questions.length}'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await _confirmExit() && mounted) {
                nav.pop();
              }
            },
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6),
            child: LinearProgressIndicator(
              value: (_index + (_phase == _Phase.done ? 1 : 0)) /
                  _questions.length,
              backgroundColor: Colors.grey.shade200,
            ),
          ),
        ),
        body: SafeArea(
          child: _phase == _Phase.done
              ? _buildResult()
              : Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          _buildPrompt(),
                          const SizedBox(height: 20),
                          Expanded(child: _buildOptions()),
                        ],
                      ),
                    ),
                    if (_phase == _Phase.fireworks)
                      FireworksOverlay(
                        onDone: _next,
                        caption: '🎆 答对啦！点一下继续',
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildPrompt() {
    final q = _q;
    switch (q.type) {
      case QuizType.imageToWord:
        return Column(
          children: [
            Text('看贴纸，它是什么？',
                style: TextStyle(fontSize: 15, color: Colors.grey.shade700)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  File(q.word.stickerPath),
                  height: 170,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Image.file(
                    File(q.word.photoPath),
                    height: 170,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(Icons.image_outlined,
                        size: 64, color: Colors.grey.shade400),
                  ),
                ),
              ),
            ),
          ],
        );
      case QuizType.listenToMeaning:
        return Column(
          children: [
            Text('听发音，它是什么意思？',
                style: TextStyle(fontSize: 15, color: Colors.grey.shade700)),
            const SizedBox(height: 12),
            IconButton.filled(
              iconSize: 52,
              padding: const EdgeInsets.all(18),
              icon: const Icon(Icons.volume_up),
              onPressed: () => ref
                  .read(ttsServiceProvider)
                  .speak(q.word.english, 'en'),
            ),
            Text('点喇叭再听一遍',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ],
        );
      case QuizType.wordToMeaning:
        return Column(
          children: [
            Text('这个单词是什么意思？',
                style: TextStyle(fontSize: 15, color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            Text(q.word.english,
                style: const TextStyle(
                    fontSize: 36, fontWeight: FontWeight.w800)),
          ],
        );
    }
  }

  Widget _buildOptions() {
    final q = _q;
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.9,
      children: [
        for (var i = 0; i < q.options.length; i++)
          _OptionTile(
            text: q.options[i],
            state: _optionState(i),
            onTap: () => _answer(i),
          ),
      ],
    );
  }

  _OptionState _optionState(int i) {
    final q = _q;
    if (_phase == _Phase.wrong) {
      if (i == q.correctIndex) return _OptionState.correct;
      if (i == _selected) return _OptionState.wrong;
    }
    return _OptionState.normal;
  }

  Widget _buildResult() {
    final total = _questions.length;
    final percent = total <= 0 ? 0 : _score / total * 100;
    final (emoji, msg) = percent >= 100
        ? ('🏆', '满分！你是单词小天才！')
        : percent >= 80
            ? ('🎉', '太厉害了！')
            : percent >= 60
                ? ('😊', '不错哦，继续加油！')
                : ('💪', '多拍多练，下次一定更好！');

    return Stack(
      children: [
        Column(
          children: [
            const Spacer(),
            Text(emoji, style: const TextStyle(fontSize: 72)),
            const SizedBox(height: 12),
            Text('$_score / $total 题',
                style: const TextStyle(
                    fontSize: 32, fontWeight: FontWeight.w800)),
            Text('正确率 ${percent.toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            Text(msg,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w600)),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('完成'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
        if (percent >= 100)
          TrophySpotlightOverlay(
            onDone: () => Navigator.of(context).pop(),
            caption: '🎆 满分！你是单词小天才！点一下收工',
          )
        else if (percent >= 80)
          FireworksOverlay(
            onDone: () => Navigator.of(context).pop(),
            caption: '🎆 $msg 点一下收工',
          ),
      ],
    );
  }
}

enum _OptionState { normal, correct, wrong }

class _OptionTile extends StatelessWidget {
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  const _OptionTile(
      {required this.text, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (state) {
      case _OptionState.normal:
        bg = Colors.white;
        fg = Colors.black87;
      case _OptionState.correct:
        bg = Colors.green.shade400;
        fg = Colors.white;
      case _OptionState.wrong:
        bg = Colors.red.shade300;
        fg = Colors.white;
    }
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 每日测验提醒：半屏弹窗（每天 20:00 后、当天未完成时提示一次）。
/// [words] 为贴纸墙当前词条。返回 true 表示用户点了"开始测验"。
Future<bool?> showDailyQuizSheet(
  BuildContext context, {
  required List<WordEntry> words,
  required int count,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isDismissible: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎆', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 8),
            const Text('今日单词测验',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text(
              '每天 20:00 提醒你巩固单词。\n今天的测验还没完成，来一场吧：'
              '从贴纸墙随机抽 $count 个词，猜对就放烟花！',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.grey.shade700, height: 1.6, fontSize: 14),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.rocket_launch_outlined),
                label: const Text('开始测验'),
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
          ],
        ),
      ),
    ),
  );
}
