@testMethodName:unitScenario
@testerType:ScenarioState
Feature: sync service
  Background:
    Given scenario state is isolated

  Rule: Syncing the selected task list

    Scenario: sync should share one push and pull when refresh requests overlap
      Given refresh requests overlap for sync to share one push and pull
      When sync is performed
      Then the result should share one push and pull

      When sync continues
      Then the result should share one push and pull

    Scenario: sync should allow retry when a shared refresh fails
      Given a shared refresh fails for sync to allow retry
      When sync is performed
      Then the result should allow retry

    Scenario: sync should push dirty local changes to remote then pull remote when a tasklist is selected
      Given a tasklist is selected for sync to push dirty local changes to remote then pull remote
      When sync is performed
      Then the result should push dirty local changes to remote then pull remote

    Scenario: sync should skip clean entries when tasks have no local changes
      Given tasks have no local changes for sync to skip clean entries
      When sync is performed
      Then the result should skip clean entries

    Scenario: sync should do nothing when no tasklist is selected
      Given no tasklist is selected for sync to do nothing
      When sync is performed
      Then the result should do nothing
