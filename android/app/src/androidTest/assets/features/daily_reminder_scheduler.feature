@daily_reminders @daily_reminder_scheduler
Feature: Daily reminder scheduler

  Rule: Local scheduling

    Scenario: nextOccurrence should use tomorrow when time has passed
      Given the Singapore clock is at the reminder time
      When the next eight oclock reminder is calculated
      Then the reminder is tomorrow at eight

    Scenario: nextOccurrence should preserve local hour when DST starts
      Given the New York clock is before the spring transition
      When the next morning reminder is calculated across DST
      Then the reminder keeps eight oclock after twenty two hours

    Scenario: nextOccurrence should restore chosen hour when today has missing DST hour
      Given the New York clock is after the missing spring hour
      When the next two thirty reminder is calculated
      Then the reminder uses two thirty tomorrow

    Scenario: nextOccurrence should use local date when timezone changes
      Given three local timezones are available
      When the reminder is calculated one minute before eight in each timezone
      Then each reminder keeps the local date and is one minute away

    Scenario: nextOccurrence should skip repeated hour when reminder already fired
      Given the New York clock is in the repeated autumn hour
      When the already fired one thirty reminder is calculated
      Then the repeated hour is skipped until tomorrow

  Rule: Repeating daily checks

    Scenario: schedule should retain the daily alarm when tasks refresh or a check runs
      Given an active reminder schedule is saved
      When the saved task list becomes empty
      Then the original repeating alarm is unchanged

      When a daily check finds no tasks
      Then the original repeating alarm is unchanged

    Scenario: schedule should replace or cancel the daily alarm when reminder settings change
      Given an active reminder schedule is saved
      When the reminder time changes to nine fifteen
      Then one daily alarm targets nine fifteen

      When the daily reminder is disabled
      Then no daily alarm remains

      When the daily reminder is enabled again
      Then one daily alarm targets nine fifteen

      When the reminder account is disconnected
      Then no daily alarm remains

  Rule: Alarm restoration and arming

    Scenario: receive should restore one alarm without posting when Android restarts before the reminder time
      Given a morning reminder is saved before its time
      When boot package and clock change broadcasts are received
      Then each broadcast restores the alarm without a notification

    @arm_alarm
    Scenario: armAlarm should retain schedule when closed app delivery is requested
      Given closed app alarm arming is explicitly requested
      When a repeating reminder is armed for an upcoming minute
      Then the armed schedule is retained for manual closed app observation
