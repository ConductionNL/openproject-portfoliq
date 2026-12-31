## ADDED Requirements

### Requirement: A value stream is one list of labels on trains and on epics

The setup MUST make a project attribute "Value stream" and a filterable work package field "Value stream", both lists, MUST give each every option of the other, and MUST find them afterwards by stored id only. The setup MUST NOT ship labels of its own. A value stream MUST stay a label: it MUST NOT become a project and nothing MUST be stored for it beyond the two fields.

#### Scenario: A label added on the project side
- GIVEN an administrator adds the option "Water" to the project attribute Value stream
- WHEN the setup runs again
- THEN the work package field Value stream MUST offer "Water" too

#### Scenario: A fresh instance
- GIVEN an instance where the setup ran and no example data was loaded
- WHEN an administrator opens the field Value stream
- THEN it MUST have no options

### Requirement: A team carries its train's label

Where a project has no value stream of its own, the All tab of core's Portfolios page and its Value stream filter MUST show the label of the nearest project above it that has one, and "No value stream" when none has.

#### Scenario: A team under a train
- GIVEN the release train "Grid ART" with the label "Grid and infrastructure" and its team "Team Kiel" without a label
- WHEN the All tab of core's Portfolios page is filtered on "Grid and infrastructure"
- THEN "Team Kiel" MUST be in the list

### Requirement: A portfolio's overview shows its trains, teams, epics and flow

The overview of a portfolio workspace with trains below it MUST show, for the work the person may see: its release trains with value stream chip, status, PI progress and budget spent of the train's guardrail; its teams with current sprint and planned points of capacity; its open epics ranked by WSJF with #id and label; the hierarchy of portfolio, trains and teams; and the flow: velocity, features in progress and predictability. Budget MUST show only to people who may view budgets in the portfolio.

#### Scenario: PI progress
- GIVEN the train "Grid ART" whose current PI runs 1 October to 31 December and 3 of its 4 features due in that span are closed
- WHEN its portfolio's overview renders
- THEN the train's PI progress MUST read 75 %

#### Scenario: Epics by WSJF
- GIVEN the open epics #41 with WSJF 6.2 and #42 with WSJF 8.0 in the portfolio
- WHEN the overview renders
- THEN #42 MUST come before #41, each with its #id

#### Scenario: Predictability
- GIVEN committed PI objectives with planned business value 10 and 10 and actual 8 and 9
- WHEN the overview renders
- THEN predictability MUST read 85 %

#### Scenario: No budget right
- GIVEN a member of the portfolio without "View budgets"
- WHEN they open the overview
- THEN the train rows MUST show "–" for budget

### Requirement: Every value stream has a page with five views

Value streams MUST list every label with the trains that carry it, and a value stream's page MUST show the work of that label, only what the person may see, in the views Overview, Work packages, Boards, Backlogs and Roadmaps, opened inside the label's portfolio with that portfolio's menu leading to the label's views when the person may see the portfolio. An unknown label MUST answer 404, and the pages MUST NOT write anything.

#### Scenario: The list
- GIVEN the label "Grid and infrastructure" on the train "Grid ART" and "Water" on no train
- WHEN a member opens Value streams
- THEN "Grid and infrastructure" MUST show with "Grid ART" AND come before "Water", which MUST show "–"

#### Scenario: Inside its portfolio
- GIVEN "Grid ART" sits under the portfolio "Digital region", which the member may see
- WHEN they open the value stream "Grid and infrastructure"
- THEN the menu of "Digital region" MUST show AND its item Work packages MUST open the label's Work packages view AND the page MUST carry the badge "Value stream · Grid and infrastructure"

#### Scenario: Work of the label only
- GIVEN the epic #41 in "Team Kiel" under "Grid ART" without a label of its own, and the epic #44 in "Team Kiel" labelled "Citizen services"
- WHEN the member opens the Work packages view of "Grid and infrastructure"
- THEN #41 MUST show under Epics AND #44 MUST NOT

#### Scenario: The board's columns
- GIVEN the feature #61 of the label with status In development
- WHEN the member opens Boards
- THEN #61 MUST show in the column Implementing

#### Scenario: An unknown label
- GIVEN no label "Space"
- WHEN someone opens `/value_streams/space`
- THEN the answer MUST be 404

### Requirement: Home shows the flow of the person's portfolio

Home MUST offer the blocks Flow metrics and Epics for a person who is a member of a portfolio with trains, showing that portfolio's flow with "<done> of <total> features done" and its first eight epics with their label. For anyone else the blocks MUST NOT show.

#### Scenario: No portfolio
- GIVEN a person who is a member of no portfolio with trains
- WHEN they open Home
- THEN Flow metrics and Epics MUST NOT show
