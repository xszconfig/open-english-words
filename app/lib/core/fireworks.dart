import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 全屏烟花：循环燃放，直到用户点击屏幕才退出。
///
/// 用法：正确答题后弹出；[onDone] 在用户点击后回调（进入下一题）。
class FireworksOverlay extends StatefulWidget {
  final VoidCallback onDone;
  final String? caption; // 底部提示文案

  const FireworksOverlay({super.key, required this.onDone, this.caption});

  @override
  State<FireworksOverlay> createState() => _FireworksOverlayState();
}

class _FireworksOverlayState extends State<FireworksOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_Spark> _sparks = [];
  final math.Random _rand = math.Random();
  int _tick = 0;

  static const _palette = [
    Color(0xFFFF5252), Color(0xFFFFD740), Color(0xFF69F0AE),
    Color(0xFF40C4FF), Color(0xFFE040FB), Color(0xFFFF8A65),
    Color(0xFFB2FF59), Color(0xFFFFF176),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _controller.addListener(_update);
    // 开场先来一发大的
    _burst();
  }

  void _burst() {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;
    final cx = w * (0.15 + _rand.nextDouble() * 0.7);
    final cy = h * (0.12 + _rand.nextDouble() * 0.35);
    final color = _palette[_rand.nextInt(_palette.length)];
    final count = 36 + _rand.nextInt(30);
    for (var i = 0; i < count; i++) {
      final angle = _rand.nextDouble() * math.pi * 2;
      final speed = 60 + _rand.nextDouble() * 260;
      _sparks.add(_Spark(
        x: cx,
        y: cy,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 40,
        color: color,
        life: 1.0,
        decay: 0.9 + _rand.nextDouble() * 0.6,
        size: 2 + _rand.nextDouble() * 3,
      ));
    }
    // 控制总粒子数，防止低端机卡顿
    if (_sparks.length > 420) {
      _sparks.removeRange(0, _sparks.length - 420);
    }
  }

  void _update() {
    setState(() {
      _tick++;
      // 每 ~0.45s 放一发
      if (_tick % 9 == 0) _burst();
      final dt = 0.033;
      for (final s in _sparks) {
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        s.vy += 190 * dt; // 重力
        s.vx *= 0.985;
        s.life -= s.decay * dt;
      }
      _sparks.removeWhere((s) => s.life <= 0);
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
            painter: _FireworksPainter(List.of(_sparks)),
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
                    widget.caption ?? '太棒了！点一下继续 🎆',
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

class _Spark {
  _Spark({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.life,
    required this.decay,
    required this.size,
  });

  double x, y, vx, vy, life;
  final double decay;
  final Color color;
  final double size;
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.sparks);

  final List<_Spark> sparks;

  @override
  void paint(Canvas canvas, Size size) {
    // 暗色底，突出烟花
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x66000000),
    );
    final paint = Paint();
    for (final s in sparks) {
      paint.color = s.color.withValues(alpha: s.life.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(s.x, s.y), s.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter oldDelegate) => true;
}
