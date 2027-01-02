import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// الهوية البصرية القصصية المعزولة 100% لركن «براعم السكينة»:
/// - ثيم Flutter مستقل تماماً (`KidsTheme.themeData`) يمنع تسرّب ألوان الوضع الليلي للكبار.
/// - خلفية سماء متحركة بهدوء (غيوم تطفو ونجوم تتلألأ) تتوقف تلقائياً عند مغادرة الشاشة.
/// - أزرار ثلاثية الأبعاد بانضغاط حقيقي وارتداد مرن + احتفال نجوم (`KidsConfettiOverlay`).
class KidsTheme {
  KidsTheme._();

  static const Color daySkyTop = Color(0xFF1BB3D8);
  static const Color daySkyMid = Color(0xFF6DD5ED);
  static const Color daySkyBottom = Color(0xFFD9F7F2);
  static const Color dayHillBack = Color(0xFF66BB6A);
  static const Color dayHillFront = Color(0xFF34A853);

  static const Color nightSkyTop = Color(0xFF09152B);
  static const Color nightSkyMid = Color(0xFF13274A);
  static const Color nightSkyBottom = Color(0xFF1B3A4B);
  static const Color nightHillBack = Color(0xFF0F3D2E);
  static const Color nightHillFront = Color(0xFF09281E);

  static Color textPrimary(bool isNight) =>
      isNight ? const Color(0xFFF6FAF8) : const Color(0xFF123026);

  static Color cardSurface(bool isNight) =>
      isNight ? const Color(0xFF13233A) : Colors.white;

  /// ثيم مستقل تماماً لركن الأطفال يعزله 100% عن ثيم التطبيق الأساسي للكبار.
  static ThemeData themeData(bool isNight) {
    final brightness = isNight ? Brightness.dark : Brightness.light;
    final cs = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0EA5E9),
      brightness: brightness,
      primary: isNight ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
      secondary: isNight ? const Color(0xFFFBBF24) : const Color(0xFF059669),
      surface: isNight ? const Color(0xFF13233A) : const Color(0xFFFFFFFF),
      secondaryContainer:
          isNight ? const Color(0xFF1E3A5F) : const Color(0xFFFFFFFF),
      onSecondaryContainer:
          isNight ? const Color(0xFFFDE68A) : const Color(0xFF0F3D3E),
      surfaceContainerHighest:
          isNight ? const Color(0xFF1B2E4B) : const Color(0xFFE0F2FE),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: cs,
      scaffoldBackgroundColor: isNight ? nightSkyTop : daySkyTop,
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: isNight
              ? const Color(0xFF1E3A5F)
              : Colors.white.withValues(alpha: 0.92),
          foregroundColor:
              isNight ? const Color(0xFFFDE68A) : const Color(0xFF0F3D3E),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isNight ? const Color(0xFF1B2E4B) : Colors.white,
        selectedColor:
            isNight ? const Color(0xFF0EA5E9) : const Color(0xFF0284C7),
        disabledColor: isNight
            ? const Color(0xFF162238)
            : const Color(0xFFF1F5F9),
        labelStyle: TextStyle(
          color: isNight ? const Color(0xFFF1F5F9) : const Color(0xFF0F3D3E),
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
        checkmarkColor: Colors.white,
        side: BorderSide(
          color: isNight
              ? const Color(0xFF38BDF8).withValues(alpha: 0.35)
              : const Color(0xFF0284C7).withValues(alpha: 0.28),
          width: 1.3,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isNight ? const Color(0xFF13233A) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isNight ? const Color(0xFF1E3A5F) : const Color(0xFF0F5132),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

/// خلفية السماء والغيوم المتحركة والنجوم المتلألئة والتلال الخضراء،
/// وتُغلّف تلقائياً محتواها بـ [KidsTheme.themeData] لعزل 100% عن ثيم الكبار!
class KidsSkyBackground extends StatefulWidget {
  final bool isNight;
  final Widget child;

  const KidsSkyBackground({
    super.key,
    required this.isNight,
    required this.child,
  });

  @override
  State<KidsSkyBackground> createState() => _KidsSkyBackgroundState();
}

class _KidsSkyBackgroundState extends State<KidsSkyBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _skyController;

  @override
  void initState() {
    super.initState();
    _skyController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 28),
    )..repeat();
  }

