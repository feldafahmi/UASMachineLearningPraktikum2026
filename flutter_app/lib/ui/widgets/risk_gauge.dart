import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme.dart';

/// Semicircular risk gauge: a green→amber→red track, an animated needle at the
/// probability, a tick at the decision threshold, and the score + label in the
/// center. Presentation only.
class RiskGauge extends StatelessWidget {
  final double probability;
  final double threshold;
  final String label;
  final Color color;

  const RiskGauge({
    super.key,
    required this.probability,
    required this.threshold,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = math.min(constraints.maxWidth, 320.0);
        final h = w * 0.62;
        return SizedBox(
          width: w,
          height: h,
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            tween: Tween(begin: 0, end: probability.clamp(0.0, 1.0)),
            builder: (context, value, _) {
              return Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  CustomPaint(
                    size: Size(w, h),
                    painter: _GaugePainter(
                      value: value,
                      threshold: threshold,
                      trackColor: theme.colorScheme.surfaceContainerHighest,
                      needleColor: theme.colorScheme.onSurface,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: h * 0.04),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${(value * 100).toStringAsFixed(1)}%',
                            style: theme.textTheme.displaySmall?.copyWith(
                                color: color, fontWeight: FontWeight.w800)),
                        Text(label,
                            style: theme.textTheme.titleSmall?.copyWith(
                                color: color, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value;
  final double threshold;
  final Color trackColor;
  final Color needleColor;

  _GaugePainter({
    required this.value,
    required this.threshold,
    required this.trackColor,
    required this.needleColor,
  });

  static const _start = math.pi; // left
  static const _sweep = math.pi; // to right, over the top

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.085;
    final center = Offset(size.width / 2, size.height - stroke);
    final radius = size.width / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, _start, _sweep, false, track);

    // Colored risk zones (green / amber / red).
    void zone(double from, double to, Color c) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = c;
      canvas.drawArc(rect, _start + from * _sweep, (to - from) * _sweep, false, p);
    }

    zone(0.0, 0.5, riskSafe);
    zone(0.5, 0.8, riskWarn);
    zone(0.8, 1.0, riskDanger);

    // Threshold tick.
    final tAngle = _start + threshold.clamp(0.0, 1.0) * _sweep;
    final tickInner = radius - stroke * 0.75;
    final tickOuter = radius + stroke * 0.75;
    final tick = Paint()
      ..color = needleColor.withValues(alpha: 0.8)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center + Offset(math.cos(tAngle) * tickInner, math.sin(tAngle) * tickInner),
      center + Offset(math.cos(tAngle) * tickOuter, math.sin(tAngle) * tickOuter),
      tick,
    );

    // Needle.
    final nAngle = _start + value.clamp(0.0, 1.0) * _sweep;
    final needle = Paint()
      ..color = needleColor
      ..strokeWidth = stroke * 0.28
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center,
      center + Offset(math.cos(nAngle) * (radius - stroke), math.sin(nAngle) * (radius - stroke)),
      needle,
    );
    canvas.drawCircle(center, stroke * 0.42, Paint()..color = needleColor);
    canvas.drawCircle(center, stroke * 0.18,
        Paint()..color = trackColor);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.value != value || old.threshold != threshold;
}
