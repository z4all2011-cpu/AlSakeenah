import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/kids_profile.dart';

enum KidsQuizCategory {
  pillars,
  prophets,
  seerah,
  quranManners;

  String get arabicTitle {
    switch (this) {
      case KidsQuizCategory.pillars:
        return 'أركان الإسلام والإيمان';
      case KidsQuizCategory.prophets:
        return 'قصص الأنبياء';
      case KidsQuizCategory.seerah:
        return 'السيرة والصحابة';
      case KidsQuizCategory.quranManners:
        return 'القرآن والآداب';
    }
  }

  IconData get icon {
    switch (this) {
      case KidsQuizCategory.pillars:
        return Icons.mosque_rounded;
      case KidsQuizCategory.prophets:
        return Icons.auto_stories_rounded;
      case KidsQuizCategory.seerah:
        return Icons.star_rounded;
      case KidsQuizCategory.quranManners:
        return Icons.menu_book_rounded;
    }
  }

  String get assetPath {
    switch (this) {
      case KidsQuizCategory.pillars:
        return 'assets/kids/ui/cat_pillars.webp';
      case KidsQuizCategory.prophets:
        return 'assets/kids/ui/cat_prophets.webp';
      case KidsQuizCategory.seerah:
        return 'assets/kids/ui/cat_seerah.webp';
      case KidsQuizCategory.quranManners:
        return 'assets/kids/ui/cat_quran.webp';
    }
  }

  Color get color {
    switch (this) {
      case KidsQuizCategory.pillars:
        return const Color(0xFF059669);
      case KidsQuizCategory.prophets:
        return const Color(0xFF0EA5E9);
      case KidsQuizCategory.seerah:
        return const Color(0xFFF59E0B);
      case KidsQuizCategory.quranManners:
        return const Color(0xFF8B5CF6);
    }
  }
}

