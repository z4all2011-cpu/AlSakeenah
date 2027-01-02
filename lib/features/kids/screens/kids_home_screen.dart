import 'package:flutter/material.dart';
import '../data/kids_data.dart';
import '../models/kids_profile.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';
import '../widgets/parental_gate_dialog.dart';
import 'kids_adhkar_screen.dart';
import 'kids_bedtime_stories_screen.dart';
import 'kids_games_hub_screen.dart';
import 'kids_garden_certs_screen.dart';
import 'kids_letters_screen.dart';
import 'kids_quran_teacher_screen.dart';
import 'kids_story_puzzle_screen.dart';
import 'kids_wudu_prayer_screen.dart';

/// الشاشة الرئيسية المستقلة لركن الأطفال «براعم السكينة»:
/// - تُحمّل كسولاً فقط عند الدخول من القائمة الجانبية.
/// - خلفية سماء فيروزية وغيوم وتلال (أو وضع ليلي هادئ)، هلال مبتسم يلوّح للطفل،
///   6 أزرار ثلاثية الأبعاد بعمودين متجاوبة مع 360dp، شريط تبديل ملفات الأطفال،
///   قفل الأهل (PopScope)، ومؤقّت النوم الهادئ للشاشة.
class KidsHomeScreen extends StatefulWidget {
  final KidsController? controller;

  const KidsHomeScreen({super.key, this.controller});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const KidsHomeScreen()),
    );
  }

  @override
  State<KidsHomeScreen> createState() => _KidsHomeScreenState();
}

