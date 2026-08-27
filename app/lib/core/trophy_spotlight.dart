import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 满分奖杯聚光灯：两束黄色舞台光（左上角 + 右下角）聚焦奖杯，
/// 灯光微微闪烁；点击屏幕结束。
class TrophySpotlightOverlay extends StatefulWidget {
  final VoidCallback onDone;
  final String caption;

  const TrophySpotlightOverlay({
    super.key,
    required this.onDone,
    required this.caption,
  });

  @override
  State<TrophySpotlightOverlay> createState() => _TrophySpotlightOverlayState();
}

class _TrophySpotlightOverlayState extends State<TrophySpotlightOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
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
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _SpotlightPainter(_controller.value),
              child: const SizedBox.expand(),
            ),
          ),
          // 奖杯（与光束焦点对齐：屏幕 34% 高度处）
          Positioned(
            left: 0,
            right: 0,
            top: MediaQuery.of(context).size.height * 0.34 - 52,
            child: const Center(
              child: Text('🏆', style: TextStyle(fontSize: 104)),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 80,
            child: Center(
              child: IgnorePointer(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Text(
                    widget.caption,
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

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // 舞台暗底（深蓝）
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xE6121A2E),
    );

    final cx = size.width / 2;
    final cy = size.height * 0.34;
    // 灯光微微闪烁
    final flicker = 0.86 + 0.14 * math.sin(t * math.pi * 2 * 2.2);

    _beam(
      canvas,
      corner: Offset.zero,
      cornerAlign: Alignment.topLeft,
      cx: cx,
      cy: cy,
      flicker: flicker,
    );
    _beam(
      canvas,
      corner: Offset(size.width, size.height),
      cornerAlign: Alignment.bottomRight,
      cx: cx,
      cy: cy,
      flicker: flicker,
    );

    // 奖杯脚下的光池
    final pool = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFF176).withValues(alpha: 0.55 * flicker),
          const Color(0xFFFFF176).withValues(alpha: 0.0),
        ],
      ).createShader(
          Rect.fromCircle(center: Offset(cx, cy + 70), radius: 120));
    canvas.drawCircle(Offset(cx, cy + 70), 120, pool);
  }

  /// 一束从角落打到奖杯的锥形黄光
  void _beam(
    Canvas canvas, {
    required Offset corner,
    required Alignment cornerAlign,
    required double cx,
    required double cy,
    required double flicker,
  }) {
    // 锥形：角点为底边中点，向奖杯张开
    final dir = (Offset(cx, cy) - corner);
    final len = dir.distance;
    if (len < 1) return;
    final u = dir / len; // 方向
    final n = Offset(-u.dy, u.dx); // 法向
    final halfBase = 90.0 + 18 * math.sin(t * math.pi * 2 * 1.3);
    final halfApex = 52.0;

    final baseC = corner;
    final apex = Offset(cx, cy);
    final p1 = baseC + n * halfBase;
    final p2 = baseC - n * halfBase;
    final p3 = apex + n * halfApex;
    final p4 = apex - n * halfApex;

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p4.dx, p4.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();

    final shader = LinearGradient(
      begin: cornerAlign,
      end: Alignment.center,
      colors: [
        const Color(0xFFFFF176).withValues(alpha: 0.5 * flicker),
        const Color(0xFFFFF176).withValues(alpha: 0.06 * flicker),
      ],
    ).createShader(Rect.fromPoints(corner, apex));

    canvas.drawPath(
      path,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) => true;
}
