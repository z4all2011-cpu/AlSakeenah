package com.alsakeenah.al_sakeenah.reminders

object ReminderConstants {
    const val PREFS_NAME = "alsakeenah_native_reminders"
    const val KEY_USE_SOUND = "use_sound"
    const val KEY_PRAYER_USE_SOUND = "prayer_use_sound"

    // Two distinct channels required by Android 8+ because channel sound cannot be mutated post-creation
    const val CHANNEL_SOUND_ID = "al_sakeenah_reminders_sound"
    const val CHANNEL_SOUND_NAME = "تذكيرات السكينة (صوت هادئ)"
    const val CHANNEL_SOUND_DESC = "تذكيرات لطيفة للأذكار وسورة الكهف والختمة بصوت تنبيه هادئ"

    const val CHANNEL_SILENT_ID = "al_sakeenah_reminders_silent"
    const val CHANNEL_SILENT_NAME = "تذكيرات السكينة (صامت)"
    const val CHANNEL_SILENT_DESC = "تذكيرات لطيفة صامتة بدون صوت أو اهتزاز"

    // Dedicated silent ongoing channel for live next-prayer countdown + Hijri date
    const val CHANNEL_PRAYER_ONGOING_ID = "al_sakeenah_prayer_ongoing"
    const val CHANNEL_PRAYER_ONGOING_NAME = "العدّ التنازلي للصلاة والتاريخ الهجري"
    const val CHANNEL_PRAYER_ONGOING_DESC = "شريط إشعار ثابت صامت يعرض الوقت المتبقي للصلاة القادمة والتاريخ الهجري"
    const val NOTIFICATION_ID_PRAYER_ONGOING = 5301
    const val ACTION_REFRESH_PRAYER_ONGOING = "com.alsakeenah.al_sakeenah.ACTION_REFRESH_PRAYER_ONGOING"

    const val ACTION_FIRE_REMINDER = "com.alsakeenah.al_sakeenah.ACTION_FIRE_REMINDER"
    const val EXTRA_REMINDER_ID = "reminder_id"
    const val EXTRA_REMINDER_TARGET = "reminder_target"

    const val ID_MORNING_ADHKAR = "morning_adhkar"
    const val ID_EVENING_ADHKAR = "evening_adhkar"
    const val ID_SURAH_KAHF = "surah_kahf"
    const val ID_KHATMAH_WIRD = "khatmah_wird"
    const val ID_SALAWAT_DHIKR = "salawat_dhikr"

    const val ID_PRAYER_FAJR = "prayer_fajr"
    const val ID_PRAYER_DHUHR = "prayer_dhuhr"
    const val ID_PRAYER_ASR = "prayer_asr"
    const val ID_PRAYER_MAGHRIB = "prayer_maghrib"
    const val ID_PRAYER_ISHA = "prayer_isha"

    data class ReminderSpec(
        val id: String,
        val notificationId: Int,
        val title: String,
        val body: String,
        val target: String,
        val defaultHour: Int,
        val defaultMinute: Int,
        val isFridayOnly: Boolean = false
    )

    val specs: Map<String, ReminderSpec> = mapOf(
        ID_MORNING_ADHKAR to ReminderSpec(
            id = ID_MORNING_ADHKAR,
            notificationId = 5101,
            title = "أذكار الصباح • السكينة",
            body = "ابدأ يومك بذكر الله وطمأنينة القلب، اضغط لقراءة أذكار الصباح.",
            target = "adhkar_morning",
            defaultHour = 7,
            defaultMinute = 0
        ),
        ID_EVENING_ADHKAR to ReminderSpec(
            id = ID_EVENING_ADHKAR,
            notificationId = 5102,
            title = "أذكار المساء • السكينة",
            body = "حصّن مساءك بالذكر والسكينة، اضغط لقراءة أذكار المساء.",
            target = "adhkar_evening",
            defaultHour = 17,
            defaultMinute = 0
        ),
        ID_SURAH_KAHF to ReminderSpec(
            id = ID_SURAH_KAHF,
            notificationId = 5103,
            title = "جمعة مباركة • سورة الكهف",
            body = "نورٌ ما بين الجمعتين، اضغط لقراءة سورة الكهف في المصحف.",
            target = "surah_kahf",
            defaultHour = 10,
            defaultMinute = 0,
            isFridayOnly = true
        ),
        ID_KHATMAH_WIRD to ReminderSpec(
            id = ID_KHATMAH_WIRD,
            notificationId = 5104,
            title = "ورد الختمة اليومي • السكينة",
            body = "دقائق هادئة مع كتاب الله لإتمام وردك اليومي من الختمة.",
            target = "khatmah",
            defaultHour = 21,
            defaultMinute = 0
        ),
        ID_SALAWAT_DHIKR to ReminderSpec(
            id = ID_SALAWAT_DHIKR,
            notificationId = 5105,
            title = "ذكر لطيف • الصلاة على النبي ﷺ",
            body = "اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ.",
            target = "adhkar_tasbih",
            defaultHour = 14,
            defaultMinute = 0
        ),
        ID_PRAYER_FAJR to ReminderSpec(
            id = ID_PRAYER_FAJR,
            notificationId = 5201,
            title = "حان الآن موعد صلاة الفجر",
            body = "الصلاة خير من النوم • اللهم بارك لنا في فجرنا.",
            target = "prayer_times",
            defaultHour = 5,
            defaultMinute = 0
        ),
        ID_PRAYER_DHUHR to ReminderSpec(
            id = ID_PRAYER_DHUHR,
            notificationId = 5202,
            title = "حان الآن موعد صلاة الظهر",
            body = "حيّ على الصلاة، حيّ على الفلاح • تقبّل الله طاعتك.",
            target = "prayer_times",
            defaultHour = 12,
            defaultMinute = 0
        ),
        ID_PRAYER_ASR to ReminderSpec(
            id = ID_PRAYER_ASR,
            notificationId = 5203,
            title = "حان الآن موعد صلاة العصر",
            body = "حافظوا على الصلوات والصلاة الوسطى • تقبّل الله منك.",
            target = "prayer_times",
            defaultHour = 15,
            defaultMinute = 0
        ),
        ID_PRAYER_MAGHRIB to ReminderSpec(
            id = ID_PRAYER_MAGHRIB,
            notificationId = 5204,
            title = "حان الآن موعد صلاة المغرب",
            body = "حيّ على الصلاة • بارك الله لك في مسائك.",
            target = "prayer_times",
            defaultHour = 17,
            defaultMinute = 30
        ),
        ID_PRAYER_ISHA to ReminderSpec(
            id = ID_PRAYER_ISHA,
            notificationId = 5205,
            title = "حان الآن موعد صلاة العشاء",
            body = "اللهم اجعل قرة أعيننا في الصلاة • تقبّل الله منك.",
            target = "prayer_times",
            defaultHour = 19,
            defaultMinute = 0
        )
    )

    fun enabledKey(id: String) = "enabled_$id"
    fun hourKey(id: String) = "hour_$id"
    fun minuteKey(id: String) = "minute_$id"
}
