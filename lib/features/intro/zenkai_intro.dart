import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/zenkai_theme.dart';

/// Animated start screen shown on every cold start, above the app. The app
/// (router, home feeds, settings) builds and loads behind it, so the first
/// screen is ready when the intro fades away.
class ZenkaiIntro extends StatefulWidget {
  final VoidCallback onFinished;
  final bool reducedMotion;
  const ZenkaiIntro({super.key, required this.onFinished, this.reducedMotion = false});

  @override
  State<ZenkaiIntro> createState() => _ZenkaiIntroState();
}

class _ZenkaiIntroState extends State<ZenkaiIntro> with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _ambient;
  Timer? _holdTimer;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7000),
    );
    if (widget.reducedMotion) {
      _enter.value = 1;
      _holdTimer = Timer(const Duration(milliseconds: 1100), _beginExit);
    } else {
      _enter.forward();
      _ambient.repeat();
      _holdTimer = Timer(const Duration(milliseconds: 2800), _beginExit);
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _enter.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _beginExit() {
    if (!mounted) return;
    setState(() => _exiting = true);
  }

  double _interval(double t, double start, double end, [Curve curve = Curves.easeOutCubic]) {
    final v = ((t - start) / (end - start)).clamp(0.0, 1.0);
    return curve.transform(v);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;
    final exitDuration = widget.reducedMotion ? const Duration(milliseconds: 280) : const Duration(milliseconds: 560);

    return AbsorbPointer(
      child: AnimatedOpacity(
        opacity: _exiting ? 0 : 1,
        duration: exitDuration,
        curve: Curves.easeInOutCubic,
        onEnd: () {
          if (_exiting) widget.onFinished();
        },
        child: AnimatedScale(
          scale: _exiting ? 1.045 : 1.0,
          duration: exitDuration,
          curve: Curves.easeInOutCubic,
          child: ColoredBox(
            color: ZenkaiColors.bgObsidian,
            child: AnimatedBuilder(
              animation: Listenable.merge([_enter, _ambient]),
              builder: (context, _) {
                final enter = _enter.value;
                final ambient = widget.reducedMotion ? 0.18 : _ambient.value;
                final markIn = _interval(enter, 0.0, 0.55);
                final titleIn = _interval(enter, 0.16, 0.72);
                final taglineIn = _interval(enter, 0.38, 0.88);
                final barIn = _interval(enter, 0.22, 1.0, Curves.easeInOut);
                final markSize = compact ? 84.0 : 112.0;
                final titleSize = compact ? 38.0 : 52.0;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _IntroBackdropPainter(
                        enter: enter,
                        ambient: ambient,
                        reduced: widget.reducedMotion,
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: markSize + 96,
                            height: markSize + 96,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: Size.square(markSize + 96),
                                  painter: _IntroRingPainter(
                                    rotation: ambient * math.pi * 2,
                                    opacity: markIn,
                                  ),
                                ),
                                Opacity(
                                  opacity: markIn,
                                  child: Transform.scale(
                                    scale: 0.72 + 0.28 * markIn,
                                    child: SvgPicture.asset(
                                      'assets/icons/zenkai-mark-color.svg',
                                      width: markSize,
                                      height: markSize,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: compact ? 14 : 20),
                          Opacity(
                            opacity: titleIn,
                            child: Transform.translate(
                              offset: Offset(0, 14 * (1 - titleIn)),
                              child: Text(
                                'ZENKAI',
                                style: TextStyle(
                                  fontFamily: ZText.display,
                                  fontSize: titleSize,
                                  fontWeight: FontWeight.w800,
                                  height: 1.0,
                                  letterSpacing: titleSize * (0.42 - 0.24 * titleIn),
                                  color: ZenkaiColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: compact ? 16 : 20),
                          Opacity(
                            opacity: titleIn,
                            child: Container(
                              width: 46 * titleIn,
                              height: 2,
                              decoration: BoxDecoration(
                                color: ZenkaiColors.accentPrimary,
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: const [BoxShadow(color: Color(0x80E64840), blurRadius: 10, spreadRadius: 1)],
                              ),
                            ),
                          ),
                          SizedBox(height: compact ? 14 : 18),
                          Opacity(
                            opacity: taglineIn,
                            child: Transform.translate(
                              offset: Offset(0, 8 * (1 - taglineIn)),
                              child: const Text(
                                'ANIME, WITHOUT THE CLUTTER',
                                style: TextStyle(
                                  fontFamily: ZText.sans,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 2.9,
                                  color: ZenkaiColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: compact ? 58 : 68),
                        child: Opacity(
                          opacity: barIn,
                          child: SizedBox(
                            width: 148,
                            height: 2,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: ColoredBox(
                                color: const Color(0x1FFFFFFF),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: barIn,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFFE64840), Color(0xFFFF8A7F)],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _IntroRingPainter extends CustomPainter {
  final double rotation;
  final double opacity;
  const _IntroRingPainter({required this.rotation, required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.5 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final accent = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = ZenkaiColors.accentPrimary.withValues(alpha: 0.62 * opacity);
    final soft = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.16 * opacity);

    canvas.drawArc(rect, rotation, 1.15, false, accent);
    canvas.drawArc(rect, rotation + math.pi, 1.15, false, accent);
    canvas.drawArc(rect, -rotation * 0.6 + 0.9, 0.65, false, soft);
    canvas.drawArc(rect, -rotation * 0.6 + 0.9 + math.pi, 0.65, false, soft);

    // Small travelling dot on the ring.
    final dotAngle = rotation * 1.4;
    final dot = Offset(center.dx + radius * math.cos(dotAngle), center.dy + radius * math.sin(dotAngle));
    canvas.drawCircle(dot, 2.2, Paint()..color = ZenkaiColors.accentText.withValues(alpha: 0.9 * opacity));
    canvas.drawCircle(
      dot,
      7,
      Paint()
        ..color = ZenkaiColors.accentPrimary.withValues(alpha: 0.22 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(_IntroRingPainter old) => old.rotation != rotation || old.opacity != opacity;
}

class _IntroBackdropPainter extends CustomPainter {
  final double enter;
  final double ambient;
  final bool reduced;
  const _IntroBackdropPainter({required this.enter, required this.ambient, required this.reduced});

  static double _hash(int i, int salt) {
    final x = math.sin((i + 1) * 12.9898 + salt * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final fade = (enter / 0.35).clamp(0.0, 1.0);
    final center = Offset(size.width * 0.5, size.height * 0.45);
    final shortest = size.shortestSide;

    // Deep base gradient.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF07080A), Color(0xFF040507), Color(0xFF07080A)],
        ).createShader(rect),
    );

    // Breathing red glow behind the mark.
    final pulse = 0.5 + 0.5 * math.sin(ambient * math.pi * 2 * 2);
    final glowRadius = shortest * (0.52 + 0.035 * pulse);
    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            ZenkaiColors.accentPrimary.withValues(alpha: (0.23 + 0.07 * pulse) * fade),
            ZenkaiColors.accentPrimary.withValues(alpha: 0.07 * fade),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: glowRadius)),
    );

    // Secondary cool glow at the lower edge.
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 1.04),
      shortest * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF3B4B7A).withValues(alpha: 0.16 * fade),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset(size.width * 0.5, size.height * 1.04), radius: shortest * 0.55)),
    );

    // Fine drifting particles, mainly red and white sparks.
    if (reduced) return;
    final scale = (shortest / 820).clamp(0.65, 1.6);
    for (var i = 0; i < 34; i++) {
      final h1 = _hash(i, 1);
      final h2 = _hash(i, 2);
      final h3 = _hash(i, 3);
      final h4 = _hash(i, 4);
      final h5 = _hash(i, 5);
      final h6 = _hash(i, 6);
      final speed = 0.045 + 0.085 * h3;
      final phase = h4 * math.pi * 2;
      final progress = (h2 + ambient * 2 * speed) % 1.0;
      final y = size.height * (1.06 - progress * 1.12);
      final drift = math.sin(ambient * math.pi * 2 + phase) * (10 + 26 * h5) * scale;
      final x = size.width * h1 + drift;
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(ambient * math.pi * 2 * (1.2 + h6 * 1.8) + phase));
      final edgeFade = math.min(1.0, math.min(y / (size.height * 0.14), (size.height - y) / (size.height * 0.14)));
      final alpha = (0.10 + 0.42 * h6) * twinkle * fade * edgeFade.clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;
      final radius = (0.8 + 1.9 * h5) * scale;
      final isRed = i % 3 != 0;
      final color = isRed ? ZenkaiColors.accentText : Colors.white;
      if (radius > 1.8) {
        canvas.drawCircle(
          Offset(x, y),
          radius * 3.2,
          Paint()
            ..color = color.withValues(alpha: alpha * 0.35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 2.4),
        );
      }
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = color.withValues(alpha: alpha));
    }
  }

  @override
  bool shouldRepaint(_IntroBackdropPainter old) => old.enter != enter || old.ambient != ambient || old.reduced != reduced;
}
