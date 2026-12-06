import 'dart:math' hide log;

import 'package:material_ui/material_ui.dart';
import 'package:sideris/themes/app_theme.dart';

class Star {
  final double x;
  final double y;
  final double size;
  final double opacity;

  Star({
    required this.x,
    required this.y,
    required this.size,
    required this.opacity,
  });
}

class ShootingStar {
  final double startX;
  final double startY;
  final double length;
  final double angle;
  final double speedMultiplier;
  final double delay;
  double progress = 0.0;

  ShootingStar({
    required this.startX,
    required this.startY,
    required this.length,
    required this.angle,
    this.speedMultiplier = 1.0,
    this.delay = 0.0,
  });

  double get activeProgress {
    if (progress < delay) return 0.0;
    return ((progress - delay) / (1.0 - delay)).clamp(0.0, 1.0);
  }

  bool get hasStarted => progress >= delay;
}

class NightSkyBackground extends StatefulWidget {
  final Widget child;
  const NightSkyBackground({super.key, required this.child});

  @override
  State<NightSkyBackground> createState() => _NightSkyBackgroundState();
}

class _NightSkyBackgroundState extends State<NightSkyBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final List<ShootingStar> _shootingStars = [];
  final List<Star> _stars = [];
  final Random _random = Random();

  final ValueNotifier<double> _scrollOffset = ValueNotifier(0.0);

  late final Listenable _repaintListenable;

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < 150; i++) {
      _stars.add(
        Star(
          x: _random.nextDouble(),
          y: _random.nextDouble(),
          size: _random.nextDouble() * 2.0 + 0.8,
          opacity: _random.nextDouble() * 0.7 + 0.3,
        ),
      );
    }

    _animationController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..addListener(_updateShootingStars)
          ..repeat();

    _repaintListenable = Listenable.merge([
      _animationController,
      _scrollOffset,
    ]);
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  void _updateShootingStars() {
    if (_shootingStars.length < 5 && _random.nextDouble() < 0.02) {
      _shootingStars.add(
        ShootingStar(
          startX: _random.nextDouble(),
          startY: -0.12,
          length: 100 + _random.nextDouble() * 100,
          angle: pi / 2 - _random.nextDouble() * 0.35,
          speedMultiplier: 0.8 + _random.nextDouble() * 0.5,
          delay: _random.nextDouble() * 0.35,
        ),
      );
    }

    _shootingStars.removeWhere((star) {
      star.progress += 0.01 * star.speedMultiplier;
      return star.progress >= 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentGeometry.topCenter,
          end: AlignmentGeometry.bottomCenter,
          colors: [
            colors.backgroundTop,
            colors.backgroundMid,
            colors.backgroundBottom,
          ],
        ),
      ),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollUpdateNotification &&
              notification.metrics.axis == Axis.vertical) {
            _scrollOffset.value = notification.metrics.pixels;
          }
          return false;
        },
        child: Stack(
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: StarPainter(
                  repaint: _repaintListenable,
                  stars: _stars,
                  scrollOffset: _scrollOffset,
                  shootingStars: _shootingStars,
                  color: colors.star,
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}

class StarPainter extends CustomPainter {
  final List<Star> stars;
  final Color color;
  final ValueNotifier<double> scrollOffset;
  final List<ShootingStar> shootingStars;

  StarPainter({
    required this.stars,
    required this.scrollOffset,
    required this.shootingStars,
    required this.color,
    required Listenable repaint,
  }) : super(repaint: repaint);

  double edgeFade(double y, double height) {
    if (height <= 0) return 1.0;

    final normY = y / height;
    if (normY < 0.1) return (normY / 0.1).clamp(0.0, 1.0);
    if (normY > 0.9) return ((1.0 - normY) / 0.1).clamp(0.0, 1.0);
    return 1.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;

    for (var star in stars) {
      final double rawY = star.y * size.height - (scrollOffset.value * 0.2);
      double starY = rawY % size.height;
      if (starY < 0) {
        starY += size.height;
      }

      final double pixelX = star.x * size.width;

      paint.color = color.withValues(
        alpha: star.opacity * edgeFade(starY, size.height),
      );
      canvas.drawCircle(Offset(pixelX, starY), star.size, paint);
    }

    for (var shootingStar in shootingStars) {
      if (!shootingStar.hasStarted) continue;

      final s = shootingStar;
      final p = s.activeProgress;

      final headX =
          s.startX * size.width +
          cos(s.angle) * (max(size.width, size.height) * s.progress * 1.35);
      final headY =
          s.startY * size.height +
          sin(s.angle) * (max(size.width, size.height) * s.progress * 1.35);
      final head = Offset(headX, headY);

      double currentTailLength = s.length;
      if (p < 0.2) {
        currentTailLength = s.length * (p / 0.2);
      } else if (p > 0.8) {
        currentTailLength = s.length * ((1.0 - p) / 0.2);
      }
      final tail = Offset(
        head.dx - cos(s.angle) * currentTailLength,
        head.dy - sin(s.angle) * currentTailLength,
      );

      final streakPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            color.withValues(
              alpha: (1.0 - s.progress) * edgeFade(headY, size.height),
            ),
          ],
        ).createShader(Rect.fromPoints(head, tail))
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(head, tail, streakPaint);
    }
  }

  @override
  bool shouldRepaint(covariant StarPainter oldDelegate) => true;
}