class _KidsHomeScreenState extends State<KidsHomeScreen> {
  KidsController? _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    KidsVoiceService.preloadSfx();
    if (widget.controller != null) {
      _controller = widget.controller;
      _controller!.addListener(_onControllerChanged);
    } else {
      _initLazyController();
    }
  }

  Future<void> _initLazyController() async {
    final storage = await KidsStorageService.init();
    if (!mounted) return;
    final ctrl = KidsController(storage);
    ctrl.addListener(_onControllerChanged);
    setState(() {
      _controller = ctrl;
      _ownsController = true;
    });
  }

  void _onControllerChanged() {
    final ctrl = _controller;
    if (!mounted || ctrl == null) return;
    final promoted = ctrl.pendingPromotedLevel;
    if (promoted != null) {
      ctrl.clearPendingPromotion();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showLevelUpCelebration(promoted);
      });
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller?.dispose();
    }
    KidsVoiceService.stop();
    KidsVoiceService.releaseSfx();
    super.dispose();
  }

  Future<void> _showLevelUpCelebration(KidsAdaptiveLevel newLevel) async {
    final childName = _controller?.activeProfile.name ?? 'بطلنا';
    final isNight = _controller?.parental.isNightTheme ?? false;
    KidsVoiceService.playSparkle();
    KidsConfettiOverlay.show(context);
    await KidsVoiceService.speak(
      'مُبَارَكٌ يَا $childName! لَقَدِ ارْتَقَيْتَ إِلَى مُسْتَوَى ${newLevel.arabicTitle}',
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Theme(
        data: KidsTheme.themeData(isNight),
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: Color(0xFFF59E0B), size: 28),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ترقية رائعة يا بطل! ⭐',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Text(
            'ما شاء الله يا $childName! أتممت 80% من أنشطة مستواك بنجاح، '
            'وارتقيت تلقائياً إلى مستوى «${newLevel.arabicTitle}» مع 5 نجوم إضافية!',
            style: const TextStyle(height: 1.6),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('رائع! 🌟'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openParentalSettings() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final verified = await ParentalGateDialog.verify(
      context,
      isNight: ctrl.parental.isNightTheme,
      title: ctrl.parental.isLocked ? 'فك قفل الأهل والإعدادات' : 'إعدادات وقفل الأهل',
    );
    if (!verified || !mounted) return;
    await ParentalSettingsSheet.show(
      context,
      controller: ctrl,
      onOpenCertificate: () {
        if (mounted) {
          KidsGardenAndCertsScreen.open(context, ctrl, initialTabIndex: 1);
        }
      },
      onExitKidsCorner: () {
        if (mounted) Navigator.of(context).pop();
      },
    );
  }

  Future<void> _showAddChildDialog() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final isNight = ctrl.parental.isNightTheme;

    final nameCtrl = TextEditingController();
    var selectedAvatar = KidsData.avatars.first.id;
    var selectedLevel = KidsAdaptiveLevel.sprout;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: KidsTheme.themeData(isNight),
        child: StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text(
            'إضافة طفل جديد',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  maxLength: 18,
                  decoration: const InputDecoration(
                    labelText: 'اسم الطفل',
                    hintText: 'مثال: يوسف / مريم',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'اختر أيقونة لطيفة:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: KidsData.avatars.map((a) {
                    final sel = a.id == selectedAvatar;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setDlgState(() => selectedAvatar = a.id),
                      child: Container(
                        width: 52,
                        height: 52,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: a.color.withValues(alpha: sel ? 0.25 : 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: sel ? a.color : Colors.transparent,
                            width: 2.2,
                          ),
                        ),
                        child: Image.asset(
                          a.assetPath,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Icon(a.icon, color: a.color),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                const Text(
                  'المستوى الابتدائي:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 6),
                for (final lvl in KidsAdaptiveLevel.values)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selectedLevel == lvl
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: selectedLevel == lvl
                          ? Theme.of(ctx).colorScheme.primary
                          : null,
                    ),
                    title: Text('${lvl.arabicTitle} (${lvl.ageRangeLabel})'),
                    onTap: () => setDlgState(() => selectedLevel = lvl),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await ctrl.addProfile(
                  name: nameCtrl.text.trim(),
                  avatarId: selectedAvatar,
                  level: selectedLevel,
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
      ),
    );
    nameCtrl.dispose();
    if (created == true && mounted) {
      KidsVoiceService.playSparkle();
      KidsConfettiOverlay.show(
        context,
        praiseMessage: 'أهلاً بك يا ${ctrl.activeProfile.name} في براعم السكينة 🌟',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (ctrl == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return AnimatedBuilder(
      animation: ctrl,
      builder: (context, _) {
        final isNight = ctrl.parental.isNightTheme;
        final isLocked = ctrl.parental.isLocked;
        final profile = ctrl.activeProfile;

        return PopScope(
          canPop: !isLocked && !ctrl.isBedtimeExpired,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && (isLocked || ctrl.isBedtimeExpired)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  duration: Duration(seconds: 2),
                  content: Text('قفل الأهل مفعّل — اضغط على «قفل الأهل» للخروج'),
                ),
              );
            }
          },
          child: Stack(
            children: [
              Scaffold(
                body: KidsSkyBackground(
                  isNight: isNight,
                  child: SafeArea(
                    child: Column(
                      children: [
                        // Top Bar: Right (Back / Locked) | Left (Night Toggle + Parental Gate)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                          child: Row(
                            children: [
                              if (!isLocked)
                                IconButton.filledTonal(
                                  tooltip: 'العودة للسكينة',
                                  onPressed: () => Navigator.of(context).pop(),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF059669),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.shield_rounded, color: Colors.white, size: 15),
                                      SizedBox(width: 4),
                                      Text(
                                        'وضع آمن',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              const Spacer(),
                              IconButton.filledTonal(
                                tooltip: isNight ? 'وضع النهار المشرق' : 'وضع الليل الهادئ',
                                onPressed: () => ctrl.setNightTheme(!isNight),
                                icon: Icon(
                                  isNight
                                      ? Icons.wb_sunny_rounded
                                      : Icons.nights_stay_rounded,
                                  color: isNight
                                      ? const Color(0xFFFDE047)
                                      : const Color(0xFF1D4ED8),
                                ),
                              ),
                              const SizedBox(width: 6),
                              FilledButton.tonalIcon(
                                key: const Key('kids_parental_gate_btn'),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _openParentalSettings,
                                icon: Icon(
                                  isLocked
                                      ? Icons.lock_rounded
                                      : Icons.lock_open_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'قفل الأهل',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Greeting Banner with Smiling Waving Crescent Mascot
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: KidsTheme.cardSurface(isNight)
                                  .withValues(alpha: isNight ? 0.88 : 0.90),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const KidsCrescentMascot(size: 64),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'أهلاً يا ${profile.name}!',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                          color: KidsTheme.textPrimary(isNight),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0EA5E9)
                                                  .withValues(alpha: 0.16),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              profile.level.arabicTitle,
                                              style: const TextStyle(
                                                color: Color(0xFF0284C7),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF59E0B)
                                                  .withValues(alpha: 0.18),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${profile.stars} ⭐',
                                              style: const TextStyle(
                                                color: Color(0xFFD97706),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // 2-Column Chunky 3D Game-Style Cards Grid (8 Balanced Cards: 4 rows × 2)
                        Expanded(
                          child: GridView.count(
                            padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.08,
                            children: [
                              // 1. المصحف المعلّم (Open Mushaf with golden glow & stars — NO eyes/mouth!)
                              Kids3DMenuCard(
                                title: 'المصحف المعلّم',
                                badgeText: '${profile.memorizedSurahs.length}/37',
                                topColor: const Color(0xFF10B981),
                                bottomColor: const Color(0xFF059669),
                                ledgeColor: const Color(0xFF047857),
                                graphic: const KidsMushafIllustration(size: 74),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsQuranTeacherScreen.open(context, ctrl);
                                },
                              ),
                              // 2. أذكاري
                              Kids3DMenuCard(
                                title: 'أذكاري',
                                badgeText:
                                    '${profile.completedAdhkarToday.length}/${KidsData.dailyAdhkar.length}',
                                topColor: const Color(0xFFFB923C),
                                bottomColor: const Color(0xFFEA580C),
                                ledgeColor: const Color(0xFFC2410C),
                                graphic: Image.asset(
                                  'assets/kids/art/home_adhkar.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsAdhkarScreen.open(context, ctrl);
                                },
                              ),
                              // 3. الوضوء والصلاة
                              Kids3DMenuCard(
                                title: 'الوضوء والصلاة',
                                badgeText: profile.wuduMastered ? 'متقن ⭐' : '10 خطوات',
                                topColor: const Color(0xFF22D3EE),
                                bottomColor: const Color(0xFF0891B2),
                                ledgeColor: const Color(0xFF0E7490),
                                graphic: Image.asset(
                                  'assets/kids/art/home_wudu.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsWuduPrayerScreen.open(context, ctrl);
                                },
                              ),
                              // 4. بازل القصص
                              Kids3DMenuCard(
                                title: 'بازل القصص',
                                badgeText:
                                    '${profile.completedPuzzles.length}/${KidsData.storyPuzzles.length}',
                                topColor: const Color(0xFF38BDF8),
                                bottomColor: const Color(0xFF0284C7),
                                ledgeColor: const Color(0xFF0369A1),
                                graphic: Image.asset(
                                  'assets/kids/art/home_puzzle.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsStoryPuzzleScreen.open(context, ctrl);
                                },
                              ),
                              // 5. الحروف المضيئة
                              Kids3DMenuCard(
                                title: 'الحروف المضيئة',
                                badgeText: '${profile.exploredLetters.length}/28',
                                topColor: const Color(0xFFA78BFA),
                                bottomColor: const Color(0xFF7C3AED),
                                ledgeColor: const Color(0xFF5B21B6),
                                graphic: Image.asset(
                                  'assets/kids/art/home_letters.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsLettersScreen.open(context, ctrl);
                                },
                              ),
                              // 6. العب وتعلّم
                              Kids3DMenuCard(
                                title: 'العب وتعلّم',
                                badgeText: '100 سؤال',
                                topColor: const Color(0xFFFBBF24),
                                bottomColor: const Color(0xFFD97706),
                                ledgeColor: const Color(0xFFB45309),
                                graphic: Image.asset(
                                  'assets/kids/art/home_games.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsGamesHubScreen.open(context, ctrl);
                                },
                              ),
                              // 7. قصص قبل النوم
                              Kids3DMenuCard(
                                title: 'قصص قبل النوم',
                                badgeText:
                                    '${profile.completedBedtimeStories.length}/20',
                                topColor: const Color(0xFF818CF8),
                                bottomColor: const Color(0xFF4F46E5),
                                ledgeColor: const Color(0xFF3730A3),
                                graphic: Image.asset(
                                  'assets/kids/art/home_stories.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsBedtimeStoriesScreen.open(context, ctrl);
                                },
                              ),
                              // 8. حديقتي وشهاداتي
                              Kids3DMenuCard(
                                title: 'حديقتي وشهاداتي',
                                badgeText: '${profile.stars} ⭐',
                                topColor: const Color(0xFFF472B6),
                                bottomColor: const Color(0xFFDB2777),
                                ledgeColor: const Color(0xFFBE185D),
                                graphic: Image.asset(
                                  'assets/kids/art/home_garden.webp',
                                  width: 74,
                                  height: 74,
                                  fit: BoxFit.contain,
                                ),
                                onTap: () {
                                  KidsVoiceService.playPop();
                                  KidsGardenAndCertsScreen.open(context, ctrl);
                                },
                              ),
                            ],
                          ),
                        ),

                        // Bottom Child Profile Switcher Bar (عمر، سارة، + طفل)
                        Container(
                          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: KidsTheme.cardSurface(isNight)
                                .withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.10),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final p in ctrl.profiles) ...[
                                  _ChildProfilePill(
                                    profile: p,
                                    selected: p.id == profile.id,
                                    isNight: isNight,
                                    onTap: () => ctrl.selectProfile(p.id),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    KidsVoiceService.playPop();
                                    _showAddChildDialog();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isNight
                                          ? const Color(0xFF1E3A5F)
                                          : const Color(0xFFE0F2FE),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(0xFF0EA5E9)
                                            .withValues(alpha: 0.55),
                                        width: 1.4,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.add_circle_rounded,
                                          size: 17,
                                          color: Color(0xFF0284C7),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'طفل جديد',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                            color: isNight
                                                ? const Color(0xFFBAE6FD)
                                                : const Color(0xFF0369A1),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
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

              // Gentle Bedtime Screen Lock Overlay when timer finishes
              if (ctrl.isBedtimeExpired)
                Positioned.fill(
                  child: KidsBedtimeLockOverlay(
                    onParentUnlock: () async {
                      final ok = await ParentalGateDialog.verify(
                        context,
                        isNight: true,
                        title: 'فك قفل وقت النوم',
                      );
                      if (ok && mounted) {
                        ctrl.unlockAfterBedtime();
                      }
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ChildProfilePill extends StatelessWidget {
  final KidsProfile profile;
  final bool selected;
  final bool isNight;
  final VoidCallback onTap;

  const _ChildProfilePill({
    required this.profile,
    required this.selected,
    required this.isNight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = KidsData.avatarById(profile.avatarId);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? avatar.color
              : avatar.color.withValues(alpha: isNight ? 0.22 : 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? Colors.white : avatar.color.withValues(alpha: 0.45),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.90)
                    : Colors.white.withValues(alpha: isNight ? 0.14 : 0.72),
                shape: BoxShape.circle,
              ),
              child: Image.asset(
                avatar.assetPath,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(
                  avatar.icon,
                  size: 16,
                  color: selected ? avatar.color : avatar.color,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              profile.name,
              style: TextStyle(
                color: selected ? Colors.white : KidsTheme.textPrimary(isNight),
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
