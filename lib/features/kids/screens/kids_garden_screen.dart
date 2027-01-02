import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// شاشة «حديقة الحسنات» التفاعلية الحيّة:
/// - أزهار موزّعة توزيعاً طبيعياً بأحجام متفاوتة تتمايل برفق.
/// - فراشة ملونة تحلّق بهدوء فوق التلال.
/// - فوانيس إسلامية أنيقة معلّقة على حبل زينة مقوّس (لا خطوط عمودية جامدة).
/// - لمس أي زهرة أو فانوس يُصدر نقرة خشبية دافئة وينثر نجوماً متلألئة في مكان اللمس!
class KidsGardenScreen extends StatefulWidget {
  final KidsController controller;
  final bool embedded;

  const KidsGardenScreen({
    super.key,
    required this.controller,
    this.embedded = false,
  });

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsGardenScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsGardenScreen> createState() => _KidsGardenScreenState();
}

class _KidsGardenScreenState extends State<KidsGardenScreen>
    with TickerProviderStateMixin {
  late final AnimationController _ambientCtrl;
  late final AnimationController _tapBurstCtrl;
  Offset? _tapPoint;

  @override
  void initState() {
    super.initState();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _tapBurstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
  }

  @override
  void dispose() {
    _ambientCtrl.dispose();
    _tapBurstCtrl.dispose();
    super.dispose();
  }

  void _onGardenTap(TapDownDetails details) {
    KidsVoiceService.playPop();
    setState(() => _tapPoint = details.localPosition);
    _tapBurstCtrl.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final profile = widget.controller.activeProfile;
        final flowersCount =
            (profile.stars + profile.completedAdhkarToday.length).clamp(3, 18);
        final treesCount =
            (profile.memorizedSurahs.length + (profile.stars ~/ 6)).clamp(1, 5);
        final lanternsCount =
            (profile.completedPuzzles.length + (profile.stars ~/ 8)).clamp(2, 5);

        final content = Column(
          children: [
            if (!widget.embedded)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'حديقة حسنات ${profile.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: KidsTheme.textPrimary(isNight),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${profile.stars} ⭐',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Interactive Living Garden Canvas
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.50),
                    width: 2.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: GestureDetector(
                  onTapDown: _onGardenTap,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;
                      return AnimatedBuilder(
                        animation: Listenable.merge([_ambientCtrl, _tapBurstCtrl]),
                        builder: (_, _) {
                          final phase = _ambientCtrl.value;
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              // Sky, Sun/Crescent, Curved Rope, and Rolling Hills
                              CustomPaint(
                                painter: _GardenBackdropPainter(
                                  isNight: isNight,
                                  phase: phase,
                                ),
                                child: const SizedBox.expand(),
                              ),
                              // Swaying Storybook Trees (garden_tree.webp)
                              for (var i = 0; i < treesCount; i++) ...[
                                Builder(
                                  builder: (_) {
                                    final frac = (i + 1) / (treesCount + 1);
                                    final treeSize = (w * 0.24).clamp(68.0, 96.0);
                                    final tx = w * frac - treeSize / 2;
                                    final ty = h * (0.53 + 0.03 * math.sin(i * 1.9)) -
                                        treeSize * 0.55;
                                    final angle =
                                        math.sin(phase * 2 * math.pi + i) * 0.035;
                                    return Positioned(
                                      left: tx,
                                      top: ty,
                                      width: treeSize,
                                      height: treeSize,
                                      child: Transform.rotate(
                                        angle: angle,
                                        alignment: Alignment.bottomCenter,
                                        child: Image.asset(
                                          'assets/kids/ui/garden_tree.webp',
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                              // Hanging Swaying Storybook Lanterns (garden_lantern.webp)
                              for (var i = 0; i < lanternsCount; i++) ...[
                                Builder(
                                  builder: (_) {
                                    final t = (i + 1) / (lanternsCount + 1);
                                    final lanternSize = (w * 0.14).clamp(44.0, 58.0);
                                    final lx = w * t - lanternSize / 2;
                                    final ropeY = (1 - t) * (1 - t) * (h * 0.14) +
                                        2 * (1 - t) * t * (h * 0.29) +
                                        t * t * (h * 0.14);
                                    final sway =
                                        math.sin(phase * 2 * math.pi + i * 1.1) * 0.075;
                                    return Positioned(
                                      left: lx,
                                      top: ropeY - 4,
                                      width: lanternSize,
                                      height: lanternSize,
                                      child: Transform.rotate(
                                        angle: sway,
                                        alignment: Alignment.topCenter,
                                        child: Image.asset(
                                          'assets/kids/ui/garden_lantern.webp',
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                              // Organic Swaying Storybook Flowers (garden_flower.webp)
                              for (var i = 0;
                                  i < flowersCount &&
                                      i < _GardenBackdropPainter.flowerSpots.length;
                                  i++) ...[
                                Builder(
                                  builder: (_) {
                                    final (fxFrac, fyFrac, sc) =
                                        _GardenBackdropPainter.flowerSpots[i];
                                    final fSize = (36.0 * sc).clamp(28.0, 44.0);
                                    final sway =
                                        math.sin(phase * 2 * math.pi + i * 0.9) * 0.08;
                                    return Positioned(
                                      left: w * fxFrac - fSize / 2,
                                      top: h * fyFrac - fSize / 2,
                                      width: fSize,
                                      height: fSize,
                                      child: Transform.rotate(
                                        angle: sway,
                                        alignment: Alignment.bottomCenter,
                                        child: Image.asset(
                                          'assets/kids/ui/garden_flower.webp',
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                              // Foreground Fluttering Butterfly & Interactive Tap Sparkles
                              IgnorePointer(
                                child: CustomPaint(
                                  painter: _GardenForegroundPainter(
                                    phase: phase,
                                    tapPoint: _tapPoint,
                                    tapProgress: _tapBurstCtrl.value,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                              Positioned(
                                bottom: 10,
                                left: 12,
                                right: 12,
                                child: IgnorePointer(
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.28),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'المس الزهور والفوانيس لتتألق بالنجوم ✨',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),

            // Stats Summary Bar
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: KidsTheme.cardSurface(isNight),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _GardenStat(
                    assetPath: 'assets/kids/ui/garden_flower.webp',
                    fallbackEmoji: '🌸',
                    value: '$flowersCount',
                    label: 'زهرة',
                    isNight: isNight,
                  ),
                  _GardenStat(
                    assetPath: 'assets/kids/ui/garden_tree.webp',
                    fallbackEmoji: '🌳',
                    value: '$treesCount',
                    label: 'شجرة',
                    isNight: isNight,
                  ),
                  _GardenStat(
                    assetPath: 'assets/kids/ui/garden_lantern.webp',
                    fallbackEmoji: '🏮',
                    value: '$lanternsCount',
                    label: 'فانوس',
                    isNight: isNight,
                  ),
                ],
              ),
            ),
          ],
        );

        if (widget.embedded) return content;

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(child: content),
          ),
        );
      },
    );
  }
}

class _GardenStat extends StatelessWidget {
  final String assetPath;
  final String fallbackEmoji;
  final String value;
  final String label;
  final bool isNight;

  const _GardenStat({
    required this.assetPath,
    required this.fallbackEmoji,
    required this.value,
    required this.label,
    required this.isNight,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          assetPath,
          width: 36,
          height: 36,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) =>
              Text(fallbackEmoji, style: const TextStyle(fontSize: 24)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: KidsTheme.textPrimary(isNight),
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: KidsTheme.textPrimary(isNight).withValues(alpha: 0.72),
          ),
        ),
      ],
    );
  }
}

class _GardenBackdropPainter extends CustomPainter {
  final bool isNight;
  final double phase;

  const _GardenBackdropPainter({
    required this.isNight,
    required this.phase,
  });

  // Organic varied flower coordinates (natural meadow layout, never a rigid row!)
  static const List<(double x, double y, double scale)> flowerSpots = [
    (0.11, 0.78, 1.05),
    (0.24, 0.72, 0.85),
    (0.37, 0.82, 1.15),
    (0.51, 0.75, 0.92),
    (0.65, 0.83, 1.10),
    (0.79, 0.73, 0.88),
    (0.90, 0.80, 1.00),
    (0.18, 0.87, 0.95),
    (0.44, 0.88, 0.85),
    (0.73, 0.88, 0.98),
    (0.30, 0.77, 0.80),
    (0.58, 0.71, 0.82),
    (0.84, 0.86, 0.90),
    (0.08, 0.71, 0.78),
    (0.61, 0.78, 0.96),
    (0.28, 0.86, 1.02),
    (0.48, 0.82, 0.88),
    (0.92, 0.72, 0.82),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Sky Gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isNight
              ? const [Color(0xFF0A192F), Color(0xFF1D3557)]
              : const [Color(0xFF38BDF8), Color(0xFFDCFCE7)],
        ).createShader(Offset.zero & size),
    );

    // 2. Radiant Sun or Glowing Night Crescent
    if (isNight) {
      final mc = Offset(w * 0.84, h * 0.14);
      final outer = Path()..addOval(Rect.fromCircle(center: mc, radius: 26));
      final cut = Path()
        ..addOval(Rect.fromCircle(center: mc.translate(-11, -4), radius: 21));
      canvas.drawPath(
        Path.combine(PathOperation.difference, outer, cut),
        Paint()..color = const Color(0xFFFDE047),
      );
    } else {
      final sc = Offset(w * 0.84, h * 0.14);
      canvas.drawCircle(
        sc,
        36,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFDE047).withValues(alpha: 0.45),
              const Color(0xFFFDE047).withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: sc, radius: 36)),
      );
      canvas.drawCircle(sc, 22, Paint()..color = const Color(0xFFFDE047));
    }

    // 3. Curved Garland Rope for the hanging storybook lanterns
    final ropePath = Path()
      ..moveTo(0, h * 0.14)
      ..quadraticBezierTo(w * 0.5, h * 0.29, w, h * 0.14);
    canvas.drawPath(
      ropePath,
      Paint()
        ..color = isNight
            ? const Color(0xFFFDE68A).withValues(alpha: 0.65)
            : const Color(0xFFB45309).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // 4. Rolling Green Hills
    final backHill = Path()
      ..moveTo(0, h * 0.56)
      ..quadraticBezierTo(w * 0.35, h * 0.46, w * 0.72, h * 0.55)
      ..quadraticBezierTo(w * 0.9, h * 0.59, w, h * 0.52)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      backHill,
      Paint()..color = isNight ? const Color(0xFF14532D) : const Color(0xFF4ADE80),
    );

    final frontHill = Path()
      ..moveTo(0, h * 0.67)
      ..quadraticBezierTo(w * 0.5, h * 0.58, w, h * 0.66)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      frontHill,
      Paint()..color = isNight ? const Color(0xFF064E3B) : const Color(0xFF22C55E),
    );
  }

  @override
  bool shouldRepaint(covariant _GardenBackdropPainter oldDelegate) =>
      oldDelegate.isNight != isNight;
}

class _GardenForegroundPainter extends CustomPainter {
  final double phase;
  final Offset? tapPoint;
  final double tapProgress;

  const _GardenForegroundPainter({
    required this.phase,
    required this.tapPoint,
    required this.tapProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Fluttering Butterfly gliding across the garden!
    final bx = w * (0.12 + 0.76 * (0.5 + 0.5 * math.sin(phase * 2 * math.pi)));
    final by = h * (0.46 + 0.08 * math.cos(phase * 4 * math.pi));
    final wingFlap = 0.45 + 0.55 * math.sin(phase * 28 * math.pi).abs();
    canvas.save();
    canvas.translate(bx, by);
    final wingPaint = Paint()..color = const Color(0xFFF472B6);
    final wingInner = Paint()..color = const Color(0xFFFDE047);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-8 * wingFlap, -3), width: 14 * wingFlap, height: 11),
      wingPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(8 * wingFlap, -3), width: 14 * wingFlap, height: 11),
      wingPaint,
    );
    canvas.drawCircle(Offset(-6 * wingFlap, -3), 3 * wingFlap, wingInner);
    canvas.drawCircle(Offset(6 * wingFlap, -3), 3 * wingFlap, wingInner);
    canvas.drawLine(
      const Offset(0, -6),
      const Offset(0, 6),
      Paint()
        ..color = const Color(0xFF451A03)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Interactive Tap Sparkle Star Burst!
    if (tapPoint != null && tapProgress > 0 && tapProgress < 1.0) {
      final alpha = (1.0 - tapProgress).clamp(0.0, 1.0);
      final radius = 14.0 + 48.0 * tapProgress;
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4 + tapProgress * 0.9;
        final sp = Offset(
          tapPoint!.dx + math.cos(a) * radius,
          tapPoint!.dy + math.sin(a) * radius,
        );
        canvas.drawCircle(
          sp,
          4.2 * alpha,
          Paint()
            ..color = (i.isEven ? const Color(0xFFFDE047) : Colors.white)
                .withValues(alpha: alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GardenForegroundPainter oldDelegate) => true;
}
