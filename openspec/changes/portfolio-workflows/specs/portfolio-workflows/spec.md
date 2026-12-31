## ADDED Requirements

### Requirement: Builders make workflows of a trigger and steps

Administrators and holders of the global permission "Manage workflows" MUST be able to open Workflows (global menu "Workflows", path `/flows`, never core's `/workflows`), and to list, create, change, switch on or off, save as draft and delete workflows. A workflow MUST be a trigger and a list of conditions, approvals and actions, where an approval has an Approved and a Rejected branch. A workflow MUST NOT be saved while a step has an unknown kind or action or an approval lacks a branch. Everyone else MUST get 403, whatever the menu shows.

#### Scenario: Not a builder
- GIVEN a user without the permission who is not an administrator
- WHEN they open `/flows` or post a new workflow
- THEN they MUST get 403

#### Scenario: A draft does not run
- GIVEN the workflow "Folder for approved requests" saved as draft
- WHEN a Request reaches the status Approved
- THEN no run MUST start

### Requirement: Triggers start runs from core's events

An active workflow MUST start a run when its trigger fires: a work package is made, changes, or reaches a status (optionally of one type), a project is created, and in the daily round a finish date has come, a budget passes a limit, or a PI or sprint ends. Triggers on changes MUST come from core's events and MUST NOT need callbacks added to core classes. A scheduled trigger MUST start once per work package or project a day, and a budget trigger once a month.

#### Scenario: A status reached
- GIVEN the active workflow with trigger "A work package changes status" to Approved for the type Request
- WHEN the Request #88 moves to Approved
- THEN one run MUST start on #88

#### Scenario: Once a day
- GIVEN the workflow "Overdue reminder" on "A finish date has come" and the overdue task #91
- WHEN the daily round runs twice on the same day
- THEN #91 MUST have one run of it that day

### Requirement: A run walks its steps and keeps a log

A run MUST walk its steps in order, stop at a condition that does not hold, wait at an approval until the chain is decided and then go down the Approved or Rejected branch, wait at a Wait step until its date, and log every step with its outcome. A run MUST NOT start other runs while it acts, and runs started by its changes MUST go at most three rounds deep.

#### Scenario: Approval then the branch
- GIVEN a workflow with the condition priority is High, then an approval by the role Portfolio board, with the action "Message in Element" when approved
- WHEN a High request triggers it and the board approves
- THEN the run MUST log the condition passed, the approval approved and the message, and end done

#### Scenario: A condition stops
- GIVEN the same workflow
- WHEN a Normal request triggers it
- THEN the run MUST stop at the condition and log it as stopped

#### Scenario: Two workflows cannot ping-pong
- GIVEN two workflows that each set the status the other one triggers on
- WHEN one of them fires
- THEN the runs MUST stop after three rounds

### Requirement: Actions change OpenProject through its services

Set a field and Set the status MUST go through core's update service, so the change is validated, journalled and notified, with a note naming the workflow. Create a work package, Notify (a comment), Post news, Wait and move the project through the gate of its current phase MUST work on the run's work package or project. An action without the work package or project it needs MUST be skipped and logged.

#### Scenario: A status that core's workflow forbids
- GIVEN an action that sets #88 to a status core's workflow does not allow from its current one
- WHEN the run reaches it
- THEN the action MUST be logged as failed and #88 MUST keep its status

#### Scenario: Create a work package
- GIVEN the action Create a work package of type Task "Rework the request {subject}", due in 5 days
- WHEN the run reaches it on the request "Open data portal"
- THEN a Task "Rework the request Open data portal" MUST exist, due 5 days later, and the log MUST name its #id

### Requirement: Connectors are kept safe

The Element connector (homeserver, room, token) MUST be set by administrators only, with the token masked, kept when its field is left empty, and overridden by the environment when set there. Create a Nextcloud folder MUST use the project's Nextcloud file storage in core and the plugin MUST keep no Nextcloud password. An action whose connector or storage is missing MUST be skipped and logged as such.

#### Scenario: No storage
- GIVEN a project without a Nextcloud file storage
- WHEN a run reaches Create a Nextcloud folder
- THEN the step MUST be logged as skipped because Nextcloud is not linked

#### Scenario: Builders do not see secrets
- GIVEN a workflow builder who is not an administrator
- WHEN they open the Workflows page
- THEN the connectors form MUST NOT show, and saving connectors MUST get 403

### Requirement: Test run changes nothing

Test run MUST show what a workflow would do on the latest work package or project its trigger fits, with each step's outcome, taking an approval as approved, and MUST NOT change anything.

#### Scenario: Dry
- GIVEN the workflow "Folder for approved requests"
- WHEN a builder presses Test run
- THEN the page MUST show the steps it would take on the latest approved Request, and no folder, comment or run MUST be made
