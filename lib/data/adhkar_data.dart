import 'package:flutter/material.dart';

/// تصنيفات الأذكار في تطبيق "السكينة".
enum AdhkarCategory {
  morning,
  evening,
  afterPrayer,
  tasbih,
}

extension AdhkarCategoryX on AdhkarCategory {
  String get shortLabel {
    switch (this) {
      case AdhkarCategory.morning:
        return 'الصباح';
      case AdhkarCategory.evening:
        return 'المساء';
      case AdhkarCategory.afterPrayer:
        return 'بعد الصلاة';
      case AdhkarCategory.tasbih:
        return 'المسبحة';
    }
  }

  String get fullTitle {
    switch (this) {
      case AdhkarCategory.morning:
        return 'أذكار الصباح';
      case AdhkarCategory.evening:
        return 'أذكار المساء';
      case AdhkarCategory.afterPrayer:
        return 'أذكار بعد الصلاة';
      case AdhkarCategory.tasbih:
        return 'المسبحة الإلكترونية';
    }
  }

  IconData get icon {
    switch (this) {
      case AdhkarCategory.morning:
        return Icons.wb_sunny_outlined;
      case AdhkarCategory.evening:
        return Icons.nights_stay_outlined;
      case AdhkarCategory.afterPrayer:
        return Icons.mosque_outlined;
      case AdhkarCategory.tasbih:
        return Icons.touch_app_outlined;
    }
  }
}

/// نموذج ذكر واحد مدمج أوفلاين (من حصن المسلم).
class DhikrItem {
  final String id;
  final AdhkarCategory category;
  final String title;
  final String text;
  final int targetCount;
  final String virtue;

  const DhikrItem({
    required this.id,
    required this.category,
    required this.title,
    required this.text,
    required this.targetCount,
    required this.virtue,
  });
}

/// قاعدة بيانات محلية مدمجة 100% أوفلاين لأذكار الصباح والمساء وبعد الصلاة والمسبحة
/// معتمدة من كتاب «حصن المسلم» للأذكار الصحيحة المأثورة.
class AdhkarData {
  AdhkarData._();

  static const String _ayatAlKursi =
      'أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ\n'
      'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ '
      'لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ إِلَّا بِإِذْنِهِ ۚ '
      'يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ '
      'وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ.';

  static const String _surahIkhlas =
      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n'
      'قُلْ هُوَ اللَّهُ أَحَدٌ ۝ اللَّهُ الصَّمَدُ ۝ لَمْ يَلِدْ وَلَمْ يُولَدْ ۝ وَلَمْ يَكُنْ لَهُ كُفُوًا أَحَدٌ.';

  static const String _surahFalaq =
      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n'
      'قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ ۝ مِنْ شَرِّ مَا خَلَقَ ۝ وَمِنْ شَرِّ غَاسِقٍ إِذَا وَقَبَ ۝ '
      'وَمِنْ شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ ۝ وَمِنْ شَرِّ حَاسِدٍ إِذَا حَسَدَ.';

  static const String _surahNas =
      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n'
      'قُلْ أَعُوذُ بِرَبِّ النَّاسِ ۝ مَلِكِ النَّاسِ ۝ إِلَٰهِ النَّاسِ ۝ مِنْ شَرِّ الْوَسْوَاسِ الْخَنَّاسِ ۝ '
      'الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ ۝ مِنَ الْجِنَّةِ وَالنَّاسِ.';

  static const String _sayyidAlIstighfar =
      'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَٰهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، '
      'أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ.';

