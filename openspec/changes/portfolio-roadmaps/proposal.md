## Why

OpenProject's Gantt lists work packages one tall row each, per project, and its Roadmap page is a list of versions. Gina's boards (OpGantt with the tab Roadmap, OpCalendar, OpTimelines; her ADR 0030) give a team a roadmap of releases as lanes with their epics and features under them, and give a manager every project on one time scale. Both read only what core already stores: versions with dates, work packages with dates, types and versions, project phases, sprints and milestones. The Capacity tab and the baseline use Enterprise features (below).

## What Changes

- **Roadmaps** in the project menu (nl: "Roadmaps"): a page with link tabs Roadmap, Gantt (core's Gantt, untouched) and Calendar (core's calendar). The Roadmap tab draws each version with a target date as a lane: name, target date, state, "5 of 9 work packages done"; the epics and features in that version as bars from their start to finish date, with their type and done count; a diamond on the target date, a line for today, and a warning when a bar runs past its version's date. Versions without dates or work without dates show as an outline: "no work packages with dates yet".
- **Timelines** in the global menu (nl: "Tijdlijnen"): the projects of Projects on one scale, grouped by portfolio when the area's levels exist, one 36 px row per project. Tabs Roadmap (each project's frame: versions, phases, sprints or stages side by side, and its milestones), Gantt (one bar per project, filled as far as it is done) and Milestones (every milestone in one list with its project and portfolio).
- **Timelines, Capacity tab** (nl: "Capaciteit"): per project row, the hours allocated in core's resource management against the people's availability per week, over capacity in red; a row opens core's resource planner for that project.
- **Timelines, Compare with a baseline**: the Gantt tab offers a date to compare with; bars show where each project's span was on that date, from core's baseline comparison of the work packages behind the bar.

## Enterprise features needed

`resource_management` (Capacity tab), `baseline_comparison` (Compare with a baseline), `gantt_pdf_export` (core's Gantt PDF on the Gantt tab). Without them those parts show the notice of `portfolio-ways-of-working`; the rest works.

## Not taken from Gina's design

- Gina's what-if scenarios on Timelines: not in this change. Her Capacity tab is built on core's resource management, and her baseline on core's baseline comparison (see below).
- The portfolio roadmap by program increment: in `portfolio-pi-planning`, since it needs program increments.
- Export PDF of a project's Gantt is core's own (`gantt_pdf_export`), on the Gantt tab; Roadmaps and Timelines add a print stylesheet for the browser's print, under "Print" (nl: "Afdrukken").
- The critical path Gina computes for the Gantt: not in this change.

## Impact

- `Portfoliq::RoadmapsController` (project), `TimelinesController` (global), `Portfoliq::TimeScale` (pure: weeks, positions, clipping), `assets/timelines.js` (folding, hover cards).
- A project menu item "Roadmaps" registered for projects with the work package module; core's own "Roadmap" item stays where core puts it.
- No tables.
