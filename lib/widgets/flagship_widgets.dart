import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'mili_logo.dart';

/// Flagship AMOLED surface-ladder tokens inspired by M3E & high-contrast telemetry UIs.
class FlagshipColors {
  static const Color bgVoid = Color(0xFF06090B);
  static const Color surfaceLow = Color(0xFF0C1217);
  static const Color surfaceMid = Color(0xFF111920);
  static const Color surfaceHigh = Color(0xFF17222B);
  static const Color neon = Color(0xFF00E676);
  static const Color neonSoft = Color(0xFF69F0AE);
  static const Color cyan = Color(0xFF4ED8FF);
  static const Color amber = Color(0xFFFFD24A);
  static const Color rose = Color(0xFFFF5C7A);
  static const Color violet = Color(0xFFB388FF);

  static Color borderSubtle([double alpha = 0.08]) =>
      Colors.white.withValues(alpha: alpha);
}

/// Interactive Bento container with tactile spring-scale press feedback.
class SpringBentoCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;

  const SpringBentoCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.gradient,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 24,
  });

  @override
  State<SpringBentoCard> createState() => _SpringBentoCardState();
}

class _SpringBentoCardState extends State<SpringBentoCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final content = AnimatedScale(
      scale: _pressed ? 0.975 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: Container(
        decoration: BoxDecoration(
          color: widget.gradient == null
              ? (widget.backgroundColor ?? FlagshipColors.surfaceMid)
              : null,
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: widget.borderColor ?? FlagshipColors.borderSubtle(0.08),
            width: 1,
          ),
        ),
        padding: widget.padding,
        child: widget.child,
      ),
    );

    if (widget.onTap == null) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: content,
    );
  }
}

/// Animated radar sweep orb around MiliLogo when a scan is active.
class AnimatedRadarOrb extends StatefulWidget {
  final bool active;
  final double size;

  const AnimatedRadarOrb({
    super.key,
    required this.active,
    this.size = 64,
  });

  @override
  State<AnimatedRadarOrb> createState() => _AnimatedRadarOrbState();
}

