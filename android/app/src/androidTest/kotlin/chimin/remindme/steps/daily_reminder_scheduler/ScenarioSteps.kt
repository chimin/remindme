package chimin.remindme.steps.daily_reminder_scheduler

import io.cucumber.java.en.Given
import io.cucumber.java.en.When
import io.cucumber.java.en.Then
import android.content.Intent
import androidx.test.platform.app.InstrumentationRegistry
import chimin.remindme.reminders.DailyReminderScheduler
import chimin.remindme.reminders.DailyReminderTask
import chimin.remindme.reminders.DailyReminderReceiver
import org.json.JSONArray
import org.junit.Assert.*
import java.util.Calendar

class ScenarioSteps {
    private val state = ScenarioContext()

    @Given("the Singapore clock is at the reminder time")
    fun theSingaporeClockIsAtTheReminderTime(): Unit = with(state) {
        now = date("Asia/Singapore", 2026, 11, 22, 8, 0)
    }

    @When("the next eight oclock reminder is calculated")
    fun theNextEightOclockReminderIsCalculated(): Unit = with(state) {
        next = DailyReminderScheduler.nextOccurrence(now, 8, 0)
    }

    @Then("the reminder is tomorrow at eight")
    fun theReminderIsTomorrowAtEight(): Unit = with(state) {
        assertEquals(23, next.get(Calendar.DAY_OF_MONTH))
        assertEquals(8, next.get(Calendar.HOUR_OF_DAY))
        assertTrue(next.timeInMillis > now.timeInMillis)
    }

    @Given("the New York clock is before the spring transition")
    fun theNewYorkClockIsBeforeTheSpringTransition(): Unit = with(state) {
        now = date("America/New_York", 2026, 3, 7, 9, 0)
    }

    @When("the next morning reminder is calculated across DST")
    fun theNextMorningReminderIsCalculatedAcrossDst(): Unit = with(state) {
        next = DailyReminderScheduler.nextOccurrence(now, 8, 0)
    }

    @Then("the reminder keeps eight oclock after twenty two hours")
    fun theReminderKeepsEightOclockAfterTwentyTwoHours(): Unit = with(state) {
        assertEquals(8, next.get(Calendar.HOUR_OF_DAY))
        assertEquals(8, next.get(Calendar.DAY_OF_MONTH))
        assertEquals(22L * 60 * 60 * 1000, next.timeInMillis - now.timeInMillis)
    }

    @Given("the New York clock is after the missing spring hour")
    fun theNewYorkClockIsAfterTheMissingSpringHour(): Unit = with(state) {
        now = date("America/New_York", 2026, 3, 8, 12, 0)
    }

    @When("the next two thirty reminder is calculated")
    fun theNextTwoThirtyReminderIsCalculated(): Unit = with(state) {
        next = DailyReminderScheduler.nextOccurrence(now, 2, 30)
    }

    @Then("the reminder uses two thirty tomorrow")
    fun theReminderUsesTwoThirtyTomorrow(): Unit = with(state) {
        assertEquals(9, next.get(Calendar.DAY_OF_MONTH))
        assertEquals(2, next.get(Calendar.HOUR_OF_DAY))
        assertEquals(30, next.get(Calendar.MINUTE))
    }

    @Given("three local timezones are available")
    fun threeLocalTimezonesAreAvailable(): Unit = with(state) {
        occurrences.clear()
    }

    @When("the reminder is calculated one minute before eight in each timezone")
    fun theReminderIsCalculatedOneMinuteBeforeEightInEachTimezone(): Unit = with(state) {
        for (zone in listOf("Asia/Singapore", "America/New_York", "Pacific/Auckland")) {
            val local = date(zone, 2026, 11, 22, 7, 59)
            occurrences.add(local to DailyReminderScheduler.nextOccurrence(local, 8, 0))
        }
    }

    @Then("each reminder keeps the local date and is one minute away")
    fun eachReminderKeepsTheLocalDateAndIsOneMinuteAway(): Unit = with(state) {
        for ((local, reminder) in occurrences) {
            assertEquals(22, reminder.get(Calendar.DAY_OF_MONTH))
            assertEquals(60_000L, reminder.timeInMillis - local.timeInMillis)
        }
    }

