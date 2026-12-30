## Why

Much of a portfolio office's work is the same step after the same change: an approved request needs a project folder, a gate needs the board's approval, a budget past its limit needs a message, a work package past its finish date needs a nudge. Without a tool, that is somebody's memory. Gina built a workflow builder into planniq (her board OpWorkflows and ADR 0033): a trigger, conditions, approvals with an approved and a rejected branch, and actions in OpenProject, Element and Nextcloud, with a log of every run. Ruben decided on 30 December 2026 to plan her extra code. This change describes Workflows as Gina built them, amended to our rules.

## What Changes

- **Workflows** (global menu, nl: "Werkstromen"), for administrators and holders of the global permission "Manage workflows" (the role Workflow builder): a list with each workflow's state (On, Draft, Off), number of runs and last run; tiles for workflows on, drafts and switched off.
- **The builder**: a trigger and a list of steps on a canvas, with a palette of triggers, conditions, approvals and actions, and the settings of the chosen step. An approval has an Approved and a Rejected branch, each its own list of steps. A workflow is saved only when every branch ends in known steps; Save draft keeps it off.
- **Triggers**: a work package is made; changes; reaches a status (optionally of one type); a project is created; a finish date has come; a budget passes a limit (percent); a PI or sprint ends.
- **Conditions**: the project's label (level, way of working), the project, a field of the work package or project, type, status, priority; a value is one of a comma-separated list. A condition that does not hold stops the run.
- **Approvals**: ask roles, people or a group in order (the chain of `portfolio-intake-and-decisions`), inform others as watchers; the run waits until the decision and goes on down the branch.
- **Actions**: set a field or the status (through core's update service), create a work package, add a comment (notify), post news, wait a number of days, move the project through the gate of its current phase, message an Element room, create a folder in the project's Nextcloud storage. An action whose connector is not set up is skipped and logged.
- **Runs**: each run keeps where it stands (running, waiting, done, stopped, failed) and a log of every step. A daily round at 08:00 goes on with waits that are over and starts the scheduled triggers, once per work package or project a day (a budget once a month). Test run shows what a workflow would do on the latest fitting work package or project without changing anything.
- **Connectors**: the Element homeserver, room and token are kept by administrators only, masked; Nextcloud goes through core's Nextcloud file storage of the project, so the plugin keeps no Nextcloud password.

## Enterprise features needed

None. The gate action uses core's project phases; `customize_life_cycle` only where the way of working brings its own phases.

## Impact

- Tables `portfoliq_workflows`, `portfoliq_workflow_runs` (renamed from Gina's `planniq_*` by #54); the settings `nextcloud_url`, `nextcloud_user`, `nextcloud_password` are dropped.
- Global permission `manage_portfoliq_workflows`; cron job `Portfoliq::WorkflowTickJob` at 08:00.
- `Portfoliq::Flow` (pure engine), `Portfoliq::WorkflowsPage` (events, adapter, round), `Portfoliq::WorkflowsController`.
