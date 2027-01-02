import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/kids_data.dart';
import '../data/kids_quiz_data.dart';
import '../services/kids_storage_service.dart';
import '../services/kids_voice_service.dart';
import '../theme/kids_theme.dart';

/// منطق قابل للاختبار للعبة «طابق الصورة بالذكر» (عمر 2–6).
class KidsDhikrMatchQuestion {
  final KidsDhikrItem target;
  final List<KidsDhikrItem> options;

  const KidsDhikrMatchQuestion({required this.target, required this.options});

  bool isCorrect(KidsDhikrItem chosen) => chosen.id == target.id;

  static List<KidsDhikrMatchQuestion> buildRound({
    int count = 5,
    math.Random? random,
  }) {
    final rng = random ?? math.Random();
    final pool = List<KidsDhikrItem>.from(KidsData.dailyAdhkar)..shuffle(rng);
    final selected = pool.take(count).toList();
    return selected.map((target) {
      final distractors = KidsData.dailyAdhkar
          .where((d) => d.id != target.id)
          .toList()
        ..shuffle(rng);
      final opts = [target, distractors[0], distractors[1]]..shuffle(rng);
      return KidsDhikrMatchQuestion(target: target, options: opts);
    }).toList();
  }
}

/// مركز «العب وتعلّم» (100% أوفلاين) ويضم 3 أنشطة ممتعة ومناسبة لكل الأعمار:
/// 1. المسابقة الإسلامية (100 سؤال مع خلط تلقائي للخيارات وتفاعل الهلال المرافق).
/// 2. طابق الصورة بالذكر (لعمر 2–6 مع زر استماع 🔊 على كل خيار ومشهد واضح للموقف).
/// 3. صائد النجوم — أكمل الآية (لعمر 6–12 بأولوية السور التي حفظها الطفل).
class KidsGamesHubScreen extends StatelessWidget {
  final KidsController controller;