  /// أذكار الصباح (16 ذكراً)
  static const List<DhikrItem> morningAdhkar = [
    DhikrItem(
      id: 'm_01',
      category: AdhkarCategory.morning,
      title: 'آية الكرسي',
      text: _ayatAlKursi,
      targetCount: 1,
      virtue: 'من قالها حين يصبح أُجير من الجن حتى يمسي (حصن المسلم).',
    ),
    DhikrItem(
      id: 'm_02',
      category: AdhkarCategory.morning,
      title: 'سورة الإخلاص',
      text: _surahIkhlas,
      targetCount: 3,
      virtue: 'من قرأها مع المعوذتين ثلاثاً حين يصبح كفته من كل شيء (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'm_03',
      category: AdhkarCategory.morning,
      title: 'سورة الفلق',
      text: _surahFalaq,
      targetCount: 3,
      virtue: 'تكفي قارئها مع الإخلاص والناس ثلاثاً من كل شر (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'm_04',
      category: AdhkarCategory.morning,
      title: 'سورة الناس',
      text: _surahNas,
      targetCount: 3,
      virtue: 'حرزٌ وكفايةٌ بإذن الله من الوسواس وكل سوء (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'm_05',
      category: AdhkarCategory.morning,
      title: 'أصبحنا وأصبح الملك لله',
      text:
          'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، '
          'لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَٰذَا الْيَوْمِ وَخَيْرَ مَا بَعْدَهُ، '
          'وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَٰذَا الْيَوْمِ وَشَرِّ مَا بَعْدَهُ، رَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ، '
          'رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ.',
      targetCount: 1,
      virtue: 'من أذكار النبي ﷺ الثابتة في الصباح (رواه مسلم).',
    ),
    DhikrItem(
      id: 'm_06',
      category: AdhkarCategory.morning,
      title: 'اللهم بك أصبحنا',
      text:
          'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ.',
      targetCount: 1,
      virtue: 'كان النبي ﷺ يعلمها أصحابه عند الصباح (رواه الترمذي).',
    ),
    DhikrItem(
      id: 'm_07',
      category: AdhkarCategory.morning,
      title: 'سيد الاستغفار',
      text: _sayyidAlIstighfar,
      targetCount: 1,
      virtue: 'من قالها موقناً بها حين يصبح فمات من يومه دخل الجنة (رواه البخاري).',
    ),
    DhikrItem(
      id: 'm_08',
      category: AdhkarCategory.morning,
      title: 'الإشهاد على التوحيد',
      text:
          'اللَّهُمَّ إِنِّي أَصْبَحْتُ أُشْهِدُكَ وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ وَجَمِيعَ خَلْقِكَ، '
          'أَنَّكَ أَنْتَ اللَّهُ لَا إِلَٰهَ إِلَّا أَنْتَ وَحْدَكَ لَا شَرِيكَ لَكَ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ.',
      targetCount: 4,
      virtue: 'من قالها أربع مرات حين يصبح أعتقه الله من النار (حصن المسلم).',
    ),
    DhikrItem(
      id: 'm_09',
      category: AdhkarCategory.morning,
      title: 'شكر النعمة',
      text:
          'اللَّهُمَّ مَا أَصْبَحَ بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ فَمِنْكَ وَحْدَكَ لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ.',
      targetCount: 1,
      virtue: 'من قالها حين يصبح فقد أدى شكر يومه (رواه أبو داود).',
    ),
    DhikrItem(
      id: 'm_10',
      category: AdhkarCategory.morning,
      title: 'سؤال العافية',
      text:
          'اللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي فِي بَصَرِي، لَا إِلَٰهَ إِلَّا أَنْتَ. '
          'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْكُفْرِ وَالْفَقْرِ، وَأَعُوذُ بِكَ مِنْ عَذَابِ الْقَبْرِ، لَا إِلَٰهَ إِلَّا أَنْتَ.',
      targetCount: 3,
      virtue: 'دعاء جامع للعافية في البدن والدين والدنيا (رواه أبو داود).',
    ),
    DhikrItem(
      id: 'm_11',
      category: AdhkarCategory.morning,
      title: 'التوكل على الله',
      text:
          'حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ.',
      targetCount: 7,
      virtue: 'من قالها سبعاً حين يصبح كفاه الله ما أهمّه من أمر الدنيا والآخرة (حصن المسلم).',
    ),
    DhikrItem(
      id: 'm_12',
      category: AdhkarCategory.morning,
      title: 'التحصين بسم الله',
      text:
          'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ.',
      targetCount: 3,
      virtue: 'من قالها ثلاثاً صباحاً لم يضره شيء (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'm_13',
      category: AdhkarCategory.morning,
      title: 'الرضا بالله رباً',
      text:
          'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا.',
      targetCount: 3,
      virtue: 'من قالها ثلاثاً حين يصبح كان حقاً على الله أن يرضيه يوم القيامة (رواه أحمد والترمذي).',
    ),
    DhikrItem(
      id: 'm_14',
      category: AdhkarCategory.morning,
      title: 'الاستغاثة بالحي القيوم',
      text:
          'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ.',
      targetCount: 1,
      virtue: 'وصية النبي ﷺ لفاطمة رضي الله عنها في الصباح والمساء (رواه النسائي والحاكم).',
    ),
    DhikrItem(
      id: 'm_15',
      category: AdhkarCategory.morning,
      title: 'سبحان الله وبحمده',
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
      targetCount: 100,
      virtue: 'من قالها مائة مرة حين يصبح حُطّت خطاياه وإن كانت مثل زبد البحر (متفق عليه).',
    ),
    DhikrItem(
      id: 'm_16',
      category: AdhkarCategory.morning,
      title: 'التهليل والصلاة على النبي ﷺ',
      text:
          'لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
      targetCount: 10,
      virtue: 'كانت له عدل أربع رقاب وكُتبت له عشر حسنات وحرز من الشيطان (رواه مسلم والنسائي).',
    ),
  ];

