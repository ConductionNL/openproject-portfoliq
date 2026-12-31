## ADDED Requirements

### Requirement: Simulations ship only in the demo gem

Simulations MUST ship only in the gem `openproject-portfoliq-demo` from the folder `demo/` of this repository, which MUST depend on `openproject-portfoliq`; the client gem MUST contain no simulation code and MUST NOT require or reference the demo gem, and an instance without the demo gem MUST have no simulation table, menu item, route, permission or job.

#### Scenario: A client instance
- GIVEN an OpenProject with only the gem `openproject-portfoliq`
- WHEN its migrations have run and an administrator opens `/simulations`
- THEN the answer MUST be 404 AND no table `portfoliq_simulation_runs` MUST exist AND no permission "View simulation runs" MUST be offered

#### Scenario: The client gem's contents
- GIVEN the client gem is built from its gemspec
- WHEN the client test suite checks the packed files
- THEN no packed file MUST come from `demo/` AND none MUST mention `PortfoliqDemo`

### Requirement: Simulations exist only on a simulation server

With the demo gem installed, simulations MUST exist only when the environment variable `PORTFOLIQ_SIMULATION_SERVER` is `1`. Without it the global menu MUST NOT show Simulations, every simulation address MUST answer 404 and the nightly sweep MUST change nothing.

#### Scenario: A normal instance
- GIVEN an OpenProject with the demo gem and without `PORTFOLIQ_SIMULATION_SERVER`
- WHEN an administrator opens `/simulations`
- THEN the answer MUST be 404 and the global menu MUST NOT list Simulations

#### Scenario: A simulation server
- GIVEN an OpenProject with the demo gem, started with `PORTFOLIQ_SIMULATION_SERVER=1`
- WHEN a signed-in user opens the global menu
- THEN Simulations MUST be listed and open the library

### Requirement: A run is a private project with a clock of its own

Starting a scenario MUST create, in one transaction, a private project of the scenario's way of working and level with the person as its only member, the scenario's plan and sprints dated from today, and a run on day 0. Moving the clock by a day or a week MUST move the dates of the project's work packages, phases and sprints back by the days moved, MUST NOT pass the scenario's length, and MUST be refused while an event waits for an answer. Only the run's owner MUST be able to advance, answer or stop it; stopping MUST delete the run and its project.

#### Scenario: Start the depot
- GIVEN the scenario "A new depot for the road service" (PRINCE2, 50 days)
- WHEN Anna presses Start
- THEN a private project "A new depot for the road service (Anna)" MUST exist with Anna as its only member and six planned work packages
- AND the run page MUST show day 0 of 50

#### Scenario: The clock moves the plan
- GIVEN Anna's run on day 0 with "Build the salt hall" starting in 14 days
- WHEN she presses "7 days forward"
- THEN the run MUST be on day 7 and "Build the salt hall" MUST start in 7 days from today

#### Scenario: An event waits
- GIVEN the event "Steel for the salt hall will cost more" fired on day 18 and is not answered
- WHEN Anna presses "1 day forward"
- THEN the run MUST stay on day 18 and say "Something happened. Answer it first."

#### Scenario: Someone else's run
- GIVEN Anna's run
- WHEN Ben posts "1 day forward" for it
- THEN the answer MUST be 404 and the run MUST NOT move

### Requirement: Checks measure what is really in the project

A check MUST compare a fact of the run's project with its value on its day, however the person got it there, and MUST record passed or not with the value found. A fact with nothing to measure MUST NOT pass. Events MUST land as a task assigned to the person. The score MUST be the points of passed checks and chosen answers against the most possible, with each answer's feedback shown after it is chosen.

#### Scenario: Three risks by day 12
- GIVEN the check "The risk register holds at least three risks" on day 12 and Anna logged three risks in her project
- WHEN the clock passes day 12
- THEN the check MUST show as passed with the value 3

#### Scenario: No risks, no owners
- GIVEN the check "Every open risk has an owner" and a project without risks
- WHEN the clock passes its day
- THEN the check MUST NOT pass

#### Scenario: A choice and its feedback
- GIVEN the waiting event "Steel for the salt hall will cost more"
- WHEN Anna chooses "Raise an exception to the project board, with options and their cost"
- THEN 10 points MUST be added and its feedback MUST show

### Requirement: Scenarios are data that the tests check

Scenarios MUST be YAML files in `demo/config/simulations` without code. The test suite MUST refuse a scenario with a missing key, method, way, title or length, an unknown fact or operator, a check after the end, or an event of an unknown kind or without choices.

#### Scenario: A check after the end
- GIVEN a scenario of 30 days with a check on day 40
- WHEN the unit tests run
- THEN they MUST fail naming that check

### Requirement: Trainers see every run and the method coverage

Administrators and holders of the global permission "View simulation runs" MUST see the Trainer tab with every run's person, scenario, day, state and score; anyone else MUST get 403 there. Everyone MUST see Method coverage: per method its elements, where each is in the product, and whether a simulation measures it.

#### Scenario: A trainee opens Trainer
- GIVEN a user without the trainer permission
- WHEN they open the Trainer tab
- THEN the answer MUST be 403

### Requirement: Untouched runs are cleared

Every night at 03:00 a run nobody touched for 30 days MUST be deleted with its project, only on a simulation server.

#### Scenario: A forgotten run
- GIVEN a run last touched 31 days ago
- WHEN the sweep runs on a simulation server
- THEN the run and its project MUST be gone
