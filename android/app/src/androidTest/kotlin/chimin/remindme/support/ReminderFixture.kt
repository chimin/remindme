package chimin.remindme.support

import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.UiDevice
import chimin.remindme.reminders.DailyReminderTask
import org.json.JSONObject
import org.junit.Assert.assertEquals
import java.util.Calendar
import java.util.TimeZone

open class ReminderFixture {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    val context = instrumentation.targetContext
    val device = UiDevice.getInstance(instrumentation)
    val manager get() = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun alarmEntries(): List<String> {
        val lines = device.executeShellCommand("dumpsys alarm").lines()
        return lines.indices.filter { lines[it].trim() == "tag=*walarm*:chimin.remindme.DAILY_REMINDER" }
            .map { lines[it - 1].substringAfter("Alarm{") + " " + lines[it + 1].trim() }
    }

    fun fixture(): JSONObject {
        val today = Calendar.getInstance()
        val yesterday = today.clone() as Calendar
        yesterday.add(Calendar.DAY_OF_MONTH, -1)
        fun task(title: String, day: Calendar) = JSONObject().put("title", title)
            .put("year", day.get(Calendar.YEAR)).put("month", day.get(Calendar.MONTH) + 1)
            .put("day", day.get(Calendar.DAY_OF_MONTH))
        return JSONObject().put("active", true).put("enabled", true).put("hour", 8).put("minute", 0)
            .put("tasks", org.json.JSONArray().put(task("Renew library books", yesterday))
                .put(task("Pick up groceries", today)))
    }

    fun waitForNotification(expected: Boolean) {
        repeat(50) {
            if (manager.activeNotifications.any { it.id == 804 } == expected) return
            Thread.sleep(100)
        }
        assertEquals(expected, manager.activeNotifications.any { it.id == 804 })
    }

    fun grantPermission() {
        if (Build.VERSION.SDK_INT >= 33) device.executeShellCommand("pm grant ${context.packageName} android.permission.POST_NOTIFICATIONS")
    }

    fun date(zone: String, year: Int, month: Int, day: Int, hour: Int, minute: Int): Calendar =
        Calendar.getInstance(TimeZone.getTimeZone(zone)).apply {
            clear(); set(year, month - 1, day, hour, minute, 0)
        }
}

class ReminderHooks : ReminderFixture() {
    private var snapshotSaved = false
    private var previousState: String? = null
    private var previousAlert = 0

    @io.cucumber.java.Before("@daily_reminders")
    fun rememberState() {
        val prefs = context.getSharedPreferences("daily_reminders", Context.MODE_PRIVATE)
        previousState = prefs.getString("state", null)
        previousAlert = prefs.getInt("lastAlertDay", 0)
        snapshotSaved = true
        DailyReminderTask.replace(context, JSONObject("{}"))
        waitForNotification(false)
    }

    @io.cucumber.java.After("@daily_reminders")
    fun restoreState() {
        if (snapshotSaved && InstrumentationRegistry.getArguments().getString("armDailyReminder") != "true") {
            DailyReminderTask.replace(context, JSONObject(previousState ?: "{}"))
            val editor = context.getSharedPreferences("daily_reminders", Context.MODE_PRIVATE).edit()
            if (previousAlert == 0) editor.remove("lastAlertDay") else editor.putInt("lastAlertDay", previousAlert)
            editor.commit()
            device.pressHome()
        }
    }
}