  /// أذكار المساء (16 ذكراً)
  static const List<DhikrItem> eveningAdhkar = [
    DhikrItem(
      id: 'e_01',
      category: AdhkarCategory.evening,
      title: 'آية الكرسي',
      text: _ayatAlKursi,
      targetCount: 1,
      virtue: 'من قالها حين يمسي أُجير من الجن حتى يصبح (حصن المسلم).',
    ),
    DhikrItem(
      id: 'e_02',
      category: AdhkarCategory.evening,
      title: 'سورة الإخلاص',
      text: _surahIkhlas,
      targetCount: 3,
      virtue: 'من قرأها مع المعوذتين ثلاثاً حين يمسي كفته من كل شيء (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'e_03',
      category: AdhkarCategory.evening,
      title: 'سورة الفلق',
      text: _surahFalaq,
      targetCount: 3,
      virtue: 'تكفي قارئها مع الإخلاص والناس ثلاثاً من كل شر (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'e_04',
      category: AdhkarCategory.evening,
      title: 'سورة الناس',
      text: _surahNas,
      targetCount: 3,
      virtue: 'حرزٌ وكفايةٌ بإذن الله من الوسواس وكل سوء (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'e_05',
      category: AdhkarCategory.evening,
      title: 'أمسينا وأمسى الملك لله',
      text:
          'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، '
          'لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَٰذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا، '
          'وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَٰذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا، رَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ، '
          'رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ.',
      targetCount: 1,
      virtue: 'من أذكار النبي ﷺ الثابتة في المساء (رواه مسلم).',
    ),
    DhikrItem(
      id: 'e_06',
      category: AdhkarCategory.evening,
      title: 'اللهم بك أمسينا',
      text:
          'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ.',
      targetCount: 1,
      virtue: 'كان النبي ﷺ يعلمها أصحابه عند المساء (رواه الترمذي).',
    ),
    DhikrItem(
      id: 'e_07',
      category: AdhkarCategory.evening,
      title: 'سيد الاستغفار',
      text: _sayyidAlIstighfar,
      targetCount: 1,
      virtue: 'من قالها موقناً بها حين يمسي فمات من ليلته دخل الجنة (رواه البخاري).',
    ),
    DhikrItem(
      id: 'e_08',
      category: AdhkarCategory.evening,
      title: 'الإشهاد على التوحيد',
      text:
          'اللَّهُمَّ إِنِّي أَمْسَيْتُ أُشْهِدُكَ وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ وَجَمِيعَ خَلْقِكَ، '
          'أَنَّكَ أَنْتَ اللَّهُ لَا إِلَٰهَ إِلَّا أَنْتَ وَحْدَكَ لَا شَرِيكَ لَكَ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ.',
      targetCount: 4,
      virtue: 'من قالها أربع مرات حين يمسي أعتقه الله من النار (حصن المسلم).',
    ),
    DhikrItem(
      id: 'e_09',
      category: AdhkarCategory.evening,
      title: 'شكر النعمة',
      text:
          'اللَّهُمَّ مَا أَمْسَى بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ فَمِنْكَ وَحْدَكَ لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ.',
      targetCount: 1,
      virtue: 'من قالها حين يمسي فقد أدى شكر ليلته (رواه أبو داود).',
    ),
    DhikrItem(
      id: 'e_10',
      category: AdhkarCategory.evening,
      title: 'سؤال العافية',
      text:
          'اللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي فِي بَصَرِي، لَا إِلَٰهَ إِلَّا أَنْتَ. '
          'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْكُفْرِ وَالْفَقْرِ، وَأَعُوذُ بِكَ مِنْ عَذَابِ الْقَبْرِ، لَا إِلَٰهَ إِلَّا أَنْتَ.',
      targetCount: 3,
      virtue: 'دعاء جامع للعافية في البدن والدين والدنيا (رواه أبو داود).',
    ),
    DhikrItem(
      id: 'e_11',
      category: AdhkarCategory.evening,
      title: 'التوكل على الله',
      text:
          'حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ.',
      targetCount: 7,
      virtue: 'من قالها سبعاً حين يمسي كفاه الله ما أهمّه من أمر الدنيا والآخرة (حصن المسلم).',
    ),
    DhikrItem(
      id: 'e_12',
      category: AdhkarCategory.evening,
      title: 'التحصين بسم الله',
      text:
          'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ.',
      targetCount: 3,
      virtue: 'من قالها ثلاثاً مساءً لم يضره شيء (رواه أبو داود والترمذي).',
    ),
    DhikrItem(
      id: 'e_13',
      category: AdhkarCategory.evening,
      title: 'الاستعاذة بكلمات الله التامات',
      text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.',
      targetCount: 3,
      virtue: 'من قالها ثلاثاً إذا أمسى لم تضره حمة تلك الليلة (رواه مسلم).',
    ),
    DhikrItem(
      id: 'e_14',
      category: AdhkarCategory.evening,
      title: 'الرضا بالله رباً',
      text:
          'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا.',
      targetCount: 3,
      virtue: 'من قالها ثلاثاً حين يمسي كان حقاً على الله أن يرضيه يوم القيامة (رواه أحمد والترمذي).',
    ),
    DhikrItem(
      id: 'e_15',
      category: AdhkarCategory.evening,
      title: 'الاستغاثة بالحي القيوم',
      text:
          'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ.',
      targetCount: 1,
      virtue: 'وصية النبي ﷺ في الصباح والمساء (رواه النسائي والحاكم).',
    ),
    DhikrItem(
      id: 'e_16',
      category: AdhkarCategory.evening,
      title: 'سبحان الله وبحمده',
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
      targetCount: 100,
      virtue: 'من قالها مائة مرة حين يمسي حُطّت خطاياه وإن كانت مثل زبد البحر (متفق عليه).',
    ),
  ];

