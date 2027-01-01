package com.alsakeenah.al_sakeenah.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.alsakeenah.al_sakeenah.MainActivity
import com.alsakeenah.al_sakeenah.R

class AlSakeenahWidgetProvider : AppWidgetProvider() {

    private data class WidgetEntry(
        val badge: String,
        val mainText: String,
        val subText: String
    )

    companion object {
        const val ACTION_REFRESH_WIDGET = "com.alsakeenah.al_sakeenah.ACTION_REFRESH_WIDGET"
        private const val PREFS_NAME = "alsakeenah_home_widget"
        private const val KEY_INDEX = "current_entry_index"

        private val entries = listOf(
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾",
                "سورة الرعد (٢٨) • تطمئن قلوب المؤمنين بذكر الله وتلاوة كتابه."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ",
                "كلمتان خفيفتان على اللسان ثقيلتان في الميزان حبيبتان إلى الرحمن."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ فَإِنَّ مَعَ الْعُسْرِ يُسْرًا ۝ إِنَّ مَعَ الْعُسْرِ يُسْرًا ﴾",
                "سورة الشرح (٥-٦) • بشارة إلهية بأن كل شدة يعقبها فرج وتيسير."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ",
                "كنزٌ من كنوز الجنة وتفويض كامل للأمر إلى الله تعالى."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ ﴾",
                "سورة الطلاق (٣) • من اعتمد على الله بصدق كفاه ما أهمّه."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ",
                "من صلى على النبي ﷺ واحدة صلى الله عليه بها عشراً."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ وَإِذَا سَأَلَكَ عِبَادِي عَنِّي فَإِنِّي قَرِيبٌ ﴾",
                "سورة البقرة (١٨٦) • الله قريب مجيب لدعاء الداعي إذا دعاه."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ",
                "الاستغفار مفتاح الطمأنينة والرزق ومغفرة الذنوب."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا ﴾",
                "سورة البقرة (٢٨٦) • رحمة الله بعباده، فلا يكلفهم فوق طاقتهم."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ",
                "من قالها سبعاً صباحاً ومساءً كفاه الله ما أهمّه."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ رَبِّ اشْرَحْ لِي صَدْرِي ۝ وَيَسِّرْ لِي أَمْرِي ﴾",
                "سورة طه (٢٥-٢٦) • دعاء مبارك لانشراح الصدر وتيسير الأمور."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ أَصْلِحْ لِي شَأْنِي كُلَّهُ",
                "وصية النبي ﷺ في الصباح والمساء."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ إِنَّ اللَّهَ مَعَ الصَّابِرِينَ ﴾",
                "سورة البقرة (١٥٣) • معيّة الله وتأييده وعونه لمن صبر واحتسب."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "لَا إِلَٰهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ",
                "دعوة ذي النون ما دعا بها مسلم في شيء قط إلا استجاب الله له."
            ),
            WidgetEntry(
                "السكينة • آية وتدبّر",
                "﴿ وَلَسَوْفَ يُعْطِيكَ رَبُّكَ فَتَرْضَىٰ ﴾",
                "سورة الضحى (٥) • وعد كريم بالعطاء الواسع والرضا التام."
            ),
            WidgetEntry(
                "السكينة • ذكر متجدّد",
                "رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ ﷺ نَبِيًّا",
                "من قالها ثلاثاً صباحاً ومساءً كان حقاً على الله أن يرضيه."
            )
        )

        fun updateWidgetViews(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            advanceIndex: Boolean
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val currentIdx = prefs.getInt(KEY_INDEX, 0)
            val nextIdx = if (advanceIndex) (currentIdx + 1) % entries.size else (currentIdx % entries.size)
            if (advanceIndex) {
                prefs.edit().putInt(KEY_INDEX, nextIdx).apply()
            }

            val entry = entries[nextIdx]
            val views = RemoteViews(context.packageName, R.layout.widget_al_sakeenah)
            views.setTextViewText(R.id.widget_badge, entry.badge)
            views.setTextViewText(R.id.widget_main_text, entry.mainText)
            views.setTextViewText(R.id.widget_sub_text, entry.subText)

            // Tap card body -> open Al-Sakeenah directly
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val launchPi = PendingIntent.getActivity(
                context,
                6101,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, launchPi)

            // Tap refresh icon -> cycle to next Ayah/Dhikr immediately
            val refreshIntent = Intent(context, AlSakeenahWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_WIDGET
            }
            val refreshPi = PendingIntent.getBroadcast(
                context,
                6102,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_refresh_btn, refreshPi)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        // Advance naturally on periodic updatePeriodMillis refreshes
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val hasRunBefore = prefs.contains(KEY_INDEX)
        if (!hasRunBefore) {
            prefs.edit().putInt(KEY_INDEX, 0).apply()
        }
        val shouldAdvance = hasRunBefore
        var advancedOnce = false
        for (appWidgetId in appWidgetIds) {
            updateWidgetViews(
                context,
                appWidgetManager,
                appWidgetId,
                advanceIndex = shouldAdvance && !advancedOnce
            )
            advancedOnce = true
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH_WIDGET) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, AlSakeenahWidgetProvider::class.java)
            )
            var advancedOnce = false
            for (id in ids) {
                updateWidgetViews(context, manager, id, advanceIndex = !advancedOnce)
                advancedOnce = true
            }
        }
    }
}