class _AnimatedRadarOrbState extends State<AnimatedRadarOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant AnimatedRadarOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            return CustomPaint(
              painter: _RadarOrbPainter(
                progress: _ctrl.value,
                active: widget.active,
              ),
              child: Center(
                child: MiliLogo(
                  size: widget.size * 0.72,
                  showBackplate: true,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RadarOrbPainter extends CustomPainter {
  final double progress;
  final bool active;

  _RadarOrbPainter({required this.progress, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Static outer ring
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = FlagshipColors.neon.withValues(alpha: active ? 0.42 : 0.16),
    );

    if (!active) return;

    // Expanding pulse ring
    final pulseRadius = radius * (0.65 + 0.35 * progress);
    canvas.drawCircle(
      center,
      pulseRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = FlagshipColors.neon.withValues(alpha: (1.0 - progress) * 0.55),
    );

    // Radar sweep arc
    final rect = Rect.fromCircle(center: center, radius: radius - 2);
    final startAngle = progress * math.pi * 2;
    final sweepPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 0.75,
        colors: [
          FlagshipColors.neon.withValues(alpha: 0.0),
          FlagshipColors.neon,
        ],
        transform: GradientRotation(startAngle),
      ).createShader(rect);

    canvas.drawArc(rect, startAngle, math.pi * 0.65, false, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarOrbPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

/// 60-tick radial gauge displaying scan progress, phase, and elapsed time.
class ScanProgressRadialGauge extends StatelessWidget {
  final double fraction;
  final String phaseLabel;
  final String subLabel;
  final bool active;
  final Color accent;
  final double size;

  const ScanProgressRadialGauge({
    super.key,
    required this.fraction,
    required this.phaseLabel,
    required this.subLabel,
    this.active = false,
    this.accent = FlagshipColors.neon,
    this.size = 124,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = fraction.clamp(0.0, 1.0);
    final pct = (clamped * 100).round();

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: clamped),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          builder: (_, animatedFraction, __) {
            return CustomPaint(
              painter: _RadialTickGaugePainter(
                fraction: animatedFraction,
                accent: accent,
                active: active,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$pct%',
                      style: TextStyle(
                        fontSize: size * 0.23,
                        fontWeight: FontWeight.w900,
                        color: accent,
                        height: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      phaseLabel,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: Colors.white70,
                      ),
                    ),
                    if (subLabel.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        subLabel,
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white38,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RadialTickGaugePainter extends CustomPainter {
  final double fraction;
  final Color accent;
  final bool active;

  _RadialTickGaugePainter({
    required this.fraction,
    required this.accent,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const tickCount = 60;
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 2;
    final innerR = outerR - 9;
    final activeTicks = (tickCount * fraction).round();

    for (var i = 0; i < tickCount; i++) {
      final angle = -math.pi / 2 + (i / tickCount) * math.pi * 2;
      final isMajor = i % 5 == 0;
      final lit = i < activeTicks;
      final startR = isMajor ? innerR - 2.5 : innerR;
      final p1 = Offset(
        center.dx + math.cos(angle) * startR,
        center.dy + math.sin(angle) * startR,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * outerR,
        center.dy + math.sin(angle) * outerR,
      );

      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = isMajor ? 2.4 : 1.5
        ..color = lit
            ? accent.withValues(alpha: isMajor ? 1.0 : 0.85)
            : Colors.white.withValues(alpha: isMajor ? 0.16 : 0.08);

      canvas.drawLine(p1, p2, paint);
    }

    // Subtle inner track
    canvas.drawCircle(
      center,
      innerR - 6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = active
            ? accent.withValues(alpha: 0.25)
            : Colors.white.withValues(alpha: 0.06),
    );
  }

  @override
  bool shouldRepaint(covariant _RadialTickGaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.accent != accent ||
      oldDelegate.active != active;
}

/// Live cubic-spline area chart for latency telemetry during scans.
class LiveLatencySplineChart extends StatelessWidget {
  final List<double> samples;
  final Color color;
  final String title;
  final String unit;
  final double height;

  const LiveLatencySplineChart({
    super.key,
    required this.samples,
    this.color = FlagshipColors.cyan,
    required this.title,
    this.unit = 'ms',
    this.height = 86,
  });

  @override
  Widget build(BuildContext context) {
    final valid = samples.where((v) => v > 0).toList();
    final minVal = valid.isEmpty ? 0.0 : valid.reduce(math.min);
    final avgVal = valid.isEmpty
        ? 0.0
        : valid.reduce((a, b) => a + b) / valid.length;

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
              const Spacer(),
              Text(
                valid.isEmpty
                    ? '—'
                    : 'MIN ${minVal.round()}$unit • AVG ${avgVal.round()}$unit',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _SplineChartPainter(samples: valid, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplineChartPainter extends CustomPainter {
  final List<double> samples;
  final Color color;

  _SplineChartPainter({required this.samples, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // Horizontal guide lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (samples.length < 2) {
      // Idle flat baseline
      final midY = size.height * 0.72;
      canvas.drawLine(
        Offset(0, midY),
        Offset(size.width, midY),
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..strokeWidth = 1.5,
      );
      return;
    }

    final maxVal = math.max(100.0, samples.reduce(math.max) * 1.15);
    final minVal = math.max(0.0, samples.reduce(math.min) * 0.75);
    final range = math.max(1.0, maxVal - minVal);
    final stepX = size.width / (samples.length - 1);

    final points = <Offset>[];
    for (var i = 0; i < samples.length; i++) {
      final norm = ((samples[i] - minVal) / range).clamp(0.0, 1.0);
      final x = i * stepX;
      final y = size.height - 8 - norm * (size.height - 16);
      points.add(Offset(x, y));
    }

    final strokePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      strokePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(strokePath)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      strokePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = color,
    );

    // Highlight latest point
    final last = points.last;
    canvas.drawCircle(last, 5.5, Paint()..color = color.withValues(alpha: 0.28));
    canvas.drawCircle(last, 2.8, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SplineChartPainter oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.color != color;
}

/// Quality grade chip (S / A / B / C / F) derived from numeric scan score.
class QualityGradeBadge extends StatelessWidget {
  final double score;
  final bool passed;

  const QualityGradeBadge({
    super.key,
    required this.score,
    required this.passed,
  });

  static String gradeFor(double score, bool passed) {
    if (!passed) return 'F';
    if (score >= 88) return 'S';
    if (score >= 76) return 'A';
    if (score >= 60) return 'B';
    if (score >= 42) return 'C';
    return 'D';
  }

  static Color colorFor(String grade) {
    return switch (grade) {
      'S' => FlagshipColors.neon,
      'A' => FlagshipColors.cyan,
      'B' => FlagshipColors.amber,
      'C' => const Color(0xFFFF9E43),
      _ => FlagshipColors.rose,
    };
  }

  @override
  Widget build(BuildContext context) {
    final g = gradeFor(score, passed);
    final c = colorFor(g);
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Text(
        g,
        style: TextStyle(
          color: c,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// Zero-emoji crisp vector country flag badge rendered via CustomPainter.
class CountryFlagBadge extends StatelessWidget {
  final String countryCode;
  final double width;
  final double height;

  const CountryFlagBadge({
    super.key,
    required this.countryCode,
    this.width = 34,
    this.height = 24,
  });

  @override
  Widget build(BuildContext context) {
    final cc = countryCode.trim().toUpperCase();
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 0.8,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: CustomPaint(
            painter: _VectorFlagPainter(cc),
          ),
        ),
      ),
    );
  }
}

class _VectorFlagPainter extends CustomPainter {
  final String cc;

  _VectorFlagPainter(this.cc);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void hStripes(List<Color> colors) {
      final sh = h / colors.length;
      for (var i = 0; i < colors.length; i++) {
        canvas.drawRect(
          Rect.fromLTWH(0, i * sh, w, sh + 0.5),
          Paint()..color = colors[i],
        );
      }
    }

    void vStripes(List<Color> colors) {
      final sw = w / colors.length;
      for (var i = 0; i < colors.length; i++) {
        canvas.drawRect(
          Rect.fromLTWH(i * sw, 0, sw + 0.5, h),
          Paint()..color = colors[i],
        );
      }
    }

    switch (cc) {
      case 'DE':
        hStripes(const [Color(0xFF141414), Color(0xFFDD0000), Color(0xFFFFCE00)]);
        break;
      case 'NL':
        hStripes(const [Color(0xFFAE1C28), Colors.white, Color(0xFF21468B)]);
        break;
      case 'FR':
        vStripes(const [Color(0xFF0055A4), Colors.white, Color(0xFFEF4135)]);
        break;
      case 'IE':
        vStripes(const [Color(0xFF169B62), Colors.white, Color(0xFFFF883E)]);
        break;
      case 'PL':
        hStripes(const [Colors.white, Color(0xFFDC143C)]);
        break;
      case 'LV':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF9E3039));
        canvas.drawRect(Rect.fromLTWH(0, h * 0.4, w, h * 0.2), Paint()..color = Colors.white);
        break;
      case 'ES':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFAA151B));
        canvas.drawRect(Rect.fromLTWH(0, h * 0.25, w, h * 0.5), Paint()..color = const Color(0xFFF1BF00));
        break;
      case 'FI':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
        final blue = Paint()..color = const Color(0xFF003580);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.36, w, h * 0.28), blue);
        canvas.drawRect(Rect.fromLTWH(w * 0.26, 0, w * 0.2, h), blue);
        break;
      case 'SE':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF006AA7));
        final yellow = Paint()..color = const Color(0xFFFECC00);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.4, w, h * 0.2), yellow);
        canvas.drawRect(Rect.fromLTWH(w * 0.28, 0, w * 0.16, h), yellow);
        break;
      case 'CH':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFD52B1E));
        final white = Paint()..color = Colors.white;
        canvas.drawRect(Rect.fromCenter(center: Offset(w / 2, h / 2), width: w * 0.46, height: h * 0.2), white);
        canvas.drawRect(Rect.fromCenter(center: Offset(w / 2, h / 2), width: w * 0.16, height: h * 0.62), white);
        break;
      case 'JP':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.28, Paint()..color = const Color(0xFFBC002D));
        break;
      case 'TR':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFE30A17));
        canvas.drawCircle(Offset(w * 0.42, h / 2), h * 0.26, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(w * 0.48, h / 2), h * 0.21, Paint()..color = const Color(0xFFE30A17));
        canvas.drawCircle(Offset(w * 0.64, h / 2), h * 0.09, Paint()..color = Colors.white);
        break;
      case 'AE':
        canvas.drawRect(Rect.fromLTWH(w * 0.28, 0, w * 0.72, h / 3), Paint()..color = const Color(0xFF00732F));
        canvas.drawRect(Rect.fromLTWH(w * 0.28, h / 3, w * 0.72, h / 3), Paint()..color = Colors.white);
        canvas.drawRect(Rect.fromLTWH(w * 0.28, h * 2 / 3, w * 0.72, h / 3), Paint()..color = const Color(0xFF141414));
        canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.28, h), Paint()..color = const Color(0xFFFF0000));
        break;
      case 'US':
        for (var i = 0; i < 7; i++) {
          canvas.drawRect(
            Rect.fromLTWH(0, i * (h / 7), w, h / 7 + 0.5),
            Paint()..color = i.isEven ? const Color(0xFFB22234) : Colors.white,
          );
        }
        canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.46, h * 0.54), Paint()..color = const Color(0xFF3C3B6E));
        break;
      case 'CA':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
        final red = Paint()..color = const Color(0xFFFF0000);
        canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.25, h), red);
        canvas.drawRect(Rect.fromLTWH(w * 0.75, 0, w * 0.25, h), red);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.18, red);
        break;
      case 'GB':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF012169));
        final diagW = Paint()
          ..color = Colors.white
          ..strokeWidth = h * 0.18;
        canvas.drawLine(Offset.zero, Offset(w, h), diagW);
        canvas.drawLine(Offset(w, 0), Offset(0, h), diagW);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.36, w, h * 0.28), Paint()..color = Colors.white);
        canvas.drawRect(Rect.fromLTWH(w * 0.4, 0, w * 0.2, h), Paint()..color = Colors.white);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.42, w, h * 0.16), Paint()..color = const Color(0xFFC8102E));
        canvas.drawRect(Rect.fromLTWH(w * 0.44, 0, w * 0.12, h), Paint()..color = const Color(0xFFC8102E));
        break;
      case 'SG':
        hStripes(const [Color(0xFFEF3340), Colors.white]);
        canvas.drawCircle(Offset(w * 0.24, h * 0.25), h * 0.16, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(w * 0.29, h * 0.25), h * 0.13, Paint()..color = const Color(0xFFEF3340));
        break;
      case 'AU':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF00008B));
        canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.46, h * 0.5), Paint()..color = const Color(0xFFC8102E));
        canvas.drawCircle(Offset(w * 0.74, h * 0.34), h * 0.08, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(w * 0.78, h * 0.68), h * 0.09, Paint()..color = Colors.white);
        break;
      case 'BR':
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF009C3B));
        final diamond = Path()
          ..moveTo(w / 2, h * 0.14)
          ..lineTo(w * 0.86, h / 2)
          ..lineTo(w / 2, h * 0.86)
          ..lineTo(w * 0.14, h / 2)
          ..close();
        canvas.drawPath(diamond, Paint()..color = const Color(0xFFFFDF00));
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.18, Paint()..color = const Color(0xFF002776));
        break;
      case 'IN':
        hStripes(const [Color(0xFFFF9933), Colors.white, Color(0xFF138808)]);
        canvas.drawCircle(Offset(w / 2, h / 2), h * 0.13, Paint()..color = const Color(0xFF000080));
        break;
      default:
        // Clean tech badge for CUSTOM / CLEAN / CF / XX
        canvas.drawRect(
          Rect.fromLTWH(0, 0, w, h),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF0F2922), Color(0xFF102030)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(Rect.fromLTWH(0, 0, w, h)),
        );
        final tp = TextPainter(
          text: TextSpan(
            text: cc.length > 3 ? cc.substring(0, 2) : (cc.isEmpty ? 'CF' : cc),
            style: const TextStyle(
              color: FlagshipColors.neon,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset((w - tp.width) / 2, (h - tp.height) / 2),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _VectorFlagPainter oldDelegate) =>
      oldDelegate.cc != cc;
}
