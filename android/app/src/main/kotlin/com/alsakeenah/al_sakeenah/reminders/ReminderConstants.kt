package com.alsakeenah.al_sakeenah.reminders

object ReminderConstants {
    const val PREFS_NAME = "alsakeenah_native_reminders"
    const val KEY_USE_SOUND = "use_sound"

    // Two distinct channels required by Android 8+ because channel sound cannot be mutated post-creation
    const val CHANNEL_SOUND_ID = "al_sakeenah_reminders_sound"
    const val CHANNEL_SOUND_NAME = "تذكيرات السكينة (صوت هادئ)"
    const val CHANNEL_SOUND_DESC = "تذكيرات لطيفة للأذكار وسورة الكهف والختمة بصوت تنبيه هادئ"

    const val CHANNEL_SILENT_ID = "al_sakeenah_reminders_silent"
    const val CHANNEL_SILENT_NAME = "تذكيرات السكينة (صامت)"
    const val CHANNEL_SILENT_DESC = "تذكيرات لطيفة صامتة بدون صوت أو اهتزاز"

    const val ACTION_FIRE_REMINDER = "com.alsakeenah.al_sakeenah.ACTION_FIRE_REMINDER"
    const val EXTRA_REMINDER_ID = "reminder_id"
    const val EXTRA_REMINDER_TARGET = "reminder_target"

    const val ID_MORNING_ADHKAR = "morning_adhkar"
    const val ID_EVENING_ADHKAR = "evening_adhkar"
    const val ID_SURAH_KAHF = "surah_kahf"
    const val ID_KHATMAH_WIRD = "khatmah_wird"
    const val ID_SALAWAT_DHIKR = "salawat_dhikr"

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
        )
    )

    fun enabledKey(id: String) = "enabled_$id"
    fun hourKey(id: String) = "hour_$id"
    fun minuteKey(id: String) = "minute_$id"
}
