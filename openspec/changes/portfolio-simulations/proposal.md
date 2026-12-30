## Why

People learn a method (PRINCE2, PM², Scrum, PMBOK, Waterfall, PM flex) best by playing a project in the real tool, with things that go wrong and feedback on what they actually did. Gina built simulations for this (her ADR 0041, the simulation server): a library of scenarios, a private practice project per person with a clock of its own, events with choices, checks on what is really in the project, a score, method coverage and a trainer's view. Ruben decided on 30 Dec 2026 to plan her further modules now; this change specifies simulations as built, amended to our rules.

## What Changes

- **Only on a simulation server.** A separate OpenProject with the same plugins, started with `PORTFOLIQ_SIMULATION_SERVER=1`. On every other OpenProject simulations do not exist: no menu item, every address answers 404, the sweep does nothing.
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

- Table `portfoliq_simulation_runs`; scenarios as YAML files in `config/simulations/` (data, no code); `Portfoliq::Simulation` (pure: scenarios, problems, due, passed, score, coverage), `Portfoliq::SimulationRuns` (start, advance, choose, stop, facts, sweep); `Portfoliq::SimulationsController`; `Portfoliq::SimulationSweepJob` (cron 03:00); a view hook for the bar; Rake task `portfoliq:simulation_setup`; docs/simulation.md.
