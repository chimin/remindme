package chimin.remindme.steps.daily_reminder_task

import io.cucumber.java.en.Given
import io.cucumber.java.en.When
import io.cucumber.java.en.Then
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.test.uiautomator.By
import androidx.test.uiautomator.Until
import chimin.remindme.reminders.DailyReminderTask
import chimin.remindme.reminders.DailyReminderReceiver
import org.json.JSONObject
import org.junit.Assert.*
import java.io.File
import java.util.Calendar

class ScenarioSteps {
    private val state = ScenarioContext()

    @Given("a reminder snapshot contains mixed task states")
    fun aReminderSnapshotContainsMixedTaskStates(): Unit = with(state) {
        snapshot = JSONObject("""{"tasks":[
          {"title":"Overdue","year":2026,"month":11,"day":21},
          {"title":"Today","year":2026,"month":11,"day":22},
          {"title":"Future","year":2026,"month":11,"day":23},
          {"title":"Completed","year":2026,"month":11,"day":21,"completed":true},
          {"title":"Deleted","year":2026,"month":11,"day":21,"deleted":true},
          {"title":"Undated","year":null}, {"title":"Invalid"}
        ]}""")
    }

    @When("the mixed snapshot is summarized for November twenty second")
    fun theMixedSnapshotIsSummarizedForNovemberTwentySecond(): Unit = with(state) {
        summary = DailyReminderTask.summary(snapshot, date("Asia/Singapore", 2026, 11, 22, 0, 0))
    }

    @Then("only overdue and today tasks appear in the summary")
    fun onlyOverdueAndTodayTasksAppearInTheSummary(): Unit = with(state) {
        assertEquals("1 overdue \u00b7 1 today", summary.first)
        assertEquals(listOf("Overdue", "Today"), summary.second)
    }

    @Given("a reminder snapshot contains two tasks due on November {int}")
    fun aReminderSnapshotContainsTwoTasksDueOnNovember(day: Int): Unit = with(state) {
        snapshot = JSONObject("""{"tasks":[
          {"title":"First task","year":2026,"month":11,"day":$day},
          {"title":"Second task","year":2026,"month":11,"day":$day}
        ]}""")
    }

    @Then("the summary heading is {string}")
    fun theSummaryHeadingIs(heading: String): Unit = with(state) {
        assertEquals(heading, summary.first)
    }

    @Then("the summary contains both task titles")
    fun theSummaryContainsBothTaskTitles(): Unit = with(state) {
        assertEquals(listOf("First task", "Second task"), summary.second)
    }

    @Given("a reminder snapshot has no tasks")
    fun aReminderSnapshotHasNoTasks(): Unit = with(state) {
        snapshot = JSONObject("""{"tasks":[]}""")
    }

    @When("the empty snapshot is summarized")
    fun theEmptySnapshotIsSummarized(): Unit = with(state) {
        summary = DailyReminderTask.summary(snapshot, Calendar.getInstance())
    }

    @Then("the summary has no task titles")
    fun theSummaryHasNoTaskTitles(): Unit = with(state) {
        assertEquals("", summary.first)
        assertTrue(summary.second.isEmpty())
    }

    private fun prepareBroadcast(reminder: JSONObject) = with(state) {
        DailyReminderTask.replace(context, fixture().put("hour", 0).put("tasks", org.json.JSONArray()))
        DailyReminderTask.replace(context, reminder.put("hour", 0))
        waitForNotification(false)
    }

    @Given("due reminders have notification permission")
    fun dueRemindersHaveNotificationPermission(): Unit = with(state) {
        grantPermission()
        prepareBroadcast(fixture())
    }

