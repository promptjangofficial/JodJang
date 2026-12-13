package com.promptjang.jodjang

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shows the reminders that the app has written down, also when it is not
 * running. The app hands over a new list whenever something changes, see
 * reminders.dart. Only the earliest one has an alarm; when that goes off, the
 * next one gets it. The alarm may be a few minutes late, so it needs no
 * permission.
 */
object Reminders {
    const val OPENED = "reminder"
    private const val CHANNEL = "reminders"
    private const val LIST = "list"
    private const val SEEN = "seen"
    private const val HOUR = 9

    private fun store(context: Context) =
        context.getSharedPreferences("reminders", Context.MODE_PRIVATE)

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    /**
     * Replaces all reminders. Those from before now are not shown any more:
     * the user is looking at the app. What is on screen and no longer in the
     * list goes away.
     */
    fun set(context: Context, list: String, channelName: String) {
        val tags = read(list).map { it.getString("tag") }.toSet()
        store(context).edit()
            .putString(LIST, list)
            .putLong(SEEN, System.currentTimeMillis())
            .apply()
        val manager = manager(context)
        if (Build.VERSION.SDK_INT >= 26 && tags.isNotEmpty()) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, channelName, NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
        for (shown in manager.activeNotifications) {
            // Android adds one without a tag when it groups them.
            if (shown.tag != null && shown.tag !in tags) manager.cancel(shown.tag, shown.id)
        }
        plan(context)
    }

    fun allowed(context: Context): Boolean = manager(context).areNotificationsEnabled() &&
        (Build.VERSION.SDK_INT < 33 ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED)

    /** Shows what has come up since the last time and plans the next one. */
    fun showDue(context: Context) {
        val store = store(context)
        val now = System.currentTimeMillis()
        val seen = store.getLong(SEEN, now)
        for (item in read(store.getString(LIST, null))) {
            if (time(item) in (seen + 1)..now) show(context, item)
        }
        store.edit().putLong(SEEN, now).apply()
        plan(context)
    }

    private fun read(list: String?): List<JSONObject> {
        val all = JSONArray(list ?: "[]")
        return List(all.length()) { all.getJSONObject(it) }
    }

    /** The day is kept, not the moment, so it stays in the morning after travelling. */
    private fun time(item: JSONObject): Long {
        val day = item.getInt("day")
        return Calendar.getInstance().apply {
            clear()
            set(day / 10000, day / 100 % 100 - 1, day % 100, HOUR, 0)
        }.timeInMillis
    }

    private fun plan(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = PendingIntent.getBroadcast(
            context, 0, Intent(context, ReminderReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val now = System.currentTimeMillis()
        val next = read(store(context).getString(LIST, null)).map(::time).filter { it > now }.minOrNull()
        if (next == null) {
            alarms.cancel(intent)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)
        }
    }

    private fun show(context: Context, item: JSONObject) {
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra(OPENED, true),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder =
            if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        manager(context).notify(
            item.getString("tag"), 1,
            builder
                .setSmallIcon(R.drawable.ic_notify)
                .setColor(context.getColor(R.color.reminder))
                .setContentTitle(item.getString("title"))
                .setContentText(item.getString("body"))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build(),
        )
    }
}

/**
 * Wakes up for the alarm, and when Android has forgotten it or its moment has
 * moved: after a restart, an update, or a change of the clock.
 */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Reminders.showDue(context)
}
