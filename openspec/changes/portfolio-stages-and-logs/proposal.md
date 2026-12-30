## Why

A PRINCE2 or waterfall project steers by management stages, tolerances and earned value; an Agifall project by stages with sprints inside; a programme by its projects and their figures. Gina's boards OpProjectWaterfall, OpProjectStages, OpProjectAgifall, OpProgramme and OpLogs (her ADR 0025) give each its own frame on the overview, and every classic project a Logs page with its risks, issues, decisions and changes.

Ruben decided on 30 Dec 2026: **stages are core's project phases**, with customised phase definitions (Enterprise, `customize_life_cycle`) where a way of working needs its own, and no stage data of the plugin's own. Phases, their dates and gates are kept in core's life cycle; budgets in core's budgets; progress worked out from the work packages. Ruben decided on 30 Dec 2026 that Gina's own tables become core objects plus plugin extensions: what core's phase has no place for (a stage's time and cost tolerance, what it delivers, when it was closed) sits in one extension table keyed by the core phase id, and her register items, checkpoint reports and logs become work packages of plugin-created types with custom fields.

## What Changes

- **Stages are phases**: PRINCE2, Waterfall and Agifall projects get their own phase definitions from the setup (`portfolio-ways-of-working`). The overview opens core's life cycle settings under "Edit stages"; the plugin keeps no stage table of its own, only the extension `portfoliq_phase_details`, one row per core phase.
- **Waterfall and PRINCE2 frame** on the overview: the phases with the current one and the next gate, tiles (current phase, budget, SPI, CPI, open logs), earned value (BAC, PV, EV, AC, SV, CV, EAC) from core budgets per phase, the phases' dates and work package progress, and core's costs; tolerances for time and cost (per phase, in the phase extension) with a warning when one is forecast out; the project board by role.
- **Agifall frame**: the phases on top, the current phase's sprints (sprints whose start falls in the phase), phase time and cost tiles, velocity, and a phase burndown with the forecast date against the phase end and its time tolerance.
- **Programme frame**: a program workspace's projects with ID, way of working, current phase, SPI, CPI, budget and finish.
- **Gina's data moves**: two reversible data migrations move `planniq_stages` onto core phases, budgets and the phase extension, and `planniq_register_items` and `planniq_checkpoints` into work packages, project attributes and memberships, then drop those tables.
- **Logs** (nl: "Logboeken", PRINCE2: "Registers"): tabs Risks, Issues, Decisions and Changes, lists of work packages of the setup's types, with a 3 by 3 heat map of open risks; rating as a calculated field.

## Enterprise features needed

`customize_life_cycle` (phase definitions per way of working), `calculated_values` (risk rating), `portfolio_management` (programme frame on program workspaces).

## Impact

- One extension table `portfoliq_phase_details` keyed by `project_phase_id` (core's `project_phases`); no other table. Gina's `planniq_stages`, `planniq_register_items` and `planniq_checkpoints` are migrated and dropped. Setup keys for the project attributes Project time tolerance, Project cost tolerance, Project scope tolerance, Project quality tolerance, Project risk tolerance and Project benefits tolerance (text, PRINCE2's six), the types Risk, Issue, Decision, Change request, Benefit, Quality check, Product, Dependency, Checkpoint report, the fields Likelihood, Impact (lists 1 to 3), ROAM (list) and Rating (calculated value Likelihood × Impact).
- `Portfoliq::EarnedValue` (pure), frames registered in the overview frame registry.