    @Given("two reminder tasks are due {int} days ago with notification permission")
    fun twoReminderTasksAreDueDaysAgoWithNotificationPermission(daysAgo: Int): Unit = with(state) {
        grantPermission()
        val due = Calendar.getInstance().apply { add(Calendar.DAY_OF_MONTH, -daysAgo) }
        val reminder = fixture()
        val tasks = reminder.getJSONArray("tasks")
        for (index in 0 until tasks.length()) {
            tasks.getJSONObject(index)
                .put("year", due.get(Calendar.YEAR))
                .put("month", due.get(Calendar.MONTH) + 1)
                .put("day", due.get(Calendar.DAY_OF_MONTH))
        }
        prepareBroadcast(reminder)
        device.pressHome()
        device.waitForIdle()
    }

    @Then("the reminder titled {string} is visible and captured as {string}")
    fun captureReminderWithTitle(heading: String, condition: String): Unit = with(state) {
        captureReminder(condition) {
            waitForNotification(true)
            val posted = manager.activeNotifications.single { it.id == 804 }.notification
            assertEquals(heading, posted.extras.getString("android.title"))
            assertTrue(device.wait(Until.hasObject(By.text(heading)), 10000))
            device.findObject(By.desc("Collapse"))?.click()
            device.waitForIdle()
            assertTrue(device.hasObject(By.text(heading)))
        }
    }

    @When("the daily reminder broadcast is received")
    fun theDailyReminderBroadcastIsReceived(): Unit = with(state) {
        DailyReminderReceiver().onReceive(context, Intent("chimin.remindme.DAILY_REMINDER"))
    }

    @Then("an expandable reminder summary contains the due tasks")
    fun checkExpandableSummary(): Unit = with(state) {
        waitForNotification(true)
        val posted = manager.activeNotifications.single { it.id == 804 }.notification
        assertEquals(chimin.remindme.reminders.R.drawable.ic_reminder, posted.smallIcon.resId)
        assertEquals("1 overdue \u00b7 1 today", posted.extras.getString("android.title"))
        assertTrue(posted.extras.getCharSequence("android.bigText").toString().contains("Pick up groceries"))
    }

    @When("the reminder notification shade is opened")
    fun openNotificationShade(): Unit = with(state) {
        waitForNotification(true)
        device.waitForIdle()
        assertTrue(device.openNotification())
    }

    @Then("the app symbol is visible in the status bar and captured")
    fun captureStatusBar(): Unit = with(state) {
        device.pressHome()
        device.waitForIdle()
        captureReminder("visible_in_status_bar") {
            assertTrue(device.wait(Until.gone(By.text("1 overdue \u00b7 1 today")), 15000))
            device.waitForIdle()
        }
    }

    @Then("the reminder notification is visible and captured")
    fun captureNotification(): Unit = with(state) {
        captureReminder("tasks_are_due") {
            assertTrue(device.wait(Until.hasObject(By.text("1 overdue \u00b7 1 today")), 10000))
            device.findObject(By.desc("Collapse"))?.click()
            device.waitForIdle()
        }
    }

    @When("the reminder notification is expanded")
    fun expandNotification(): Unit = with(state) {
        device.findObject(By.desc("Expand"))?.click()
        device.waitForIdle()
    }

    @Then("the expanded reminder notification is visible and captured")
    fun captureExpandedNotification(): Unit = with(state) {
        captureReminder("expanded") {
            assertTrue(device.wait(Until.hasObject(By.textContains("Pick up groceries")), 10000))
        }
    }

    private fun captureReminder(condition: String, check: () -> Unit = {}) = with(state) {
        val directory = File(context.getExternalFilesDir("test_output"), "golden/daily_reminder")
        directory.mkdirs()
        try {
            check()
            assertTrue(device.takeScreenshot(File(directory, "daily_reminder_when_$condition.png")))
        } catch (failure: Throwable) {
            device.takeScreenshot(File(directory, "daily_reminder_when_${condition}_FAILED.png"))
            throw failure
        }
    }

    @When("the reminder summary notification is tapped")
    fun tapNotification(): Unit = with(state) {
        device.findObject(By.text("1 overdue \u00b7 1 today")).click()
    }

    @Then("the reminder opens the app home")
    fun checkReminderHome(): Unit = with(state) {
        assertTrue(device.wait(Until.hasObject(By.pkg(context.packageName)), 20000))
    }