  @override
  void dispose() {
    _skyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: KidsTheme.themeData(widget.isNight),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _skyController,
                builder: (_, _) => CustomPaint(
                  painter: _KidsSkyPainter(
                    isNight: widget.isNight,
                    phase: _skyController.value,
                  ),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _KidsSkyPainter extends CustomPainter {
  final bool isNight;
  final double phase;

  const _KidsSkyPainter({required this.isNight, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isNight
            ? const [
                KidsTheme.nightSkyTop,
                KidsTheme.nightSkyMid,
                KidsTheme.nightSkyBottom,
              ]
            : const [
                KidsTheme.daySkyTop,
                KidsTheme.daySkyMid,
                KidsTheme.daySkyBottom,
              ],
      ).createShader(Offset.zero & size);

    canvas.drawRect(Offset.zero & size, skyPaint);

    // Softly twinkling stars
    const starCoords = [
      Offset(0.12, 0.08),
      Offset(0.28, 0.05),
      Offset(0.74, 0.07),
      Offset(0.88, 0.13),
      Offset(0.54, 0.04),
      Offset(0.19, 0.17),
      Offset(0.81, 0.22),
      Offset(0.42, 0.12),
    ];
    for (var i = 0; i < starCoords.length; i++) {
      final twinkle = 0.45 +
          0.55 * (0.5 + 0.5 * math.sin((phase * 4 * math.pi) + i * 1.15));
      final starPaint = Paint()
        ..color = (isNight ? const Color(0xFFFDE047) : Colors.white)
            .withValues(alpha: (isNight ? 0.85 : 0.62) * twinkle);
      final p = Offset(
        starCoords[i].dx * size.width,
        starCoords[i].dy * size.height,
      );
      final r = (i.isEven ? 3.2 : 2.1) * (0.85 + 0.25 * twinkle);
      canvas.drawCircle(p, r, starPaint);
    }

    // Gently drifting clouds kept cleanly BELOW the top header bar (top >= 96dp)
    // so they NEVER obscure screen titles!
    final cloudPaint = Paint()
      ..color = isNight
          ? Colors.white.withValues(alpha: 0.06)
          : Colors.white.withValues(alpha: 0.56);

    double wrapX(double baseFrac, double speed) {
      final f = (baseFrac + phase * speed) % 1.28 - 0.14;
      return f * size.width;
    }

    final minCloudY = math.max(108.0, size.height * 0.22);
    _drawCloud(canvas, Offset(wrapX(0.16, 1.0), minCloudY), 28, cloudPaint);
    _drawCloud(canvas, Offset(wrapX(0.78, 0.7), minCloudY + 42), 24, cloudPaint);
    _drawCloud(canvas, Offset(wrapX(0.48, 0.5), minCloudY + 86), 20, cloudPaint);

    // Back green hill
    final backHill = Path()
      ..moveTo(0, size.height * 0.84)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.77,
        size.width * 0.60,
        size.height * 0.83,
      )
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.87,
        size.width,
        size.height * 0.80,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      backHill,
      Paint()..color = isNight ? KidsTheme.nightHillBack : KidsTheme.dayHillBack,
    );

    // Front green hill
    final frontHill = Path()
      ..moveTo(0, size.height * 0.90)
      ..quadraticBezierTo(
        size.width * 0.36,
        size.height * 0.84,
        size.width * 0.72,
        size.height * 0.91,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.94,
        size.width,
        size.height * 0.89,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      frontHill,
      Paint()..color = isNight ? KidsTheme.nightHillFront : KidsTheme.dayHillFront,
    );
  }

  void _drawCloud(Canvas canvas, Offset center, double scale, Paint paint) {
    canvas.drawOval(
      Rect.fromCenter(center: center, width: scale * 2.4, height: scale * 0.92),
      paint,
    );
    canvas.drawCircle(
      center.translate(-scale * 0.55, -scale * 0.14),
      scale * 0.46,
      paint,
    );
    canvas.drawCircle(
      center.translate(scale * 0.35, -scale * 0.26),
      scale * 0.60,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _KidsSkyPainter oldDelegate) =>
      oldDelegate.isNight != isNight || oldDelegate.phase != phase;
}

/// الشخصية المرافِقة: هلال مبتسم لطيف متوهّج بهالة ناعمة (خالية من القرص الرمادي في الوضع الليلي)
/// مع دعم وضع النوم (`sleeping`) ووضع الفرح والتشجيع (`celebrating`).
class KidsCrescentMascot extends StatefulWidget {
  final double size;
  final bool sleeping;
  final bool celebrating;

  const KidsCrescentMascot({
    super.key,
    this.size = 76,
    this.sleeping = false,
    this.celebrating = false,
  });

  @override
  State<KidsCrescentMascot> createState() => _KidsCrescentMascotState();
}

class _KidsCrescentMascotState extends State<KidsCrescentMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.celebrating ? 750 : 2400),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant KidsCrescentMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.celebrating != widget.celebrating) {
      _controller.duration =
          Duration(milliseconds: widget.celebrating ? 750 : 2400);
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final wave = math.sin(_controller.value * math.pi * 2);
        final angle = (widget.sleeping
                ? 0.04
                : widget.celebrating
                    ? 0.16
                    : 0.09) *
            wave;
        final dy = widget.celebrating ? -5.0 * wave.abs() : 0.0;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.rotate(
            angle: angle,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: _CrescentMascotPainter(
                  sleeping: widget.sleeping,
                  celebrating: widget.celebrating,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CrescentMascotPainter extends CustomPainter {
  final bool sleeping;
  final bool celebrating;

  const _CrescentMascotPainter({
    required this.sleeping,
    required this.celebrating,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.5, size.height * 0.54);
    final r = size.width * 0.39;

    // Pure radial luminous glow (NEVER a muddy solid disc in night mode!)
    final glowRect = Rect.fromCircle(center: c, radius: r * 1.32);
    canvas.drawCircle(
      c,
      r * 1.32,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFDE047).withValues(alpha: 0.30),
            const Color(0xFFFDE047).withValues(alpha: 0.08),
            const Color(0xFFFDE047).withValues(alpha: 0.0),
          ],
          stops: const [0.25, 0.70, 1.0],
        ).createShader(glowRect),
    );

    // Clean crescent shape via PathOperation.difference
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final cutout = Path()
      ..addOval(
        Rect.fromCircle(
          center: c.translate(-r * 0.42, -r * 0.14),
          radius: r * 0.78,
        ),
      );
    final crescent = Path.combine(PathOperation.difference, outer, cutout);

    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFFFEF08A), Color(0xFFF59E0B)],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawPath(crescent, bodyPaint);

    // Subtle crisp bright rim
    canvas.drawPath(
      crescent,
      Paint()
        ..color = const Color(0xFFFFFBEB).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.018,
    );

    final faceCenter = c.translate(r * 0.28, r * 0.12);
    final ink = Paint()
      ..color = const Color(0xFF451A03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.032
      ..strokeCap = StrokeCap.round;

    if (sleeping) {
      canvas.drawArc(
        Rect.fromCenter(
          center: faceCenter.translate(0, -r * 0.12),
          width: r * 0.26,
          height: r * 0.16,
        ),
        0,
        math.pi,
        false,
        ink,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: faceCenter.translate(0, r * 0.12),
          width: r * 0.22,
          height: r * 0.14,
        ),
        0.15,
        math.pi - 0.3,
        false,
        ink,
      );
      final hatPath = Path()
        ..moveTo(c.dx - r * 0.10, c.dy - r * 0.85)
        ..quadraticBezierTo(
          c.dx + r * 0.55,
          c.dy - r * 1.15,
          c.dx + r * 0.80,
          c.dy - r * 0.45,
        )
        ..lineTo(c.dx + r * 0.28, c.dy - r * 0.55)
        ..close();
      canvas.drawPath(hatPath, Paint()..color = const Color(0xFF38BDF8));
      canvas.drawCircle(
        Offset(c.dx + r * 0.82, c.dy - r * 0.42),
        r * 0.15,
        Paint()..color = Colors.white,
      );
    } else {
      if (celebrating) {
        // Joyful smiling happy eye arc
        canvas.drawArc(
          Rect.fromCenter(
            center: faceCenter.translate(0, -r * 0.12),
            width: r * 0.26,
            height: r * 0.18,
          ),
          math.pi,
          math.pi,
          false,
          ink,
        );
      } else {
        canvas.drawCircle(
          faceCenter.translate(0, -r * 0.12),
          size.width * 0.04,
          Paint()..color = const Color(0xFF451A03),
        );
        canvas.drawCircle(
          faceCenter.translate(size.width * 0.012, -r * 0.14),
          size.width * 0.015,
          Paint()..color = Colors.white,
        );
      }
      canvas.drawCircle(
        faceCenter.translate(r * 0.14, r * 0.04),
        size.width * 0.045,
        Paint()..color = const Color(0xFFF43F5E).withValues(alpha: 0.38),
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: faceCenter.translate(-r * 0.04, r * 0.10),
          width: r * 0.32,
          height: r * (celebrating ? 0.26 : 0.20),
        ),
        0.12,
        math.pi - 0.24,
        false,
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CrescentMascotPainter oldDelegate) =>
      oldDelegate.sleeping != sleeping || oldDelegate.celebrating != celebrating;
}

