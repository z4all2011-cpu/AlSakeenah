import 'package:flutter/material.dart';

class KidsWuduStep {
  final int number;
  final String title;
  final String detail;
  final String dhikr;
  final String visualKey;
  final String voiceKey;
  final Color color;

  const KidsWuduStep({
    required this.number,
    required this.title,
    required this.detail,
    required this.dhikr,
    required this.visualKey,
    required this.voiceKey,
    required this.color,
  });
}

class KidsWuduOrderCard {
  final int orderIndex; // 0..5
  final String title;
  final String shortHint;
  final IconData icon;
  final Color color;

  const KidsWuduOrderCard({
    required this.orderIndex,
    required this.title,
    required this.shortHint,
    required this.icon,
    required this.color,
  });
}

class KidsPrayerStep {
  final int number;
  final String title;
  final String detail;
  final String dhikr;
  final String visualKey;
  final Color color;

  const KidsPrayerStep({
    required this.number,
    required this.title,
    required this.detail,
    required this.dhikr,
    required this.visualKey,
    required this.color,
  });
}

class KidsDailyPrayerInfo {
  final String name;
  final int rakaat;
  final String timeLabel;
  final IconData icon;
  final Color color;

  const KidsDailyPrayerInfo({
    required this.name,
    required this.rakaat,
    required this.timeLabel,
    required this.icon,
    required this.color,
  });
}

/// بيانات دليل الوضوء (10 خطوات) والصلاة (8 خطوات + ركعات الصلوات الخمس) ولعبة ترتيب الوضوء.
class KidsWuduPrayerData {
  KidsWuduPrayerData._();

  static const List<KidsWuduStep> wuduSteps = [
    KidsWuduStep(
      number: 1,
      title: 'النية والتسمية',
      detail: 'أنوي في قلبي أن أتوضأ طاعةً لله، ثم أقول باسم الله قبل البدء.',
      dhikr: 'بِسْمِ اللَّهِ',
      visualKey: 'niyyah',
      voiceKey: 'wudu_01',
      color: Color(0xFF0EA5E9),
    ),
    KidsWuduStep(
      number: 2,
      title: 'غسل الكفّين ثلاثاً',
      detail: 'أغسل كفّيَّ جيداً ثلاث مرات بالماء النظيف وأخلّل بين الأصابع.',
      dhikr: 'أَغْسِلُ كَفَّيَّ ثَلَاثَ مَرَّاتٍ',
      visualKey: 'hands',
      voiceKey: 'wudu_02',
      color: Color(0xFF06B6D4),
    ),
    KidsWuduStep(
      number: 3,
      title: 'المضمضة ثلاثاً',
      detail: 'أضع قليلاً من الماء في فمي وأحرّكه ثم أخرجه ثلاث مرات.',
      dhikr: 'أَتَمَضْمَضُ ثَلَاثَ مَرَّاتٍ',
      visualKey: 'mouth',
      voiceKey: 'wudu_03',
      color: Color(0xFF14B8A6),
    ),
    KidsWuduStep(
      number: 4,
      title: 'الاستنشاق والاستنثار ثلاثاً',
      detail: 'أستنشق الماء برفق في أنفي بيدي اليمنى ثم أستنثره بيدي اليسرى ثلاث مرات.',
      dhikr: 'أَسْتَنْشِقُ وَأَسْتَنْثِرُ ثَلَاثاً',
      visualKey: 'nose',
      voiceKey: 'wudu_04',
      color: Color(0xFF10B981),
    ),
    KidsWuduStep(
      number: 5,
      title: 'غسل الوجه ثلاثاً',
      detail: 'أغسل وجهي كاملاً من منبت الشعر إلى أسفل الذقن ومن الأذن إلى الأذن ثلاث مرات.',
      dhikr: 'أَغْسِلُ وَجْهِي ثَلَاثَ مَرَّاتٍ',
      visualKey: 'face',
      voiceKey: 'wudu_05',
      color: Color(0xFF22C55E),
    ),
    KidsWuduStep(
      number: 6,
      title: 'غسل اليدين إلى المرفقين ثلاثاً',
      detail: 'أغسل يدي اليمنى من أطراف الأصابع إلى المرفق ثلاثاً، ثم اليسرى مثلها ثلاثاً.',
      dhikr: 'أَغْسِلُ يَدِيَ الْيُمْنَى ثُمَّ الْيُسْرَى إِلَى الْمِرْفَقَيْنِ',
      visualKey: 'arms',
      voiceKey: 'wudu_06',
      color: Color(0xFF3B82F6),
    ),
    KidsWuduStep(
      number: 7,
      title: 'مسح الرأس مرة واحدة',
      detail: 'أمسح رأسي بالماء من مقدمة الرأس إلى الخلف ثم أرجع إلى المقدمة مرة واحدة.',
      dhikr: 'أَمْسَحُ رَأْسِي مَرَّةً وَاحِدَةً',
      visualKey: 'head',
      voiceKey: 'wudu_07',
      color: Color(0xFF6366F1),
    ),
    KidsWuduStep(
      number: 8,
      title: 'مسح الأذنين مرة واحدة',
      detail: 'أمسح داخل أذنيَّ بالسبابتين وخارجهما بالإبهامين برفق مرة واحدة.',
      dhikr: 'أَمْسَحُ أُذُنَيَّ مَرَّةً وَاحِدَةً',
      visualKey: 'ears',
      voiceKey: 'wudu_08',
      color: Color(0xFF8B5CF6),
    ),
    KidsWuduStep(
      number: 9,
      title: 'غسل الرجلين إلى الكعبين ثلاثاً',
      detail: 'أغسل رجلي اليمنى مع الكعبين وبين الأصابع ثلاثاً، ثم رجلي اليسرى ثلاثاً.',
      dhikr: 'أَغْسِلُ رِجْلِيَ الْيُمْنَى ثُمَّ الْيُسْرَى ثَلَاثاً',
      visualKey: 'feet',
      voiceKey: 'wudu_09',
      color: Color(0xFF0284C7),
    ),
    KidsWuduStep(
      number: 10,
      title: 'الدعاء بعد الوضوء',
      detail: 'بعد إتمام الوضوء أقول الشهادتين وأدعو الله أن يجعلني من المتطهرين.',
      dhikr: 'أَشْهَدُ أَنْ لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، وَأَشْهَدُ أَنَّ مُحَمَّداً عَبْدُهُ وَرَسُولُهُ، اللَّهُمَّ اجْعَلْنِي مِنَ التَّوَّابِينَ وَاجْعَلْنِي مِنَ الْمُتَطَهِّرِينَ',
      visualKey: 'dua',
      voiceKey: 'wudu_10',
      color: Color(0xFFF59E0B),
    ),
  ];

