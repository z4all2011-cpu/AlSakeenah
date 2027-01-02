import 'package:flutter/material.dart';
import '../models/kids_profile.dart';

/// قارئ المصحف المعلّم (روابط بث مباشر موثّقة فعلياً `200 audio/mpeg`).
class KidsTeacherReciter {
  final String id;
  final String name;
  final String subtitle;
  final String baseUrl;

  const KidsTeacherReciter({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.baseUrl,
  });

  String urlForSurah(int surahNumber) {
    final padded = surahNumber.toString().padLeft(3, '0');
    return '$baseUrl$padded.mp3';
  }
}

class KidsDhikrItem {
  final String id;
  final String voiceKey;
  final String title;
  final String text;
  final String childMeaning;
  final IconData icon;
  final Color color;

  String get assetPath => 'assets/kids/adhkar/$id.webp';

  const KidsDhikrItem({
    required this.id,
    required this.voiceKey,
    required this.title,
    required this.text,
    required this.childMeaning,
    required this.icon,
    required this.color,
  });
}

class KidsStoryPuzzle {
  final String id;
  final String voiceKey;
  final String title;
  final String assetPath;
  final List<String> sentences;
  final String lesson;
  final Color accentColor;

  const KidsStoryPuzzle({
    required this.id,
    required this.voiceKey,
    required this.title,
    required this.assetPath,
    required this.sentences,
    required this.lesson,
    required this.accentColor,
  });
}

class KidsLetterItem {
  final String voiceKey;
  final String letter;
  final String word;
  final String emoji;
  final String sentence;
  final Color color;

  String get assetPath => 'assets/kids/letters/$voiceKey.webp';

  const KidsLetterItem({
    required this.voiceKey,
    required this.letter,
    required this.word,
    required this.emoji,
    required this.sentence,
    required this.color,
  });
}

class KidsBadgeItem {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final bool Function(KidsProfile profile) isUnlocked;

  const KidsBadgeItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.isUnlocked,
  });
}

class KidsAvatarOption {
  final String id;
  final String label;
  final IconData icon;
  final Color color;

  String get assetPath => 'assets/kids/ui/avatar_$id.webp';

  const KidsAvatarOption({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
  });
}

/// جميع البيانات المدمجة 100% أوفلاين لركن «براعم السكينة».
class KidsData {
  KidsData._();

  /// روابط بث مباشر تم التحقق من استجابتها `200 audio/mpeg` لجزء عمّ (078..114).
  static const List<KidsTeacherReciter> teacherReciters = [
    KidsTeacherReciter(
      id: 'minshawi_teacher',
      name: 'الشيخ محمد صديق المنشاوي',
      subtitle: 'المصحف المعلّم (بترديد الأطفال)',
      baseUrl: 'https://server10.mp3quran.net/minsh/Almusshaf-Al-Mo-lim/',
    ),
    KidsTeacherReciter(
      id: 'hussary_teacher',
      name: 'الشيخ محمود خليل الحصري',
      subtitle: 'المصحف المعلّم (تجويد متأنٍّ)',
      baseUrl: 'https://server13.mp3quran.net/husr/Almusshaf-Al-Mo-lim/',
    ),
  ];

  static KidsTeacherReciter reciterById(String? id) {
    for (final r in teacherReciters) {
      if (r.id == id) return r;
    }
    return teacherReciters.first;
  }

  static const List<KidsAvatarOption> avatars = [
    KidsAvatarOption(id: 'crescent', label: 'هلال', icon: Icons.nights_stay_rounded, color: Color(0xFFF59E0B)),
    KidsAvatarOption(id: 'star', label: 'نجمة', icon: Icons.star_rounded, color: Color(0xFFEAB308)),
    KidsAvatarOption(id: 'flower', label: 'زهرة', icon: Icons.local_florist_rounded, color: Color(0xFFEC4899)),
    KidsAvatarOption(id: 'bird', label: 'عصفور', icon: Icons.flutter_dash_rounded, color: Color(0xFF0EA5E9)),
    KidsAvatarOption(id: 'leaf', label: 'غصن', icon: Icons.eco_rounded, color: Color(0xFF10B981)),
    KidsAvatarOption(id: 'sun', label: 'شمس', icon: Icons.wb_sunny_rounded, color: Color(0xFFF97316)),
  ];

  static KidsAvatarOption avatarById(String id) {
    for (final a in avatars) {
      if (a.id == id) return a;
    }
    return avatars.first;
  }