    @Given("the New York clock is in the repeated autumn hour")
    fun theNewYorkClockIsInTheRepeatedAutumnHour(): Unit = with(state) {
        now = date("America/New_York", 2026, 11, 1, 1, 30)
    }

    @When("the already fired one thirty reminder is calculated")
    fun theAlreadyFiredOneThirtyReminderIsCalculated(): Unit = with(state) {
        next = DailyReminderScheduler.nextOccurrence(now, 1, 30, tomorrow = true)
    }

    @Then("the repeated hour is skipped until tomorrow")
    fun theRepeatedHourIsSkippedUntilTomorrow(): Unit = with(state) {
        assertEquals(2, next.get(Calendar.DAY_OF_MONTH))
        assertEquals(1, next.get(Calendar.HOUR_OF_DAY))
        assertTrue(next.timeInMillis > now.timeInMillis)
    }

    @Given("an active reminder schedule is saved")
    fun anActiveReminderScheduleIsSaved(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture())
        originalAlarm = dailyAlarm()
    }

    @When("the saved task list becomes empty")
    fun clearTasks(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("tasks", JSONArray()))
    }

    @When("a daily check finds no tasks")
    fun checkEmptyList(): Unit = with(state) {
        DailyReminderReceiver().onReceive(context, Intent("chimin.remindme.DAILY_REMINDER"))
        waitForNotification(false)
    }

    @Then("the original repeating alarm is unchanged")
    fun checkOriginalAlarm(): Unit = with(state) {
        assertEquals(originalAlarm, dailyAlarm())
    }

    @When("the reminder time changes to nine fifteen")
    fun enableAtNineFifteen(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("hour", 9).put("minute", 15))
    }

    @When("the daily reminder is enabled again")
    fun reenableReminder() = enableAtNineFifteen()

    @Then("one daily alarm targets nine fifteen")
    fun checkNewTime(): Unit = with(state) {
        assertNotEquals(originalAlarm, dailyAlarm())
        assertTrue(alarmEntries().single().contains("09:15:00"))
    }

    @When("the daily reminder is disabled")
    fun disableReminder(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("enabled", false))
    }

    @When("the reminder account is disconnected")
    fun disconnectAccount(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("active", false))
    }

    @Then("no daily alarm remains")
    fun checkCancelled(): Unit = with(state) {
        assertTrue(alarmEntries().isEmpty())
    }

    @Given("a morning reminder is saved before its time")
    fun saveMorningReminder(): Unit = with(state) {
        grantPermission()
        now = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, 7)
        }
        DailyReminderTask.replace(context, fixture(), now)
        originalAlarm = dailyAlarm()
    }

    @When("boot package and clock change broadcasts are received")
    fun bootPackageAndClockChangeBroadcastsAreReceived(): Unit = with(state) {
        for (action in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED)) {
            DailyReminderTask.receive(context, Intent(action), now)
            assertTrue(alarmEntries().single().contains("08:00:00"))
            restoredAlarms.add(manager.activeNotifications.any { it.id == 804 } to dailyAlarm())
        }
    }

    @Then("each broadcast restores the alarm without a notification")
    fun eachBroadcastRestoresTheAlarmWithoutANotification(): Unit = with(state) {
        for ((posted, alarm) in restoredAlarms) {
            assertFalse(posted)
            assertNotEquals(originalAlarm, alarm)
            originalAlarm = alarm
        }
    }

    @Given("closed app alarm arming is explicitly requested")
    fun closedAppAlarmArmingIsExplicitlyRequested(): Unit = with(state) {
        org.junit.Assume.assumeTrue("Pass -e armDailyReminder true to retain the armed alarm",
            InstrumentationRegistry.getArguments().getString("armDailyReminder") == "true")
    }

    @When("a repeating reminder is armed for an upcoming minute")
    fun armUpcomingReminder(): Unit = with(state) {
        grantPermission()
        val target = Calendar.getInstance().apply { add(Calendar.SECOND, 75) }
        DailyReminderTask.replace(context, fixture()
            .put("hour", target.get(Calendar.HOUR_OF_DAY)).put("minute", target.get(Calendar.MINUTE)))
    }

    @Then("the armed schedule is retained for manual closed app observation")
    fun checkArmedAlarm(): Unit = with(state) {
        dailyAlarm()
    }
}