  /// أذكار بعد السلام من الصلاة المفروضة (9 أذكار)
  static const List<DhikrItem> afterPrayerAdhkar = [
    DhikrItem(
      id: 'p_01',
      category: AdhkarCategory.afterPrayer,
      title: 'الاستغفار بعد السلام',
      text: 'أَسْتَغْفِرُ اللَّهَ.',
      targetCount: 3,
      virtue: 'كان النبي ﷺ إذا انصرف من صلاته استغفر ثلاثاً (رواه مسلم).',
    ),
    DhikrItem(
      id: 'p_02',
      category: AdhkarCategory.afterPrayer,
      title: 'اللهم أنت السلام',
      text: 'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ.',
      targetCount: 1,
      virtue: 'ثابت عن النبي ﷺ مباشرة بعد الاستغفار ثلاثاً (رواه مسلم).',
    ),
    DhikrItem(
      id: 'p_03',
      category: AdhkarCategory.afterPrayer,
      title: 'التهليل والتعظيم',
      text:
          'لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، '
          'اللَّهُمَّ لَا مَانِعَ لِمَا أَعْطَيْتَ، وَلَا مُعْطِيَ لِمَا مَنَعْتَ، وَلَا يَنْفَعُ ذَا الْجَدِّ مِنْكَ الْجَدُّ.',
      targetCount: 1,
      virtue: 'من الأذكار الثابتة دبر كل صلاة مكتوبة (متفق عليه).',
    ),
    DhikrItem(
      id: 'p_04',
      category: AdhkarCategory.afterPrayer,
      title: 'التسبيح',
      text: 'سُبْحَانَ اللَّهِ.',
      targetCount: 33,
      virtue: 'من سبّح الله دبر كل صلاة ثلاثاً وثلاثين مع الحمد والتكبير غُفرت خطاياه (رواه مسلم).',
    ),
    DhikrItem(
      id: 'p_05',
      category: AdhkarCategory.afterPrayer,
      title: 'التحميد',
      text: 'الْحَمْدُ لِلَّهِ.',
      targetCount: 33,
      virtue: 'ثلاثاً وثلاثين دبر كل صلاة مكتوبة (رواه مسلم).',
    ),
    DhikrItem(
      id: 'p_06',
      category: AdhkarCategory.afterPrayer,
      title: 'التكبير',
      text: 'اللَّهُ أَكْبَرُ.',
      targetCount: 33,
      virtue: 'ثلاثاً وثلاثين دبر كل صلاة مكتوبة (رواه مسلم).',
    ),
    DhikrItem(
      id: 'p_07',
      category: AdhkarCategory.afterPrayer,
      title: 'تمام المائة',
      text:
          'لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
      targetCount: 1,
      virtue: 'تمام المائة بعد التسبيح والتحميد والتكبير؛ تُغفر بها الخطايا وإن كانت مثل زبد البحر (رواه مسلم).',
    ),
    DhikrItem(
      id: 'p_08',
      category: AdhkarCategory.afterPrayer,
      title: 'آية الكرسي',
      text: _ayatAlKursi,
      targetCount: 1,
      virtue: 'من قرأها دبر كل صلاة مكتوبة لم يمنعه من دخول الجنة إلا أن يموت (رواه النسائي).',
    ),
    DhikrItem(
      id: 'p_09',
      category: AdhkarCategory.afterPrayer,
      title: 'المعوذات والدعاء بالإعانة',
      text:
          'قراءة سورة الإخلاص والفلق والناس (مرة بعد كل صلاة، وثلاثاً بعد الفجر والمغرب).\n'
          'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ.',
      targetCount: 1,
      virtue: 'وصية النبي ﷺ لمعاذ بن جبل رضي الله عنه دبر كل صلاة (رواه أبو داود والنسائي).',
    ),
  ];

