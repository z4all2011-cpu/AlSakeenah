import 'package:flutter/material.dart';
import '../data/kids_data.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// شاشة «أذكاري» للأطفال (14 بطاقة يومية مشكولة بالكامل):
/// - لمس البطاقة ينطق الذكر بصوت هادئ فوري عبر KidsVoiceService.
/// - زر «قلتها اليوم ✓» يمنح نجمة ويزرع وردة في حديقة الحسنات.
class KidsAdhkarScreen extends StatefulWidget {
  final KidsController controller;

  const KidsAdhkarScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsAdhkarScreen(controller: controller),
      ),
    );
  }

  @override
  State<KidsAdhkarScreen> createState() => _KidsAdhkarScreenState();
}

class _KidsAdhkarScreenState extends State<KidsAdhkarScreen> {
  String? _speakingId;

  @override
  void dispose() {
    KidsVoiceService.stop();
    super.dispose();
  }

  Future<void> _speakDhikr(KidsDhikrItem item) async {
    KidsVoiceService.playPop();
    setState(() => _speakingId = item.id);
    await KidsVoiceService.speak(
      '${item.title}: ${item.text}',
      voiceKey: item.voiceKey,
      onComplete: () {
        if (mounted && _speakingId == item.id) {
          setState(() => _speakingId = null);
        }
      },
      onArabicUnavailable: () {
        if (mounted) KidsVoiceService.showArabicVoiceGuidance(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isNight = widget.controller.parental.isNightTheme;
        final profile = widget.controller.activeProfile;
        final doneSet = profile.completedAdhkarToday;

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(
              child: Column(
                children: [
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
                            'أذكاري اليومية',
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
                            '${doneSet.length} / ${KidsData.dailyAdhkar.length} ✓',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                      itemCount: KidsData.dailyAdhkar.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final item = KidsData.dailyAdhkar[idx];
                        final isDone = doneSet.contains(item.id);
                        final isSpeaking = _speakingId == item.id;

                        return Material(
                          color: KidsTheme.cardSurface(isNight),
                          borderRadius: BorderRadius.circular(22),
                          elevation: 3,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => _speakDhikr(item),
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: isDone
                                      ? const Color(0xFF10B981)
                                      : item.color.withValues(alpha: 0.4),
                                  width: isDone ? 2.2 : 1.4,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 58,
                                        height: 58,
                                        decoration: BoxDecoration(
                                          color: item.color.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                            color: item.color.withValues(alpha: 0.28),
                                            width: 1.2,
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Image.asset(
                                          item.assetPath,
                                          width: 58,
                                          height: 58,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Icon(
                                            item.icon,
                                            color: item.color,
                                            size: 28,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          style: TextStyle(
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w800,
                                            color: item.color,
                                          ),
                                        ),
                                      ),
                                      KidsBouncyTap(
                                        onTap: () => _speakDhikr(item),
                                        child: Container(
                                          width: 46,
                                          height: 46,
                                          decoration: BoxDecoration(
                                            color: isSpeaking
                                                ? item.color
                                                : item.color.withValues(
                                                    alpha: isNight ? 0.28 : 0.16,
                                                  ),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: item.color.withValues(alpha: 0.55),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Icon(
                                            isSpeaking
                                                ? Icons.graphic_eq_rounded
                                                : Icons.volume_up_rounded,
                                            color: isSpeaking
                                                ? Colors.white
                                                : item.color,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    item.text,
                                    style: TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      height: 1.85,
                                      color: KidsTheme.textPrimary(isNight),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item.color.withValues(
                                        alpha: isNight ? 0.16 : 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      item.childMeaning,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        height: 1.45,
                                        color: KidsTheme.textPrimary(isNight)
                                            .withValues(alpha: 0.88),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isDone
                                          ? const Color(0xFF10B981)
                                          : item.color,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: isDone
                                        ? null
                                        : () async {
                                            final rewarded = await widget.controller
                                                .markDhikrSaidToday(item.id);
                                            if (rewarded && context.mounted) {
                                              KidsVoiceService.playSparkle();
                                              KidsConfettiOverlay.show(
                                                context,
                                                praiseMessage:
                                                    'أحسنت يا بطل! نجمة وزهرة جديدة في حديقتك 🌸⭐',
                                              );
                                            }
                                          },
                                    icon: Icon(
                                      isDone
                                          ? Icons.check_circle_rounded
                                          : Icons.star_rounded,
                                      size: 20,
                                    ),
                                    label: Text(
                                      isDone ? 'قلتها اليوم ✓ 🌸' : 'قلتها اليوم ✓',
                                      style: const TextStyle(fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
