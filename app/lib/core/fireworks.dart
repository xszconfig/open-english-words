import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 全屏庆典动画（答对每题时播放，循环直到点击结束）：
///
/// 时间线：
/// ① 开场一次：顶部彩色纸片球打开，彩色纸带从中喷出、飘落到地面；
/// ② 纸带落地后：地面随机位置持续发射 2~3 枚礼花（带上升轨迹），
///    升空后爆炸成圆圆的彩色烟花——循环播放直到用户点击屏幕。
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
  final List<_Piece> _pieces = [];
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
    final groundY = h - 82;

    setState(() {
      _tick++;
      // ① 彩纸球开场（只放一次）
      if (_tick == 1) {
        final cx = w / 2;
        final cy = h * 0.18;
        for (var i = 0; i < 48; i++) {
          _pieces.add(_Piece.ribbon(cx, cy, _rand));
        }
      }
      // ② 纸带落地后，地面持续发射 2~3 枚礼花
      if (_tick >= 46 && _tick % 58 == 0) {
        final n = 2 + _rand.nextInt(2);
        for (var i = 0; i < n; i++) {
          _pieces.add(_Piece.rocket(w, h, _rand));
        }
      }

      const dt = 0.033;
      for (final p in _pieces) {
        switch (p.kind) {
          case _Kind.ribbon:
            p.vy += 600 * dt;
            p.y += p.vy * dt;
            if (!p.settled) {
              p.x = p.baseX +
                  math.sin(_tick * 0.033 * p.swayFreq + p.swayPhase) *
                      p.swayAmp;
            }
            if (p.y >= groundY) {
              p.y = groundY;
              p.vy = 0;
              p.settled = true;
              p.spinDir = 0;
            }
            p.rot += (p.settled ? 0 : p.spinDir) * dt;
          case _Kind.rocket:
            p.y -= p.speed * dt;
            p.x += math.sin(_tick * 0.09 + p.swayPhase) * 0.8;
            // 上升尾迹
            if (_tick % 2 == 0) {
              _pieces.add(_Piece.trail(p.x, p.y + 14, p.color));
            }
            if (p.y <= p.targetY) {
              p.dead = true;
              _explode(p.x, p.y, _rand);
            }
          case _Kind.spark:
            p.vy += 110 * dt;
            p.x += p.vx * dt;
            p.y += p.vy * dt;
            p.life -= p.decay * dt;
            if (p.life <= 0) p.dead = true;
        }
      }
      _pieces.removeWhere((p) => p.dead || p.y > h + 60 || p.x < -80 || p.x > w + 80);
      if (_pieces.length > 620) {
        _pieces.removeRange(0, _pieces.length - 620);
      }
    });
  }

  /// 圆圆的彩色烟花爆炸
  void _explode(double x, double y, math.Random r) {
    final color = _palette[r.nextInt(_palette.length)];
    final count = 32 + r.nextInt(16);
    for (var i = 0; i < count; i++) {
      final angle = i / count * math.pi * 2 + (r.nextDouble() - 0.5) * 0.25;
      final speed = 95 + r.nextDouble() * 130;
      _pieces.add(_Piece.spark(
        x: x,
        y: y,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        color: i.isEven
            ? color
            : _palette[r.nextInt(_palette.length)],
        r: r,
      ));
    }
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
            painter: _CelebrationPainter(
              pieces: List.of(_pieces),
              ballProgress: (_tick / 46.0).clamp(0.0, 1.0),
            ),
            child: const SizedBox.expand(),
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

enum _Kind { ribbon, rocket, spark }

class _Piece {
  _Piece._({
    required this.kind,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rot,
    required this.size,
    required this.color,
    this.baseX = 0,
    this.swayAmp = 0,
    this.swayFreq = 0,
    this.swayPhase = 0,
    this.spinDir = 0,
    this.speed = 0,
    this.targetY = 0,
    this.life = 1,
    this.decay = 0,
  });

  final _Kind kind;
  double x, y, vx, vy, rot;
  double size;
  final Color color;
  final double baseX;
  final double swayAmp;
  final double swayFreq;
  final double swayPhase;
  double spinDir;
  final double speed;
  final double targetY;
  double life;
  final double decay;
  bool settled = false;
  bool dead = false;

  /// 彩纸球里喷出的彩带
  factory _Piece.ribbon(double cx, double cy, math.Random r) {
    final angle = -math.pi / 2 + (r.nextDouble() - 0.5) * 1.5;
    final speed = 70 + r.nextDouble() * 230;
    return _Piece._(
      kind: _Kind.ribbon,
      x: cx,
      y: cy,
      vx: math.cos(angle) * speed,
      vy: math.sin(angle) * speed,
      rot: r.nextDouble() * math.pi * 2,
      spinDir: (r.nextDouble() - 0.5) * 9,
      size: 5 + r.nextDouble() * 6,
      color: _FireworksOverlayState
          ._palette[r.nextInt(_FireworksOverlayState._palette.length)],
      baseX: cx,
      swayAmp: 14 + r.nextDouble() * 34,
      swayFreq: 1.4 + r.nextDouble() * 2.0,
      swayPhase: r.nextDouble() * math.pi * 2,
    );
  }

  /// 地面发射的礼花（上升后爆炸）
  factory _Piece.rocket(double w, double h, math.Random r) {
    final x = w * (0.14 + r.nextDouble() * 0.72);
    return _Piece._(
      kind: _Kind.rocket,
      x: x,
      y: h - 70,
      vx: 0,
      vy: 0,
      rot: 0,
      size: 4.5,
      color: const Color(0xFFFFF59D),
      speed: 430 + r.nextDouble() * 160,
      targetY: h * (0.18 + r.nextDouble() * 0.26),
      swayPhase: r.nextDouble() * math.pi * 2,
    );
  }

  /// 上升尾迹
  factory _Piece.trail(double x, double y, Color color) => _Piece._(
        kind: _Kind.spark,
        x: x,
        y: y,
        vx: 0,
        vy: 0,
        rot: 0,
        size: 2.4,
        color: color,
        life: 0.4,
        decay: 1.5,
      );

  /// 爆炸烟花粒子
  factory _Piece.spark({
    required double x,
    required double y,
    required double vx,
    required double vy,
    required Color color,
    required math.Random r,
  }) =>
      _Piece._(
        kind: _Kind.spark,
        x: x,
        y: y,
        vx: vx,
        vy: vy,
        rot: 0,
        size: 2 + r.nextDouble() * 2.6,
        color: color,
        life: 1,
        decay: 1.1 + r.nextDouble() * 0.6,
      );
}

class _CelebrationPainter extends CustomPainter {
  _CelebrationPainter({required this.pieces, required this.ballProgress});

  final List<_Piece> pieces;
  final double ballProgress; // 0=未开，1=开完

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x55000000),
    );
    final paint = Paint();

    // 彩纸球（开场一次，打开后消失）
    if (ballProgress < 1.0) {
      final cx = size.width / 2;
      final cy = size.height * 0.18;
      final r = 26 * (1 + ballProgress * 0.9);
      final alpha = (1 - ballProgress * ballProgress).clamp(0.0, 1.0);
      final ballColors = [
        const Color(0xFFFF5252), const Color(0xFFFFD740),
        const Color(0xFF69F0AE), const Color(0xFF40C4FF),
        const Color(0xFFE040FB), const Color(0xFFFF8A65),
      ];
      for (var i = 0; i < 6; i++) {
        final start = i * math.pi / 3 + ballProgress * 2.4;
        paint.color =
            ballColors[i].withValues(alpha: alpha * 0.95);
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, cy), radius: r),
          start,
          math.pi / 3 + 0.04,
          true,
          paint,
        );
      }
    }

    for (final p in pieces) {
      switch (p.kind) {
        case _Kind.ribbon:
          paint.color = p.color.withValues(alpha: 0.95);
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rot);
          final flip = math.cos(p.rot).abs();
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * (0.4 + 0.6 * flip),
                height: p.size * 2.4,
              ),
              Radius.circular(p.size * 0.2),
            ),
            paint,
          );
          canvas.restore();
        case _Kind.rocket:
          // 弹头
          paint.color = p.color;
          canvas.drawCircle(Offset(p.x, p.y), p.size, paint);
          // 尾焰
          paint.color = const Color(0xFFFF7043).withValues(alpha: 0.85);
          canvas.drawCircle(Offset(p.x, p.y + p.size + 4), p.size * 0.75, paint);
        case _Kind.spark:
          paint.color = p.color.withValues(alpha: p.life.clamp(0.0, 1.0));
          canvas.drawCircle(Offset(p.x, p.y), p.size, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationPainter oldDelegate) => true;
}
