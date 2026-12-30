## Context

Builds on `portfolio-ways-of-working` (switch, setup, `Portfoliq::Level.of`, presets, dialog). Enterprise features: `portfolio_management` (portfolio and program workspaces). Without it core's Portfolios page shows core's own Enterprise notice and none of the plugin's tabs, the portfolio frame shows the notice of `portfolio-ways-of-working`, and trains and teams still work at the top of the tree.

## Level rules (`Portfoliq::LevelRules`)

| Level | Allowed parent levels | Notes |
|---|---|---|
| Portfolio | none (top) | |
| Programme | Portfolio, or top | |
| Solution train | Portfolio | |
| Release train | Portfolio, Programme, Solution train | |
| Team | Release train, or top | a team never sits under a project |
| Project | Portfolio, Programme, or top | never under a train or a team |
| Subproject | Project, Subproject | |

- A project without a Level counts as Project (or Subproject under a project) and is never refused for having no level.
- `LevelRules.check(level, parent_level)` is pure and returns nil or an error key. Messages (en / nl): "A team sits under a release train or on its own." / "Een team staat onder een release train of op zichzelf.", "A project does not sit under a train or a team." / "Een project staat niet onder een trein of een team.", "A subproject needs a project as its parent." / "Een subproject heeft een project als ouder nodig.", "A portfolio sits at the top." / "Een portfolio staat bovenaan.", "A solution train sits under a portfolio." / "Een solution train staat onder een portfolio.", "A release train sits under a portfolio, a programme or a solution train." / "Een release train staat onder een portfolio, programma of solution train.".
- Checked in the New project dialog (before create), and in a guarded prepend of `Projects::BaseContract#validate` that adds the error to `parent` or to the Level attribute when either changes. Children are checked too: changing a project's level to Team while it has a subproject of level Project is refused with "Team Lyon has subprojects that cannot sit under a team: Pilot." The check calls `super` first and only adds errors; with the guard tripped, core saves without the check and the All tab of core's Portfolios page lists the misplaced item under "Not in a valid place" (nl: "Niet op een geldige plek").

## Core's Portfolios page, extended

