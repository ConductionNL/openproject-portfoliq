## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Gina's ADR 0041 put simulations on a server of their own, so that practice projects, moved dates and trainees never mix with real work. This change keeps that.

## The demo gem (Ruben, 31 Dec 2026)

Simulations are for training and demos, never for a client's production instance, so they ship apart from the client plugin:

- **Where**: the folder `demo/` of this repository, with its own `demo/openproject-portfoliq-demo.gemspec` (name `openproject-portfoliq-demo`, the same version as the client gem, `add_dependency "openproject-portfoliq", "= <version>"`), its own engine `OpenProject::PortfoliqDemo::Engine` registered as the OpenProject plugin "Portfoliq demo" (nl: "Portfoliq demo"), its own `app/`, `config/`, `db/migrate/`, `lib/`, locales and tests. No second repository.
- **One direction only**: the demo gem requires the client gem; the client gem never requires, references or checks for the demo gem. The client gemspec packs only `app`, `config`, `db`, `frontend` and `lib` of the root, so nothing under `demo/` ends up in it. A test in the client suite fails when a file the client gemspec packs comes from `demo/`, mentions `PortfoliqDemo`, or is a simulation, example set or demo seed file (`*simulation*`, `examples/`, `demo*.rb`, `*_seed.rb`).
- **What it holds**: simulations (this change), the example sets and their loader, and the demo clock (`portfolio-example-data`).
- **What it uses of the client**: only public parts: the setup keys and the services the client documents (type keys of `portfolio-stages-and-logs`, ways of working and levels of `portfolio-ways-of-working`). When the client's setup has not run, the demo gem's pages say so and change nothing.
- **Who installs it**: development (`docker/compose.yml` profiles `simulation` and `demo`), CI for the demo gem's own tests, and ConductionNL/workspace-demo's Northwind OpenProject image. A client image never does.
- **Release**: the release workflow builds both gems from one tag; the client package and its Docker image contain only the client gem.

## The switch

