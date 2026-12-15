@daily_reminders @daily_reminder_task
Feature: Daily reminder task

  Rule: Notification summaries

    Scenario: summary should exclude ineligible tasks when snapshot has mixed states
      Given a reminder snapshot contains mixed task states
      When the mixed snapshot is summarized for November twenty second
      Then only overdue and today tasks appear in the summary

    Scenario Outline: summary should omit zero counts when only one category has tasks
      Given a reminder snapshot contains two tasks due on November <day>
      When the mixed snapshot is summarized for November twenty second
      Then the summary heading is "<heading>"
      And the summary contains both task titles

      Examples:
        | day | heading   |
        | 21  | 2 overdue |
        | 22  | 2 today   |

    Scenario: summary should return empty when no tasks qualify
      Given a reminder snapshot has no tasks
      When the empty snapshot is summarized
      Then the summary has no task titles

  Rule: Notification delivery and refresh

    Scenario: receive should post expandable summary and open home when tasks are due
      Given due reminders have notification permission
      When the daily reminder broadcast is received
      Then an expandable reminder summary contains the due tasks
      And the app symbol is visible in the status bar and captured

      When the reminder notification shade is opened
      Then the reminder notification is visible and captured

      When the reminder notification is expanded
      Then the expanded reminder notification is visible and captured

      When the reminder summary notification is tapped
      Then the reminder opens the app home

    Scenario Outline: receive should capture only positive counts when one task category is populated
      Given two reminder tasks are due <days_ago> days ago with notification permission
      When the daily reminder broadcast is received
      And the reminder notification shade is opened
      Then the reminder titled "<heading>" is visible and captured as "<condition>"

      Examples:
        | days_ago | heading   | condition          |
        | 1        | 2 overdue | only_overdue_tasks |
        | 0        | 2 today   | only_today_tasks   |

    Scenario: replace should clear snapshot and notification when signed out
      Given a due reminder notification is posted
      When the account signs out
      Then the notification and saved tasks are cleared

    @api33 @permission_denied
    Scenario: receive should skip notification when permission was denied
      Given notification permission was revoked before instrumentation
      When a daily reminder is received without permission
      Then notifications remain disabled and no reminder appears

    Scenario: receive should skip notification when disabled or empty
      Given notification permission is granted for suppression checks
      When disabled and empty reminder snapshots are received
      Then neither disabled nor empty reminders post notifications

    Scenario: replace should post and keep summary when the app opens and tasks refresh
      Given notification permission is granted for refresh
      When the app opens after the reminder time
      Then a reminder notification is posted immediately

      When the grocery task title is refreshed
      Then the posted summary contains the refreshed task title

      When reminders are disabled while immediate delivery is requested
      Then the refreshed reminder notification is removed

  Rule: Catch up on opening and recovery

    Scenario: replace should wait until the configured time when the app opens early
      Given a saved reminder before eight with due tasks
      When the app resumes before eight
      Then no daily alert is visible

      When the app resumes at eight
      Then a reminder notification is posted immediately

    Scenario: replace should avoid repeat alerts when the app resumes after a dismissal
      Given a saved reminder before eight with due tasks
      When the app resumes after eight
      Then a reminder notification is posted immediately

      When the alert is dismissed and the app resumes after eight
      Then no daily alert is visible

      When a delayed check arrives for the same day
      Then no daily alert is visible

    Scenario: receive should alert again when a restart follows a dismissed reminder
      Given a saved reminder before eight with due tasks
      When the app resumes after eight
      Then a reminder notification is posted immediately

      When the alert is dismissed and Android restores the schedule after eight
      Then a reminder notification is posted immediately

      When the alert is dismissed and recovery callbacks overlap
      Then no daily alert is visible

    Scenario: replace should catch up from cache when the alarm is missing on resume
      Given a saved reminder before eight with due tasks
      When the app resumes after eight
      Then a reminder notification is posted immediately

      When the alert and alarm are removed before the app resumes after eight
      Then a reminder notification is posted immediately
      And a daily check is scheduled for tomorrow at eight

    Scenario: receive should skip an empty summary when the phone restarts late
      Given a saved reminder before eight without due tasks
      When Android restores the reminder after eight
      Then no daily alert is visible
      And a daily check is scheduled for tomorrow at eight

  Rule: Notification channel settings

    Scenario: createChannel should provide system sound settings when channel is created
      Given the device supports notification channels
      When the reminder channel and its sound settings are opened
      Then the named channel has sound and system settings are displayed
