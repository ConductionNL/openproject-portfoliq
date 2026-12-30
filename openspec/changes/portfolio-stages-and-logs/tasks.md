## 1. Phases as stages
- [ ] 1.1 Budget per phase by name, progress per phase; Edit stages link to core's life cycle settings
- [ ] 1.2 Extension `portfoliq_phase_details` (keyed by `project_phase_id`), `Portfoliq::PhaseDetail`, tolerance card; setup keys for the six project tolerance attributes
- [ ] 1.3 Data migration `PortfoliqStagesToCore` from Gina's stages, with its report and rollback; drop the table; migration tests per row of the table in design.md
## 2. Frames
- [ ] 2.1 `Portfoliq::EarnedValue` pure with tests; stages frame with tolerances and project board
- [ ] 2.2 Agifall frame with phase burndown and forecast
- [ ] 2.3 Programme frame on program workspaces
## 3. Logs
- [ ] 3.1 Setup keys for the types (Risk, Issue, Decision, Change request, Benefit, Quality check, Product, Dependency, Checkpoint report) and the fields of design.md, Rating as a calculated value
- [ ] 3.2 Logs page, tabs, heat map, menu rule; e2e; docs/user-guide.md "Stages and logs"; CHANGELOG
- [ ] 3.3 Data migration `PortfoliqRegistersToCore` from Gina's register items and checkpoints, with its report and rollback; drop both tables