- Without the demo gem there are no simulations at all. With it, `PortfoliqDemo::Simulation.server?` is true only when the environment variable `PORTFOLIQ_SIMULATION_SERVER` is `1` (Gina's code reads `SIMULATION_SERVER`; the demo gem keeps reading the old name for one release with a deprecation line in the log). The demo gem alone, without the variable, is what the Northwind demo runs for its example data.
- Off: the global menu item is not registered, `SimulationsController` answers 404 before the login check, the sweep job returns 0, the view hook renders nothing.
- `docker/compose.yml` has a profile `simulation` (both gems) with a service `openproject-simulation` on port 8088 (`PORTFOLIQ_SIMULATION_PORT`) and its own database.

## Scenarios (`demo/config/simulations/*.yml`)

- Keys: key, version, method, way, level, title, role, length (days), summary, briefing, plan (subject, type, start, finish, points), sprints (name, start, finish, status), events (key, day, kind risk | issue | change, title, text, choices with key, label, points, feedback), checks (key, day, fact, op `>=` `<=` `==`, value, points, element, label, why), covers (element, where).
- Shipped: `pm2_portal`, `pmbok_lab`, `pmflex_permits`, `prince2_depot`, `scrum_team`, `waterfall_move`. Text in our own words, never from a method's guide.
- `Simulation.problems(scenario)` lists what makes a scenario unplayable: a missing key, method, way, title or length, an unknown fact or operator, a check after the end, an event of an unknown kind or without choices. A unit test runs it over every shipped file and fails on any problem.
- Scenario text is English; the scenario files gain an `nl` block per text field, shown when the person's language is Dutch, with English as fallback.

## A run

- Start (POST): in one transaction, a project "<title> (<person>)" with identifier `sim-<key>-<user id>-<6 hex>`, private, the way of working and level attributes of the scenario, the types Task, Milestone, Risk, Issue, Decision, the decision types and User story when it has sprints; the person as its only member with the role Project admin; the scenario's sprints (core backlogs sprints) and plan dated from today. A failed start leaves nothing.
- Advance (POST, own run only): 1 or 7 days, never past the length; refused with "Something happened. Answer it first." while an event waits, and when the run is finished. In one transaction: move the dates of the project's work packages, phases and sprints back by the days moved; evaluate the checks due in that span against `facts_of(project)`; add each event due as a task assigned to the person, due in five days; set day, results and state (finished at the length).
- Choose (POST, own run only): records one choice per event, only for an event whose day has come.
- Stop (DELETE, own run only): deletes the run and its project.
- Facts: risks, risks_unowned (nil when there are no risks, so it cannot pass), issues, changes, decisions, phases_dated, overdue_open, sprint_items, sprint_items_later, points_in_sprints, stories_ready, links (follows relations). Type names come from the setup keys of `portfolio-stages-and-logs` (Risk, Issue, Decision, Change request), not literal names.
- Score: passed checks' points plus the points of the chosen answers, against the sum of all check points and each event's best answer; shown as points of most and percent.

## Who may do what

- Everyone signed in on a simulation server may start, play and stop their own runs. `show` opens a run for its owner or a trainer; `advance`, `choose` and `destroy` find the run among the person's own runs, so another person's run answers 404.
- Trainer = administrator, or the global permission `view_portfoliq_simulation_runs` (declared once in the demo engine, held by no role until granted). `rake portfoliq_demo:simulation_setup` creates the global role "Simulation trainer" with it.
- The trainer tab and its data answer 403 for anyone else.

## Screens

- Library: cards per scenario: title, method, "<role> · <days> days · <events> events · <checks> moments", summary, Start. Your simulations: each run with scenario, day of length, state, score, Open.
- Run: "Day <n> of <length>" with "1 day forward" and "7 days forward"; briefing; Waiting for you (each event with its choices); after a choice its feedback; Coming up (moments with their label and why); Results (each check passed or not with the value found); score; "Open the project"; "Stop and remove this simulation" (with a confirmation).
- Bar (view hook at the foot of a simulation project's pages): "Simulation: day <n> of <length>" and the way back to the run.
- Method coverage: per method, its elements, where each is in the product, and "Measured" when a check covers it.
- Trainer: table of all runs: person, scenario, day, state, score, last activity.

## Storage

Core has no object for a practice run, its clock, its choices or its results, so one table stays, keyed by core's user and project ids:

- `portfoliq_simulation_runs`: user_id (FK, cascade), project_id (FK, nullify), scenario, version, day, state (`running` or `finished`), results (jsonb), choices (jsonb), last_at, timestamps.

Gina's `planniq_stages` is no longer moved by the clock: stages are core phases (`portfolio-stages-and-logs`), and their tolerances are not dates.

The table's migration lives in `demo/db/migrate`, so a client instance never has it. Nothing of the client gem is released yet, so no client instance holds Gina's `planniq_sim_runs`; on a demo instance that does, the demo gem's first migration renames it to `portfoliq_simulation_runs` with its rows (or adopts a `portfoliq_simulation_runs` the rename story already made). The client gem gets a migration that does nothing to this table and no longer creates it.

## Gina's code

Under the name planniq until #54, all of it moving to `demo/` under `PortfoliqDemo::`: `lib/open_project/planniq/simulation.rb`, `simulation_runs.rb`, `simulation_hooks.rb`, `app/controllers/planniq/simulations_controller.rb`, `app/models/planniq/sim_run.rb`, `app/workers/planniq/simulation_sweep_job.rb`, `app/views/planniq/simulations/` (`index`, `show`, `_bar`), `config/simulations/*.yml`, `db/migrate/20261107120000_planniq_sim_runs.rb`, the menu entry, permission and cron job in `engine.rb`, `simulation_setup` in `lib/tasks/planniq.rake`, `docs/simulation.md`, the `simulation` profile in `docker/compose.yml`.

To change against her code: the Rake task prints with `puts` (allowed in `lib/tasks/` by ADR-146); `move_dates` also moves `Planniq::Stage` (drop it); fact counts use literal type names; there is no Dutch text for the scenarios or the pages.
