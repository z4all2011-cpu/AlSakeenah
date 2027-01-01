package com.alsakeenah.al_sakeenah.reminders

import java.util.Calendar

/**
 * حساب التاريخ الهجري العربي 100% أوفلاين (خوارزمية التقويم الإسلامي القياسية / الكويتية)
 * متطابق حرفياً مع `lib/utils/hijri_date.dart` مع دعم إزاحة من -2 إلى +2 يوم.
 */
object HijriCalendarHelper {
    private val arabicMonths = arrayOf(
        "محرم",
        "صفر",
        "ربيع الأول",
        "ربيع الآخر",
        "جمادى الأولى",
        "جمادى الآخرة",
        "رجب",
        "شعبان",
        "رمضان",
        "شوال",
        "ذو القعدة",
        "ذو الحجة"
    )

    data class HijriDate(val year: Int, val month: Int, val day: Int) {
        val monthNameArabic: String
            get() = arabicMonths[(month - 1).coerceIn(0, arabicMonths.lastIndex)]

        val formattedArabic: String
            get() = "$day $monthNameArabic $year هـ"
    }

    fun gregorianToJdn(year: Int, month: Int, day: Int): Int {
        val a = (14 - month) / 12
        val y = year + 4800 - a
        val m = month + 12 * a - 3
        return day +
            ((153 * m + 2) / 5) +
            365 * y +
            (y / 4) -
            (y / 100) +
            (y / 400) -
            32045
    }

    fun fromCalendar(cal: Calendar, dayOffset: Int = 0): HijriDate {
        val year = cal.get(Calendar.YEAR)
        val month = cal.get(Calendar.MONTH) + 1
        val day = cal.get(Calendar.DAY_OF_MONTH)
        return fromGregorian(year, month, day, dayOffset)
    }

    fun fromGregorian(year: Int, month: Int, day: Int, dayOffset: Int = 0): HijriDate {
        val clampedOffset = dayOffset.coerceIn(-2, 2)
        val jdn = gregorianToJdn(year, month, day) + clampedOffset

        var l = jdn - 1948440 + 10632
        val n = (l - 1) / 10631
        l = l - 10631 * n + 354
        val j = ((10985 - l) / 5316) * ((50 * l) / 17719) +
            (l / 5670) * ((43 * l) / 15238)
        l = l -
            ((30 - j) / 15) * ((17719 * j) / 50) -
            (j / 16) * ((15238 * j) / 43) +
            29
        val hMonth = (24 * l) / 709
        val hDay = l - (709 * hMonth) / 24
        val hYear = 30 * n + j - 30

        return HijriDate(year = hYear, month = hMonth, day = hDay)
    }
}
