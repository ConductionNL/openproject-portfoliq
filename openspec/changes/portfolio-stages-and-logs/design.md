## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Stages are core's `Project::Phase` records of the phase definitions the setup made; the plugin reads them and never writes them (core's life cycle settings and gates do), except once, in the data migration below.

## Money per phase

- A phase's budget is the core `Budget` of the project whose subject equals the phase's name (case-insensitive); the overview's "Add a budget per phase" links to core's new budget form with the subject filled. A phase without one counts 0 and is marked "No budget".
- A phase's progress is the closed share of the work packages whose start date falls in the phase (estimated hours as weight when every one has an estimate, else by count).

## Earned value (`Portfoliq::EarnedValue`, pure)

- BAC = sum of phase budgets. PV = for each phase, budget × share of its duration gone by today. EV = sum of budget × progress. AC = actual costs of the project from core's costs module up to today. SV = EV − PV, CV = EV − AC, SPI = EV / PV, CPI = EV / AC ("n/a" when the divisor is 0), EAC = BAC / CPI.
- Shown only to users with `view_budgets`. SPI or CPI below 0.95 in the attention colour, below 0.85 in the danger colour.

## Frames

- **stages** (waterfall, prince2): a phase strip (done, current, coming) with "Next gate: <name> on <date>", tiles (current phase, budget and forecast at completion, SPI, CPI, open logs count), the earned value table, tolerances of the current phase from its row in `portfoliq_phase_details`: time (forecast end = phase start + elapsed / progress; out when past its finish + `time_tolerance_days`) and cost (phase AC against its budget × (1 + `cost_tolerance_percent` / 100)); the project's six PRINCE2 tolerances (project attributes) under them as text. A tolerance forecast out shows "Forecast out" and "An exception report goes to the project board." (nl: "Er gaat een afwijkingsrapport naar de stuurgroep."). The project board card lists members by the role names Executive, Senior user, Senior supplier, Project manager, Project assurance. "Edit stages" opens core's life cycle settings of the project, for users who may edit them.
- **agifall**: the phase strip; the current phase's sprints (backlogs sprints with a start date inside the phase); tiles phase time (days left), phase cost (AC in the phase period against its budget), current sprint, velocity (average done points of the last three closed sprints); a burndown of the phase: points left of the work packages in the phase's sprints per day, the ideal line to the phase finish, and the forecast date = today + points left / velocity per day (calendar days; velocity per day is the average of the last three closed sprints divided by their length in days), against the phase finish and the current phase's `time_tolerance_days`.
- **programme** (core's workspace type program): its child projects: ID, name, way of working, current phase, SPI, CPI (with `view_budgets`), budget, finish (last phase finish). No sprints.

## Logs

- Project menu item "Logs" (PRINCE2 projects: "Registers"), last in the group Collaborate, for projects whose way of working is Waterfall, PRINCE2, PM², PM²-Agile, Agifall, and for programs and portfolios; never for trains and teams.
- Tabs Risks, Issues, Decisions, Changes: work packages of the matching type in the project and its subprojects. Risks: #id, subject, owner, likelihood and impact in words (Low, Medium, High), rating (core's calculated field), ROAM, response (first line of the description), review date (due date). Issues: owner, priority, status, due. Decisions and Changes: owner, status, decide by; one that waits links to Decisions (`portfolio-intake-and-decisions`).
- Heat map: 3 by 3 of likelihood against impact, the #ids of open risks in each cell, coloured from the token set's status colours by rating.
- "New risk" (and the others) opens core's new work package form with the type set.

## Storage

Ruben, 30 Dec 2026: Gina's own tables become core objects plus plugin extensions. Patches only per ADR-146 (guarded prepend); an extension table is keyed by the core id and holds only what core has no column for.

### `portfoliq_phase_details` (extension of core's `project_phases`, 1:1)

`id`, `project_phase_id` (FK to `project_phases`, unique, cascade), `time_tolerance_days` integer default 0, `cost_tolerance_percent` integer default 0, `delivers` text (what the stage hands over), `closed_on` date (null while open), timestamps. A phase without a row counts as tolerance 0 and open. Edited on the overview's tolerance card by users with core's `edit_project_phases` (or `edit_project` where that permission does not exist in the pinned line), written through a plugin service, never on a GET. `Portfoliq::PhaseDetail.for(phase)` reads it; nothing in core reads it.

### Work package types and fields

The setup creates, only where missing and remembered in `portfoliq_keys`: types Risk, Issue, Decision, Change request (the Logs tabs), Benefit, Quality check, Product, Dependency (the PRINCE2 registers Gina kept as register items), Checkpoint report; fields Likelihood, Impact, ROAM, Rating (calculated), Register state (list: Open, In progress, Met, Not met, Closed), Reported on (date), Work done, Next work, Issues raised (long text), Tolerance warning (boolean). Logs gets the tabs Benefits, Quality, Products and Dependencies for PRINCE2, Waterfall and Agifall projects, and Checkpoints for PRINCE2.

### From Gina's tables (two reversible data migrations)

`PortfoliqStagesToCore` moves `portfoliq_stages` (the rows from `stages` below; story #27). `PortfoliqRegistersToCore` moves `portfoliq_register_items` and `portfoliq_checkpoints` (the rows from `register_items` and `checkpoints`; story #30). Both run after the rename (#54), so they read the `portfoliq_` names. Every row they cannot place is written to the migration's report (Rails log and the plugin's admin page, "Moved from earlier stages") and never silently dropped.

| Her table and column | Goes to |
|---|---|
| `stages` row | the core phase of the project with the same name (case-insensitive), else the one at the same position; none: the row is reported and kept in the report |
| `stages.starts_on`, `ends_on` | the phase's start and finish, only when the phase has none (core's dates win) |
| `stages.gate` | reported when it differs from the phase's gate name; core's gate is kept |
| `stages.tolerance_days`, `tolerance_percent`, `delivers`, `closed_on` | `portfoliq_phase_details` of that phase |
| `stages.budget` | a core budget of the project with the phase's name as subject, when none exists (one fixed-cost line of that amount); an existing budget of that name wins |
| `stages.actual_cost`, `forecast_cost`, `progress` | dropped: worked out from core's costs and the work packages (reported with their last values) |
| `register_items` kind `tolerance` | the project attribute of the same tolerance (time, cost, scope, quality, risk, benefits) as text "detail, note"; an unknown name is reported |
| kind `board` | a membership with the role of that name (Executive, Senior user, Senior supplier, Project manager, Project assurance) for the user whose name matches `detail`; no match: reported |
| kinds `benefit`, `check`, `artefact`, `dependency` | a work package of type Benefit, Quality check, Product, Dependency in the project: subject = `name`, description = `detail` and `note`, Register state from `state`, ordered by `position` |
| `checkpoints` row | a work package of type Checkpoint report: subject "Checkpoint <package> <reported_on>", author by name or the system user, Reported on, Work done, Next work, Issues raised, Tolerance warning |

Down: each recreates its tables from the extension, the work packages, memberships and budgets it made (both keep the ids they created in `portfoliq_migrated_records` for the rollback, dropped with the next minor release).
