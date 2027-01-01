package com.alsakeenah.al_sakeenah.reminders

import java.util.Calendar
import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.tan

/**
 * حساب مواقيت الصلاة الخمس 100% أوفلاين في Kotlin بنفس المعادلات الفلكية
 * الموجودة في `lib/services/prayer_times_service.dart` حتى يتمكّن الإشعار الثابت
 * من التحديث تلقائياً عند كل صلاة وبعد إعادة تشغيل الهاتف دون تشغيل Flutter.
 */
object PrayerTimesCalculator {

    data class Config(
        val cityName: String,
        val latitude: Double,
        val longitude: Double,
        val utcOffsetHours: Double,
        val method: String,
        val madhab: String,
        val hijriDayOffset: Int
    )

    data class NextPrayerInfo(
        val prayerId: String,
        val prayerFullTitle: String,
        val triggerMillis: Long,
        val formattedTimeArabic: String
    )

    private fun degToRad(d: Double) = d * Math.PI / 180.0
    private fun radToDeg(r: Double) = r * 180.0 / Math.PI
    private fun sinD(d: Double) = sin(degToRad(d))
    private fun cosD(d: Double) = cos(degToRad(d))
    private fun tanD(d: Double) = tan(degToRad(d))
    private fun asinD(x: Double) = radToDeg(asin(x.coerceIn(-1.0, 1.0)))
    private fun acosD(x: Double) = radToDeg(acos(x.coerceIn(-1.0, 1.0)))
    private fun atan2D(y: Double, x: Double) = radToDeg(atan2(y, x))
    private fun acotD(x: Double) = radToDeg(atan(1.0 / x))

    private fun fixAngle(a: Double): Double {
        val r = a - 360.0 * floor(a / 360.0)
        return if (r < 0.0) r + 360.0 else r
    }

    private fun fixHour(h: Double): Double {
        val r = h - 24.0 * floor(h / 24.0)
        return if (r < 0.0) r + 24.0 else r
    }

    private fun julianDay(year: Int, month: Int, day: Int): Double {
        var y = year
        var m = month
        if (m <= 2) {
            y -= 1
            m += 12
        }
        val a = floor(y / 100.0)
        val b = 2.0 - a + floor(a / 4.0)
        return floor(365.25 * (y + 4716)) +
            floor(30.6001 * (m + 1)) +
            day +
            b -
            1524.5
    }

    private fun sunPosition(jd: Double): Pair<Double, Double> {
        val d = jd - 2451545.0
        val g = fixAngle(357.529 + 0.98560028 * d)
        val q = fixAngle(280.459 + 0.98564736 * d)
        val l = fixAngle(q + 1.915 * sinD(g) + 0.020 * sinD(2.0 * g))

        val e = 23.439 - 0.00000036 * d
        val ra = atan2D(cosD(e) * sinD(l), cosD(l)) / 15.0
        val decl = asinD(sinD(e) * sinD(l))
        val eqt = q / 15.0 - fixHour(ra)
        return decl to eqt
    }

    private fun midDay(jd: Double, dayFraction: Double): Double {
        val (_, eqt) = sunPosition(jd + dayFraction)
        return fixHour(12.0 - eqt)
    }

    private fun sunAngleTime(
        jd: Double,
        lat: Double,
        angleDeg: Double,
        dayFraction: Double,
        isMorning: Boolean
    ): Double {
        val (decl, _) = sunPosition(jd + dayFraction)
        val noon = midDay(jd, dayFraction)
        val numerator = -sinD(angleDeg) - sinD(decl) * sinD(lat)
        val denominator = cosD(decl) * cosD(lat)
        val cosT = (numerator / denominator).coerceIn(-1.0, 1.0)
        val t = acosD(cosT) / 15.0
        return noon + if (isMorning) -t else t
    }

    private fun asrTime(
        jd: Double,
        lat: Double,
        shadowFactor: Int,
        dayFraction: Double
    ): Double {
        val (decl, _) = sunPosition(jd + dayFraction)
        val angle = -acotD(shadowFactor + tanD(abs(lat - decl)))
        return sunAngleTime(jd, lat, angle, dayFraction, isMorning = false)
    }

    private fun methodParams(method: String): Triple<Double, Double?, Int> = when (method) {
        "ummAlQura" -> Triple(18.5, null, 90)
        "mwl" -> Triple(18.0, 17.0, 0)
        "karachi" -> Triple(18.0, 18.0, 0)
        "isna" -> Triple(15.0, 15.0, 0)
        else -> Triple(19.5, 17.5, 0) // egyptian
    }

