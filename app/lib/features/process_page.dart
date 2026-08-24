import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_db.dart';
import '../core/mock_recognizer.dart';
import '../core/state.dart';
import 'result_page.dart';

/// 处理页：抠图（端侧）与识别（云端 GLM）并行执行。
class ProcessPage extends ConsumerStatefulWidget {
  final String photoPath;

  const ProcessPage({super.key, required this.photoPath});

  @override
  ConsumerState<ProcessPage> createState() => _ProcessPageState();
}

class _ProcessPageState extends ConsumerState<ProcessPage> {
  String _status = '正在抠出主体…';
  String? _error;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    setState(() => _error = null);

    final settings = ref.read(settingsProvider);
    final photoPath = widget.photoPath;
    String? stickerPath;
    RecognizeOutcome? outcome;
    Object? cutoutError;
    Object? recogError;

    Future<void> cutoutJob() async {
      try {
        final out = await AppDb.instance.newStickerPath();
        stickerPath =
            await ref.read(cutoutServiceProvider).cutout(photoPath, out);
      } catch (e) {
        cutoutError = e;
      }
    }

    Future<void> recogJob() async {
      try {
        outcome = await ref
            .read(recognitionServiceProvider)
            .recognize(photoPath: photoPath, settings: settings);
      } catch (e) {
        recogError = e;
      }
    }

    // 两路并行：视觉进度按先完成者切换文案
    cutoutJob().then((_) {
      if (mounted) setState(() => _status = '正在认出它…');
    });
    recogJob().then((_) {
      if (mounted) setState(() => _status = '正在抠出主体…');
    });
    await Future.wait([cutoutJob(), recogJob()]);

    if (!mounted) return;

    if (outcome == null) {
      // 极端兜底：识别服务未返回，用 Mock 占位，保证链路可走通
      final mock = await MockRecognizer().recognize(photoPath);
      outcome = RecognizeOutcome(
        mock,
        recogError != null ? '识别异常（$recogError），已显示示例数据' : null,
      );
    }
    if (!mounted) return;

    final sticker = stickerPath ?? photoPath;
    final warning = cutoutError != null
        ? '抠图未完成，贴纸降级为原图（${cutoutError.toString().split('\n').first}）'
        : null;

    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => ResultPage(
        photoPath: photoPath,
        stickerPath: sticker,
        outcome: outcome!,
        cutoutWarning: warning,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final err = _error;
    return Scaffold(
      body: Center(
        child: err != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline,
                      size: 56, color: Colors.grey),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(err, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => _run(),
                    child: const Text('重试'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('返回'),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 64,
                    height: 64,
                    child: CircularProgressIndicator(strokeWidth: 6),
                  ),
                  const SizedBox(height: 24),
                  Text(_status,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  const Text('马上就好 ✨',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
      ),
    );
  }
}
