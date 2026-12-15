@testMethodName:unitScenario
@testerType:ScenarioState
Feature: background sync scheduler
  Background:
    Given scenario state is isolated

  Scenario: schedule should register daily sync with network access when the app starts
    Given a background work manager
    When background sync is scheduled
    Then the sync task should repeat daily with a network connection

  Scenario: schedule should preserve the unique periodic job when the app starts again
    Given a returning app with a background work manager
    When background sync is scheduled twice
    Then both registrations should keep the same periodic job
