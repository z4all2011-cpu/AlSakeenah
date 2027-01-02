import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../../services/share_service.dart';
import '../data/kids_data.dart';
import '../services/kids_storage_service.dart';
import '../theme/kids_theme.dart';

/// شاشة «نجومي وشهاداتي»:
/// - عرض الأوسمة المفتوحة والمقفلة للطفل.
/// - زر «مشاركة شهادة فخر» يولّد صورة PNG أنيقة باسم الطفل وإنجازه عبر RepaintBoundary + ShareService.
class KidsCertificatesScreen extends StatefulWidget {
  final KidsController controller;
  final bool embedded;

  const KidsCertificatesScreen({
    super.key,
    required this.controller,
    this.embedded = false,
  });

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsCertificatesScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsCertificatesScreen> createState() => _KidsCertificatesScreenState();
}

class _KidsCertificatesScreenState extends State<KidsCertificatesScreen> {
  final GlobalKey _certKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _shareCertificate() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final boundary =
          _certKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null || !mounted) return;
      final profile = widget.controller.activeProfile;
      await ShareService.shareImage(
        context,
        bytes: data.buffer.asUint8List(),
        fileName: 'alsakeenah_kids_certificate_${profile.id}.png',
        caption: 'ما شاء الله! شهادة فخر للبطل ${profile.name} من ركن براعم السكينة ⭐',
        chooserTitle: 'مشاركة شهادة فخر الطفل',
      );
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final profile = widget.controller.activeProfile;
        final unlockedCount =
            KidsData.badges.where((b) => b.isUnlocked(profile)).length;

        final listBody = ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          children: [
            if (!widget.embedded) ...[
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'نجومي وشهاداتي',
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
                      color: const Color(0xFFEC4899),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '$unlockedCount / ${KidsData.badges.length} وسام',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],

                  // Capturable PNG Pride Certificate
                  RepaintBoundary(
                    key: _certKey,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Color(0xFF0F5132),
                            Color(0xFF093621),
                            Color(0xFF062114),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFF3DCA0),
                          width: 2.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.star_rounded, color: Color(0xFFFDE047), size: 22),
                              SizedBox(width: 6),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'شهادة فخر واعتزاز',
                                    style: TextStyle(
                                      color: Color(0xFFF3DCA0),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.star_rounded, color: Color(0xFFFDE047), size: 22),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'تُمنح بكل فخر إلى البطل الصغير',
                            style: TextStyle(
                              color: Color(0xFFD2E5DA),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            profile.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD9B66B).withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              'مستوى: ${profile.level.arabicTitle}',
                              style: const TextStyle(
                                color: Color(0xFFF3DCA0),
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _CertMetric(
                                      label: 'النجوم',
                                      value: '${profile.stars} ⭐',
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _CertMetric(
                                      label: 'سور محفوظة',
                                      value: '${profile.memorizedSurahs.length}',
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _CertMetric(
                                      label: 'قصص مكتملة',
                                      value: '${profile.completedPuzzles.length}',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'براعم السكينة • تطبيق السكينة للقرآن الكريم',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFA9C8B8),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  if (!widget.controller.parental.isLocked)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _isSharing ? null : _shareCertificate,
                      icon: _isSharing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.share_rounded, size: 20),
                      label: const Text(
                        'مشاركة شهادة فخر كصورة للعائلة',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),

                  const SizedBox(height: 18),
                  Text(
                    'أوسمتي وإنجازاتي',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: KidsTheme.textPrimary(isNight),
                    ),
                  ),
                  const SizedBox(height: 10),

                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.25,
                    ),
                    itemCount: KidsData.badges.length,
                    itemBuilder: (context, idx) {
                      final badge = KidsData.badges[idx];
                      final unlocked = badge.isUnlocked(profile);
                      return Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: KidsTheme.cardSurface(isNight),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: unlocked
                                ? badge.color
                                : Colors.grey.withValues(alpha: 0.35),
                            width: unlocked ? 2.2 : 1,
                          ),
                        ),
                        child: Opacity(
                          opacity: unlocked ? 1.0 : 0.45,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: (unlocked ? badge.color : Colors.grey)
                                      .withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  unlocked ? badge.icon : Icons.lock_outline_rounded,
                                  color: unlocked ? badge.color : Colors.grey,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                badge.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: KidsTheme.textPrimary(isNight),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                badge.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: KidsTheme.textPrimary(isNight)
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ],
        );

        if (widget.embedded) return listBody;

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(child: listBody),
          ),
        );
      },
    );
  }
}

class _CertMetric extends StatelessWidget {
  final String label;
  final String value;

  const _CertMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFFFDE047),
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFD2E5DA),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