  /// عبارات تشجيعية معرّفة صوتياً (`praise_01`..`praise_05`) للتسجيل البشري اللاحق.
  static const List<({String voiceKey, String text})> praisePhrases = [
    (voiceKey: 'praise_01', text: 'أَحْسَنْتَ يَا بَطَلُ!'),
    (voiceKey: 'praise_02', text: 'مَا شَاءَ اللَّهُ! إِجَابَةٌ رَائِعَةٌ!'),
    (voiceKey: 'praise_03', text: 'بَارَكَ اللَّهُ فِيكَ يَا صَغِيرِي!'),
    (voiceKey: 'praise_04', text: 'مُمْتَازٌ! نَجْمَةٌ جَدِيدَةٌ تَضِيءُ حَدِيقَتَكَ!'),
    (voiceKey: 'praise_05', text: 'رَائِعٌ جِدّاً! وَاصِلِ التَّمَيُّزَ يَا بَطَلَ السَّكِينَةِ!'),
  ];

  /// 14 بطاقة مواقف يومية مشكولة بالكامل مع شرح لطيف يناسب الطفل.
  static const List<KidsDhikrItem> dailyAdhkar = [
    KidsDhikrItem(
      id: 'kd_wake',
      voiceKey: 'dhikr_01',
      title: 'عند الاستيقاظ',
      text: 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
      childMeaning: 'نشكر الله في الصباح لأنّه حفظنا في نومنا وأيقظنا بخير.',
      icon: Icons.wb_sunny_rounded,
      color: Color(0xFFF59E0B),
    ),
    KidsDhikrItem(
      id: 'kd_before_eat',
      voiceKey: 'dhikr_02',
      title: 'قبل الأكل',
      text: 'بِسْمِ اللَّهِ',
      childMeaning: 'نبدأ طعامنا باسم الله ليبارك لنا فيه ويزيدنا قوّة.',
      icon: Icons.restaurant_rounded,
      color: Color(0xFF10B981),
    ),
    KidsDhikrItem(
      id: 'kd_after_eat',
      voiceKey: 'dhikr_03',
      title: 'بعد الأكل',
      text: 'الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
      childMeaning: 'نشكر الله الكريم على النعمة اللذيذة التي أكلناها.',
      icon: Icons.emoji_food_beverage_rounded,
      color: Color(0xFF14B8A6),
    ),
    KidsDhikrItem(
      id: 'kd_enter_home',
      voiceKey: 'dhikr_04',
      title: 'دخول المنزل',
      text: 'بِسْمِ اللَّهِ وَلَجْنَا، وَبِسْمِ اللَّهِ خَرَجْنَا، وَعَلَى اللَّهِ رَبِّنَا تَوَكَّلْنَا',
      childMeaning: 'ندخل بيتنا بذكر الله ونسلّم على أهلنا بابتسامة جميلة.',
      icon: Icons.home_rounded,
      color: Color(0xFF0EA5E9),
    ),
    KidsDhikrItem(
      id: 'kd_leave_home',
      voiceKey: 'dhikr_05',
      title: 'الخروج من المنزل',
      text: 'بِسْمِ اللَّهِ، تَوَكَّلْتُ عَلَى اللَّهِ، وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      childMeaning: 'نطلب من الله أن يحفظنا في طريقنا حتى نعود بسلام.',
      icon: Icons.directions_walk_rounded,
      color: Color(0xFF3B82F6),
    ),
    KidsDhikrItem(
      id: 'kd_car',
      voiceKey: 'dhikr_06',
      title: 'ركوب السيارة',
      text: 'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ',
      childMeaning: 'نشكر الله الذي جعل لنا السيارة تسهل علينا السفر والرحلات.',
      icon: Icons.directions_car_rounded,
      color: Color(0xFF6366F1),
    ),
    KidsDhikrItem(
      id: 'kd_sleep',
      voiceKey: 'dhikr_07',
      title: 'قبل النوم',
      text: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
      childMeaning: 'ننام مطمئنين بحفظ الله ورعايته طوال الليل.',
      icon: Icons.bedtime_rounded,
      color: Color(0xFF8B5CF6),
    ),
    KidsDhikrItem(
      id: 'kd_sneeze',
      voiceKey: 'dhikr_08',
      title: 'عند العطاس',
      text: 'الْحَمْدُ لِلَّهِ',
      childMeaning: 'نحمد الله بعد العطاس، ومن يسمعنا يقول لنا: يرحمك الله.',
      icon: Icons.air_rounded,
      color: Color(0xFF06B6D4),
    ),
    KidsDhikrItem(
      id: 'kd_rain',
      voiceKey: 'dhikr_09',
      title: 'عند نزول المطر',
      text: 'اللَّهُمَّ صَيِّباً نَافِعاً',
      childMeaning: 'ندعو الله أن يجعل المطر خيراً وبركة للناس والأشجار.',
      icon: Icons.water_drop_rounded,
      color: Color(0xFF0284C7),
    ),
    KidsDhikrItem(
      id: 'kd_sick',
      voiceKey: 'dhikr_10',
      title: 'عند زيارة المريض',
      text: 'لَا بَأْسَ، طَهُورٌ إِنْ شَاءَ اللَّهُ',
      childMeaning: 'نُدخل السرور على قلب المريض وندعو الله أن يشفيه سريعاً.',
      icon: Icons.favorite_rounded,
      color: Color(0xFFEC4899),
    ),
    KidsDhikrItem(
      id: 'kd_parents',
      voiceKey: 'dhikr_11',
      title: 'دعاء للوالدين',
      text: 'رَبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيراً',
      childMeaning: 'ندعو لأمنا وأبينا بالخير والرحمة لأنهما يحباننا ويرعياننا.',
      icon: Icons.volunteer_activism_rounded,
      color: Color(0xFFF43F5E),
    ),
    KidsDhikrItem(
      id: 'kd_wudu_before',
      voiceKey: 'dhikr_12',
      title: 'قبل الوضوء',
      text: 'بِسْمِ اللَّهِ',
      childMeaning: 'نذكر اسم الله قبل أن نتوضأ لنكون نظيفين ومستعدين للصلاة.',
      icon: Icons.clean_hands_rounded,
      color: Color(0xFF22C55E),
    ),
    KidsDhikrItem(
      id: 'kd_knowledge',
      voiceKey: 'dhikr_13',
      title: 'دعاء طلب العلم',
      text: 'رَبِّ زِدْنِي عِلْماً',
      childMeaning: 'نسأل الله أن يرزقنا الفهم والذكاء والعلم النافع.',
      icon: Icons.school_rounded,
      color: Color(0xFFEA580C),
    ),
    KidsDhikrItem(
      id: 'kd_salawat',
      voiceKey: 'dhikr_14',
      title: 'الصلاة على النبي ﷺ',
      text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      childMeaning: 'نعبّر عن حبّنا لنبينا محمد ﷺ فيصلّي الله علينا عشراً.',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFFD97706),
    ),
  ];

  /// 8 قصص قرآنية ونبوية مبهجة ومضبوطة شرعياً (بدون تجسيد للأنبياء).
  static const List<KidsStoryPuzzle> storyPuzzles = [
    KidsStoryPuzzle(
      id: 'story_01_noah',
      voiceKey: 'puzzle_01',
      title: 'سفينة نوح وسط الأمواج',
      assetPath: 'assets/kids/puzzles/01_noah_ark.webp',
      accentColor: Color(0xFF0EA5E9),
      sentences: [
        'أَمَرَ اللَّهُ نَبِيَّهُ نُوحاً عَلَيْهِ السَّلَامُ أَنْ يَصْنَعَ سَفِينَةً كَبِيرَةً وَمَتِينَةً.',
        'صَبَرَ نُوحٌ كَثِيراً وَأَطَاعَ أَمْرَ اللَّهِ بِكُلِّ إِخْلَاصٍ وَثِقَةٍ.',
        'حَمَلَ فِي السَّفِينَةِ الْمُؤْمِنِينَ وَمِنْ كُلِّ الْحَيَوَانَاتِ زَوْجَيْنِ اثْنَيْنِ.',
        'وَعِنْدَمَا جَاءَ الطُّوفَانُ، حَفِظَ اللَّهُ السَّفِينَةَ تَسِيرُ بِأَمَانٍ فَوْقَ الْأَمْوَاجِ حَتَّى رَسَتْ بِسَلَامٍ.',
      ],
      lesson: 'طاعةُ الله والصبرُ والعملُ المتقن سببُ النجاة والبركة دائماً.',
    ),
    KidsStoryPuzzle(
      id: 'story_02_kaaba',
      voiceKey: 'puzzle_02',
      title: 'الكعبة المشرفة وبئر زمزم',
      assetPath: 'assets/kids/puzzles/02_kaaba_zamzam.webp',
      accentColor: Color(0xFFEAB308),
      sentences: [
        'فِي مَكَّةَ الْمُكَرَّمَةِ، فَجَّرَ اللَّهُ مَاءَ زَمْزَمَ الْمُبَارَكَ رَحْمَةً بِهَاجَرَ وَابْنِهَا إِسْمَاعِيلَ.',
        'وَبَعْدَ سِنِينَ، رَفَعَ إِبْرَاهِيمُ وَإِسْمَاعِيلُ عَلَيْهِمَا السَّلَامُ قَوَاعِدَ الْكَعْبَةِ الْمُشَرَّفَةِ.',
        'كَانَا يَدْعُوَانِ اللَّهَ قَائِلَيْنِ: رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ الْعَلِيمُ.',
        'وَأَصْبَحَتِ الْكَعْبَةُ قِبْلَةَ الْمُسْلِمِينَ فِي كُلِّ مَكَانٍ يَتَّجِهُونَ إِلَيْهَا فِي صَلَاتِهِمْ.',
      ],
      lesson: 'التوكلُ على الله يفتح أبواب الرزق والبركة مثل ماء زمزم المبارك.',
    ),
    KidsStoryPuzzle(
      id: 'story_03_hudhud',
      voiceKey: 'puzzle_03',
      title: 'هدهد سليمان والرسالة',
      assetPath: 'assets/kids/puzzles/03_hudhud_sulaiman.webp',
      accentColor: Color(0xFFEA580C),
      sentences: [
        'عَلَّمَ اللَّهُ نَبِيَّهُ سُلَيْمَانَ عَلَيْهِ السَّلَامُ لُغَةَ الطَّيْرِ وَالْحَيَوَانَاتِ.',
        'ذَاتَ يَوْمٍ، حَلَّقَ الْهُدْهُدُ بَعِيداً وَجَاءَ بِخَبَرٍ مُهِمٍّ عَنْ مَمْلَكَةِ سَبَأٍ.',
        'أَرْسَلَ سُلَيْمَانُ مَعَ الْهُدْهُدِ رِسَالَةً كَرِيمَةً تَبْدَأُ بِـ: بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ.',
        'أَدَّى الْهُدْهُدُ أَمَانَتَهُ بِإِتْقَانٍ وَسُرْعَةٍ، فَكَانَ سَبَباً فِي هِدَايَةِ قَوْمٍ كَثِيرِينَ.',
      ],
      lesson: 'الأمانةُ في نقل الكلامِ وحبُّ الخير للناس يصنعان أثراً عظيماً مهما كان صغرنا.',
    ),
    KidsStoryPuzzle(
      id: 'story_04_ants',
      voiceKey: 'puzzle_04',
      title: 'وادي النمل والتعاون',
      assetPath: 'assets/kids/puzzles/04_valley_of_ants.webp',
      accentColor: Color(0xFF22C55E),
      sentences: [
        'فِي وَادٍ أَخْضَرَ جَمِيلٍ، كَانَتِ النَّمْلَاتُ تَعْمَلُ بِنَشَاطٍ وَتَعَاوُنٍ كُلَّ يَوْمٍ.',
        'عِنْدَمَا رَأَتْ نَمْلَةٌ ذَكِيَّةٌ جَيْشَ سُلَيْمَانَ قَادِماً، نَادَتْ أَخَوَاتِهَا لِيَدْخُلْنَ مَسَاكِنَهُنَّ بِأَمَانٍ.',
        'سَمِعَ سُلَيْمَانُ كَلَامَ النَّمْلَةِ فَتَبَسَّمَ ضَاحِكاً وَشَكَرَ اللَّهَ عَلَى نِعْمَتِهِ.',
        'وَحَرَصَ عَلَى حِمَايَةِ النَّمْلِ وَعَدَمِ إِيذَاءِ أَيِّ مَخْلُوقٍ صَغِيرٍ.',
      ],
      lesson: 'التعاونُ والاهتمامُ بسلامة الآخرين والرحمةُ بالمخلوقات صفاتٌ يحبّها الله.',
    ),
    KidsStoryPuzzle(
      id: 'story_05_ababil',
      voiceKey: 'puzzle_05',
      title: 'أصحاب الفيل والطير الأبابيل',
      assetPath: 'assets/kids/puzzles/05_ababil_elephants.webp',
      accentColor: Color(0xFFD97706),
      sentences: [
        'أَرَادَ أَبْرَهَةُ الْأَشْرَمُ أَنْ يَهْدِمَ الْكَعْبَةَ بِجَيْشٍ فِيهِ فِيلٌ عَظِيمٌ.',
        'لَكِنَّ الْفِيلَ بَرَكَ فِي مَكَانِهِ وَرَفَضَ التَّقَدُّمَ نَحْوَ بَيْتِ اللَّهِ الْحَرَامِ.',
        'فَأَرْسَلَ اللَّهُ طَيْراً أَبَابِيلَ تَحْمِي الْكَعْبَةَ وَتُبْعِدُ الْمُعْتَدِينَ عَنْهَا.',
        'وَحَفِظَ اللَّهُ بَيْتَهُ الْحَرَامَ آمِناً، وَفِي ذَلِكَ الْعَامِ وُلِدَ نَبِيُّنَا مُحَمَّدٌ ﷺ.',
      ],
      lesson: 'اللهُ قويٌّ قادرٌ يحفظ بيته الحرام ويحمي عباده المؤمنين دائماً.',
    ),
    KidsStoryPuzzle(
      id: 'story_06_whale',
      voiceKey: 'puzzle_06',
      title: 'الحوت والبحر — تسبيح يونس',
      assetPath: 'assets/kids/puzzles/06_whale_sea.webp',
      accentColor: Color(0xFF2563EB),
      sentences: [
        'ابْتَلَعَ حُوتٌ ضَخْمٌ نَبِيَّ اللَّهِ يُونُسَ عَلَيْهِ السَّلَامُ فِي ظُلُمَاتِ الْبَحْرِ اللَّيْلِيِّ.',
        'فَلَمْ يَيْأَسْ يُونُسُ، بَلْ نَادَى رَبَّهُ بِتَسْبِيحٍ صَادِقٍ وَدُعَاءٍ خَاشِعٍ.',
        'قَالَ: لَا إِلَٰهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ.',
        'فَاسْتَجَابَ اللَّهُ دُعَاءَهُ وَأَمَرَ الْحُوتَ أَنْ يُخْرِجَهُ سَالِماً إِلَى الشَّاطِئِ.',
      ],
      lesson: 'التسبيحُ والدعاءُ بصدقٍ يُفرّجان الكرب ويملآن القلب طمأنينةً وأملاً.',
    ),
    KidsStoryPuzzle(
      id: 'story_07_qaswa',
      voiceKey: 'puzzle_07',
      title: 'الناقة القصواء والمسجد النبوي',
      assetPath: 'assets/kids/puzzles/07_qaswa_madinah.webp',
      accentColor: Color(0xFF059669),
      sentences: [
        'عِنْدَمَا وَصَلَ النَّبِيُّ ﷺ إِلَى الْمَدِينَةِ الْمُنَوَّرَةِ، اسْتَقْبَلَهُ أَهْلُهَا بِالْفَرَحِ وَالْمَحَبَّةِ.',
        'طَلَبَ كُلُّ وَاحِدٍ أَنْ يَسْتَضِيفَ النَّبِيَّ ﷺ، فَقَالَ: دَعُوا النَّاقَةَ فَإِنَّهَا مَأْمُورَةٌ.',
        'سَارَتِ النَّاقَةُ الْقَصْوَاءُ بِهُدُوءٍ حَتَّى بَرَكَتْ فِي مَكَانٍ مُبَارَكٍ.',
        'وَفِي ذَلِكَ الْمَكَانِ بُنِيَ الْمَسْجِدُ النَّبَوِيُّ الشَّرِيفُ مَنَارَةً لِلْعِلْمِ وَالصَّلَاةِ.',
      ],
      lesson: 'المسجدُ بيتُ الله ومكانُ المحبة والتعاون والسكينة لجميع المسلمين.',
    ),
    KidsStoryPuzzle(
      id: 'story_08_kindness',
      voiceKey: 'puzzle_08',
      title: 'الرفق بالحيوان',
      assetPath: 'assets/kids/puzzles/08_kindness_cat.webp',
      accentColor: Color(0xFFF97316),
      sentences: [
        'عَلَّمَنَا نَبِيُّنَا مُحَمَّدٌ ﷺ أَنَّ الرَّحْمَةَ تَشْمَلُ كُلَّ كَائِنٍ حَيٍّ عَلَى الْأَرْضِ.',
        'فَعِنْدَمَا نَسْقِي قِطَّةً عَطْشَانَةً أَوْ نُطْعِمُ عُصْفُوراً صَغِيراً، يَفْرَحُ اللَّهُ بِعَمَلِنَا.',
        'قَالَ رَسُولُ اللَّهِ ﷺ: فِي كُلِّ كَبِدٍ رَطْبَةٍ أَجْرٌ.',
        'فَلْنَكُنْ دَائِماً رُحَمَاءَ بِالْحَيَوَانَاتِ وَنَحْفَظْ جَمَالَ الطَّبِيعَةِ مِنْ حَوْلِنَا.',
      ],
      lesson: 'الرفقُ بالحيواناتِ والرحمةُ بها سببٌ لنيل محبة الله والأجر العظيم.',
    ),
  ];

  /// 28 حرفاً عربياً بألوان مبهجة ورسوم تعبيرية وكلمات إسلامية وطبيعية لطيفة لعمر 2–4+.
  static const List<KidsLetterItem> arabicLetters = [
    KidsLetterItem(voiceKey: 'letter_01', letter: 'أ', word: 'أَرْنَب', emoji: '🐇', sentence: 'أَلِفٌ أَرْنَبٌ لَطِيفٌ يَقْفِزُ فِي الْحَدِيقَةِ', color: Color(0xFFEF4444)),
    KidsLetterItem(voiceKey: 'letter_02', letter: 'ب', word: 'بَيْتُ اللَّه', emoji: '🕋', sentence: 'بَاءٌ بَيْتُ اللَّهِ الْكَعْبَةُ الْمُشَرَّفَةُ', color: Color(0xFFF97316)),
    KidsLetterItem(voiceKey: 'letter_03', letter: 'ت', word: 'تَمْر', emoji: '🌴', sentence: 'تَاءٌ تَمْرٌ حُلْوٌ نَأْكُلُهُ وَنَقُولُ بِسْمِ اللَّهِ', color: Color(0xFFF59E0B)),
    KidsLetterItem(voiceKey: 'letter_04', letter: 'ث', word: 'ثَوْب', emoji: '👕', sentence: 'ثَاءٌ ثَوْبٌ نَظِيفٌ نَلْبَسُهُ لِلصَّلَاةِ', color: Color(0xFF10B981)),
    KidsLetterItem(voiceKey: 'letter_05', letter: 'ج', word: 'جَمَل', emoji: '🐪', sentence: 'جِيمٌ جَمَلٌ صَبُورٌ يَسِيرُ فِي الصَّحْرَاءِ', color: Color(0xFF14B8A6)),
    KidsLetterItem(voiceKey: 'letter_06', letter: 'ح', word: 'حَمَامَة', emoji: '🕊️', sentence: 'حَاءٌ حَمَامَةٌ بَيْضَاءُ تَطِيرُ بِسَلَامٍ', color: Color(0xFF0EA5E9)),
    KidsLetterItem(voiceKey: 'letter_07', letter: 'خ', word: 'خَيْر', emoji: '🎁', sentence: 'خَاءٌ خَيْرٌ نَفْعَلُهُ كُلَّ يَوْمٍ لِلنَّاسِ', color: Color(0xFF3B82F6)),
    KidsLetterItem(voiceKey: 'letter_08', letter: 'د', word: 'دُعَاء', emoji: '🤲', sentence: 'دَالٌ دُعَاءٌ نَرْفَعُ بِهِ أَيْدِيَنَا إِلَى اللَّهِ', color: Color(0xFF6366F1)),
    KidsLetterItem(voiceKey: 'letter_09', letter: 'ذ', word: 'ذِكْر', emoji: '📿', sentence: 'ذَالٌ ذِكْرُ اللَّهِ تَطْمَئِنُّ بِهِ الْقُلُوبُ', color: Color(0xFF8B5CF6)),
    KidsLetterItem(voiceKey: 'letter_10', letter: 'ر', word: 'رَحْمَة', emoji: '💗', sentence: 'رَاءٌ رَحْمَةٌ نُعَامِلُ بِهَا كُلَّ مَخْلُوقٍ', color: Color(0xFFA855F7)),
    KidsLetterItem(voiceKey: 'letter_11', letter: 'ز', word: 'زَمْزَم', emoji: '💧', sentence: 'زَايٌ زَمْزَمُ مَاءٌ مُبَارَكٌ مِنْ مَكَّةَ', color: Color(0xFFEC4899)),
    KidsLetterItem(voiceKey: 'letter_12', letter: 'س', word: 'سَمَاء', emoji: '🌌', sentence: 'سِينٌ سَمَاءٌ زَرْقَاءُ خَلَقَهَا اللَّهُ الْعَظِيمُ', color: Color(0xFFF43F5E)),
    KidsLetterItem(voiceKey: 'letter_13', letter: 'ش', word: 'شَمْس', emoji: '☀️', sentence: 'شِينٌ شَمْسٌ مُشْرِقَةٌ تُضِيءُ الصَّبَاحَ', color: Color(0xFFEA580C)),
    KidsLetterItem(voiceKey: 'letter_14', letter: 'ص', word: 'صَلَاة', emoji: '🕌', sentence: 'صَادٌ صَلَاةٌ نُحَافِظُ عَلَيْهَا كُلَّ يَوْمٍ', color: Color(0xFF059669)),
    KidsLetterItem(voiceKey: 'letter_15', letter: 'ض', word: 'ضَوْء', emoji: '💡', sentence: 'ضَادٌ ضَوْءٌ جَمِيلٌ يَمْلَأُ حَيَاتَنَا نُوراً', color: Color(0xFF0284C7)),
    KidsLetterItem(voiceKey: 'letter_16', letter: 'ط', word: 'طَيْر', emoji: '🐦', sentence: 'طَاءٌ طَيْرٌ صَغِيرٌ يُسَبِّحُ اللَّهَ صَبَاحاً', color: Color(0xFF2563EB)),
    KidsLetterItem(voiceKey: 'letter_17', letter: 'ظ', word: 'ظِلّ', emoji: '🌳', sentence: 'ظَاءٌ ظِلُّ الشَّجَرَةِ يُرِيحُنَا فِي الصَّيْفِ', color: Color(0xFF4F46E5)),
    KidsLetterItem(voiceKey: 'letter_18', letter: 'ع', word: 'عَسَل', emoji: '🍯', sentence: 'عَيْنٌ عَسَلٌ شِفَاءٌ وَطَعْمُهُ لَذِيذٌ', color: Color(0xFFD97706)),
    KidsLetterItem(voiceKey: 'letter_19', letter: 'غ', word: 'غَيْمَة', emoji: '☁️', sentence: 'غَيْنٌ غَيْمَةٌ بَيْضَاءُ تَحْمِلُ الْمَطَرَ', color: Color(0xFF0891B2)),
    KidsLetterItem(voiceKey: 'letter_20', letter: 'ف', word: 'فَانُوس', emoji: '🏮', sentence: 'فَاءٌ فَانُوسٌ مُضِيءٌ يُزَيِّنُ لَيَالِيَ رَمَضَانَ', color: Color(0xFF7C3AED)),
    KidsLetterItem(voiceKey: 'letter_21', letter: 'ق', word: 'قُرْآن', emoji: '📖', sentence: 'قَافٌ قُرْآنٌ كَرِيمٌ نُحِبُّ قِرَاءَتَهُ وَحِفْظَهُ', color: Color(0xFF15803D)),
    KidsLetterItem(voiceKey: 'letter_22', letter: 'ك', word: 'كَعْبَة', emoji: '🕋', sentence: 'كَافٌ كَعْبَةٌ مُشَرَّفَةٌ قِبْلَةُ الْمُسْلِمِينَ', color: Color(0xFFCA8A04)),
    KidsLetterItem(voiceKey: 'letter_23', letter: 'ل', word: 'لَيْل', emoji: '🌃', sentence: 'لَامٌ لَيْلٌ هَادِئٌ نَقُولُ فِيهِ أَذْكَارَ النَّوْمِ', color: Color(0xFF1D4ED8)),
    KidsLetterItem(voiceKey: 'letter_24', letter: 'م', word: 'مَسْجِد', emoji: '🕌', sentence: 'مِيمٌ مَسْجِدٌ نُصَلِّي فِيهِ بِسَكِينَةٍ', color: Color(0xFF0F766E)),
    KidsLetterItem(voiceKey: 'letter_25', letter: 'ن', word: 'نَجْمَة', emoji: '⭐', sentence: 'نُونٌ نَجْمَةٌ لَامِعَةٌ فِي السَّمَاءِ', color: Color(0xFFE11D48)),
    KidsLetterItem(voiceKey: 'letter_26', letter: 'هـ', word: 'هِلَال', emoji: '🌙', sentence: 'هَاءٌ هِلَالٌ مُبْتَسِمٌ يُرَافِقُنَا فِي السَّكِينَةِ', color: Color(0xFFD97706)),
    KidsLetterItem(voiceKey: 'letter_27', letter: 'و', word: 'وَرْدَة', emoji: '🌹', sentence: 'وَاوٌ وَرْدَةٌ جَمِيلَةٌ تَنْمُو فِي حَدِيقَةِ الْحَسَنَاتِ', color: Color(0xFFDB2777)),
    KidsLetterItem(voiceKey: 'letter_28', letter: 'ي', word: 'يَد', emoji: '🤝', sentence: 'يَاءٌ يَدٌ كَرِيمَةٌ تُسَاعِدُ الْآخَرِينَ بِحُبٍّ', color: Color(0xFF16A34A)),
  ];

  /// 11 وساماً تحفيزياً للطفل.
  static final List<KidsBadgeItem> badges = [
    KidsBadgeItem(
      id: 'b_first_surah',
      title: 'أول سورة',
      description: 'حفظ أول سورة من جزء عمّ',
      icon: Icons.auto_stories_rounded,
      color: const Color(0xFF10B981),
      isUnlocked: (p) => p.memorizedSurahs.isNotEmpty,
    ),
    KidsBadgeItem(
      id: 'b_five_surahs',
      title: 'حافظ 5 سور',
      description: 'إتمام حفظ 5 سور من جزء عمّ',
      icon: Icons.workspace_premium_rounded,
      color: const Color(0xFF059669),
      isUnlocked: (p) => p.memorizedSurahs.length >= 5,
    ),
    KidsBadgeItem(
      id: 'b_juz_amma',
      title: 'نجم جزء عمّ',
      description: 'حفظ 15 سورة أو أكثر من جزء عمّ',
      icon: Icons.military_tech_rounded,
      color: const Color(0xFFEAB308),
      isUnlocked: (p) => p.memorizedSurahs.length >= 15,
    ),
    KidsBadgeItem(
      id: 'b_wudu',
      title: 'متقن الوضوء',
      description: 'ترتيب خطوات الوضوء بنجاح',
      icon: Icons.water_drop_rounded,
      color: const Color(0xFF06B6D4),
      isUnlocked: (p) => p.wuduMastered,
    ),
    KidsBadgeItem(
      id: 'b_adhkar',
      title: 'الذاكر الصغير',
      description: 'قول 5 أذكار يومية',
      icon: Icons.wb_sunny_rounded,
      color: const Color(0xFFF97316),
      isUnlocked: (p) => p.completedAdhkarToday.length >= 5,
    ),
    KidsBadgeItem(
      id: 'b_puzzle',
      title: 'بطل القصص',
      description: 'إكمال 3 قصص بازل ممتعة',
      icon: Icons.extension_rounded,
      color: const Color(0xFF0EA5E9),
      isUnlocked: (p) => p.completedPuzzles.length >= 3,
    ),
    KidsBadgeItem(
      id: 'b_all_puzzles',
      title: 'حكواتي السكينة',
      description: 'إكمال جميع قصص البازل الثمانية',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF2563EB),
      isUnlocked: (p) => p.completedPuzzles.length >= 8,
    ),
    KidsBadgeItem(
      id: 'b_bedtime',
      title: 'محبّ القصص',
      description: 'إتمام 3 قصص قبل النوم',
      icon: Icons.bedtime_rounded,
      color: const Color(0xFF6366F1),
      isUnlocked: (p) => p.completedBedtimeStories.length >= 3,
    ),
    KidsBadgeItem(
      id: 'b_quiz',
      title: 'نجم المسابقات',
      description: 'إكمال 3 جولات في العب وتعلّم',
      icon: Icons.emoji_events_rounded,
      color: const Color(0xFFD97706),
      isUnlocked: (p) => p.quizRoundsCompleted >= 3,
    ),
    KidsBadgeItem(
      id: 'b_letters',
      title: 'صديق الحروف',
      description: 'استكشاف 10 حروف مضيئة',
      icon: Icons.abc_rounded,
      color: const Color(0xFF8B5CF6),
      isUnlocked: (p) => p.exploredLetters.length >= 10,
    ),
    KidsBadgeItem(
      id: 'b_garden',
      title: 'بستاني الحسنات',
      description: 'جمع 20 نجمة في حديقة الحسنات',
      icon: Icons.local_florist_rounded,
      color: const Color(0xFFEC4899),
      isUnlocked: (p) => p.stars >= 20,
    ),
  ];
}
