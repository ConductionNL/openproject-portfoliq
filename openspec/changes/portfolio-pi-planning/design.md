## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md), building on levels (`portfolio-hierarchy`). Enterprise features: `sprint_sharing` (the train's iterations shared with its teams), `multiple_active_sprints`.

## Data

- **A PI is a core version** of the release train, shared with its subprojects (core version sharing "With subprojects"), with start and finish dates. Its name is the PI's name ("PI 26.4"). What core's version has no place for sits in a 1:1 extension keyed by the version id, and a version is a PI when it has that row (Ruben, 30 Dec 2026: Gina's own tables become core objects plus plugin extensions).
- `portfoliq_increment_details` (extension of core's `versions`, 1:1): `id`, `version_id` (FK, unique, cascade), `iterations` integer default 5, `iteration_weeks` integer default 2, `ip_weeks` integer default 3, `vote_closed_at` datetime (null while the vote is open), timestamps. Written only by "Plan PI", "Close the vote" and the data migration.
- **Iterations are core sprints of the release train** (backlogs module) whose dates fall inside the PI, shared with the train's team projects (`sprint_sharing`), named I1 to I5 and IP. Teams plan their work into the shared sprints, so every team's I2 is the same sprint. With `multiple_active_sprints` a team may also run its own sprint next to the shared one.
- **"Plan PI <next>"** (for users with core's `manage_versions` in the train) creates the next PI version and its sprints in one step: start on the Monday after the current PI, 5 iterations of 2 weeks and an IP iteration by default, all shared with the subprojects; an overlap with the current PI is refused.
- `portfoliq_capacities`: `sprint_id`, `team_project_id`, `points` integer; default when absent: the team's attribute Capacity per sprint (`portfolio-hierarchy`).
- `portfoliq_votes`: `version_id` (the PI), `team_project_id` (null for the train), `user_id`, `value` 1 to 5, timestamps; unique on PI, team, user. Votes show to members of the train once the vote is closed (`vote_closed_at` of the PI's extension).
- `portfoliq_sprint_changes` (Gina's sprint change requests, kept because core has no request to move a sprint): her columns, with `program_increment_id` replaced by `version_id` (the PI's core version, nullify on delete).

## Mapping to core

- A team's work in an iteration: work packages in the team project whose sprint is that shared sprint. Planned points: sum of their story points. A feature sits in a cell by its own sprint, or, when its children are in sprints, in the iteration of its latest child.
- Features: work packages of type Feature in the train or team projects; a feature's team is its project. Epics live in the portfolio (parent relation across projects, as core allows).
- Milestones: type Milestone with a due date inside the iteration.
- PI objectives: type PI objective in a team project, in the PI version, with the fields Business value planned, Business value actual (integer 1 to 10) and Committed (boolean).
- Dependencies: core relations (`blocks`, `precedes`, `requires`) between features or stories of different team projects in the PI; state: Planned when the predecessor's iteration is before the successor's, At risk when equal, Late when after or the predecessor is past its due date and open.
- Risks: type Risk (`portfolio-stages-and-logs` setup) in the train or teams, in the PI version, with ROAM.

## Pages

- **PI planner** in the release train's menu ("PI planner", nl: "PI-planner"), `/projects/<id>/pi`: PI picker (current first), "Plan PI <next>" (opens a form for the next PI, prefilled after the current one, for users with core's `manage_versions` in the train), "Add feature" (core's new work package form with type Feature).
  - Tab **PI planning**: the grid (rows teams, columns iterations and IP), cell "19 of 24 points" and its cards (#id, subject, type colour), red over capacity; capacity editable per cell by users with `manage_versions`. Under it PI objectives per team (team, objective, planned, actual, committed) and Dependencies (subject, from, to, needed in, state).
  - Tab **ART backlog**: features of the train and teams not done: ranked by core's backlog position, with "Committed to PI 26.4" or "Ready for next" (has points and a description) or "Refining".
  - Tab **ROAM**: four columns Resolved, Owned, Accepted, Mitigated with the PI's risks; dragging a risk changes its ROAM field through core's API.
  - Tab **Confidence**: per team and for the train, the person's vote (five buttons 1 to 5) and, once closed, the average and count; "Close the vote" for users with `manage_versions`.
- **On a portfolio**: the same PI planner across its release trains (rows trains, each folding to its teams), for the PI of the same name in each train; a train in the grid opens its own planner. Voting and capacity stay on each train. A portfolio without trains says "This portfolio has no release trains." The Release trains tab on core's Portfolios page lists each train with its current PI, progress (days gone), planned and actual business value, and a link to its planner.
- **Portfolio roadmap by PI**: on the portfolio's Roadmaps (from `portfolio-roadmaps`) a tab "By PI": a column per PI of its trains, epics as bars from their start to finish, done (closed), committed (has features committed in a PI) or forecast (dashed), sections per train folding.
- **Portfolio backlog**: on the portfolio's backlogs page the epics of the portfolio ranked by WSJF (needs `portfolio-intake-and-decisions` for the fields; until then by core's position) with business value, time criticality, risk reduction and job size.

## From Gina's tables (one reversible data migration, `PortfoliqIncrementsToCore`)

Runs after the rename (#54). Patches only per ADR-146; every row it cannot place goes to the migration's report.

| Her table | Goes to |
|---|---|
| `program_increments` row (project, name, start_date, iterations, weeks, ip_weeks) | a core version of that project named `name`, sharing "With subprojects", start = `start_date`, finish = start + (iterations × weeks + ip_weeks) weeks − 1 day; an existing version of that name in the project is adopted; plus its `portfoliq_increment_details` row. The train's sprints I1 to I5 and IP are made by the same service as "Plan PI" only where the train has no sprint in that period |
| `confidence_votes` (program_increment_id, user_id, vote) | `portfoliq_votes` with the PI's `version_id`, `team_project_id` null (her votes were per train), `value` = `vote` |
| `sprint_changes.program_increment_id` | `version_id` of the version made from that PI |
| `sprint_notes.capacity` | `portfoliq_capacities` for that sprint and the sprint's project, when the project is a team |

Then `portfoliq_program_increments` and `portfoliq_confidence_votes` are dropped; the version custom field "Program increment" of earlier drafts is not created. Down: recreates them from the versions with an extension row.
