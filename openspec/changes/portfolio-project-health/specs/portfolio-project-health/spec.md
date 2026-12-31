## ADDED Requirements

### Requirement: A project's health is a score with its factors

The health of a project MUST be 100 less penalties for its status, its share of overdue open work packages, its forecast over budget, its missed milestones and its open high risks, over the project and its active subprojects and only from what the person may see, between 0 and 100. It MUST be Thriving from 80, Healthy from 62, Thirsty from 44, Wilting from 26 and Withered below. A high risk MUST be an open risk with a Rating of 6 or more. For a person without "View budgets" in the project the money factor MUST be left out.

#### Scenario: At risk with overdue work
- GIVEN a project at risk with 20 open work packages of which 4 are overdue, within budget, no missed milestones and no high risks
- WHEN its health is worked out
- THEN the score MUST be 66 and the state Healthy
- AND the factors MUST read Status −22 and Overdue work −12

#### Scenario: Budget hidden
- GIVEN a project 30 % over budget and a member without "View budgets"
- WHEN they see its health
- THEN Over budget MUST NOT be a factor and the widget MUST say "Budget not counted"

### Requirement: The overview shows project health first

The overview of every project, train, team and portfolio MUST offer the Project health widget, first by default: a plant in the state's look with a text label for screen readers, the state, the score out of 100, the state's note and at most four factors, largest first. The plant MUST NOT move when the person prefers reduced motion.

#### Scenario: Reduced motion
- GIVEN a person whose system asks for reduced motion
- WHEN they open the overview of a Thirsty project
- THEN the plant MUST stand still AND the state "Thirsty", the score and the note MUST show as text beside it

#### Scenario: A withered project
- GIVEN a project off track with half its work overdue and two missed milestones
- WHEN its overview renders
- THEN the widget MUST show Withered with "In trouble: act now." and its factors

### Requirement: Administrators can check the plugin from the server

`rake portfoliq:health` MUST print the plugin version, the running OpenProject version with ", not a tested release" when it is not a tested release, and the openproject-thematiq version or "not installed", without reading the database. This report MUST NOT be offered over HTTP.

#### Scenario: Without thematiq
- GIVEN OpenProject 17.9.12 with openproject-portfoliq and without openproject-thematiq
- WHEN an administrator runs `rake portfoliq:health`
- THEN it MUST print "openproject-thematiq not installed"
