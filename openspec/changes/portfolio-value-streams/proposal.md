## Why

A SAFe portfolio funds and steers its work by value stream: the trains that deliver one kind of value and the epics that feed them. `portfolio-hierarchy` keeps a value stream as a label that can be filtered on, not a project (Gina's ADR 0014). Gina built more on that label (her ADRs 0028, 0039 and the boards OpValueStream and OpPortfolioPage): the label kept alike on trains and on epics, a team inheriting its train's label, and a portfolio overview that shows its trains with their label, the teams under them, its epics ranked by WSJF and the flow. Ruben decided on 30 Dec 2026 to plan her further modules now; this change specifies that, as built and amended to our rules.

## What Changes

- **One list of labels, two fields kept alike**: the project attribute "Value stream" (list) for trains and the work package field "Value stream" (list, filterable) for epics, capabilities, features and enablers. The setup makes both, gives each the options of the other, and enables the work package field for every type. Administrators add a label in either field; the next setup run copies it to the other.
- **A team carries its train's label**: on the All tab of core's Portfolios page and in its filter a project without a label of its own shows the label of the train it sits under; work without any shows under "No value stream".
- **The portfolio's trains** (below the portfolio frame of `portfolio-hierarchy`): Release trains (name, value stream chip, status, PI progress, budget spent of its guardrail), Teams (cards: train, current sprint with planned points of capacity, the first three members with their role), Epics ranked by WSJF (#id, subject, project, value stream chip, WSJF), the hierarchy (portfolio, trains, teams) and Flow (velocity, features in progress, predictability).
- **Home blocks** Flow metrics and Epics for a person in a portfolio with trains (through the Home block registry of openproject-thematiq).
- **Value stream pages** (Ruben, 31 Dec 2026: build Gina's per-stream pages too, not only the label). Value streams (nl: "Waardestromen") lists every label with its trains; a value stream's page opens inside its portfolio and shows the portfolio's work filtered on the label in five views: Overview, Work packages, Boards, Backlogs and Roadmaps (her boards OpValueStream, OpValueStreamWorkItems, OpValueStreamBoards, OpValueStreamBacklogs, OpValueStreamRoadmaps). A value stream stays a label: it is not a project, it has no members and nothing is stored for it.

## Enterprise features needed

`portfolio_management` (the portfolio overview sits on a portfolio workspace). The labels need none.

## Impact

- `Portfoliq::ValueStreams` (labels, setup of the two fields, inherited labels, flow, PI progress, the portfolio's trains, and the views of one label); setup keys `stream_field` and `stream_wp_field`; the trains partial of the portfolio overview; two Home blocks; `Portfoliq::ValueStreamsController` with routes `/value_streams` and `/value_streams/:key`.
- No tables. Labels for the example organisations move to `portfolio-example-data`.