    private fun calculateObligatoryForDay(
        year: Int,
        month: Int,
        day: Int,
        config: Config
    ): List<Triple<String, String, Long>> {
        val lat = config.latitude
        val lng = config.longitude
        val tz = config.utcOffsetHours
        val (fajrAngle, ishaAngle, ishaIntervalMinutes) = methodParams(config.method)
        val shadowFactor = if (config.madhab == "hanafi") 2 else 1

        val jdBase = julianDay(year, month, day) - lng / (15.0 * 24.0)

        var fajr = 5.0 / 24.0
        var dhuhr = 12.0 / 24.0
        var asr = 13.0 / 24.0
        var maghrib = 18.0 / 24.0
        var isha = 19.0 / 24.0

        repeat(2) {
            fajr = sunAngleTime(jdBase, lat, fajrAngle, fajr, isMorning = true) / 24.0
            dhuhr = midDay(jdBase, dhuhr) / 24.0
            asr = asrTime(jdBase, lat, shadowFactor, asr) / 24.0
            maghrib = sunAngleTime(jdBase, lat, 0.833, maghrib, isMorning = false) / 24.0
            isha = if (ishaAngle != null) {
                sunAngleTime(jdBase, lat, ishaAngle, isha, isMorning = false) / 24.0
            } else {
                maghrib + (ishaIntervalMinutes / (24.0 * 60.0))
            }
        }

        val tzShift = tz - lng / 15.0

        fun toMillis(dayFrac: Double): Long {
            val hours = fixHour(dayFrac * 24.0 + tzShift)
            val totalMinutes = (hours * 60.0).roundToInt()
            val h = (totalMinutes / 60) % 24
            val m = totalMinutes % 60
            return Calendar.getInstance().apply {
                set(Calendar.YEAR, year)
                set(Calendar.MONTH, month - 1)
                set(Calendar.DAY_OF_MONTH, day)
                set(Calendar.HOUR_OF_DAY, h)
                set(Calendar.MINUTE, m)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
        }

        val fajrMs = toMillis(fajr)
        val dhuhrMs = toMillis(dhuhr)
        val asrMs = toMillis(asr)
        val maghribMs = toMillis(maghrib)
        val ishaMs = if (ishaAngle != null) {
            toMillis(isha)
        } else {
            maghribMs + ishaIntervalMinutes * 60_000L
        }

        return listOf(
            Triple("fajr", "صلاة الفجر", fajrMs),
            Triple("dhuhr", "صلاة الظهر", dhuhrMs),
            Triple("asr", "صلاة العصر", asrMs),
            Triple("maghrib", "صلاة المغرب", maghribMs),
            Triple("isha", "صلاة العشاء", ishaMs)
        )
    }

    fun formatTimeArabic(timeMillis: Long): String {
        val cal = Calendar.getInstance().apply { timeInMillis = timeMillis }
        val hour24 = cal.get(Calendar.HOUR_OF_DAY)
        val minute = cal.get(Calendar.MINUTE)
        val isPm = hour24 >= 12
        val h12 = if (hour24 % 12 == 0) 12 else hour24 % 12
        val mm = minute.toString().padStart(2, '0')
        return "$h12:$mm ${if (isPm) "م" else "ص"}"
    }

    fun resolveNextPrayer(
        config: Config,
        nowMillis: Long = System.currentTimeMillis()
    ): NextPrayerInfo {
        val todayCal = Calendar.getInstance().apply { timeInMillis = nowMillis }
        val todayPrayers = calculateObligatoryForDay(
            todayCal.get(Calendar.YEAR),
            todayCal.get(Calendar.MONTH) + 1,
            todayCal.get(Calendar.DAY_OF_MONTH),
            config
        )

        for ((id, title, millis) in todayPrayers) {
            if (millis > nowMillis + 1000L) {
                return NextPrayerInfo(
                    prayerId = id,
                    prayerFullTitle = title,
                    triggerMillis = millis,
                    formattedTimeArabic = formatTimeArabic(millis)
                )
            }
        }

        val tomorrowCal = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            add(Calendar.DAY_OF_YEAR, 1)
        }
        val tomorrowFajr = calculateObligatoryForDay(
            tomorrowCal.get(Calendar.YEAR),
            tomorrowCal.get(Calendar.MONTH) + 1,
            tomorrowCal.get(Calendar.DAY_OF_MONTH),
            config
        ).first()

        return NextPrayerInfo(
            prayerId = tomorrowFajr.first,
            prayerFullTitle = tomorrowFajr.second,
            triggerMillis = tomorrowFajr.third,
            formattedTimeArabic = formatTimeArabic(tomorrowFajr.third)
        )
    }
}
