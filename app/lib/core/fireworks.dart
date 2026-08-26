import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 全屏庆典动画（双段式，同一动画循环播放直到点击）：
/// ① 顶部：彩色纸片持续飘落（左右摇摆 + 自转，像彩纸雨）；
/// ② 底部：纸片礼炮定期喷发，纸片冲上天后受重力自由落体。
///
/// 用法：答对后弹出；[onDone] 在用户点击屏幕后回调。
class FireworksOverlay extends StatefulWidget {
  final VoidCallback onDone;
  final String? caption;

  const FireworksOverlay({super.key, required this.onDone, this.caption});

  @override
  State<FireworksOverlay> createState() => _FireworksOverlayState();
}

class _FireworksOverlayState extends State<FireworksOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_PaperPiece> _pieces = [];
  final math.Random _rand = math.Random();
  int _tick = 0;

  static const _palette = [
    Color(0xFFFF5252), Color(0xFFFFB300), Color(0xFFFFF176),
    Color(0xFF69F0AE), Color(0xFF40C4FF), Color(0xFFE040FB),
    Color(0xFFFF8A65), Color(0xFF80D8FF), Color(0xFFCCFF90),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _controller.addListener(_update);
  }

  void _update() {
    if (!mounted) return;
    final size = MediaQuery.of(context).size;
    final w = size.width;
    final h = size.height;
    setState(() {
      _tick++;
      // ① 顶部彩纸雨：持续飘落
      if (_tick % 2 == 0) {
        for (var i = 0; i < 2; i++) {
          _pieces.add(_PaperPiece.falling(w, _rand));
        }
      }
      // ② 底部礼炮：每 ~0.9s 一发
      if (_tick % 55 == 0) {
        final cx = w * (0.18 + _rand.nextDouble() * 0.64);
        for (var i = 0; i < 60; i++) {
          _pieces.add(_PaperPiece.cannon(cx, h, _rand));
        }
      }

      // 物理
      const dt = 0.033;
      for (final p in _pieces) {
        if (p.kind == _Kind.falling) {
          p.y += p.vy * dt;
          p.x = p.baseX +
              math.sin(_tick * 0.033 * p.swayFreq + p.swayPhase) * p.swayAmp;
        } else {
          p.vy += 860 * dt; // 重力
          p.x += p.vx * dt;
          p.y += p.vy * dt;
          p.vx *= 0.99;
        }
        p.rot += p.spin * dt;
      }
      _pieces.removeWhere(
          (p) => p.y > h + 50 || p.x < -80 || p.x > w + 80);
      if (_pieces.length > 520) {
        _pieces.removeRange(0, _pieces.length - 520);
      }
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_update);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onDone,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _PaperPainter(List.of(_pieces)),
            child: const SizedBox.expand(),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 80,
            child: Center(
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 22, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Text(
                    widget.caption ?? '太棒了！点一下继续 🎉',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Kind { falling, cannon }

class _PaperPiece {
  _PaperPiece({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rot,
    required this.spin,
    required this.size,
    required this.color,
    required this.kind,
    this.baseX = 0,
    this.swayAmp = 0,
    this.swayFreq = 0,
    this.swayPhase = 0,
  });

  double x, y, vx, vy, rot;
  final double spin;
  final double size;
  final Color color;
  final _Kind kind;
  final double baseX;
  final double swayAmp;
  final double swayFreq;
  final double swayPhase;

  /// 顶部飘落的彩纸
  factory _PaperPiece.falling(double w, math.Random r) {
    return _PaperPiece(
      x: -40,
      y: -30 - r.nextDouble() * 80,
      vx: 0,
      vy: 110 + r.nextDouble() * 170,
      rot: r.nextDouble() * math.pi * 2,
      spin: (r.nextDouble() - 0.5) * 7,
      size: 6 + r.nextDouble() * 7,
      color: _FireworksOverlayState._palette[
          r.nextInt(_FireworksOverlayState._palette.length)],
      kind: _Kind.falling,
      baseX: r.nextDouble() * w,
      swayAmp: 18 + r.nextDouble() * 40,
      swayFreq: 1.2 + r.nextDouble() * 2.2,
      swayPhase: r.nextDouble() * math.pi * 2,
    );
  }

  /// 底部礼炮喷出的纸片
  factory _PaperPiece.cannon(double cx, double h, math.Random r) {
    final angle = -math.pi / 2 + (r.nextDouble() - 0.5) * 1.15;
    final speed = 320 + r.nextDouble() * 640;
    return _PaperPiece(
      x: cx + (r.nextDouble() - 0.5) * 26,
      y: h - 26,
      vx: math.cos(angle) * speed,
      vy: math.sin(angle) * speed,
      rot: r.nextDouble() * math.pi * 2,
      spin: (r.nextDouble() - 0.5) * 14,
      size: 7 + r.nextDouble() * 7,
      color: _FireworksOverlayState._palette[
          r.nextInt(_FireworksOverlayState._palette.length)],
      kind: _Kind.cannon,
    );
  }
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(this.pieces);

  final List<_PaperPiece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    // 半暗底，突出彩色纸片
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x55000000),
    );
    final paint = Paint();
    for (final p in pieces) {
      paint.color = p.color.withValues(alpha: 0.95);
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rot);
      // 纸片翻转效果：宽度随转角正弦收缩，像真实纸片在空中翻面
      final flip = math.cos(p.rot).abs();
      final w = p.size * (0.4 + 0.6 * flip);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset.zero, width: w, height: p.size * 1.35),
        Radius.circular(p.size * 0.18),
      );
      canvas.drawRRect(rect, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PaperPainter oldDelegate) => true;
}