  /// 6 بطاقات أساسية للعبة «رتّب خطوات الوضوء».
  static const List<KidsWuduOrderCard> wuduOrderGameCards = [
    KidsWuduOrderCard(
      orderIndex: 0,
      title: 'التسمية وغسل الكفين',
      shortHint: 'نقول بسم الله ونغسل كفّينا',
      icon: Icons.clean_hands_rounded,
      color: Color(0xFF0EA5E9),
    ),
    KidsWuduOrderCard(
      orderIndex: 1,
      title: 'المضمضة والاستنشاق',
      shortHint: 'تنظيف الفم والأنف ثلاثاً',
      icon: Icons.water_drop_rounded,
      color: Color(0xFF14B8A6),
    ),
    KidsWuduOrderCard(
      orderIndex: 2,
      title: 'غسل الوجه كاملاً',
      shortHint: 'غسل الوجه ثلاث مرات',
      icon: Icons.face_retouching_natural_rounded,
      color: Color(0xFF10B981),
    ),
    KidsWuduOrderCard(
      orderIndex: 3,
      title: 'غسل اليدين إلى المرفقين',
      shortHint: 'اليمنى ثم اليسرى ثلاثاً',
      icon: Icons.front_hand_rounded,
      color: Color(0xFF3B82F6),
    ),
    KidsWuduOrderCard(
      orderIndex: 4,
      title: 'مسح الرأس والأذنين',
      shortHint: 'مسح لطيف مرة واحدة',
      icon: Icons.waves_rounded,
      color: Color(0xFF8B5CF6),
    ),
    KidsWuduOrderCard(
      orderIndex: 5,
      title: 'غسل الرجلين والدعاء',
      shortHint: 'إلى الكعبين ثم دعاء الوضوء',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFFF59E0B),
    ),
  ];

  static const List<KidsPrayerStep> prayerSteps = [
    KidsPrayerStep(
      number: 1,
      title: 'استقبال القبلة والنية',
      detail: 'أتوضأ وأقف بطمأنينة متجهاً نحو الكعبة المشرفة وأنوي الصلاة بقلبي.',
      dhikr: 'أَسْتَقْبِلُ الْقِبْلَةَ بِخُشُوعٍ',
      visualKey: 'stand',
      color: Color(0xFF059669),
    ),
    KidsPrayerStep(
      number: 2,
      title: 'تكبيرة الإحرام',
      detail: 'أرفع يديَّ حذو منكبيَّ وأقول الله أكبر لأدخل في الصلاة.',
      dhikr: 'اللَّهُ أَكْبَرُ',
      visualKey: 'takbir',
      color: Color(0xFF0EA5E9),
    ),
    KidsPrayerStep(
      number: 3,
      title: 'قراءة الفاتحة وسورة قصيرة',
      detail: 'أضع يدي اليمنى على اليسرى على صدري، وأقرأ سورة الفاتحة ثم سورة قصيرة.',
      dhikr: 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ...',
      visualKey: 'qiyam',
      color: Color(0xFF10B981),
    ),
    KidsPrayerStep(
      number: 4,
      title: 'الركوع بخشوع',
      detail: 'أكبّر وأركع وأضع يديَّ على ركبتيَّ وظهري مستوٍ وأسبّح الله ثلاثاً.',
      dhikr: 'سُبْحَانَ رَبِّيَ الْعَظِيمِ (3 مَرَّاتٍ)',
      visualKey: 'ruku',
      color: Color(0xFF3B82F6),
    ),
    KidsPrayerStep(
      number: 5,
      title: 'الاعتدال من الركوع',
      detail: 'أرفع من الركوع معتدلاً وأحمد الله تعالى.',
      dhikr: 'سَمِعَ اللَّهُ لِمَنْ حَمِدَهُ، رَبَّنَا وَلَكَ الْحَمْدُ',
      visualKey: 'stand',
      color: Color(0xFF6366F1),
    ),
    KidsPrayerStep(
      number: 6,
      title: 'السجود على الأرض',
      detail: 'أكبّر وأسجد على جبهتي وأنفي وكفّيَّ وركبتيَّ وأطراف قدميَّ وأسبّح ثلاثاً.',
      dhikr: 'سُبْحَانَ رَبِّيَ الْأَعْلَى (3 مَرَّاتٍ)',
      visualKey: 'sujud',
      color: Color(0xFF8B5CF6),
    ),
    KidsPrayerStep(
      number: 7,
      title: 'الجلوس بين السجدتين',
      detail: 'أرفع من السجود وأجلس مطمئناً وأدعو الله بالمغفرة ثم أسجد السجدة الثانية.',
      dhikr: 'رَبِّ اغْفِرْ لِي، رَبِّ اغْفِرْ لِي',
      visualKey: 'juloos',
      color: Color(0xFFEC4899),
    ),
    KidsPrayerStep(
      number: 8,
      title: 'التشهد والتسليم',
      detail: 'في نهاية الصلاة أجلس وأقرأ التشهد والصلاة الإبراهيمية ثم أسلّم يميناً ويساراً.',
      dhikr: 'السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللَّهِ',
      visualKey: 'taslim',
      color: Color(0xFFF59E0B),
    ),
  ];

  static const List<KidsDailyPrayerInfo> fiveDailyPrayers = [
    KidsDailyPrayerInfo(
      name: 'الفجر',
      rakaat: 2,
      timeLabel: 'عند بزوغ الفجر',
      icon: Icons.wb_twilight_rounded,
      color: Color(0xFF0EA5E9),
    ),
    KidsDailyPrayerInfo(
      name: 'الظهر',
      rakaat: 4,
      timeLabel: 'منتصف النهار',
      icon: Icons.wb_sunny_rounded,
      color: Color(0xFFF59E0B),
    ),
    KidsDailyPrayerInfo(
      name: 'العصر',
      rakaat: 4,
      timeLabel: 'بعد الظهر',
      icon: Icons.light_mode_rounded,
      color: Color(0xFFF97316),
    ),
    KidsDailyPrayerInfo(
      name: 'المغرب',
      rakaat: 3,
      timeLabel: 'عند غروب الشمس',
      icon: Icons.nights_stay_rounded,
      color: Color(0xFFEC4899),
    ),
    KidsDailyPrayerInfo(
      name: 'العشاء',
      rakaat: 4,
      timeLabel: 'في أول الليل',
      icon: Icons.bedtime_rounded,
      color: Color(0xFF6366F1),
    ),
  ];
}
