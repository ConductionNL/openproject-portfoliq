## Why

People learn a method (PRINCE2, PM², Scrum, PMBOK, Waterfall, PM flex) best by playing a project in the real tool, with things that go wrong and feedback on what they actually did. Gina built simulations for this (her ADR 0041, the simulation server): a library of scenarios, a private practice project per person with a clock of its own, events with choices, checks on what is really in the project, a score, method coverage and a trainer's view. Ruben decided on 30 Dec 2026 to plan her further modules now; this change specifies simulations as built, amended to our rules.

## What Changes

- **A demo-only gem, not the client plugin** (Ruben, 31 Dec 2026). Simulations ship in the gem `openproject-portfoliq-demo`, in the folder `demo/` of this repository with its own gemspec. The client gem `openproject-portfoliq` contains no simulation code, never requires the demo gem, and a client instance never gets its table. The demo gem also carries the example data and the demo clock (`portfolio-example-data`). ConductionNL/workspace-demo's Northwind OpenProject image installs it.
- **Only on a simulation server.** A separate OpenProject with both gems, started with `PORTFOLIQ_SIMULATION_SERVER=1`. Without the demo gem simulations do not exist at all; with the gem but without the variable they stay off: no menu item, every address answers 404, the sweep does nothing.
- **Simulations** (nl: "Simulaties") in the global menu, tabs Simulations (the library and "Your simulations"), Method coverage, and Trainer (trainers only).
- **A run**: "Start" makes a private project of the scenario's way of working and level, of which the person is the only member, with the scenario's plan and sprints; the run page (cockpit) shows the day, the briefing, events that wait for an answer, the moments to come and the score.
- **The clock**: "1 day forward" and "7 days forward" move the run forward by moving the dates of the project back, so "today" is right on every page; an event that waits must be answered first. Events land as a task on the person's desk; checks compare a fact of the project with a value on their day.
- **Score**: points of passed checks and chosen answers against the most possible, with feedback per answer.
- **Method coverage**: per method each element it asks for, where it is in the product and whether a simulation measures it.
- **Trainer**: everyone's runs with scenario, day and score, for administrators and the global role Simulation trainer (permission `view_portfoliq_simulation_runs`).
- **Clean-up**: a run nobody touched for 30 days goes, with its project, in a nightly job.
- A bar at the foot of every page of a simulation's project with the day and the way back to the run.

## Enterprise features needed

None. A scenario of a way of working whose phases need `customize_life_cycle` uses them when the token is there.

## Impact

- Everything under `demo/` (the gem `openproject-portfoliq-demo`): table `portfoliq_simulation_runs` (its migration in `demo/db/migrate`); scenarios as YAML files in `demo/config/simulations/` (data, no code); `PortfoliqDemo::Simulation` (pure: scenarios, problems, due, passed, score, coverage), `PortfoliqDemo::SimulationRuns` (start, advance, choose, stop, facts, sweep); `PortfoliqDemo::SimulationsController`; `PortfoliqDemo::SimulationSweepJob` (cron 03:00); a view hook for the bar; Rake task `portfoliq_demo:simulation_setup`; `demo/docs/simulation.md`.
- Removed from the client gem: every simulation file Gina put under `lib/`, `app/`, `config/simulations/` and `db/migrate/`, the menu entry, permission and cron job in its engine.
