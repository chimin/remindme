@testMethodName:widgetScenario
@testerType:ScenarioState
Feature: analytics service
  Background:
    Given scenario state is isolated

  Rule: Initializing analytics

    Scenario: initialize should skip backend setup when analytics is disabled
      Given analytics is disabled
      When initialization runs
      Then the backend should stay unused

    Scenario: initialize should enable collection when analytics is enabled
      Given analytics is enabled
      When initialization runs
      Then collection should be enabled

    Scenario: initialize should remain no op when backend initialization fails
      Given backend initialization fails
      When initialization runs
      Then analytics should stay inactive without throwing

    Scenario: initialize should flush early events when initialization finishes
      Given initialization is still in progress
      When an event is logged before initialization finishes
      Then the event should be sent once initialization finishes

  Rule: Logging feature events

    Scenario: log should forward formatted parameters when analytics is active
      Given analytics is active
      When every feature event is logged
      Then all events and properties should reach the backend without personal data

    Scenario: log should swallow backend errors when logging fails
      Given analytics logging throws an error
      When an event is logged
      Then logging should fail silently

    Scenario: log should ignore events when analytics is disabled
      Given analytics is disabled for logging
      When an event is logged
      Then no backend events should be recorded

  Rule: Observing route navigation

    Scenario: route observer should log named routes when screens are pushed and popped
      Given an app with the analytics route observer
      When named and unnamed routes are navigated
      Then only named routes should be logged as screen views

  Rule: Tracking app UI actions

    Scenario: home and edit screens should emit feature events when user performs actions
      Given a signed in app with analytics enabled
      When tasks lists reminders and widget appearance are used
      Then the corresponding feature events should be recorded

    Scenario: widget navigator should emit launch and creation events when opened from widget
      Given a signed in app receiving a widget add task launch
      When the user saves the task from the widget
      Then widget launch and widget task create events should be recorded
