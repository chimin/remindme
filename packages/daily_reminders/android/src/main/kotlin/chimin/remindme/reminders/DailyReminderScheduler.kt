package chimin.remindme.reminders

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.json.JSONObject
import java.util.Calendar

object DailyReminderScheduler {
    internal const val ACTION = "chimin.remindme.DAILY_REMINDER"
    private const val REQUEST_CODE = 804
    private const val FIRST_TRIGGER = "firstTrigger"

    private fun alarm(context: Context) = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private fun intent(context: Context) = Intent(context, DailyReminderReceiver::class.java).setAction(ACTION)

    private fun existing(context: Context) = PendingIntent.getBroadcast(
        context, REQUEST_CODE, intent(context), PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
    )

    private fun today(now: Calendar, hour: Int, minute: Int): Calendar {
        val next = now.clone() as Calendar
        next.set(Calendar.HOUR_OF_DAY, hour)
        next.set(Calendar.MINUTE, minute)
        next.set(Calendar.SECOND, 0)
        next.set(Calendar.MILLISECOND, 0)
        return next
    }

    internal fun isDue(now: Calendar, state: JSONObject): Boolean =
        today(now, state.optInt("hour", 8), state.optInt("minute", 0)).timeInMillis <= now.timeInMillis

    fun nextOccurrence(now: Calendar, hour: Int, minute: Int, tomorrow: Boolean = false): Calendar {
        val next = today(now, hour, minute)
        if (tomorrow || next.timeInMillis <= now.timeInMillis) {
            next.timeInMillis = now.timeInMillis
            next.add(Calendar.DAY_OF_MONTH, 1)
            next.set(Calendar.HOUR_OF_DAY, hour)
            next.set(Calendar.MINUTE, minute)
            next.set(Calendar.SECOND, 0)
            next.set(Calendar.MILLISECOND, 0)
        }
        return next
    }

    internal fun cancel(context: Context) {
        existing(context)?.let {
            alarm(context).cancel(it)
            it.cancel()
        }
    }

    internal enum class Schedule { UNCHANGED, CONFIGURED, RECOVERED }

    internal fun schedule(context: Context, state: JSONObject, previous: JSONObject?, now: Calendar): Schedule {
        val hour = state.optInt("hour", 8)
        val minute = state.optInt("minute", 0)
        val unchanged = previous != null && previous.optBoolean("active") && previous.optBoolean("enabled") &&
            previous.optInt("hour", 8) == hour && previous.optInt("minute", 0) == minute
        if (unchanged && existing(context) != null) return Schedule.UNCHANGED

        repeatDaily(context, nextOccurrence(now, hour, minute))
        return if (previous == null || unchanged) Schedule.RECOVERED else Schedule.CONFIGURED
    }

    internal fun adjustForClockShift(context: Context, state: JSONObject, intent: Intent) {
        val first = intent.getLongExtra(FIRST_TRIGGER, 0L)
        if (first == 0L) return
        val next = nextOccurrence(
            Calendar.getInstance(), state.optInt("hour", 8), state.optInt("minute", 0), tomorrow = true
        )
        // A fixed 24-hour interval can cross a daylight-saving transition.
        if ((next.timeInMillis - first) % AlarmManager.INTERVAL_DAY != 0L) repeatDaily(context, next)
    }

    private fun repeatDaily(context: Context, first: Calendar) {
        val pending = PendingIntent.getBroadcast(
            context, REQUEST_CODE, intent(context).putExtra(FIRST_TRIGGER, first.timeInMillis),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarm(context).setInexactRepeating(
            AlarmManager.RTC_WAKEUP, first.timeInMillis, AlarmManager.INTERVAL_DAY, pending
        )
    }
}