/// المصحف المفتوح بتوهّج ونجوم ذهبية — منضبط شرعياً بالكامل (بدون عيون أو فم).
class KidsMushafIllustration extends StatelessWidget {
  final double size;

  const KidsMushafIllustration({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/kids/art/home_mushaf.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}

/// زر بطاقة ثلاثي الأبعاد ضخم بانضغاط حقيقي (`translateY` + تقليص الحافة + ارتداد `elasticOut`).
class Kids3DMenuCard extends StatefulWidget {
  final String title;
  final String? badgeText;
  final Color topColor;
  final Color bottomColor;
  final Color ledgeColor;
  final Widget graphic;
  final VoidCallback onTap;

  const Kids3DMenuCard({
    super.key,
    required this.title,
    this.badgeText,
    required this.topColor,
    required this.bottomColor,
    required this.ledgeColor,
    required this.graphic,
    required this.onTap,
  });

  @override
  State<Kids3DMenuCard> createState() => _Kids3DMenuCardState();
}

class _Kids3DMenuCardState extends State<Kids3DMenuCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: Duration(milliseconds: _pressed ? 80 : 320),
        curve: _pressed ? Curves.easeOut : Curves.elasticOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          margin: EdgeInsets.only(top: _pressed ? 4 : 0),
          padding: EdgeInsets.only(bottom: _pressed ? 2 : 6),
          decoration: BoxDecoration(
            color: widget.ledgeColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: widget.ledgeColor.withValues(alpha: _pressed ? 0.18 : 0.36),
                blurRadius: _pressed ? 5 : 12,
                offset: Offset(0, _pressed ? 2 : 6),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [widget.topColor, widget.bottomColor],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.38),
                width: 1.6,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.badgeText != null)
                  Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        widget.badgeText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                Expanded(child: Center(child: widget.graphic)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      shadows: [
                        Shadow(
                          color: Color(0x45000000),
                          offset: Offset(0, 1.5),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// غلاف ارتداد مرن (`Bounce`) لأي زر أو بطاقة لعب في الشاشات الفرعية.
class KidsBouncyTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const KidsBouncyTap({super.key, required this.child, required this.onTap});

  @override
  State<KidsBouncyTap> createState() => _KidsBouncyTapState();
}

class _KidsBouncyTapState extends State<KidsBouncyTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _down = false);
              HapticFeedback.selectionClick();
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: Duration(milliseconds: _down ? 75 : 300),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}

/// احتفال نجوم وجسيمات ملونة خفيف الوزن (`CustomPainter`، 0 KB أصول)
/// يعمل عبر `Overlay.of(context, rootOverlay: true)` ليظهر دائماً فوق كل الشاشات والنوافذ.
class KidsConfettiOverlay {
  KidsConfettiOverlay._();

