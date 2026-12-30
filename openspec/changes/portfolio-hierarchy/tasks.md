## 1. Level rules
- [ ] 1.1 `Portfoliq::LevelRules.check` (pure) with every row of the table; messages en and nl
- [ ] 1.2 Check in the New project dialog; guarded prepend of `Projects::BaseContract#validate` for parent, level and children
- [ ] 1.3 Unit tests per rule; e2e: move a team under a project, refused

## 2. Core's Portfolios page, extended
- [ ] 2.1 `Portfoliq::PortfoliosExtension` on core's `/portfolios`: view hooks or a guarded prepend with checksums in `core_guard.rb`, head line and tabs registry; redirect from `/planniq/portfolios`; guard-tripped test shows core's page unchanged
- [ ] 2.2 All tab: one query tree, group rows, folding (assets/portfolio_tree.js), columns, budget from core budgets and costs
- [ ] 2.3 Filter panel in the URL, CSV export, Portfolio item into the dialog
- [ ] 2.4 Programmes tab
- [ ] 2.5 Query count test; e2e for the scenarios; axe

## 3. Level frames on the overview
- [ ] 3.1 Portfolio frame (tiles, purpose, items, tree)
- [ ] 3.2 Train frames (solution train, release train)
- [ ] 3.3 Team frame (sprint, burndown, backlog readiness, velocity, members, delivers for), Kanban variant; attribute `capacity` in the setup
- [ ] 3.4 Sprints page in the team menu
- [ ] 3.5 docs/user-guide.md "Levels"; CHANGELOG
