## ADDED Requirements

### Requirement: A PI is a version of the train with shared iterations

A program increment MUST be a core version of the release train shared with its subprojects, and its iterations MUST be core sprints of the train shared with the train's teams. "Plan PI <next>" MUST create the next PI and its iterations in one step for users who may manage versions, and MUST refuse an overlap.

#### Scenario: Plan the next PI
- GIVEN "Workplace ART" has PI 26.4 from 12 October with five iterations of two weeks and IP
- WHEN the release train engineer presses "Plan PI 27.1"
- THEN a version PI 27.1 starting the Monday after IP of PI 26.4 MUST exist with six sprints, all shared with "Team Lyon" and "Team Core"

#### Scenario: A team plans into a shared iteration
- GIVEN PI 27.1 exists
- WHEN the product owner of "Team Lyon" opens Backlogs
- THEN the sprints I1 to IP of PI 27.1 MUST be offered there

#### Scenario: Overlap refused
- GIVEN PI 26.4 runs to 3 January
- WHEN someone plans a PI starting 28 December
- THEN it MUST be refused

### Requirement: PI planning shows teams against iterations

The PI planner of a release train MUST show a row per team and a column per iteration and IP, each cell with its planned points against capacity, red over capacity, and the features and milestones planned there, with the PI objectives per team (planned and actual business value, committed) and the dependencies between teams with their state.

#### Scenario: Over capacity
- GIVEN Team Core plans 27 points in I1 against a capacity of 24
- WHEN a member opens the PI planner
- THEN the cell I1 of Team Core MUST show "27 of 24 points" in red

#### Scenario: A late dependency
- GIVEN F-502 of Team Core in I2 precedes F-63 of Team Lyon in I1
- WHEN the dependencies render
- THEN the dependency MUST show Late

#### Scenario: Objectives
- GIVEN Team Lyon has the committed objective "Single sign-on live" with planned business value 10
- WHEN the PI planner renders
- THEN the objective MUST show under Lyon with planned 10 and committed

### Requirement: The PI's risks are ROAMed and the train votes

The PI planner MUST have a ROAM tab with the PI's risks in Resolved, Owned, Accepted and Mitigated, moving a risk changing its field, and a Confidence tab where each member of the train votes 1 to 5 per team and for the train once per PI, the result shown after the vote is closed.

#### Scenario: Move a risk
- GIVEN the risk "Keycloak realm per district" is Owned
- WHEN a member drags it to Mitigated
- THEN its ROAM field MUST be Mitigated

#### Scenario: One vote each
- GIVEN Jonas voted 4 for the train
- WHEN he votes 3
- THEN his vote MUST be 3 and the count MUST not change

### Requirement: A portfolio plans across its trains

A portfolio MUST have a PI planner across its release trains for the PI of the same name, each train folding to its teams and opening its own planner, and Core's Portfolios page MUST have a Release trains tab with each train's current PI and business value. A portfolio's Roadmaps MUST offer a tab By PI with its epics as bars over the PIs they span, done, committed or forecast.

#### Scenario: Two trains
- GIVEN "Digital services" holds "Workplace ART" and "Citizen ART", both with PI 26.4
- WHEN its PI planner opens
- THEN both trains MUST show as rows that fold open to their teams

#### Scenario: No trains
- GIVEN a portfolio without release trains
- WHEN its PI planner opens
- THEN it MUST say "This portfolio has no release trains."

### Requirement: Gina's program increments move to core versions

A PI MUST be a core version of the train with a 1:1 extension row keyed by the version id, and nothing else. One reversible data migration MUST turn every program increment in Gina's table into such a version with its extension, move her confidence votes and sprint change requests onto that version, and then drop her tables. A row it cannot place MUST be listed in the migration's report.

#### Scenario: A program increment becomes a version
- GIVEN the release train "Citizen ART" has Gina's program increment "PI 26.4" from 5 October 2026 with 5 iterations of 2 weeks and 3 IP weeks
- WHEN the migration runs
- THEN "Citizen ART" MUST have a core version "PI 26.4" from 5 October 2026 to 3 January 2027, shared with its subprojects, with an extension row of 5, 2 and 3 AND the PI planner MUST offer it

#### Scenario: Votes follow the PI
- GIVEN 12 confidence votes on Gina's "PI 26.4"
- WHEN the migration runs
- THEN the Confidence tab of "PI 26.4" MUST count 12 votes for the train

#### Scenario: A version without an extension is not a PI
- GIVEN the train has a core version "Release 3" without an extension row
- WHEN the PI picker renders
- THEN "Release 3" MUST NOT be offered