  /// أذكار جاهزة للمسبحة الإلكترونية
  static const List<DhikrItem> tasbihPresets = [
    DhikrItem(
      id: 't_01',
      category: AdhkarCategory.tasbih,
      title: 'التسبيح',
      text: 'سُبْحَانَ اللَّهِ',
      targetCount: 33,
      virtue: 'أحب الكلام إلى الله أربع: سبحان الله، والحمد لله، ولا إله إلا الله، والله أكبر.',
    ),
    DhikrItem(
      id: 't_02',
      category: AdhkarCategory.tasbih,
      title: 'التحميد',
      text: 'الْحَمْدُ لِلَّهِ',
      targetCount: 33,
      virtue: 'الحمد لله تملأ الميزان (رواه مسلم).',
    ),
    DhikrItem(
      id: 't_03',
      category: AdhkarCategory.tasbih,
      title: 'التكبير',
      text: 'اللَّهُ أَكْبَرُ',
      targetCount: 33,
      virtue: 'من الباقيات الصالحات التي يُضاعف بها الأجر.',
    ),
    DhikrItem(
      id: 't_04',
      category: AdhkarCategory.tasbih,
      title: 'الاستغفار',
      text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
      targetCount: 100,
      virtue: 'كان النبي ﷺ يستغفر الله ويتوب إليه في اليوم أكثر من سبعين مرة (رواه البخاري).',
    ),
    DhikrItem(
      id: 't_05',
      category: AdhkarCategory.tasbih,
      title: 'التسبيح والتحميد',
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      targetCount: 100,
      virtue: 'كلمتان خفيفتان على اللسان ثقيلتان في الميزان حبيبتان إلى الرحمن (متفق عليه).',
    ),
    DhikrItem(
      id: 't_06',
      category: AdhkarCategory.tasbih,
      title: 'الصلاة على النبي ﷺ',
      text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      targetCount: 100,
      virtue: 'من صلى عليّ واحدة صلى الله عليه بها عشراً (رواه مسلم).',
    ),
    DhikrItem(
      id: 't_07',
      category: AdhkarCategory.tasbih,
      title: 'الحوقلة',
      text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      targetCount: 100,
      virtue: 'كنزٌ من كنوز الجنة (متفق عليه).',
    ),
  ];

  static List<DhikrItem> itemsForCategory(AdhkarCategory category) {
    switch (category) {
      case AdhkarCategory.morning:
        return morningAdhkar;
      case AdhkarCategory.evening:
        return eveningAdhkar;
      case AdhkarCategory.afterPrayer:
        return afterPrayerAdhkar;
      case AdhkarCategory.tasbih:
        return tasbihPresets;
    }
  }

  static List<DhikrItem> get allAdhkar => [
        ...morningAdhkar,
        ...eveningAdhkar,
        ...afterPrayerAdhkar,
        ...tasbihPresets,
      ];

  /// يزيل حركات التشكيل وعلامات الوقف القرآنية مؤقتاً لمن يفضّل القراءة بدون تشكيل.
  static final RegExp _diacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED]',
  );

  static String stripDiacritics(String text) {
    return text.replaceAll(_diacriticsRegex, '').replaceAll(RegExp(r' {2,}'), ' ').trim();
  }
}
