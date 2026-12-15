package chimin.remindme.steps.daily_reminder_scheduler

import android.app.AlarmManager
import chimin.remindme.support.ReminderFixture
import org.junit.Assert.*
import java.util.Calendar

class ScenarioContext : ReminderFixture() {
    lateinit var now: Calendar
    lateinit var next: Calendar
    val occurrences = mutableListOf<Pair<Calendar, Calendar>>()
    lateinit var originalAlarm: String
    val restoredAlarms = mutableListOf<Pair<Boolean, String>>()

    fun dailyAlarm(): String {
        val entry = alarmEntries().single()
        assertTrue(entry, entry.contains("repeatInterval=${AlarmManager.INTERVAL_DAY} "))
        assertFalse(entry, entry.contains("window=0 "))
        return entry.substringBefore(" ")
    }
}