    @Given("a due reminder notification is posted")
    fun aDueReminderNotificationIsPosted(): Unit = with(state) {
        grantPermission()
        prepareBroadcast(fixture())
        DailyReminderReceiver().onReceive(context, Intent("chimin.remindme.DAILY_REMINDER"))
    }

    @When("the account signs out")
    fun theAccountSignsOut(): Unit = with(state) {
        DailyReminderTask.replace(context, JSONObject("""{"active":false,"enabled":true,"tasks":[]}"""))
    }

    @Then("the notification and saved tasks are cleared")
    fun theNotificationAndSavedTasksAreCleared(): Unit = with(state) {
        waitForNotification(false)
        assertFalse(manager.activeNotifications.any { it.id == 804 })
        val saved = context.getSharedPreferences("daily_reminders", Context.MODE_PRIVATE).getString("state", null)!!
        assertEquals(0, JSONObject(saved).getJSONArray("tasks").length())
    }

    @Given("notification permission was revoked before instrumentation")
    fun notificationPermissionWasRevokedBeforeInstrumentation(): Unit = with(state) {
        org.junit.Assume.assumeTrue("Revoke POST_NOTIFICATIONS before this isolated run",
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED)
        prepareBroadcast(fixture())
    }

    @When("a daily reminder is received without permission")
    fun aDailyReminderIsReceivedWithoutPermission(): Unit = with(state) {
        DailyReminderReceiver().onReceive(context, Intent("chimin.remindme.DAILY_REMINDER"))
    }

    @Then("notifications remain disabled and no reminder appears")
    fun notificationsRemainDisabledAndNoReminderAppears(): Unit = with(state) {
        waitForNotification(false)
        assertFalse(manager.areNotificationsEnabled())
        assertTrue(alarmEntries().single().contains("repeatInterval=86400000"))
        assertFalse(context.getSharedPreferences("daily_reminders", Context.MODE_PRIVATE).contains("lastAlertDay"))
    }

    @Given("notification permission is granted for suppression checks")
    fun notificationPermissionIsGrantedForSuppressionChecks(): Unit = with(state) {
        grantPermission()
    }

