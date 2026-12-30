## Why

Gina's boards (OpProjects, OpPortfolios, OpPortfolioPage, OpSolutionTrain, OpReleaseTrain, OpTeam, OpSprints; her ADRs 0005, 0012, 0014, 0017, 0027, 0028) model a portfolio as a tree of ordinary projects, each with a level: portfolio, programme, solution train, release train, team, project, subproject. Agile work runs in long-lived teams under trains; classic work runs in temporary projects under programmes. Every level has a page that shows what that level steers by, and one page lists every portfolio with its items.

OpenProject Enterprise has portfolios and programs as workspace types (`portfolio_management`), with a portfolio overview. This change uses them as the top of the tree and adds what OpenProject lacks below and beside them: solution trains, release trains and teams as projects with the Level attribute, the rules between levels, the portfolio backlog on core's own Portfolios page, and pages per level. Enterprise features needed: `portfolio_management`.

## What Changes

- **Level rules**: which level may sit under which, checked in the New project dialog and when a parent or level changes in core's project settings, with a message in plain words.
- **Core's Portfolios page, extended** (Ruben, 30 Dec 2026: Enterprise is on, so the plugin extends core's page instead of adding a page of its own): core's Portfolios page (`/portfolios`, `portfolio_management`) gains the plugin's tabs and the portfolio backlog: every portfolio as a grey group row, its items one step in (solution trains, release trains, programmes, projects), each with ID, level label, ways of working as chips, owner, budget bar, status and goal count; items fold open to their trains and teams or projects.
- **The portfolio's overview**: a frame with purpose, owner, ways of working, budget, goals and its items.
- **Train page**: a solution train with its release trains, a release train with its teams, current sprints and features.
- **Team page**: a team's sprint (core's backlogs sprint) with goal, items, planned points against capacity, burndown, velocity, members and who it delivers for; Sprints in the team's menu.

## Not taken from Gina's design

- Value streams as projects (her ADR 0014 already dropped this); a value stream is a list attribute on trains and epics, filterable only.
- Role-specific global menus (her persona boards): one menu for everyone; permissions hide what a person may not see.
- The portfolio kanban and the strategic goals tab: in `portfolio-intake-and-decisions` and `portfolio-goals`. The release trains tab with the program board: in `portfolio-pi-planning`. Budget figures come from `portfolio-finances` once built; until then the budget bar shows core's budgets of the item.

## Impact

- `Portfoliq::Level`, `Portfoliq::LevelRules`, guarded prepend of `Projects::BaseContract` (validation), `Portfoliq::PortfoliosExtension` (core's Portfolios page: view hooks first, a guarded prepend of the core controller or component that renders the page where no hook exists), controllers `Portfoliq::TrainsController`, `TeamsController`, frames for the overview. No page and no menu item of its own for portfolios; Gina's `/planniq/portfolios` redirects to `/portfolios`.
- Setup adds the attribute `value_stream` (list, values entered by the administrator, starting empty) and the role names Product owner, Scrum master, Release train engineer used for display only.
- No new tables.
