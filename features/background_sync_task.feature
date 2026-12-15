@testMethodName:unitScenario
@testerType:ScenarioState
Feature: background sync task
  Background:
    Given scenario state is isolated

  Rule: Running background sync

    Scenario: background sync should defer without creating a repository when foreground storage is owned
      Given foreground storage is owned for background sync to defer without creating a repository
      When background sync is performed
      Then the result should defer without creating a repository

    Scenario: background sync should release storage when no account is linked
      Given no account is linked for background sync to release storage
      When background sync is performed
      Then the result should release storage

      When background sync continues
      Then the result should release storage

    Scenario: background sync should avoid retrying consent when interaction is required
      Given interaction is required for background sync to avoid retrying consent
      When background sync is performed
      Then the result should avoid retrying consent

    Scenario: background sync should refresh reminders and the widget when the selected list syncs
      Given a linked account with a selected task list
      When background sync is performed
      Then reminders and the widget should reflect the selected list
