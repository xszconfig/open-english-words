import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_db.dart';
import '../core/mock_recognizer.dart';
import '../core/state.dart';
import 'result_page.dart';

/// 处理页：抠图（端侧）与识别（云端 GLM）并行执行。
///
/// 视觉流程（参考 CapWords）：
/// 1. 先全屏展示原图（主体清晰可见，不再是干巴巴的 loading）；
/// 2. 抠图完成 → 原图淡出，白色"雪花/风"粒子从右往左扫过，
///    像一阵风把背景吹掉，底下已就位的贴纸（主体保留）自然显现；
/// 3. 识别完成 → 进入结果卡片。
class ProcessPage extends ConsumerStatefulWidget {
  final String photoPath;

  const ProcessPage({super.key, required this.photoPath});

  @override
  ConsumerState<ProcessPage> createState() => _ProcessPageState();
}

class _ProcessPageState extends ConsumerState<ProcessPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wind;

  String _status = '正在抠出主体…';
  String? _error;
  bool _running = false;
  bool _stickerReady = false;
  String? _stickerPath;
  bool _degraded = false;
  bool _navigated = false;
  TickerFuture? _windFuture;

  @override
  void initState() {
    super.initState();
    // WIND_DURATION_MS 仅供测试取证用（--dart-define 加长动画便于截图），
    // 正式包不传，默认 1400ms。
    const windMs = int.fromEnvironment('WIND_DURATION_MS', defaultValue: 1400);
    _wind = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: windMs),
    );
    _run();
  }

  @override
  void dispose() {
    _wind.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    setState(() => _error = null);

    final settings = ref.read(settingsProvider);
    final photoPath = widget.photoPath;
    RecognizeOutcome? outcome;
    Object? recogError;

    Future<void> cutoutJob() async {
      try {
        final out = await AppDb.instance.newStickerPath();
        final r =
            await ref.read(cutoutServiceProvider).cutout(photoPath, out);
        if (!mounted) return;
        setState(() {
          _stickerPath = r.path;
          _degraded = r.degraded;
          _stickerReady = true;
          _status = '正在认出它…';
        });
        // 抠图成功才播"风吹背景"过渡（降级时贴纸=原图，播放会穿帮）
        if (!_degraded) {
          _windFuture = _wind.forward();
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _stickerPath = photoPath;
          _degraded = true;
          _stickerReady = true;
          _status = '正在认出它…';
        });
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

    // 等过渡动画播完（或简短停顿）再进结果页
    if (_windFuture != null) {
      await _windFuture!.orCancel;
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    if (!mounted || _navigated) return;
    _navigated = true;

    final sticker = _stickerPath ?? photoPath;
    final warning = _degraded
        ? '抠图未完成，贴纸降级为原图'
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
    if (err != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56, color: Colors.grey),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(err, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _run, child: const Text('重试')),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('返回'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 底层：抠好的贴纸（主体保留；背景已被"吹走"）
          if (_stickerReady && _stickerPath != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Image.file(
                  File(_stickerPath!),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Image.file(
                    File(widget.photoPath),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          // 中层：原图（风动画中逐渐淡出）
          if (!_stickerReady)
            Center(
              child: Image.file(
                File(widget.photoPath),
                fit: BoxFit.contain,
              ),
            )
          else if (_degraded)
            const SizedBox.shrink()
          else
            AnimatedBuilder(
              animation: _wind,
              builder: (context, _) {
                final t = Curves.easeInOut.transform(_wind.value).clamp(0.0, 1.0);
                return Opacity(
                  opacity: 1.0 - t,
                  child: Center(
                    child: Image.file(
                      File(widget.photoPath),
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
          // 风粒子层（雪花被风吹过）
          if (_stickerReady && !_degraded)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _wind,
                builder: (context, _) => CustomPaint(
                  painter: _WindPainter(_wind.value),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          // 底部状态条
          Positioned(
            left: 0,
            right: 0,
            bottom: 56,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _status,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "风把背景吹走"的粒子画笔：白色雪花/碎屑从左向右掠过并逐渐消散。
class _WindPainter extends CustomPainter {
  _WindPainter(this.t);

  final double t;

  static final math.Random _rand = math.Random(20260826);
  static final List<_Particle> _particles =
      List.generate(90, (_) => _Particle(_rand));

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in _particles) {
      final dx = (p.x0 + t * p.speed) * size.width;
      if (dx < -30 || dx > size.width + 30) continue;
      final dy = p.y0 * size.height + 30 * math.sin(t * 6 + p.phase);
      final fadeIn = t < 0.10 ? t / 0.10 : 1.0;
      final alpha = (1.0 - t).clamp(0.0, 1.0) * fadeIn;
      if (alpha <= 0.01) continue;
      paint.color = Colors.white.withValues(alpha: alpha * p.a);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(t * p.rot);
      if (p.big) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 3.2,
                height: p.size * 0.9),
            const Radius.circular(2),
          ),
          paint,
        );
      } else {
        canvas.drawCircle(Offset.zero, p.size, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WindPainter oldDelegate) =>
      oldDelegate.t != t;
}

class _Particle {
  _Particle(math.Random r)
      : x0 = -0.35 + r.nextDouble() * 0.75,
        y0 = r.nextDouble(),
        size = 1.5 + r.nextDouble() * 4.5,
        speed = 0.65 + r.nextDouble() * 0.9,
        phase = r.nextDouble() * math.pi * 2,
        rot = (r.nextDouble() - 0.5) * 10,
        a = 0.35 + r.nextDouble() * 0.6,
        big = r.nextDouble() < 0.22;

  final double x0;
  final double y0;
  final double size;
  final double speed;
  final double phase;
  final double rot;
  final double a;
  final bool big;
}
