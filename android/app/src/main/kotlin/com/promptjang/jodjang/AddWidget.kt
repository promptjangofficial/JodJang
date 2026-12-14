package com.promptjang.jodjang

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import java.util.Locale

/**
 * The widget on the home screen: buttons that open the app with the form for a
 * new entry, see quick_add.dart. Anyone can see a home screen, so it never
 * shows an amount.
 */
open class AddWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        ids.forEach { draw(context, manager, it) }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        // From Android 12 on the home screen picks the right one by itself.
        if (Build.VERSION.SDK_INT < 31) draw(context, manager, id)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_LOCALE_CHANGED) drawAll(context)
    }

    companion object {
        /** What the form should be for: the name of an EntryKind. */
        const val KIND = "add"
        private val KINDS = listOf(null, "expense", "income", "transfer")
        private const val LANGUAGE = "language"

        private fun store(context: Context) = context.getSharedPreferences("widget", Context.MODE_PRIVATE)

        /**
         * The language chosen in the app. Null follows the device. Draws it in
         * any case: when the app was stopped, Android has forgotten what the
         * buttons do, and some devices never ask for them again.
         */
        fun setLanguage(context: Context, code: String?) {
            store(context).edit().putString(LANGUAGE, code).apply()
            drawAll(context)
        }

        /** Whether the home screen lets an app offer it a widget. */
        fun canPlace(context: Context): Boolean = Build.VERSION.SDK_INT >= 26 &&
            AppWidgetManager.getInstance(context)?.isRequestPinAppWidgetSupported == true

        /** Android asks the user where to put it. Some devices do nothing. */
        fun place(context: Context) {
            if (!canPlace(context) || Build.VERSION.SDK_INT < 26) return
            AppWidgetManager.getInstance(context)
                .requestPinAppWidget(ComponentName(context, AddWidget::class.java), null, null)
        }

        private fun ids(context: Context): List<Int> {
            val manager = AppWidgetManager.getInstance(context) ?: return emptyList()
            return listOf(AddWidget::class.java, SmallAddWidget::class.java)
                .flatMap { manager.getAppWidgetIds(ComponentName(context, it)).asList() }
        }

        /** How many there are on the home screen. */
        fun count(context: Context): Int = ids(context).size

        private fun drawAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            ids(context).forEach { draw(context, manager, it) }
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            val looks = looks(context)
            val views = if (Build.VERSION.SDK_INT >= 31) {
                RemoteViews(looks.associate { SizeF(it.width, it.height) to it.make() })
            } else {
                val options = manager.getAppWidgetOptions(id)
                val small = manager.getAppWidgetInfo(id)?.provider?.className == SmallAddWidget::class.java.name
                fun fitting(width: String, height: String): RemoteViews {
                    val w = options.getInt(width)
                    val h = options.getInt(height)
                    // Not every home screen tells the size.
                    val fit = if (w == 0) (if (small) looks.first() else looks.last()) else looks.filter { it.width <= w && it.height <= h }
                        .maxByOrNull { it.width * it.height } ?: looks.first()
                    return fit.make()
                }
                RemoteViews(
                    fitting(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT),
                    fitting(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT),
                )
            }
            manager.updateAppWidget(id, views)
        }

        /** One way to look, and the least room in dp that it needs. */
        private class Look(val width: Float, val height: Float, val make: () -> RemoteViews)

        /** The largest one that fits is shown. */
        private fun looks(context: Context): List<Look> {
            val code = store(context).getString(LANGUAGE, null)
            val words = if (code == null) context else context.createConfigurationContext(
                Configuration().apply { setLocale(Locale.forLanguageTag(code)) },
            )
            fun buttons(layout: Int) = RemoteViews(context.packageName, layout).apply {
                button(context, R.id.expense, "expense")
                button(context, R.id.income, "income")
                button(context, R.id.transfer, "transfer")
                setTextViewText(R.id.expense_label, words.getString(R.string.expense))
                setTextViewText(R.id.income_label, words.getString(R.string.income))
                setTextViewText(R.id.transfer_label, words.getString(R.string.transfer))
                button(context, android.R.id.background, null)
            }
            fun one(label: Boolean) = RemoteViews(context.packageName, R.layout.widget_one).apply {
                button(context, android.R.id.background, "expense")
                setContentDescription(android.R.id.background, words.getString(R.string.add_entry))
                setTextViewText(R.id.add_label, words.getString(R.string.add_entry))
                setViewVisibility(R.id.add_label, if (label) View.VISIBLE else View.GONE)
            }
            fun row(parrot: Boolean, tall: Boolean = false) = buttons(R.layout.widget_row).apply {
                setViewVisibility(R.id.parrot, if (parrot) View.VISIBLE else View.GONE)
                if (tall && Build.VERSION.SDK_INT >= 31) {
                    for (art in listOf(R.id.expense_art, R.id.income_art, R.id.transfer_art)) {
                        setViewLayoutWidth(art, 40f, TypedValue.COMPLEX_UNIT_DIP)
                        setViewLayoutHeight(art, 40f, TypedValue.COMPLEX_UNIT_DIP)
                    }
                }
            }
            return listOf(
                Look(40f, 40f) { one(label = false) },
                Look(125f, 40f) { one(label = true) },
                Look(190f, 56f) { row(parrot = false) },
                Look(125f, 120f) { buttons(R.layout.widget_square) },
                Look(260f, 100f) { row(parrot = true, tall = true) },
                Look(260f, 56f) { row(parrot = true) },
            )
        }

        private fun RemoteViews.button(context: Context, view: Int, kind: String?) {
            // The same intent as that of the app's icon. With any other one,
            // Android could start the app a second time on top of itself.
            val intent = Intent(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .setClass(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra(KIND, kind)
            setOnClickPendingIntent(
                view,
                PendingIntent.getActivity(
                    // One for each kind. What is inside does not tell two apart,
                    // so the later one would change the earlier one.
                    context, KINDS.indexOf(kind), intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
    }
}

/**
 * The same, but small from the start: not every home screen lets the user
 * change the size of a widget.
 */
class SmallAddWidget : AddWidget()