    @When("disabled and empty reminder snapshots are received")
    fun disabledAndEmptyReminderSnapshotsAreReceived(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("enabled", false))
        DailyReminderReceiver().onReceive(context, Intent("chimin.remindme.DAILY_REMINDER"))
        waitForNotification(false)
        disabledNotification = manager.activeNotifications.any { it.id == 804 }
        DailyReminderTask.replace(context, fixture().put("tasks", org.json.JSONArray()))
        DailyReminderReceiver().onReceive(context, Intent("chimin.remindme.DAILY_REMINDER"))
    }

    @Then("neither disabled nor empty reminders post notifications")
    fun neitherDisabledNorEmptyRemindersPostNotifications(): Unit = with(state) {
        waitForNotification(false)
        assertFalse(disabledNotification)
        assertFalse(manager.activeNotifications.any { it.id == 804 })
    }

    @Given("notification permission is granted for refresh")
    fun notificationPermissionIsGrantedForRefresh(): Unit = with(state) {
        grantPermission()
    }

    @When("the app opens after the reminder time")
    fun openWithReminders(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("hour", 0).put("notifyNow", true))
    }

    @Then("a reminder notification is posted immediately")
    fun checkImmediateReminder(): Unit = with(state) {
        waitForNotification(true)
    }

    @When("the grocery task title is refreshed")
    fun refreshGroceryTitle(): Unit = with(state) {
        val updated = fixture().put("hour", 0)
        updated.getJSONArray("tasks").getJSONObject(1).put("title", "Updated groceries")
        DailyReminderTask.replace(context, updated)
    }

    @Then("the posted summary contains the refreshed task title")
    fun checkRefreshedSummary(): Unit = with(state) {
        repeat(50) {
            val text = manager.activeNotifications.singleOrNull { it.id == 804 }?.notification
                ?.extras?.getCharSequence("android.bigText").toString()
            if (text.contains("Updated groceries")) return@with
            Thread.sleep(100)
        }
        val notification = manager.activeNotifications.single { it.id == 804 }.notification
        assertTrue(notification.extras.getCharSequence("android.bigText").toString().contains("Updated groceries"))
    }

    @When("reminders are disabled while immediate delivery is requested")
    fun disableImmediateReminder(): Unit = with(state) {
        DailyReminderTask.replace(context, fixture().put("enabled", false).put("notifyNow", true))
    }

    @Then("the refreshed reminder notification is removed")
    fun checkRemovedReminder(): Unit = with(state) {
        waitForNotification(false)
    }

    @Given("a saved reminder before eight with due tasks")
    fun saveBeforeEight(): Unit = with(state) {
        grantPermission()
        DailyReminderTask.replace(context, fixture(), clock(7))
        waitForNotification(false)
    }

    @Given("a saved reminder before eight without due tasks")
    fun saveEmpty(): Unit = with(state) {
        grantPermission()
        DailyReminderTask.replace(context, fixture().put("tasks", org.json.JSONArray()), clock(7))
    }

    @When("the app resumes before eight")
    fun earlyResume() = state.resumeAt(7)

    @When("the app resumes at eight")
    fun onTimeResume() = state.resumeAt(8)

    @When("the app resumes after eight")
    fun lateResume() = state.resumeAt(9)

    @Then("no daily alert is visible")
    fun checkNoAlert() = state.waitForNotification(false)

    @When("the alert is dismissed and the app resumes after eight")
    fun resumeAfterDismissal(): Unit = with(state) {
        dismiss()
        resumeAt(9)
    }

    @When("a delayed check arrives for the same day")
    fun lateAlarm(): Unit = with(state) {
        DailyReminderTask.receive(context, Intent("chimin.remindme.DAILY_REMINDER"), clock(9))
    }

    @When("the alert is dismissed and Android restores the schedule after eight")
    fun restartAfterDismissal(): Unit = with(state) {
        dismiss()
        restore()
    }

    @When("the alert is dismissed and recovery callbacks overlap")
    fun overlappingRecovery(): Unit = with(state) {
        dismiss()
        restore()
        resumeAt(9)
    }

    @When("the alert and alarm are removed before the app resumes after eight")
    fun recoverOnResume(): Unit = with(state) {
        dismiss()
        removeAlarm()
        resumeAt(9)
    }

    @When("Android restores the reminder after eight")
    fun lateBoot() = state.restore()

    @Then("a daily check is scheduled for tomorrow at eight")
    fun checkNextDay(): Unit = with(state) {
        val entry = alarmEntries().single()
        assertTrue(entry, entry.contains(expectedTomorrow()))
        assertTrue(entry, entry.contains("repeatInterval=86400000"))
    }

    @Given("the device supports notification channels")
    fun theDeviceSupportsNotificationChannels(): Unit = with(state) {
        org.junit.Assume.assumeTrue("Notification channels require API 26+", Build.VERSION.SDK_INT >= 26)
    }

    @When("the reminder channel and its sound settings are opened")
    fun theReminderChannelAndItsSoundSettingsAreOpened(): Unit = with(state) {
        DailyReminderTask.createChannel(context)
        channel = manager.getNotificationChannel(DailyReminderTask.CHANNEL)
        val intent = Intent(android.provider.Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
            .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, context.packageName)
            .putExtra(android.provider.Settings.EXTRA_CHANNEL_ID, DailyReminderTask.CHANNEL)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    }

    @Then("the named channel has sound and system settings are displayed")
    fun theNamedChannelHasSoundAndSystemSettingsAreDisplayed(): Unit = with(state) {
        assertEquals("Daily task reminders", channel.name.toString())
        assertNotNull(channel.sound)
        assertTrue(device.wait(Until.hasObject(By.pkg("com.android.settings")), 10000))
    }
}