  static void show(BuildContext context, {String? praiseMessage}) {
    HapticFeedback.mediumImpact();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: IgnorePointer(
          child: _KidsConfettiBurst(
            praiseMessage: praiseMessage,
            onDone: () {
              if (entry.mounted) entry.remove();
            },
          ),
        ),
      ),
    );
    overlay.insert(entry);
  }
}

class _KidsConfettiBurst extends StatefulWidget {
  final String? praiseMessage;
  final VoidCallback onDone;

  const _KidsConfettiBurst({
    this.praiseMessage,
    required this.onDone,
  });

  @override
  State<_KidsConfettiBurst> createState() => _KidsConfettiBurstState();
}

class _KidsConfettiBurstState extends State<_KidsConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_StarParticle> _particles;

  @override
  void initState() {
    super.initState();
    final rng = math.Random();
    const colors = [
      Color(0xFFFDE047),
      Color(0xFFF97316),
      Color(0xFF10B981),
      Color(0xFF38BDF8),
      Color(0xFFEC4899),
      Color(0xFFA855F7),
    ];
    _particles = List.generate(34, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.45;
      final speed = 170 + rng.nextDouble() * 280;
      return _StarParticle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 75,
        size: 8 + rng.nextDouble() * 9,
        spin: (rng.nextDouble() - 0.5) * 9,
        color: colors[i % colors.length],
        isStar: i % 2 == 0,
      );
    });
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onDone();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          final t = _ctrl.value;
          final bannerOpacity = t < 0.15
              ? (t / 0.15)
              : t > 0.78
                  ? ((1.0 - t) / 0.22).clamp(0.0, 1.0)
                  : 1.0;

          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ConfettiPainter(particles: _particles, progress: t),
                ),
              ),
              if (widget.praiseMessage != null &&
                  widget.praiseMessage!.isNotEmpty)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 68,
                  left: 24,
                  right: 24,
                  child: Opacity(
                    opacity: bannerOpacity,
                    child: Transform.scale(
                      scale: 0.85 + 0.15 * Curves.elasticOut.transform(math.min(1.0, t * 2.2)),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: const Color(0xFFFEF08A),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Text(
                            widget.praiseMessage!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              decoration: TextDecoration.none,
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
    );
  }
}

class _StarParticle {
  final double vx;
  final double vy;
  final double size;
  final double spin;
  final Color color;
  final bool isStar;

  const _StarParticle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.spin,
    required this.color,
    required this.isStar,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_StarParticle> particles;
  final double progress;

  const _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * 0.5, size.height * 0.42);
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    const gravity = 460.0;

    for (final p in particles) {
      final dx = origin.dx + p.vx * progress;
      final dy = origin.dy + p.vy * progress + 0.5 * gravity * progress * progress;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.spin * progress);
      if (p.isStar) {
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final r = i.isEven ? p.size : p.size * 0.45;
          final x = math.cos(a) * r;
          final y = math.sin(a) * r;
          if (i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
