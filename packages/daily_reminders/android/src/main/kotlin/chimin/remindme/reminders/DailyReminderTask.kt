package chimin.remindme.reminders

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.SystemClock
import org.json.JSONObject
import java.util.Calendar

object DailyReminderTask {
    const val CHANNEL = "daily_task_reminders"
    private const val ID = 804
    private const val LAST_ALERT = "lastAlertDay"
    private var lastRecovery: Long? = null

    private fun manager(context: Context) = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private fun prefs(context: Context) = context.getSharedPreferences("daily_reminders", Context.MODE_PRIVATE)
    private fun savedState(context: Context) = JSONObject(prefs(context).getString("state", "{}") ?: "{}")

    fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val channel = NotificationChannel(CHANNEL, "Daily task reminders", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Daily summary of overdue and today tasks"
            channel.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build())
            channel.enableVibration(true)
            channel.enableLights(true)
            manager(context).createNotificationChannel(channel)
        }
    }

    @Synchronized fun replace(context: Context, state: JSONObject, now: Calendar = Calendar.getInstance()) {
        val previous = savedState(context)
        val notifyNow = state.optBoolean("notifyNow")
        state.remove("notifyNow")
        // Commit the snapshot before returning to Dart or scheduling an alarm.
        if (!prefs(context).edit().putString("state", state.toString()).commit()) {
            throw IllegalStateException("Unable to save reminder snapshot")
        }
        reconcile(context, state, previous, now, notifyNow)
    }

    private fun reconcile(context: Context, state: JSONObject, previous: JSONObject?, now: Calendar, check: Boolean) {
        if (!state.optBoolean("active") || !state.optBoolean("enabled")) {
            DailyReminderScheduler.cancel(context)
            manager(context).cancel(ID)
            lastRecovery = null
            if (!state.optBoolean("active")) prefs(context).edit().remove(LAST_ALERT).apply()
            return
        }
        createChannel(context)
        val schedule = DailyReminderScheduler.schedule(context, state, previous, now)
        val recovered = schedule == DailyReminderScheduler.Schedule.RECOVERED
        val shouldCheck = check || schedule != DailyReminderScheduler.Schedule.UNCHANGED
        if (shouldCheck && DailyReminderScheduler.isDue(now, state) && shouldAlert(context, now, recovered)) {
            post(context, state, now)
            if (recovered) lastRecovery = SystemClock.elapsedRealtime()
        } else if (Build.VERSION.SDK_INT >= 23 && manager(context).activeNotifications.any { it.id == ID }) {
            post(context, state, now, onlyAlertOnce = true)
        }
    }

    private fun dayKey(date: Calendar) =
        date.get(Calendar.YEAR) * 10000 + (date.get(Calendar.MONTH) + 1) * 100 + date.get(Calendar.DAY_OF_MONTH)

    private fun shouldAlert(context: Context, now: Calendar, recovered: Boolean): Boolean {
        if (prefs(context).getInt(LAST_ALERT, 0) != dayKey(now)) return true
        if (!recovered) return false
        // Boot and foreground initialization can restore the same alarm together.
        return lastRecovery?.let { SystemClock.elapsedRealtime() - it >= 30_000 } ?: true
    }

    fun summary(state: JSONObject, today: Calendar): Pair<String, List<String>> {
        val day = dayKey(today)
        var overdue = 0
        var dueToday = 0
        val titles = mutableListOf<String>()
        val tasks = state.optJSONArray("tasks")
        if (tasks != null) for (index in 0 until tasks.length()) {
            val task = tasks.optJSONObject(index) ?: continue
            if (task.optBoolean("completed") || task.optBoolean("deleted") || task.isNull("year")) continue
            val due = task.optInt("year") * 10000 + task.optInt("month") * 100 + task.optInt("day")
            if (due > day) continue
            if (due == day) dueToday++ else overdue++
            titles.add(task.optString("title", "(Untitled)"))
        }
        val counts = listOfNotNull(
            if (overdue > 0) "$overdue overdue" else null,
            if (dueToday > 0) "$dueToday today" else null,
        ).joinToString(" · ")
        return Pair(counts, titles)
    }

    private fun post(context: Context, state: JSONObject, now: Calendar, onlyAlertOnce: Boolean = false) {
        if (!state.optBoolean("active") || !state.optBoolean("enabled")) return
        val (counts, titles) = summary(state, now)
        if (titles.isEmpty()) { manager(context).cancel(ID); return }
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        if (Build.VERSION.SDK_INT >= 24 && !manager(context).areNotificationsEnabled()) return
        createChannel(context)
        if (Build.VERSION.SDK_INT >= 26 &&
            manager(context).getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
        launch.putExtra("dailyReminder", true)
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val tap = PendingIntent.getActivity(context, ID, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        builder.setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle(counts)
            .setContentText(titles.joinToString(", ").take(4000))
            .setStyle(Notification.BigTextStyle().bigText(titles.joinToString("\n").take(20000)))
            .setContentIntent(tap).setAutoCancel(true).setOnlyAlertOnce(onlyAlertOnce)
            .setCategory(Notification.CATEGORY_REMINDER)
        if (Build.VERSION.SDK_INT < 26) builder.setDefaults(Notification.DEFAULT_ALL).setPriority(Notification.PRIORITY_HIGH)
        manager(context).notify(ID, builder.build())
        if (!onlyAlertOnce) prefs(context).edit().putInt(LAST_ALERT, dayKey(now)).commit()
    }

    @Synchronized fun receive(context: Context, intent: Intent, now: Calendar = Calendar.getInstance()) {
        val snapshot = savedState(context)
        if (intent.action != DailyReminderScheduler.ACTION) {
            reconcile(context, snapshot, null, now, check = true)
            return
        }
        if (!snapshot.optBoolean("active") || !snapshot.optBoolean("enabled")) return
        DailyReminderScheduler.adjustForClockShift(context, snapshot, intent)
        if (DailyReminderScheduler.isDue(now, snapshot) && shouldAlert(context, now, recovered = false)) {
            post(context, snapshot, now)
        }
    }
}

class DailyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        DailyReminderTask.receive(context, intent)
    }
}
