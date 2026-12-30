## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Core OpenProject's "Workflows" under Administration are the allowed status transitions per role and type; this module is something else: automation of steps after a change. The page is called Workflows in the global menu as Gina named it, and its path is `/flows` so it never meets core's `/workflows`.

## Gina's code (planniq names until #54)

- `lib/open_project/planniq/flow.rb` (engine, pure), `workflows_page.rb` (hooks, adapter, daily round, test run, demo seed)
- `app/controllers/planniq/workflows_controller.rb`, views `app/views/planniq/workflows/`
- Models `Planniq::Workflow`, `WorkflowRun`; migrations `*_planniq_workflows.rb`, `*_planniq_workflow_builder.rb`; `app/workers/planniq/workflow_tick_job.rb`; the cron entry in `engine.rb`
- Tests `test/flow_test.rb`, `test/e2e/specs/workflows.spec.js`

## Storage

| Gina's table | Decision | Why |
|---|---|---|
| `planniq_workflows` (name, active, draft, trigger, steps) | stays as `portfoliq_workflows` | Core has no automation definitions. |
| `planniq_workflow_runs` (workflow, work package, project, state, path, log, wait until) | stays as `portfoliq_workflow_runs` | A run's position and log have no place in core; it points at core's work package or project by id. |
| settings `nextcloud_url`, `nextcloud_user`, `nextcloud_password` | dropped; the action uses the project's Nextcloud file storage in core | Core already holds the link to Nextcloud (OAuth through integration_openproject) and the project's folder. |
| settings `element_url`, `element_room`, `element_token` | stay in the plugin settings, administrators only, masked; `PORTFOLIQ_ELEMENT_TOKEN` in the environment wins | Core has no Matrix connection. |

## What changes against Gina's code

- **Names**: `Portfoliq::`, tables `portfoliq_*`, permission `manage_portfoliq_workflows`, locale keys `portfoliq.workflows.*`. Actions say "Create a work package", not "work item"; a work package shows as `#123`; the demo's `W-1` keys go.
- **Events, not callbacks on core classes (ADR-146 decision 9)**: Gina includes a module with `after_commit` callbacks into `WorkPackage` and `Project`. That reopens core classes. The workflows subscribe instead to core's events through `OpenProject::Notifications` (the journal of a work package being written, which says whether it was made and whether its status changed, and project creation). Where core has no event for a case, the override is a guarded `Module#prepend` with its checksum in `core_guard.rb`.
- **Writes through core services**: Set the status and Set a field use `WorkPackages::UpdateService`, never `update_columns`, so the change is journalled, validated against core's workflow and notified. Actions run as the system user and each change carries the note "By the workflow <name>." (a locale key). Gina acts as the login `admin`.
- **Recursion**: a run does not start runs while it acts; the status it set starts the next round afterwards, at most three rounds deep.
- **Nextcloud folder**: the action makes the folder in the project's Nextcloud file storage through core's storage services (the storage's project folder, as the system user of the storage); without a storage on the project it is skipped and logged.
- **Authorisation (ADR-146 decision 6)**: the page and every builder action need `require_admin` or the global permission; the connectors need `require_admin`. The menu `if:` stays, but the controller checks. A workflow is found by id only after that check, and its runs list shows only work packages the viewer can see.
- **Errors**: a failed action logs the exception class and message in the server log; the run's log says "failed" with the locale text, not the exception message.
- **Scheduled triggers**: a PI ends when its core version (shared, the PI extension of `portfolio-pi-planning`) reaches its finish date; a sprint when core's sprint finishes. Budget forecasts come from `portfolio-finances`.

## Engine (`Portfoliq::Flow`, pure)

- A workflow is `trigger` `{event, type, status, limit}` and `steps`, a list of `{kind: condition | approval | action, ...}`; an approval has `approved` and `rejected` lists. Valid when every step has a known kind and action and every approval has both branches as lists.
- A run walks from a path (`[i]`, or `[i, "approved", j, ...]`): a condition that fails stops; an approval that is pending waits; an outcome goes down its branch; a waiting action (Wait) waits until its date. Each step is logged with its path, outcome and description; a waiting step logged again on resume replaces the old line.
- Placeholders in texts: `{id}`, `{subject}`, `{project}`.

## Pages

- List: name, trigger in words, state, runs, last run; New workflow; Test run per workflow ("Nothing was changed; an approval counts as approved here.").
- Builder: palette (Triggers, Conditions, Approvals, Actions), the canvas with the steps and branches, the chosen step's settings, Save and Save draft, delete. Runs page: the latest 50 runs with their work package or project, state and log.
