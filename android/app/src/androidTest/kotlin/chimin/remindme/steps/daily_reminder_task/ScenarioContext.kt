package chimin.remindme.steps.daily_reminder_task

import android.app.PendingIntent
import android.content.Intent
import chimin.remindme.reminders.DailyReminderReceiver
import chimin.remindme.reminders.DailyReminderTask
import chimin.remindme.support.ReminderFixture
import java.util.Calendar
import java.text.SimpleDateFormat
import java.util.Locale
import org.json.JSONObject

class ScenarioContext : ReminderFixture() {
    lateinit var snapshot: JSONObject
    lateinit var summary: Pair<String, List<String>>
    lateinit var channel: android.app.NotificationChannel
    var disabledNotification = false

    // Use a future date so a real alarm cannot race a simulated clock.
    fun clock(hour: Int) = Calendar.getInstance().apply {
        add(Calendar.DAY_OF_MONTH, 1)
        set(Calendar.HOUR_OF_DAY, hour)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }

    fun resumeAt(hour: Int) {
        DailyReminderTask.replace(context, fixture().put("notifyNow", true), clock(hour))
    }

    fun dismiss() {
        manager.cancel(804)
        waitForNotification(false)
    }

    fun restore() {
        DailyReminderTask.receive(context, Intent(Intent.ACTION_BOOT_COMPLETED), clock(9))
    }

    fun removeAlarm() {
        val intent = Intent(context, DailyReminderReceiver::class.java).setAction("chimin.remindme.DAILY_REMINDER")
        val pending = requireNotNull(PendingIntent.getBroadcast(context, 804, intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE))
        pending.cancel()
    }

    fun expectedTomorrow(): String {
        val tomorrow = clock(8).apply { add(Calendar.DAY_OF_MONTH, 1) }
        return SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(tomorrow.time)
    }
}
