## ADDED Requirements

### Requirement: Stages are core's phases

The stages of a PRINCE2, Waterfall or Agifall project MUST be core's project phases of the definitions the setup made, kept in core's life cycle settings. The plugin MUST NOT keep stage data of its own beyond one extension row per core phase (keyed by the phase id) for what core has no place for: time and cost tolerance, what the stage delivers and when it was closed. It MUST NOT write phases outside the one data migration. A phase's budget MUST be the project's core budget named like the phase, and its progress MUST be worked out from the work packages that start in it.

#### Scenario: Edit stages
- GIVEN the project manager of "Server migration Kiel" opens its overview
- WHEN they press Edit stages
- THEN core's life cycle settings of the project MUST open

#### Scenario: A phase without a budget
- GIVEN the phase Test has no budget named Test
- WHEN the overview renders for a user who may view budgets
- THEN Test MUST show "No budget" and the link to add one

### Requirement: A waterfall overview shows phases, tolerances and earned value

The overview of a Waterfall or PRINCE2 project MUST start with its phases and the next gate, tiles for the current phase, budget, SPI, CPI and open logs, earned value from the phase budgets, progress and core's costs, the time and cost tolerances of the current phase with "Forecast out" and the exception line when one is forecast to be exceeded, and the project board by role. Money MUST show only to users who may view budgets.

#### Scenario: Earned value
- GIVEN phase budgets of 400k in all, a planned value of 200k today, progress worth 188k and actual costs of 182k
- WHEN a user who may view budgets opens the overview
- THEN SPI MUST read 0.94 and CPI 1.03

#### Scenario: Time out of tolerance
- GIVEN the forecast end of the current phase falls after its finish plus the Time tolerance
- WHEN the overview renders
- THEN the time tolerance MUST show "Forecast out" and the line about the exception report

#### Scenario: No budget right
- GIVEN a member without "View budgets"
- WHEN they open the overview
- THEN phases and tolerances MUST show and no amounts, SPI or CPI

### Requirement: An Agifall overview joins phases and sprints

The overview of an Agifall project MUST show its phases, the sprints of the current phase, tiles for phase time, phase cost, the current sprint and velocity, and a phase burndown whose forecast date is worked out from the points left and the velocity and drawn against the phase finish and its time tolerance.

#### Scenario: Forecast within tolerance
- GIVEN the current phase finishes 30 October with a Time tolerance of 7 days, 20 points are left and the velocity is 2 points a day on 24 October
- WHEN the overview renders
- THEN the forecast MUST read 3 November, after the phase finish and within the tolerance

### Requirement: A programme lists its projects with their figures

The overview of a program workspace MUST list its projects with ID, way of working, current phase, SPI and CPI for those who may view budgets, budget and finish, each opening its overview, and MUST NOT show sprints.

#### Scenario: Data centre move
- GIVEN the program "Data centre move Kiel" holds "Server migration Kiel" and "Network migration"
- WHEN its overview renders
- THEN both MUST show with their current phase, and "Server migration Kiel" MUST open its overview

### Requirement: Classic projects have Logs

Classic, PM² and hybrid projects, programs and portfolios MUST have Logs (Registers for PRINCE2) in their menu with the tabs Risks, Issues, Decisions and Changes, listing work packages of those types in the project and its subprojects. Risks MUST show likelihood and impact in words, the rating from core's calculated field, ROAM, response and review date, and a heat map of open risks. Trains and teams MUST NOT have Logs.

#### Scenario: A risk in the heat map
- GIVEN the open risk #12 with likelihood High and impact Medium
- WHEN a member opens Logs
- THEN #12 MUST show rating 6 and sit in the cell High by Medium of the heat map

#### Scenario: A team has no Logs
- GIVEN "Team Lyon" of level Team
- WHEN its menu renders
- THEN it MUST NOT show Logs

### Requirement: Gina's stages and registers move to core objects

One reversible data migration MUST move Gina's stages onto core's phases, budgets and the phase extension, her register items into work packages of the setup's types, project attributes and memberships, and her checkpoint reports into work packages of type Checkpoint report, and MUST then drop her three tables. A row it cannot place MUST be listed in the migration's report and MUST NOT be lost silently.

#### Scenario: A stage becomes a phase with its tolerance
- GIVEN the project "Server migration Kiel" has Gina's stage "Test" with a tolerance of 5 days and 10 %, and core's phase "Test"
- WHEN the migration runs
- THEN the phase "Test" MUST have a phase extension with 5 days and 10 % AND the overview's tolerance card MUST show them

#### Scenario: A stage budget becomes a core budget
- GIVEN Gina's stage "Build" has a budget of 120,000 and the project has no budget named "Build"
- WHEN the migration runs
- THEN the project MUST have a core budget "Build" of 120,000

#### Scenario: Register items become work packages
- GIVEN the project has Gina's register items of kind benefit "Fewer outages" and dependency "Network ready"
- WHEN the migration runs
- THEN a Benefit work package "Fewer outages" and a Dependency work package "Network ready" MUST exist in the project with their notes in the description, AND Logs MUST list them on their tabs

#### Scenario: A board member without a matching user
- GIVEN a register item of kind board "Senior user" with the name "J. Visser" and no user of that name
- WHEN the migration runs
- THEN no membership MUST be made AND the report MUST list the row

#### Scenario: Rollback
- GIVEN the migration has run
- WHEN it is rolled back
- THEN Gina's three tables MUST be back with their rows AND the work packages, memberships and budgets the migration made MUST be gone