  const KidsGamesHubScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, KidsController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidsGamesHubScreen(controller: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isNight = controller.parental.isNightTheme;
        final profile = controller.activeProfile;

        return Scaffold(
          body: KidsSkyBackground(
            isNight: isNight,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'العب وتعلّم',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: KidsTheme.textPrimary(isNight),
                              ),
                            ),
                            Text(
                              'مستوى: ${profile.level.arabicTitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: KidsTheme.textPrimary(isNight)
                                    .withValues(alpha: 0.8),
                              ),
                            ),
                          ],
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
                  const SizedBox(height: 14),

                  _GameHubCard(
                    title: 'المسابقة الإسلامية',
                    subtitle: '100 سؤال شيّق • 5 أسئلة لكل جولة',
                    badge: 'كل الأعمار',
                    assetPath: 'assets/kids/art/home_games.webp',
                    colors: const [Color(0xFF10B981), Color(0xFF047857)],
                    onTap: () {
                      KidsVoiceService.playPop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _QuizCategoryPickerScreen(controller: controller),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),

                  _GameHubCard(
                    title: 'طابق الصورة بالذكر',
                    subtitle: 'استمع للأذكار واختر الذكر الصحيح 🔊',
                    badge: 'عمر 2–6 سنوات',
                    assetPath: 'assets/kids/art/home_adhkar.webp',
                    colors: const [Color(0xFFFB923C), Color(0xFFEA580C)],
                    onTap: () {
                      KidsVoiceService.playPop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _DhikrMatchGameScreen(controller: controller),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),

                  _GameHubCard(
                    title: 'صائد النجوم — أكمل الآية',
                    subtitle: 'أكمل الكلمة الناقصة من جزء عمّ ⭐',
                    badge: 'عمر 6–12 سنة',
                    assetPath: 'assets/kids/art/home_mushaf.webp',
                    colors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                    onTap: () {
                      KidsVoiceService.playPop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _AyahCompleteGameScreen(controller: controller),
                        ),
                      );
                    },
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

class _GameHubCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badge;
  final String assetPath;
  final List<Color> colors;
  final VoidCallback onTap;

  const _GameHubCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.assetPath,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return KidsBouncyTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          color: colors.last.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: colors.last.withValues(alpha: 0.30),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: colors,
            ),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Image.asset(assetPath, width: 66, height: 66, fit: BoxFit.contain),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.94),
                        fontSize: 12.8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuizCategoryPickerScreen extends StatelessWidget {
  final KidsController controller;

  const _QuizCategoryPickerScreen({required this.controller});

  void _startRound(BuildContext context, KidsQuizCategory? category) {
    KidsVoiceService.playPop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _IslamicQuizPlayScreen(
          controller: controller,
          category: category,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNight = controller.parental.isNightTheme;
    return Scaffold(
      body: KidsSkyBackground(
        isNight: isNight,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'اختر محور المسابقة',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: KidsTheme.textPrimary(isNight),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                onPressed: () => _startRound(context, null),
                icon: const Icon(Icons.shuffle_rounded),
                label: const Text(
                  'جولة شاملة متنوعة (5 أسئلة) ⭐',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 12),
              for (final cat in KidsQuizCategory.values) ...[
                KidsBouncyTap(
                  onTap: () => _startRound(context, cat),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: KidsTheme.cardSurface(isNight),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: cat.color.withValues(alpha: 0.45),
                        width: 1.6,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: cat.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Image.asset(
                            cat.assetPath,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                Icon(cat.icon, color: cat.color, size: 26),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cat.arabicTitle,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: KidsTheme.textPrimary(isNight),
                                ),
                              ),
                              Text(
                                '25 سؤالاً مراجَعاً',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: KidsTheme.textPrimary(isNight)
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.play_circle_fill_rounded, color: cat.color, size: 30),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// جولة المسابقة الإسلامية (5 أسئلة مخلوطة الخيارات، مع الهلال المرافق وشريط نجوم التقدّم).
class _IslamicQuizPlayScreen extends StatefulWidget {
  final KidsController controller;
  final KidsQuizCategory? category;

  const _IslamicQuizPlayScreen({
    required this.controller,
    this.category,
  });

  @override
  State<_IslamicQuizPlayScreen> createState() => _IslamicQuizPlayScreenState();
}

class _IslamicQuizPlayScreenState extends State<_IslamicQuizPlayScreen> {
  late List<KidsQuizQuestion> _questions;
  int _index = 0;
  int? _selectedOption;
  int _correctCount = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _questions = KidsQuizData.pickRound(
      level: widget.controller.activeProfile.level,
      category: widget.category,
    );
  }

  void _chooseOption(int optIdx) {
    if (_selectedOption != null) return;
    final q = _questions[_index];
    final isRight = optIdx == q.correctIndex;
    setState(() {
      _selectedOption = optIdx;
      if (isRight) _correctCount += 1;
    });
    if (isRight) {
      KidsVoiceService.playSparkle();
      KidsConfettiOverlay.show(context, praiseMessage: 'أحسنت! +1 ⭐');
    } else {
      KidsVoiceService.playPop();
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _nextQuestion() async {
    KidsVoiceService.playPop();
    if (_index + 1 < _questions.length) {
      setState(() {
        _index += 1;
        _selectedOption = null;
      });
    } else {
      setState(() => _finished = true);
      KidsVoiceService.playSparkle();
      if (mounted) {
        KidsConfettiOverlay.show(
          context,
          praiseMessage: 'ما شاء الله! أتممت الجولة بنجاح ⭐',
        );
      }
      await widget.controller.recordQuizRoundCompleted(
        correctCount: _correctCount,
      );
      final praise = KidsData.praisePhrases[1];
      await KidsVoiceService.speak(praise.text, voiceKey: praise.voiceKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.controller.parental.isNightTheme;

    if (_finished) {
      return Scaffold(
        body: KidsSkyBackground(
          isNight: isNight,
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: KidsTheme.cardSurface(isNight),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const KidsCrescentMascot(size: 92, celebrating: true),
                      const SizedBox(height: 10),
                      Text(
                        'رائع يا ${widget.controller.activeProfile.name}! ⭐',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: KidsTheme.textPrimary(isNight),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'أجبت بشكل صحيح عن $_correctCount من ${_questions.length} أسئلة، وتعلّمت معلومات جميلة!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: KidsTheme.textPrimary(isNight)
                              .withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('العودة'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                KidsVoiceService.playPop();
                                setState(() {
                                  _questions = KidsQuizData.pickRound(
                                    level: widget.controller.activeProfile.level,
                                    category: widget.category,
                                  );
                                  _index = 0;
                                  _selectedOption = null;
                                  _correctCount = 0;
                                  _finished = false;
                                });
                              },
                              child: const Text('جولة جديدة'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final q = _questions[_index];
    final answered = _selectedOption != null;
    final wasCorrect = _selectedOption == q.correctIndex;
    const optColors = [
      Color(0xFF0EA5E9),
      Color(0xFF8B5CF6),
      Color(0xFFF59E0B),
    ];

    return Scaffold(
      body: KidsSkyBackground(
        isNight: isNight,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 8),
                  // 5-Star Progress Bar
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_questions.length, (i) {
                        final done = i < _index || (i == _index && answered);
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Icon(
                            done ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: done
                                ? const Color(0xFFFDE047)
                                : KidsTheme.textPrimary(isNight).withValues(alpha: 0.35),
                            size: i == _index ? 28 : 22,
                          ),
                        );
                      }),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: q.category.color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      q.category.arabicTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Question Card with Live Cheering Crescent Mascot
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: KidsTheme.cardSurface(isNight),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: q.category.color.withValues(alpha: 0.45),
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    KidsCrescentMascot(
                      size: 62,
                      celebrating: answered && wasCorrect,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        q.question,
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          height: 1.5,
                          color: KidsTheme.textPrimary(isNight),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              for (var i = 0; i < q.options.length; i++) ...[
                AnimatedScale(
                  scale: answered && i == q.correctIndex ? 1.03 : 1.0,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.elasticOut,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    transform: Matrix4.translationValues(
                      answered && i == _selectedOption && !wasCorrect ? 6.0 : 0.0,
                      0,
                      0,
                    ),
                    child: KidsBouncyTap(
                      onTap: answered ? null : () => _chooseOption(i),
                      child: Container(
                        padding: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: !answered
                              ? optColors[i % optColors.length].withValues(alpha: 0.55)
                              : i == q.correctIndex
                                  ? const Color(0xFF047857)
                                  : i == _selectedOption
                                      ? const Color(0xFFB45309)
                                      : Colors.grey.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: answered && i == q.correctIndex
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.45),
                                    blurRadius: 16,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: !answered
                            ? KidsTheme.cardSurface(isNight)
                            : i == q.correctIndex
                                ? const Color(0xFF10B981)
                                : i == _selectedOption
                                    ? const Color(0xFFF59E0B)
                                    : KidsTheme.cardSurface(isNight)
                                        .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: answered &&
                                    (i == q.correctIndex || i == _selectedOption)
                                ? Colors.white.withValues(alpha: 0.25)
                                : optColors[i % optColors.length]
                                    .withValues(alpha: 0.16),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: answered &&
                                        (i == q.correctIndex ||
                                            i == _selectedOption)
                                    ? Colors.white
                                    : optColors[i % optColors.length],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              q.options[i],
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: answered &&
                                        (i == q.correctIndex ||
                                            i == _selectedOption)
                                    ? Colors.white
                                    : KidsTheme.textPrimary(isNight),
                              ),
                            ),
                          ),
                          if (answered && i == q.correctIndex)
                            const Icon(Icons.check_circle_rounded, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              if (answered) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: wasCorrect
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: wasCorrect
                          ? const Color(0xFF10B981)
                          : const Color(0xFF0284C7),
                      width: 1.6,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        wasCorrect ? 'أحسنت يا بطل! ⭐' : 'معلومة جديدة لك 💡',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: wasCorrect
                              ? const Color(0xFF065F46)
                              : const Color(0xFF075985),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        q.explanation,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: Color(0xFF1E293B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _nextQuestion,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                    _index + 1 < _questions.length
                        ? 'السؤال التالي'
                        : 'إنهاء الجولة واستلام النجوم ⭐',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// لعبة «طابق الصورة بالذكر» (عمر 2–6 سنوات) مع زر استماع 🔊 بجانب كل خيار لغير القارئ!
class _DhikrMatchGameScreen extends StatefulWidget {
  final KidsController controller;

  const _DhikrMatchGameScreen({required this.controller});

  @override
  State<_DhikrMatchGameScreen> createState() => _DhikrMatchGameScreenState();
}

class _DhikrMatchGameScreenState extends State<_DhikrMatchGameScreen> {
  late List<KidsDhikrMatchQuestion> _round;
  int _idx = 0;
  bool _matchedCurrent = false;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _round = KidsDhikrMatchQuestion.buildRound();
  }

  @override
  void dispose() {
    KidsVoiceService.stop();
    super.dispose();
  }

  void _listenOption(KidsDhikrItem opt) {
    KidsVoiceService.playPop();
    KidsVoiceService.speak(
      opt.text,
      voiceKey: opt.voiceKey,
      onArabicUnavailable: () {
        if (mounted) KidsVoiceService.showArabicVoiceGuidance(context);
      },
    );
  }

  Future<void> _select(KidsDhikrItem chosen) async {
    if (_matchedCurrent) return;
    final current = _round[_idx];
    if (current.isCorrect(chosen)) {
      setState(() {
        _matchedCurrent = true;
        _hint = null;
      });
      KidsVoiceService.playSparkle();
      if (mounted) {
        KidsConfettiOverlay.show(context, praiseMessage: 'أحسنت يا بطل! +1 نجمة ⭐');
      }
      await widget.controller.awardBonusStars(1);
      await KidsVoiceService.speak(
        '${chosen.title}: ${chosen.text}',
        voiceKey: chosen.voiceKey,
      );
    } else {
      KidsVoiceService.playPop();
      HapticFeedback.lightImpact();
      setState(() => _hint = 'جرّب بطاقة أخرى يا بطل! تذكّر: ${current.target.childMeaning}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.controller.parental.isNightTheme;
    final current = _round[_idx];

    return Scaffold(
      body: KidsSkyBackground(
        isNight: isNight,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'طابق الصورة بالذكر (${_idx + 1}/${_round.length})',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        color: KidsTheme.textPrimary(isNight),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Visual Scene Card (Storybook WebP artwork + spoken prompt)
              KidsBouncyTap(
                onTap: () {
                  KidsVoiceService.playPop();
                  KidsVoiceService.speak('ماذا نقول ${current.target.title}؟');
                },
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        current.target.color,
                        current.target.color.withValues(alpha: 0.78),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 118,
                        height: 118,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Image.asset(
                            current.target.assetPath,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Center(
                              child: Icon(
                                current.target.icon,
                                color: current.target.color,
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.volume_up_rounded, color: Colors.white, size: 20),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'ماذا نقول ${current.target.title}؟',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'اضغط 🔊 لسماع كل خيار قبل الاختيار',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.90),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (_hint != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _hint!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),

              for (final opt in current.options) ...[
                KidsBouncyTap(
                  onTap: () => _select(opt),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _matchedCurrent && current.isCorrect(opt)
                          ? const Color(0xFF10B981)
                          : KidsTheme.cardSurface(isNight),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _matchedCurrent && current.isCorrect(opt)
                            ? const Color(0xFFFDE047)
                            : opt.color.withValues(alpha: 0.40),
                        width: 1.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Dedicated 🔊 Listen Button for Non-Reading Toddlers (2-6)
                        GestureDetector(
                          onTap: () => _listenOption(opt),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: _matchedCurrent && current.isCorrect(opt)
                                  ? Colors.white.withValues(alpha: 0.25)
                                  : opt.color.withValues(alpha: isNight ? 0.28 : 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.volume_up_rounded,
                              color: _matchedCurrent && current.isCorrect(opt)
                                  ? Colors.white
                                  : opt.color,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            opt.text,
                            textAlign: TextAlign.start,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              height: 1.5,
                              color: _matchedCurrent && current.isCorrect(opt)
                                  ? Colors.white
                                  : KidsTheme.textPrimary(isNight),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              if (_matchedCurrent)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    KidsVoiceService.playPop();
                    if (_idx + 1 < _round.length) {
                      setState(() {
                        _idx += 1;
                        _matchedCurrent = false;
                        _hint = null;
                      });
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.star_rounded),
                  label: Text(
                    _idx + 1 < _round.length
                        ? 'الموقف التالي ⭐'
                        : 'أحسنت! العودة للألعاب 🌟',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// لعبة «صائد النجوم — أكمل الآية» (لعمر 6–12 سنة بأولوية السور المحفوظة).
class _AyahCompleteGameScreen extends StatefulWidget {
  final KidsController controller;

  const _AyahCompleteGameScreen({required this.controller});

  @override
  State<_AyahCompleteGameScreen> createState() =>
      _AyahCompleteGameScreenState();
}

class _AyahCompleteGameScreenState extends State<_AyahCompleteGameScreen> {
  late List<KidsAyahCompleteChallenge> _round;
  late List<String> _shuffledOptions;
  int _idx = 0;
  bool _solved = false;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _round = KidsQuizData.pickAyahRound(
      memorizedSurahs: widget.controller.activeProfile.memorizedSurahs,
    );
    _shuffleCurrentOptions();
  }

  void _shuffleCurrentOptions() {
    _shuffledOptions = List<String>.from(_round[_idx].options)..shuffle();
  }

  Future<void> _pickWord(String word) async {
    if (_solved) return;
    final challenge = _round[_idx];
    if (word == challenge.missingWord) {
      setState(() {
        _solved = true;
        _hint = null;
      });
      KidsVoiceService.playSparkle();
      if (mounted) {
        KidsConfettiOverlay.show(context, praiseMessage: 'إجابة صحيحة! ⭐');
      }
      await widget.controller.awardBonusStars(1);
    } else {
      KidsVoiceService.playPop();
      HapticFeedback.lightImpact();
      setState(() => _hint = 'اقرأ الآية بهدوء من ${challenge.surahName} وجرّب كلمة أخرى ⭐');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNight = widget.controller.parental.isNightTheme;
    final challenge = _round[_idx];
    final displayedAyah = _solved
        ? challenge.ayahWithBlank.replaceFirst('______', challenge.missingWord)
        : challenge.ayahWithBlank;

    return Scaffold(
      body: KidsSkyBackground(
        isNight: isNight,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'صائد النجوم — أكمل الآية (${_idx + 1}/${_round.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: KidsTheme.textPrimary(isNight),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F5132), Color(0xFF064E3B)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFF3DCA0), width: 2),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        KidsCrescentMascot(size: 46, celebrating: _solved),
                        const SizedBox(width: 8),
                        Text(
                          challenge.surahName,
                          style: const TextStyle(
                            color: Color(0xFFF3DCA0),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      displayedAyah,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'UthmanicHafs',
                        color: Colors.white,
                        fontSize: 28,
                        height: 1.9,
                      ),
                    ),
                  ],
                ),
              ),
              if (_hint != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _hint!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              for (final w in _shuffledOptions) ...[
                KidsBouncyTap(
                  onTap: () => _pickWord(w),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: _solved && w == challenge.missingWord
                          ? const Color(0xFF047857)
                          : const Color(0xFF7C3AED).withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: _solved && w == challenge.missingWord
                            ? const Color(0xFF10B981)
                            : KidsTheme.cardSurface(isNight),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        w,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'UthmanicHafs',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: _solved && w == challenge.missingWord
                              ? Colors.white
                              : KidsTheme.textPrimary(isNight),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_solved)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF8B5CF6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    KidsVoiceService.playPop();
                    if (_idx + 1 < _round.length) {
                      setState(() {
                        _idx += 1;
                        _solved = false;
                        _hint = null;
                        _shuffleCurrentOptions();
                      });
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(
                    _idx + 1 < _round.length
                        ? 'الآية التالية ⭐'
                        : 'أبدعت يا صائد النجوم! 🌟',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