- Ruben decided on 30 Dec 2026 to extend core's Portfolios page instead of adding a separate "Portfolio steering" page, since every client runs with an Enterprise token. Core's page (`/portfolios`, global menu item "Portfolios", needs `portfolio_management`) keeps its address, its menu item, its own list and its Enterprise notice. The plugin adds to it, and adds no menu item of its own.
- How: OpenProject's view hooks where core offers one on that page; where it does not, a guarded `Module#prepend` (ADR-146 Decision 9) of the core controller or component that renders the page, with the checksum of every core file it reads in `core_guard.rb`. With the guard tripped, or without a valid token, core's page shows exactly as core draws it and none of the plugin's tabs show; nothing raises.
- Gina's own page (`/planniq/portfolios`, `Planniq::PortfoliosController`, `portfolios_page.rb`) becomes this extension; her address redirects (301) to `/portfolios` with the same tab and filter.
- Who sees the tabs: whoever core lets open the page; rows still come from `Project.visible(user)`.
- Head: core's title, and under it the line "Every portfolio with its items and their ways of working." (nl: "Elk portfolio met zijn onderdelen en hun werkwijzen."), Filter, Export (CSV of the visible rows), and "Portfolio item" (opens the New project dialog with Portfolio or Project preselected and the parent set when one portfolio is filtered).
- Tabs (a row of link tabs above core's list; later changes add theirs): Portfolios (core's own list, first and the default), All (this change, the portfolio backlog), then Strategic goals (`portfolio-goals`), Portfolio kanban (`portfolio-intake-and-decisions`), Release trains (`portfolio-pi-planning`), Programmes (this change). A tab whose change is not built does not show.
- **All**: search ("Search by name, train or project"), Expand all / Collapse all. Table columns: ID (core's project id as `#30`), Portfolio item (kind icon from project-kinds, name, grey note: "2 release trains", "2 projects", "delivered by Team Lyon"), Label (level), Ways of working (chips: the item's own and its children's distinct ways), Owner (avatar, name, the role they hold there), Budget <year> (bar spent of budget, from core's budgets and cost/time entries of the item and its descendants; empty when the costs module is off or the user lacks `view_budgets`), Status (core's project status: on track, at risk, off track, not set), Goals (count from `portfolio-goals`, column hidden until built).
- Group rows: every workspace of core's type portfolio the user can see, grey, with "#1 Digital services · owner Anke Petersen". Items are its direct children; a chevron opens the next level (trains under a solution train, teams under a release train, projects under a programme, subprojects under a project), each level indented one step. Items start folded, except when the list has one portfolio. Projects outside any portfolio come last under "Not in a portfolio" (nl: "Niet in een portfolio").
- Filter (panel, as core's project list filter): Status, Level, Way of working, Owner, Value stream, Portfolio. The filter is kept in the URL.
- One query for all visible projects (`Project.visible(user)` with ancestors), custom values preloaded; no N+1 (a test counts queries).
- **Programmes**: each workspace of core's type program in the portfolio: ID, name, budget, its projects with ID, way of working, current phase or stage, budget and owner. Each opens its overview.

## Portfolio overview frame

For a workspace of type portfolio the overview frame, above core's own portfolio overview widgets, (registry of `portfolio-ways-of-working`) shows five tiles: items (count of direct children), need attention (children at risk or off track), budget spent (of the portfolio and its descendants), goals (from `portfolio-goals`, hidden until built), next board meeting (the next core meeting in the portfolio, else "No meeting planned"). Below: purpose (core project description), owner, ways of working chips, the items table as on the All tab of core's Portfolios page (one portfolio), and the hierarchy tree.

## Train page

- A project of level Solution train or Release train gets a train frame on its overview.
- Solution train: its release trains (cards: name, value stream chip, teams count, status), the epics of the train project (work packages of type Epic), solution roles (members by role name: Solution train engineer, Solution management, Solution architect, Business owner).
- Release train: its teams as cards (name, way of working, current sprint name and goal from the team's backlogs sprint, day x of y, planned points of capacity, velocity of the last three sprints, product owner and Scrum master by role names), the features of the train and its teams (work packages of type Feature in the train and team projects that are open) with team, sprint, status; the roles (Release train engineer, Product management, System architect, Business owner); milestones (work packages of type Milestone in the train). It never shows a finish date; it says "Long-lived" (nl: "Blijvend").

## Team page

- A project of level Team (or with Way of working Scrum or Kanban) gets a team frame on its overview. Header: release train as a link, "Team · Scrum" label, "No finish date" (nl: "Geen einddatum").
- Sprint block (Scrum): core backlogs' active sprint of the project (`Sprint` in modules/backlogs; with `multiple_active_sprints` a team may run more than one, and the block then shows each): name, goal (core's `SprintGoal`), day x of y, planned story points against capacity, the sprint's work packages (ID, type, subject, status, assignee, points), and core's burndown for that sprint. Capacity is the team's points per sprint, kept as the project attribute "Capacity per sprint" (setup key `capacity`, integer); without it the block shows points without a capacity.
- Kanban: no sprint; the block shows the board's columns with counts and the oldest open item.
- Team backlog: the top 10 of core's product backlog, ranked as core ranks it, with "Ready" when the item has story points and a description, else "Not ready: no points" (or "no description").
- Velocity: done points of the last five closed sprints as bars, with the average.
- Members: each with role and, when `portfolio-hours` is built, hours this week. Delivers for: the attribute, each name linked when a project of that name is visible.
- Sprints page: menu item "Sprints" after Backlogs in a team: every sprint of the project, newest first, with dates, goal, done of planned points, carry-over (open items moved to the next sprint) and the link to core's sprint board. No budget anywhere on a team.

## Risks

- `Projects::BaseContract` is core's central contract; the prepend only adds errors after `super`, and is guarded by this plugin's checksum guard (see the plugin identity in portfolio-ways-of-working design.md).
- The backlogs module's model names (`Sprint`, `SprintGoal`, burndown) changed in 17.x; written against 17.9.1 and guarded.
