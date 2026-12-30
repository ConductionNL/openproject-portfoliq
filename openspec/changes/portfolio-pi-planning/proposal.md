## Why

A release train plans a program increment (PI): about ten weeks of iterations in which its teams commit to features, objectives with business value, and the dependencies and risks between them, ending with a confidence vote. Gina's boards OpPiPlanning, OpPortfolioPiPlanning, OpPortfolioBacklogs, OpBacklogs, OpPortfolioRoadmaps and the Release trains tab of OpPortfolios (her ADRs 0006, 0027, 0028) draw it. OpenProject has no PI, program board, ROAM board or vote, but Enterprise has what they stand on: sprints shared across projects (`sprint_sharing`) and several active sprints (`multiple_active_sprints`). A PI is a core version of the train, its iterations are the train's sprints shared with the teams.

## What Changes

- **Program increments**: a PI is a core version of the release train shared with its teams; its iterations (I1 to I5 and IP) are the train's sprints shared with every team, made in one step by "Plan PI <next>".
- **PI planning** (nl: "PI-planning") on a release train: a grid of the train's teams against the iterations and IP, each cell with planned points against the team's capacity (red over capacity) and the features and milestones planned there; tabs PI planning, ART backlog, ROAM, Confidence.
- **PI objectives**: work packages of type PI objective in each team, with planned and actual business value (1 to 10) and committed or not.
- **Dependencies**: core relations between features of different teams, listed with their state and the iteration they are needed in.
- **ROAM board**: the PI's risks (type Risk with the ROAM field) in four columns.
- **Confidence vote**: each member of the train votes 1 to 5 per team and for the train once per PI.
- **On a portfolio**: PI planner across its release trains, the Release trains tab on core's Portfolios page, and the portfolio roadmap by PI (epics as bars over the PIs they span).
- **Backlogs by level**: the portfolio backlog of epics ranked by WSJF (from `portfolio-intake-and-decisions`), the ART backlog of features against the train's capacity.

## Enterprise features needed

`sprint_sharing`, `multiple_active_sprints`, `portfolio_management` (the portfolio's PI planner).

## Not taken from Gina's design

- Sprint change approval by the RTE, the predictability tab, the program board's dependency drawing as lines: later.

## Impact

- A PI and its iterations are core's versions and sprints; the extension `portfoliq_increment_details` (1:1, keyed by `version_id`) holds its iteration pattern and when its vote closed. Tables `portfoliq_capacities`, `portfoliq_votes`, `portfoliq_sprint_changes`. Gina's `planniq_program_increments` and `planniq_confidence_votes` are migrated into versions, extensions and votes, then dropped; setup keys for the type PI objective and the fields Business value planned, Business value actual, Committed.
- `Portfoliq::PiPlanningController`, `Portfoliq::Increment` (pure date math).