class KidsQuizQuestion {
  final String id;
  final KidsQuizCategory category;
  final KidsAdaptiveLevel difficulty;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const KidsQuizQuestion({
    required this.id,
    required this.category,
    required this.difficulty,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  /// يخلط ترتيب الخيارات عشوائياً مع تحديث مؤشر الإجابة الصحيحة ديناميكياً
  /// حتى لا تكون الإجابة الصحيحة ثابتة عند الفهرس 0 أبداً.
  KidsQuizQuestion shuffled([math.Random? random]) {
    final rng = random ?? math.Random();
    final indexed = List.generate(
      options.length,
      (i) => (text: options[i], isCorrect: i == correctIndex),
    )..shuffle(rng);
    return KidsQuizQuestion(
      id: id,
      category: category,
      difficulty: difficulty,
      question: question,
      options: indexed.map((e) => e.text).toList(),
      correctIndex: indexed.indexWhere((e) => e.isCorrect),
      explanation: explanation,
    );
  }
}

class KidsAyahCompleteChallenge {
  final String id;
  final int surahNumber;
  final String surahName;
  final String ayahWithBlank;
  final String missingWord;
  final List<String> options;

  const KidsAyahCompleteChallenge({
    required this.id,
    required this.surahNumber,
    required this.surahName,
    required this.ayahWithBlank,
    required this.missingWord,
    required this.options,
  });
}

/// بنك المسابقات الإسلامية المراجَع بدقة شرعية (100 سؤال بالضبط = 25 لكل محور)
/// + تحديات «صائد النجوم — أكمل الآية» من قصار سور جزء عمّ.
class KidsQuizData {
  KidsQuizData._();

  static const List<KidsQuizQuestion> allQuestions = [
    // =========================================================================
    // المحور 1: أركان الإسلام والإيمان (25 سؤالاً: q001 .. q025)
    // =========================================================================
    KidsQuizQuestion(
      id: 'q001',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'كم عدد أركان الإسلام؟',
      options: ['ثلاثة أركان', 'خمسة أركان', 'سبعة أركان'],
      correctIndex: 1,
      explanation: 'أركان الإسلام خمسة: الشهادتان، الصلاة، الزكاة، صوم رمضان، وحج البيت.',
    ),
    KidsQuizQuestion(
      id: 'q002',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'كم عدد الصلوات المفروضة في اليوم والليلة؟',
      options: ['ثلاث صلوات', 'أربع صلوات', 'خمس صلوات'],
      correctIndex: 2,
      explanation: 'فرض الله علينا خمس صلوات يومياً: الفجر، الظهر، العصر، المغرب، والعشاء.',
    ),
    KidsQuizQuestion(
      id: 'q003',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما هو أول ركن من أركان الإسلام؟',
      options: ['الشهادتان', 'الصيام', 'الحج'],
      correctIndex: 0,
      explanation: 'أول أركان الإسلام شهادة أن لا إله إلا الله وأن محمداً رسول الله ﷺ.',
    ),
    KidsQuizQuestion(
      id: 'q004',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'في أي شهر يصوم المسلمون؟',
      options: ['شوال', 'رمضان', 'رجب'],
      correctIndex: 1,
      explanation: 'يصوم المسلمون شهر رمضان المبارك الذي أُنزل فيه القرآن الكريم.',
    ),
    KidsQuizQuestion(
      id: 'q005',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'إلى أين يتّجه المسلم في صلاته؟',
      options: ['إلى الكعبة المشرفة', 'إلى البحر', 'إلى الشرق دائماً'],
      correctIndex: 0,
      explanation: 'الكعبة المشرفة في مكة المكرمة هي قبلة المسلمين جميعاً في الصلاة.',
    ),
    KidsQuizQuestion(
      id: 'q006',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ماذا نفعل قبل أن نصلي؟',
      options: ['نتوضأ بالماء الطاهر', 'ننام قليلاً', 'نلعب بالكرة'],
      correctIndex: 0,
      explanation: 'الوضوء شرط لصحة الصلاة، وهو يطهرنا قبل الوقوف بين يدي الله.',
    ),
    KidsQuizQuestion(
      id: 'q007',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'كم عدد ركعات صلاة الفجر؟',
      options: ['ركعتان', 'ثلاث ركعات', 'أربع ركعات'],
      correctIndex: 0,
      explanation: 'صلاة الفجر ركعتان مباركتان نصليهما في أول الصباح.',
    ),
    KidsQuizQuestion(
      id: 'q008',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو خالق السماوات والأرض وكل شيء؟',
      options: ['الله وحده لا شريك له', 'النجوم', 'الشمس'],
      correctIndex: 0,
      explanation: 'الله تعالى هو الخالق الرازق الذي خلق كل شيء وأحسن خلقه.',
    ),
    KidsQuizQuestion(
      id: 'q009',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'كم عدد أركان الإيمان؟',
      options: ['خمسة أركان', 'ستة أركان', 'أربعة أركان'],
      correctIndex: 1,
      explanation: 'أركان الإيمان ستة: الإيمان بالله، وملائكته، وكتبه، ورسله، واليوم الآخر، والقدر خيره وشره.',
    ),
    KidsQuizQuestion(
      id: 'q010',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'كم عدد ركعات صلاة المغرب؟',
      options: ['ركعتان', 'ثلاث ركعات', 'أربع ركعات'],
      correctIndex: 1,
      explanation: 'صلاة المغرب ثلاث ركعات نؤديها بعد غروب الشمس مباشرة.',
    ),
    KidsQuizQuestion(
      id: 'q011',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو الملَك الذي ينزل بالوحي على الأنبياء؟',
      options: ['جبريل عليه السلام', 'ميكائيل عليه السلام', 'إسرافيل عليه السلام'],
      correctIndex: 0,
      explanation: 'جبريل عليه السلام هو أمين الوحي الذي نزل بالقرآن على نبينا محمد ﷺ.',
    ),
    KidsQuizQuestion(
      id: 'q012',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هي الركن الثالث من أركان الإسلام وفيها مساعدة للفقراء؟',
      options: ['الزكاة', 'الصلاة', 'الشهادتان'],
      correctIndex: 0,
      explanation: 'الزكاة حق مالي يخرجه الغني للفقراء والمحتاجين فتنتشر الرحمة والتكافل.',
    ),
    KidsQuizQuestion(
      id: 'q013',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'في أي مدينة يؤدي المسلمون فريضة الحج؟',
      options: ['مكة المكرمة', 'دمشق', 'القاهرة'],
      correctIndex: 0,
      explanation: 'يؤدي المسلمون الحج في مكة المكرمة والمشاعر المقدسة لمن استطاع إليه سبيلاً.',
    ),
    KidsQuizQuestion(
      id: 'q014',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ماذا نقول في الركوع؟',
      options: ['سبحان ربي العظيم', 'سبحان ربي الأعلى', 'رب اغفر لي'],
      correctIndex: 0,
      explanation: 'في الركوع نقول: «سبحان ربي العظيم»، وفي السجود نقول: «سبحان ربي الأعلى».',
    ),
    KidsQuizQuestion(
      id: 'q015',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ماذا نقول في السجود؟',
      options: ['سبحان ربي الأعلى', 'سمع الله لمن حمده', 'السلام عليكم'],
      correctIndex: 0,
      explanation: 'في السجود نكون أقرب ما نكون إلى الله ونقول: «سبحان ربي الأعلى».',
    ),
    KidsQuizQuestion(
      id: 'q016',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'كم عدد ركعات صلاة الظهر والعصر والعشاء لكل واحدة منها؟',
      options: ['أربع ركعات', 'ركعتان', 'ثلاث ركعات'],
      correctIndex: 0,
      explanation: 'الظهر أربع ركعات، والعصر أربع ركعات، والعشاء أربع ركعات.',
    ),
    KidsQuizQuestion(
      id: 'q017',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما معنى الإحسان كما علّمنا النبي ﷺ؟',
      options: [
        'أن تعبد الله كأنك تراه',
        'أن تصلي سريعاً',
        'أن تنام مبكراً فقط',
      ],
      correctIndex: 0,
      explanation: 'الإحسان أن تعبد الله كأنك تراه، فإن لم تكن تراه فإنه يراك.',
    ),
    KidsQuizQuestion(
      id: 'q018',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما هي السورة التي لا تصح الصلاة بدون قراءتها في كل ركعة؟',
      options: ['سورة الفاتحة', 'سورة الإخلاص', 'سورة الكوثر'],
      correctIndex: 0,
      explanation: 'سورة الفاتحة ركن من أركان الصلاة وتُقرأ في كل ركعة.',
    ),
    KidsQuizQuestion(
      id: 'q019',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما اسم الليلة المباركة في رمضان التي هي خير من ألف شهر؟',
      options: ['ليلة القدر', 'ليلة العيد', 'ليلة النصف من رجب'],
      correctIndex: 0,
      explanation: 'ليلة القدر في العشر الأواخر من رمضان، والعمل الصالح فيها خير من ألف شهر.',
    ),
    KidsQuizQuestion(
      id: 'q020',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'أيّ صلاةٍ تكون ركعتين وتُسبق بخطبتين في أسبوعنا؟',
      options: ['صلاة الجمعة', 'صلاة العصر', 'صلاة المغرب'],
      correctIndex: 0,
      explanation: 'صلاة الجمعة ركعتان في جماعة بعد خطبتي الإمام، ويوم الجمعة عيد الأسبوع.',
    ),
    KidsQuizQuestion(
      id: 'q021',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'كم شوطاً يطوف المسلم حول الكعبة المشرفة؟',
      options: ['سبعة أشواط', 'خمسة أشواط', 'ثلاثة أشواط'],
      correctIndex: 0,
      explanation: 'الطواف حول الكعبة سبعة أشواط تبدأ وتنتهي عند الحجر الأسود.',
    ),
    KidsQuizQuestion(
      id: 'q022',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما هو أعظم ركن من أركان الحج الذي قال فيه النبي ﷺ «الحج عرفة»؟',
      options: ['الوقوف بعرفة', 'المبيت بمنى', 'شرب زمزم'],
      correctIndex: 0,
      explanation: 'الوقوف بعرفة يوم التاسع من ذي الحجة هو ركن الحج الأعظم.',
    ),
    KidsQuizQuestion(
      id: 'q023',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من الكتاب السماوي الذي أُنزل على نبي الله موسى عليه السلام؟',
      options: ['التوراة', 'الزبور', 'الإنجيل'],
      correctIndex: 0,
      explanation: 'أُنزل الله التوراة على موسى، والزبور على داود، والإنجيل على عيسى، والقرآن على محمد ﷺ.',
    ),
    KidsQuizQuestion(
      id: 'q024',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما اسم الزكاة التي نخرجها قبل صلاة عيد الفطر لتُفرح الفقراء؟',
      options: ['زكاة الفطر', 'زكاة الزروع', 'زكاة التجارة'],
      correctIndex: 0,
      explanation: 'زكاة الفطر طُهرة للصائم وطُعمة للمساكين قبل صلاة عيد الفطر.',
    ),
    KidsQuizQuestion(
      id: 'q025',
      category: KidsQuizCategory.pillars,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'كم مرة يُغسل الوجه واليدان في الوضوء الكامل؟',
      options: ['ثلاث مرات', 'سبع مرات', 'خمس مرات'],
      correctIndex: 0,
      explanation: 'الفرض مرة واحدة والسنة إكمال الغسل ثلاث مرات دون إسراف في الماء.',
    ),

    // =========================================================================
    // المحور 2: قصص الأنبياء (25 سؤالاً: q026 .. q050)
    // =========================================================================
    KidsQuizQuestion(
      id: 'q026',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو أول نبي وأبو البشر جميعاً؟',
      options: ['آدم عليه السلام', 'نوح عليه السلام', 'موسى عليه السلام'],
      correctIndex: 0,
      explanation: 'خلق الله آدم عليه السلام بيده وهو أول إنسان وأول نبي.',
    ),
    KidsQuizQuestion(
      id: 'q027',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو النبي الذي صنع السفينة الكبيرة بأمر الله؟',
      options: ['نوح عليه السلام', 'يوسف عليه السلام', 'داود عليه السلام'],
      correctIndex: 0,
      explanation: 'أمر الله نوحاً عليه السلام بصنع السفينة لينجو بها المؤمنون من الطوفان.',
    ),
    KidsQuizQuestion(
      id: 'q028',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو النبي الذي ابتلعه الحوت وسبّح ربه في بطنه؟',
      options: ['يونس عليه السلام', 'إدريس عليه السلام', 'شعيب عليه السلام'],
      correctIndex: 0,
      explanation: 'نادى يونس ربه: «لا إله إلا أنت سبحانك إني كنت من الظالمين» فنجّاه الله.',
    ),
    KidsQuizQuestion(
      id: 'q029',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو النبي الذي رفع قواعد الكعبة مع ابنه إسماعيل؟',
      options: ['إبراهيم عليه السلام', 'سليمان عليه السلام', 'زكريا عليه السلام'],
      correctIndex: 0,
      explanation: 'بنى إبراهيم وإسماعيل عليهما السلام الكعبة المشرفة وهما يدعوان الله أن يتقبل منهما.',
    ),
    KidsQuizQuestion(
      id: 'q030',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو النبي الذي كان يفهم لغة الطير والنمل؟',
      options: ['سليمان عليه السلام', 'لوط عليه السلام', 'هود عليه السلام'],
      correctIndex: 0,
      explanation: 'آتى الله سليمان عليه السلام ملكاً عظيماً وعلّمه منطق الطير وسماع النمل.',
    ),
    KidsQuizQuestion(
      id: 'q031',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما هو الطائر الذي حمل رسالة النبي سليمان إلى ملكة سبأ؟',
      options: ['الهدهد', 'الصقر', 'البجعة'],
      correctIndex: 0,
      explanation: 'الهدهد طائر أمين حمل رسالة سليمان التي بدأت بـ «بسم الله الرحمن الرحيم».',
    ),
    KidsQuizQuestion(
      id: 'q032',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو خاتم الأنبياء والمرسلين؟',
      options: ['نبينا محمد ﷺ', 'عيسى عليه السلام', 'موسى عليه السلام'],
      correctIndex: 0,
      explanation: 'نبينا محمد ﷺ هو خاتم الأنبياء ولا نبي بعده، أرسله الله رحمة للعالمين.',
    ),
    KidsQuizQuestion(
      id: 'q033',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما اسم البئر المباركة التي تفجّرت لإسماعيل وأمه هاجر في مكة؟',
      options: ['بئر زمزم', 'بئر النيل', 'بئر الفرات'],
      correctIndex: 0,
      explanation: 'فجّر الله ماء زمزم المبارك رحمةً بهاجر وإسماعيل ولا يزال يروي الناس إلى اليوم.',
    ),
    KidsQuizQuestion(
      id: 'q034',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو النبي الذي ضرب البحر بعصاه فانشقّ بإذن الله؟',
      options: ['موسى عليه السلام', 'يوسف عليه السلام', 'صالح عليه السلام'],
      correctIndex: 0,
      explanation: 'أوحى الله لموسى أن يضرب البحر بعصاه فانفلق طريقاً يبساً ونجا المؤمنون.',
    ),
    KidsQuizQuestion(
      id: 'q035',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو النبي الذي ألقاه إخوته في البئر ثم عفا عنهم وأصبح عزيز مصر؟',
      options: ['يوسف عليه السلام', 'إسحاق عليه السلام', 'يعقوب عليه السلام'],
      correctIndex: 0,
      explanation: 'ضرب يوسف عليه السلام أروع مثال في الصبر والعفو عندما قال لإخوته: «لا تثريب عليكم اليوم».',
    ),
    KidsQuizQuestion(
      id: 'q036',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو النبي الذي جعل الله النار عليه برداً وسلاماً؟',
      options: ['إبراهيم عليه السلام', 'أيوب عليه السلام', 'يحيى عليه السلام'],
      correctIndex: 0,
      explanation: 'حفظ الله خليله إبراهيم عليه السلام من النار فكانت برداً وسلاماً عليه.',
    ),
    KidsQuizQuestion(
      id: 'q037',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو النبي الذي يُضرب به المثل في الصبر الجميل على المرض والبلاء؟',
      options: ['أيوب عليه السلام', 'داود عليه السلام', 'إسماعيل عليه السلام'],
      correctIndex: 0,
      explanation: 'صبر أيوب عليه السلام وشكر الله حتى شفاه الله وأعاد له صحته وأهله.',
    ),
    KidsQuizQuestion(
      id: 'q038',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو النبي الذي تكلّم في المهد وهو طفل رضيع بإذن الله؟',
      options: ['عيسى عليه السلام', 'إبراهيم عليه السلام', 'نوح عليه السلام'],
      correctIndex: 0,
      explanation: 'أنطق الله عيسى ابن مريم عليه السلام في المهد فقال: «إني عبد الله آتاني الكتاب».',
    ),
    KidsQuizQuestion(
      id: 'q039',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هي معجزة نبي الله صالح عليه السلام لقومه ثمود؟',
      options: ['الناقة', 'العصا', 'السفينة'],
      correctIndex: 0,
      explanation: 'أخرج الله لقوم صالح ناقةً عظيمة آيةً لهم وأمرهم ألا يؤذوها.',
    ),
    KidsQuizQuestion(
      id: 'q040',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو النبي الذي ألان الله له الحديد وكان صوته جميلاً بالتسبيح؟',
      options: ['داود عليه السلام', 'شعيب عليه السلام', 'هود عليه السلام'],
      correctIndex: 0,
      explanation: 'ألان الله الحديد لداود عليه السلام وكانت الجبال والطير تسبّح معه.',
    ),
    KidsQuizQuestion(
      id: 'q041',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو والد النبي يوسف عليه السلام؟',
      options: ['يعقوب عليه السلام', 'زكريا عليه السلام', 'موسى عليه السلام'],
      correctIndex: 0,
      explanation: 'يعقوب عليه السلام هو والد يوسف، وقد صبر صبراً جميلاً حتى جمع الله شمله بابنه.',
    ),
    KidsQuizQuestion(
      id: 'q042',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو أخو النبي موسى الذي أعانه في دعوته إلى فرعون؟',
      options: ['هارون عليه السلام', 'إسماعيل عليه السلام', 'إسحاق عليه السلام'],
      correctIndex: 0,
      explanation: 'دعا موسى ربه أن يشد أزره بأخيه هارون عليه السلام فجعله الله نبياً معه.',
    ),
    KidsQuizQuestion(
      id: 'q043',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'كم سنةً لبث نوح عليه السلام يدعو قومه إلى عبادة الله؟',
      options: ['950 سنة', '100 سنة', '300 سنة'],
      correctIndex: 0,
      explanation: 'ذكر القرآن أن نوحاً لبث في قومه ألف سنة إلا خمسين عاماً يدعوهم بصبر.',
    ),
    KidsQuizQuestion(
      id: 'q044',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو النبي الملقّب بكليم الله لأن الله كلّمه تكليماً؟',
      options: ['موسى عليه السلام', 'داود عليه السلام', 'يونس عليه السلام'],
      correctIndex: 0,
      explanation: 'لُقّب موسى عليه السلام بكليم الله، قال تعالى: «وكلّم الله موسى تكليماً».',
    ),
    KidsQuizQuestion(
      id: 'q045',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هم أولو العزم من الرسل؟',
      options: [
        'نوح وإبراهيم وموسى وعيسى ومحمد عليهم السلام',
        'آدم وإدريس وهود فقط',
        'يوسف وسليمان وداود فقط',
      ],
      correctIndex: 0,
      explanation: 'أولو العزم خمسة رسل عِظام صبروا صبراً عظيماً في سبيل الدعوة إلى الله.',
    ),
    KidsQuizQuestion(
      id: 'q046',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو النبي الذي دعا ربه في كبره فرزقه الله بابنه يحيى عليه السلام؟',
      options: ['زكريا عليه السلام', 'لوط عليه السلام', 'إلياس عليه السلام'],
      correctIndex: 0,
      explanation: 'دعا زكريا عليه السلام ربه دعاءً خفياً فبشّرته الملائكة بابنه يحيى.',
    ),
    KidsQuizQuestion(
      id: 'q047',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو النبي الذي أُرسل إلى أهل مدين ودعاهم إلى إيفاء الكيل والميزان؟',
      options: ['شعيب عليه السلام', 'هود عليه السلام', 'صالح عليه السلام'],
      correctIndex: 0,
      explanation: 'دعا شعيب عليه السلام قومه إلى توحيد الله والأمانة في البيع والشراء والميزان.',
    ),
    KidsQuizQuestion(
      id: 'q048',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو النبي الذي أُرسل إلى قوم عاد؟',
      options: ['هود عليه السلام', 'صالح عليه السلام', 'إسماعيل عليه السلام'],
      correctIndex: 0,
      explanation: 'أُرسل هود عليه السلام إلى قوم عاد، وأُرسل صالح عليه السلام إلى قوم ثمود.',
    ),
    KidsQuizQuestion(
      id: 'q049',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو النبي الملقّب بخليل الرحمن؟',
      options: ['إبراهيم عليه السلام', 'يوسف عليه السلام', 'نوح عليه السلام'],
      correctIndex: 0,
      explanation: 'قال تعالى: «واتخذ الله إبراهيم خليلاً»، وكان إماماً في التوحيد والكرم.',
    ),
    KidsQuizQuestion(
      id: 'q050',
      category: KidsQuizCategory.prophets,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'كم نبياً ورسولاً ذُكرت أسماؤهم في القرآن الكريم؟',
      options: ['25 نبياً ورسولاً', '10 أنبياء فقط', '50 نبياً'],
      correctIndex: 0,
      explanation: 'ذُكر في القرآن الكريم 25 نبياً ورسولاً، وعدد الأنبياء الحقيقي أكثر من ذلك يعلمه الله.',
    ),

    // =========================================================================
    // المحور 3: السيرة والصحابة (25 سؤالاً: q051 .. q075)
    // =========================================================================
    KidsQuizQuestion(
      id: 'q051',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'أين وُلد نبينا محمد ﷺ؟',
      options: ['في مكة المكرمة', 'في المدينة المنورة', 'في الطائف'],
      correctIndex: 0,
      explanation: 'وُلد نبينا محمد ﷺ في مكة المكرمة في عام الفيل.',
    ),
    KidsQuizQuestion(
      id: 'q052',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما اسم أمّ نبينا محمد ﷺ؟',
      options: ['آمنة بنت وهب', 'خديجة بنت خويلد', 'فاطمة الزهراء'],
      correctIndex: 0,
      explanation: 'أمّ نبينا محمد ﷺ هي السيدة آمنة بنت وهب رضي الله عنها، وأبوه عبد الله.',
    ),
    KidsQuizQuestion(
      id: 'q053',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'بماذا لُقّب النبي محمد ﷺ قبل النبوة لشدة صدقه؟',
      options: ['الصادق الأمين', 'الشاعر', 'التاجر الكبير'],
      correctIndex: 0,
      explanation: 'اشتهر نبينا ﷺ بين قومه بالصادق الأمين لأنه لم يكذب قط وكان يحفظ الأمانات.',
    ),
    KidsQuizQuestion(
      id: 'q054',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'إلى أي مدينة هاجر النبي ﷺ وبنى فيها مسجده الشريف؟',
      options: ['المدينة المنورة', 'اليمن', 'مصر'],
      correctIndex: 0,
      explanation: 'هاجر النبي ﷺ من مكة إلى المدينة المنورة واستقبله أهلها بالترحاب والفرح.',
    ),
    KidsQuizQuestion(
      id: 'q055',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو الصحابي الصديق الذي رافق النبي ﷺ في الهجرة؟',
      options: ['أبو بكر الصديق رضي الله عنه', 'خالد بن الوليد', 'بلال بن رباح'],
      correctIndex: 0,
      explanation: 'رافق أبو بكر الصديق النبي ﷺ في رحلة الهجرة وفي غار ثور.',
    ),
    KidsQuizQuestion(
      id: 'q056',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'من هو أول مؤذّن في الإسلام وكان صوته ندياً جميلاً؟',
      options: ['بلال بن رباح رضي الله عنه', 'أبو هريرة', 'سعد بن أبي وقاص'],
      correctIndex: 0,
      explanation: 'اختار النبي ﷺ بلال بن رباح رضي الله عنه ليكون أول مؤذن يرفع الأذان في الإسلام.',
    ),
    KidsQuizQuestion(
      id: 'q057',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما اسم الناقة التي سارت بالنبي ﷺ حتى بركت في مكان المسجد النبوي؟',
      options: ['القصواء', 'الشقراء', 'البيضاء'],
      correctIndex: 0,
      explanation: 'كانت القصواء ناقة النبي ﷺ، وبُني المسجد النبوي في المكان الذي بركت فيه.',
    ),
    KidsQuizQuestion(
      id: 'q058',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما اسم مرضعة النبي محمد ﷺ التي أحبّته وبارك الله في بيتها؟',
      options: ['حليمة السعدية', 'سمية', 'أسماء'],
      correctIndex: 0,
      explanation: 'أرضعت السيدة حليمة السعدية نبينا ﷺ في البادية وعمّ الخير والبركة بيتها.',
    ),
    KidsQuizQuestion(
      id: 'q059',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما اسم الغار الذي كان يتعبّد فيه النبي ﷺ ونزل فيه الوحي أول مرة؟',
      options: ['غار حراء', 'غار ثور', 'جبل أحد'],
      correctIndex: 0,
      explanation: 'في غار حراء بجبل النور نزل جبريل بأول آيات القرآن: «اقرأ باسم ربك الذي خلق».',
    ),
    KidsQuizQuestion(
      id: 'q060',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هي أول من آمنت بالنبي ﷺ من النساء وكانت تسنده وتطمئنه؟',
      options: ['خديجة بنت خويلد رضي الله عنها', 'حفصة', 'زينب'],
      correctIndex: 0,
      explanation: 'أم المؤمنين خديجة رضي الله عنها صدّقت النبي ﷺ منذ اللحظة الأولى وواسته بمالها وقلبها.',
    ),
    KidsQuizQuestion(
      id: 'q061',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو أول من أسلم من الصبيان ونام في فراش النبي ﷺ ليلة الهجرة؟',
      options: ['علي بن أبي طالب رضي الله عنه', 'أنس بن مالك', 'عبد الله بن عباس'],
      correctIndex: 0,
      explanation: 'كان علي بن أبي طالب رضي الله عنه شجاعاً وأميناً، وردّ أمانات الناس في مكة.',
    ),
    KidsQuizQuestion(
      id: 'q062',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو الخليفة الثاني الملقّب بالفاروق لعدله وقوته في الحق؟',
      options: ['عمر بن الخطاب رضي الله عنه', 'عثمان بن عفان', 'الزبير بن العوام'],
      correctIndex: 0,
      explanation: 'عمر بن الخطاب رضي الله عنه ثاني الخلفاء الراشدين واشتهر بالعدل والرحمة بالرعية.',
    ),
    KidsQuizQuestion(
      id: 'q063',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو الصحابي الملقّب بذي النورين وجهّز جيش العسرة؟',
      options: ['عثمان بن عفان رضي الله عنه', 'طلحة بن عبيد الله', 'أبو عبيدة'],
      correctIndex: 0,
      explanation: 'لُقّب عثمان رضي الله عنه بذي النورين لزواجه من ابنتي النبي ﷺ واشتهر بالحياء والكرم.',
    ),
    KidsQuizQuestion(
      id: 'q064',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هي الصحابية الشجاعة الملقّبة بذات النطاقين التي حملت الطعام للغار؟',
      options: ['أسماء بنت أبي بكر رضي الله عنها', 'عائشة', 'أم سلمة'],
      correctIndex: 0,
      explanation: 'شقّت أسماء رضي الله عنها نطاقها نصفين لتربط به الطعام والماء للنبي ﷺ وأبيها في غار ثور.',
    ),
    KidsQuizQuestion(
      id: 'q065',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هو أول مسجد بُني في الإسلام عند قدوم النبي ﷺ إلى المدينة؟',
      options: ['مسجد قباء', 'المسجد الأقصى', 'مسجد عمرو'],
      correctIndex: 0,
      explanation: 'أسّس النبي ﷺ مسجد قباء بيديه الشريفتين، والصلاة فيه تعدل أجر عمرة.',
    ),
    KidsQuizQuestion(
      id: 'q066',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هو الصحابي الذي خدم النبي ﷺ عشر سنوات منذ طفولته؟',
      options: ['أنس بن مالك رضي الله عنه', 'معاذ بن جبل', 'سلمان الفارسي'],
      correctIndex: 0,
      explanation: 'قال أنس رضي الله عنه: خدمت النبي ﷺ عشر سنين فما قال لي أفٍّ قط، وكان أرحم الناس.',
    ),
    KidsQuizQuestion(
      id: 'q067',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'من هما سبطا النبي ﷺ الحبيبان ابنا فاطمة وعلي رضي الله عنهما؟',
      options: ['الحسن والحسين', 'زيد وأسامة', 'عمر وعبد الله'],
      correctIndex: 0,
      explanation: 'كان النبي ﷺ يحب الحسن والحسين حباً شديداً ويحملهما على ظهره ويداعبهما.',
    ),
    KidsQuizQuestion(
      id: 'q068',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو الصحابي الذي أشار بحفر الخندق حول المدينة لحمايتها؟',
      options: ['سلمان الفارسي رضي الله عنه', 'أبو ذر الغفاري', 'عمار بن ياسر'],
      correctIndex: 0,
      explanation: 'أشار سلمان الفارسي بحفر الخندق، وشارك النبي ﷺ والصحابة معاً في حفره بتعاون عظيم.',
    ),
    KidsQuizQuestion(
      id: 'q069',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'في أي عام هجري فُتحت مكة المكرمة وعفا النبي ﷺ عن أهلها؟',
      options: ['السنة الثامنة للهجرة', 'السنة الأولى للهجرة', 'السنة الرابعة للهجرة'],
      correctIndex: 0,
      explanation: 'في السنة الثامنة للهجرة دخل النبي ﷺ مكة متواضعاً وقال لأهلها: «اذهبوا فأنتم الطلقاء».',
    ),
    KidsQuizQuestion(
      id: 'q070',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو أول سفير في الإسلام أرسله النبي ﷺ ليعلم أهل المدينة القرآن؟',
      options: ['مصعب بن عمير رضي الله عنه', 'زيد بن ثابت', 'سعيد بن زيد'],
      correctIndex: 0,
      explanation: 'أُرسل مصعب بن عمير رضي الله عنه إلى المدينة فعلّم أهلها القرآن بحكمة ولطف.',
    ),
    KidsQuizQuestion(
      id: 'q071',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو الصحابي الذي لُقّب بحبر الأمة ودعا له النبي ﷺ بالفقه في الدين؟',
      options: ['عبد الله بن عباس رضي الله عنهما', 'حسان بن ثابت', 'أبو أيوب الأنصاري'],
      correctIndex: 0,
      explanation: 'دعا النبي ﷺ لابن عباس وهو صغير: «اللهم فقّهه في الدين وعلّمه التأويل».',
    ),
    KidsQuizQuestion(
      id: 'q072',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو الصحابي الذي كان كاتب الوحي وتعلّم لغة جديدة في أيام معدودة؟',
      options: ['زيد بن ثابت رضي الله عنه', 'جعفر بن أبي طالب', 'أبو الدرداء'],
      correctIndex: 0,
      explanation: 'كان زيد بن ثابت شاباً ذكياً متقناً للعلم وشارك في جمع القرآن الكريم.',
    ),
    KidsQuizQuestion(
      id: 'q073',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هو الصحابي الذي استضاف النبي ﷺ في بيته عند وصوله المدينة؟',
      options: ['أبو أيوب الأنصاري رضي الله عنه', 'عبد الرحمن بن عوف', 'سعد بن معاذ'],
      correctIndex: 0,
      explanation: 'نزل النبي ﷺ ضيفاً كريماً في بيت أبي أيوب الأنصاري رضي الله عنه حتى بُني المسجد.',
    ),
    KidsQuizQuestion(
      id: 'q074',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما اسم الرحلة المعجزة التي أُسري فيها بالنبي ﷺ من المسجد الحرام إلى المسجد الأقصى؟',
      options: ['الإسراء والمعراج', 'الهجرة إلى الحبشة', 'صلح الحديبية'],
      correctIndex: 0,
      explanation: 'في ليلة الإسراء والمعراج أُسري بالنبي ﷺ إلى المسجد الأقصى ثم عُرج به وفُرضت الصلوات الخمس.',
    ),
    KidsQuizQuestion(
      id: 'q075',
      category: KidsQuizCategory.seerah,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'من هي أم المؤمنين التي روت كثيراً من أحاديث النبي ﷺ وعلّمت الناس العلم؟',
      options: ['عائشة بنت أبي بكر رضي الله عنها', 'سودة', 'مارية'],
      correctIndex: 0,
      explanation: 'كانت السيدة عائشة رضي الله عنها عالمة فصيحة حفظت ونقلت كثيراً من سنّة النبي ﷺ.',
    ),

    // =========================================================================
    // المحور 4: القرآن والآداب (25 سؤالاً: q076 .. q100)
    // =========================================================================
    KidsQuizQuestion(
      id: 'q076',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ماذا نقول قبل أن نأكل الطعام؟',
      options: ['بسم الله', 'الحمد لله فقط', 'سبحان الله'],
      correctIndex: 0,
      explanation: 'نقول «بسم الله» ونأكل بيميننا ومما يلينا ليبارك الله لنا في طعامنا.',
    ),
    KidsQuizQuestion(
      id: 'q077',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ماذا نقول بعد أن ننتهي من الأكل أو الشرب؟',
      options: ['الحمد لله', 'أستغفر الله', 'الله أكبر'],
      correctIndex: 0,
      explanation: 'نشكر الله على نعمه بقول «الحمد لله» فيزيدنا الله من فضله.',
    ),
    KidsQuizQuestion(
      id: 'q078',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'بأي يدٍ نأكل ونشرب ونسلّم على الآخرين؟',
      options: ['باليد اليمنى', 'باليد اليسرى', 'بأي يدٍ دون اهتمام'],
      correctIndex: 0,
      explanation: 'علّمنا النبي ﷺ التيامن: «يا غلام سمّ الله، وكل بيمينك، وكل مما يليك».',
    ),
    KidsQuizQuestion(
      id: 'q079',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما هي تحية الإسلام الجميلة عندما نلقى أحداً؟',
      options: ['السلام عليكم ورحمة الله وبركاته', 'صباح الخير فقط', 'مرحباً فقط'],
      correctIndex: 0,
      explanation: 'إفشاء السلام ينشر المحبة ويكتب لنا بكل تحية كاملة ثلاثين حسنة.',
    ),
    KidsQuizQuestion(
      id: 'q080',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'كيف نعامل أمنا وأبانا دائماً؟',
      options: ['بالبرّ واللطف وطاعة كلامهما بالخير', 'برفع الصوت', 'بالانشغال عنهما'],
      correctIndex: 0,
      explanation: 'برّ الوالدين من أعظم الأعمال التي يحبها الله ويدخلنا بها الجنة.',
    ),
    KidsQuizQuestion(
      id: 'q081',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ماذا نقول إذا عطسنا؟',
      options: ['الحمد لله', 'بسم الله', 'ما شاء الله'],
      correctIndex: 0,
      explanation: 'نقول «الحمد لله»، ويرد من يسمعنا «يرحمك الله»، فنقول «يهديكم الله ويصلح بالكم».',
    ),
    KidsQuizQuestion(
      id: 'q082',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما هي أول سورة في المصحف الشريف؟',
      options: ['سورة الفاتحة', 'سورة الناس', 'سورة الفلق'],
      correctIndex: 0,
      explanation: 'سورة الفاتحة هي فاتحة الكتاب وأعظم سورة في القرآن الكريم.',
    ),
    KidsQuizQuestion(
      id: 'q083',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.sprout,
      question: 'ما هي آخر سورة في المصحف الشريف؟',
      options: ['سورة الناس', 'سورة الفاتحة', 'سورة قريش'],
      correctIndex: 0,
      explanation: 'سورة الناس هي السورة رقم 114 وهي آخر سورة في القرآن الكريم.',
    ),
    KidsQuizQuestion(
      id: 'q084',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هي أقصر سورة في القرآن الكريم؟',
      options: ['سورة الكوثر', 'سورة الإخلاص', 'سورة الفيل'],
      correctIndex: 0,
      explanation: 'سورة الكوثر ثلاث آيات قصار، والكوثر نهر عظيم في الجنة أعطاه الله لنبينا ﷺ.',
    ),
    KidsQuizQuestion(
      id: 'q085',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هي السورة التي تعدل ثلث القرآن الكريم؟',
      options: ['سورة الإخلاص', 'سورة النصر', 'سورة العصر'],
      correctIndex: 0,
      explanation: 'سورة الإخلاص (قل هو الله أحد) تعدل ثلث القرآن لأنها خالصة في توحيد الله.',
    ),
    KidsQuizQuestion(
      id: 'q086',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'كم عدد سور القرآن الكريم؟',
      options: ['114 سورة', '100 سورة', '30 سورة'],
      correctIndex: 0,
      explanation: 'يتكون القرآن الكريم من 114 سورة موزّعة على 30 جزءاً.',
    ),
    KidsQuizQuestion(
      id: 'q087',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هي أول كلمة نزلت من القرآن الكريم؟',
      options: ['اقرأ', 'اكتب', 'صلِّ'],
      correctIndex: 0,
      explanation: 'أول ما نزل من القرآن قوله تعالى: «اقْرَأْ بِاسْمِ رَبِّكَ الَّذِي خَلَقَ»، وفي هذا تشجيع عظيم على العلم.',
    ),
    KidsQuizQuestion(
      id: 'q088',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ماذا نفعل قبل دخول غرفة أحد في البيت؟',
      options: ['نستأذن ونطرق الباب برفق', 'ندخل فجأة', 'نصرخ من بعيد'],
      correctIndex: 0,
      explanation: 'الاستئذان وطرق الباب بلطف من أجمل آداب الإسلام في البيت.',
    ),
    KidsQuizQuestion(
      id: 'q089',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما جزاء الابتسامة اللطيفة في وجه أخيك كما أخبرنا النبي ﷺ؟',
      options: ['صدقة ولك بها أجر', 'ليس فيها أجر', 'تُحسب لعباً فقط'],
      correctIndex: 0,
      explanation: 'قال رسول الله ﷺ: «تبسّمك في وجه أخيك لك صدقة».',
    ),
    KidsQuizQuestion(
      id: 'q090',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هي السور التي تُسمى «المعوّذتان» ونقرؤها قبل النوم؟',
      options: ['سورة الفلق وسورة الناس', 'سورة قريش وسورة الفيل', 'سورة العصر وسورة التين'],
      correctIndex: 0,
      explanation: 'سورتا الفلق والناس هما المعوّذتان، ونقرؤهما مع الإخلاص للحفظ والسكينة.',
    ),
    KidsQuizQuestion(
      id: 'q091',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'إذا وجدنا أذىً أو حجراً يؤذي الناس في الطريق، ماذا نفعل؟',
      options: ['نميطه ونبعده عن الطريق فهو صدقة', 'نتركه مكانه', 'نرميه على الرصيف'],
      correctIndex: 0,
      explanation: 'إماطة الأذى عن الطريق صدقة وشعبة من شعب الإيمان.',
    ),
    KidsQuizQuestion(
      id: 'q092',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.explorer,
      question: 'ما هو أدب المسلم مع الحيوانات والطيور؟',
      options: ['الرفق بها وإطعامها وعدم إيذائها', 'مضايقتها', 'تركها عطشانة'],
      correctIndex: 0,
      explanation: 'في كل كبد رطبة أجر؛ فالرحمة بالحيوان سبب لنيل محبة الله ومغفرته.',
    ),
    KidsQuizQuestion(
      id: 'q093',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما هي أعظم آية في كتاب الله تعالى؟',
      options: ['آية الكرسي', 'أول آية في العصر', 'آخر آية في الكوثر'],
      correctIndex: 0,
      explanation: 'آية الكرسي (البقرة: 255) أعظم آية في القرآن، ومن قرأها قبل النوم حفظه الله.',
    ),
    KidsQuizQuestion(
      id: 'q094',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'كم عدد أجزاء القرآن الكريم؟',
      options: ['30 جزءاً', '20 جزءاً', '40 جزءاً'],
      correctIndex: 0,
      explanation: 'قُسّم القرآن الكريم إلى 30 جزءاً ليسهل قراءته وختمه في شهر رمضان وغيره.',
    ),
    KidsQuizQuestion(
      id: 'q095',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما هي السورة الوحيدة التي لا تبدأ بالبسملة؟',
      options: ['سورة التوبة', 'سورة النمل', 'سورة الكهف'],
      correctIndex: 0,
      explanation: 'سورة التوبة لا تبدأ بالبسملة، بينما وردت البسملة مرتين في سورة النمل.',
    ),
    KidsQuizQuestion(
      id: 'q096',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما هي أطول سورة في القرآن الكريم؟',
      options: ['سورة البقرة', 'سورة آل عمران', 'سورة يوسف'],
      correctIndex: 0,
      explanation: 'سورة البقرة أطول سورة في القرآن الكريم وعدد آياتها 286 آية.',
    ),
    KidsQuizQuestion(
      id: 'q097',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما هي السورة التي يُستحب قراءتها يوم الجمعة فتكون نوراً بين الجمعتين؟',
      options: ['سورة الكهف', 'سورة الفيل', 'سورة قريش'],
      correctIndex: 0,
      explanation: 'من قرأ سورة الكهف يوم الجمعة أضاء له من النور ما بين الجمعتين.',
    ),
    KidsQuizQuestion(
      id: 'q098',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ماذا نقول عند سماع الآيات الكريمة من القرآن؟',
      options: ['نستمع وننصت بأدب وخشوع', 'نتحدث بصوت عالٍ', 'نلعب دون انتباه'],
      correctIndex: 0,
      explanation: 'قال تعالى: «وإذا قُرئ القرآن فاستمعوا له وأنصتوا لعلكم تُرحمون».',
    ),
    KidsQuizQuestion(
      id: 'q099',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'كم حسنةً يُكتب للمسلم بكل حرف يقرؤه من القرآن الكريم؟',
      options: ['عشر حسنات', 'حسنة واحدة فقط', 'حسنتان'],
      correctIndex: 0,
      explanation: 'قال النبي ﷺ: من قرأ حرفاً من كتاب الله فله به حسنة، والحسنة بعشر أمثالها.',
    ),
    KidsQuizQuestion(
      id: 'q100',
      category: KidsQuizCategory.quranManners,
      difficulty: KidsAdaptiveLevel.hero,
      question: 'ما معنى الصدق في القول والعمل؟',
      options: [
        'قول الحقيقة دائماً والوفاء بالوعد',
        'تغيير الكلام عند الخطأ',
        'المبالغة في القصص',
      ],
      correctIndex: 0,
      explanation: 'الصدق يهدي إلى البرّ والبرّ يهدي إلى الجنة، وهو أحبّ الصفات إلى الله والناس.',
    ),
  ];

  /// يختار جولة من 5 أسئلة تتناسب مع مستوى الطفل [level] والمحور المختار (أو جميع المحاور).
  static List<KidsQuizQuestion> pickRound({
    required KidsAdaptiveLevel level,
    KidsQuizCategory? category,
    int count = 5,
    math.Random? random,
  }) {
    final rng = random ?? math.Random();
    final filtered = category == null
        ? allQuestions
        : allQuestions.where((q) => q.category == category).toList();
    final exactLevel = filtered.where((q) => q.difficulty == level).toList()
      ..shuffle(rng);
    final others = filtered.where((q) => q.difficulty != level).toList()
      ..shuffle(rng);
    final combined = [...exactLevel, ...others];
    return combined.take(count).map((q) => q.shuffled(rng)).toList();
  }

  /// تحديات «صائد النجوم — أكمل الآية» من قصار سور جزء عمّ (مضبوطة برسم المصحف).
  static const List<KidsAyahCompleteChallenge> ayahCompleteChallenges = [
    KidsAyahCompleteChallenge(
      id: 'ac_112_1',
      surahNumber: 112,
      surahName: 'سورة الإخلاص',
      ayahWithBlank: 'قُلْ هُوَ اللَّهُ ______',
      missingWord: 'أَحَدٌ',
      options: ['أَحَدٌ', 'عَلِيمٌ', 'قَدِيرٌ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_112_2',
      surahNumber: 112,
      surahName: 'سورة الإخلاص',
      ayahWithBlank: 'اللَّهُ ______',
      missingWord: 'الصَّمَدُ',
      options: ['الصَّمَدُ', 'الْغَفُورُ', 'الرَّحِيمُ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_113_1',
      surahNumber: 113,
      surahName: 'سورة الفلق',
      ayahWithBlank: 'قُلْ أَعُوذُ بِرَبِّ ______',
      missingWord: 'الْفَلَقِ',
      options: ['الْفَلَقِ', 'النَّاسِ', 'الْعَالَمِينَ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_114_1',
      surahNumber: 114,
      surahName: 'سورة الناس',
      ayahWithBlank: 'مَلِكِ ______',
      missingWord: 'النَّاسِ',
      options: ['النَّاسِ', 'السَّمَاءِ', 'الْأَرْضِ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_108_1',
      surahNumber: 108,
      surahName: 'سورة الكوثر',
      ayahWithBlank: 'إِنَّا أَعْطَيْنَاكَ ______',
      missingWord: 'الْكَوْثَرَ',
      options: ['الْكَوْثَرَ', 'الْقُرْآنَ', 'الْخَيْرَ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_108_2',
      surahNumber: 108,
      surahName: 'سورة الكوثر',
      ayahWithBlank: 'فَصَلِّ لِرَبِّكَ ______',
      missingWord: 'وَانْحَرْ',
      options: ['وَانْحَرْ', 'وَاشْكُرْ', 'وَاصْبِرْ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_110_1',
      surahNumber: 110,
      surahName: 'سورة النصر',
      ayahWithBlank: 'إِذَا جَاءَ نَصْرُ اللَّهِ ______',
      missingWord: 'وَالْفَتْحُ',
      options: ['وَالْفَتْحُ', 'وَالنُّورُ', 'وَالْخَيْرُ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_103_1',
      surahNumber: 103,
      surahName: 'سورة العصر',
      ayahWithBlank: 'وَالْعَصْرِ إِنَّ الْإِنسَانَ لَفِي ______',
      missingWord: 'خُسْرٍ',
      options: ['خُسْرٍ', 'سَفَرٍ', 'نَوْمٍ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_105_1',
      surahNumber: 105,
      surahName: 'سورة الفيل',
      ayahWithBlank: 'أَلَمْ تَرَ كَيْفَ فَعَلَ رَبُّكَ بِأَصْحَابِ ______',
      missingWord: 'الْفِيلِ',
      options: ['الْفِيلِ', 'السَّفِينَةِ', 'الْقَرْيَةِ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_106_1',
      surahNumber: 106,
      surahName: 'سورة قريش',
      ayahWithBlank: 'فَلْيَعْبُدُوا رَبَّ هَٰذَا ______',
      missingWord: 'الْبَيْتِ',
      options: ['الْبَيْتِ', 'الْوَقْتِ', 'الْيَوْمِ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_97_1',
      surahNumber: 97,
      surahName: 'سورة القدر',
      ayahWithBlank: 'إِنَّا أَنزَلْنَاهُ فِي لَيْلَةِ ______',
      missingWord: 'الْقَدْرِ',
      options: ['الْقَدْرِ', 'الْفَجْرِ', 'الصُّبْحِ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_94_1',
      surahNumber: 94,
      surahName: 'سورة الشرح',
      ayahWithBlank: 'فَإِنَّ مَعَ الْعُسْرِ ______',
      missingWord: 'يُسْراً',
      options: ['يُسْراً', 'فَجْراً', 'أَجْراً'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_93_1',
      surahNumber: 93,
      surahName: 'سورة الضحى',
      ayahWithBlank: 'وَالضُّحَىٰ وَاللَّيْلِ إِذَا ______',
      missingWord: 'سَجَىٰ',
      options: ['سَجَىٰ', 'دَنَا', 'أَتَىٰ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_95_1',
      surahNumber: 95,
      surahName: 'سورة التين',
      ayahWithBlank: 'وَالتِّينِ ______',
      missingWord: 'وَالزَّيْتُونِ',
      options: ['وَالزَّيْتُونِ', 'وَالرُّمَّانِ', 'وَالْعِنَبِ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_96_1',
      surahNumber: 96,
      surahName: 'سورة العلق',
      ayahWithBlank: 'اقْرَأْ بِاسْمِ رَبِّكَ الَّذِي ______',
      missingWord: 'خَلَقَ',
      options: ['خَلَقَ', 'رَزَقَ', 'صَدَقَ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_102_1',
      surahNumber: 102,
      surahName: 'سورة التكاثر',
      ayahWithBlank: 'أَلْهَاكُمُ ______',
      missingWord: 'التَّكَاثُرُ',
      options: ['التَّكَاثُرُ', 'التَّنَافُسُ', 'التَّسَابُقُ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_107_1',
      surahNumber: 107,
      surahName: 'سورة الماعون',
      ayahWithBlank: 'أَرَأَيْتَ الَّذِي يُكَذِّبُ ______',
      missingWord: 'بِالدِّينِ',
      options: ['بِالدِّينِ', 'بِالنُّورِ', 'بِالْحَقِّ'],
    ),
    KidsAyahCompleteChallenge(
      id: 'ac_99_1',
      surahNumber: 99,
      surahName: 'سورة الزلزلة',
      ayahWithBlank: 'فَمَن يَعْمَلْ مِثْقَالَ ذَرَّةٍ خَيْراً ______',
      missingWord: 'يَرَهُ',
      options: ['يَرَهُ', 'يَجِدْهُ', 'يَنَلْهُ'],
    ),
  ];

  /// يختار 5 تحديات لأكمل الآية مع أولوية للسور التي حفظها الطفل!
  static List<KidsAyahCompleteChallenge> pickAyahRound({
    required Set<int> memorizedSurahs,
    int count = 5,
    math.Random? random,
  }) {
    final rng = random ?? math.Random();
    final prioritized = ayahCompleteChallenges
        .where((c) => memorizedSurahs.contains(c.surahNumber))
        .toList()
      ..shuffle(rng);
    final rest = ayahCompleteChallenges
        .where((c) => !memorizedSurahs.contains(c.surahNumber))
        .toList()
      ..shuffle(rng);
    return [...prioritized, ...rest].take(count).toList();
  }
}
