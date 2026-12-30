## ADDED Requirements

### Requirement: OpenProject serves goals to Nextcloud

The plugin MUST serve `GET /api/v3/portfoliq/goals` in API v3, acting only as the authenticated user, listing the Goal work packages that user can see with their key results, the progress and status the Goals page shows, the latest check-in and links. It MUST answer 404 without a valid Enterprise token or with the portfolio area switched off, and MUST NOT open any connection to Nextcloud.

#### Scenario: Planninq reads the goals of a portfolio
- GIVEN the goal #58 "Open workplace for every civil servant" in the portfolio "Digital services" with one key result at 1,240 of 2,000 users
- WHEN Nextcloud calls `GET /api/v3/portfoliq/goals?filters=[{"portfolio":{"operator":"=","values":["1"]}}]` with Anke's token
- THEN the answer MUST be 200 with an element of `_type` `PortfoliqGoal`, `id` 58 and `progress` 62
- AND its key result MUST carry `current` 1240 and `target` 2000

#### Scenario: A goal the user cannot see is not listed
- GIVEN the goal #70 in a portfolio Anke is not a member of
- WHEN Nextcloud calls `GET /api/v3/portfoliq/goals` with Anke's token
- THEN #70 MUST NOT be in the answer

#### Scenario: No token
- GIVEN an instance without a valid Enterprise token
- WHEN Nextcloud calls `GET /api/v3/portfoliq/goals` with a valid user token
- THEN the answer MUST be 404

### Requirement: Nextcloud writes summaries of its projects into a portfolio

The plugin MUST serve `PUT`, `DELETE` and `GET /api/v3/portfoliq/linked_items/{source}/{externalId}` to store one summary per planninq project (name, status, progress, budget, spent, owner, dates, goal ids, an https url and `changedAt`) in a portfolio or programme workspace. A write MUST require the permission "Manage linked items" in that workspace, MUST be idempotent, MUST ignore a `changedAt` older than the stored one, and MUST keep only goal ids the caller can see. Money MUST be answered only to users who may view budgets.

#### Scenario: Planninq places a project in a portfolio
- GIVEN Anke holds "Manage linked items" in the portfolio "Digital services"
- WHEN Nextcloud puts the summary of the planninq project "Omgevingsvisie" with status `at_risk`, progress 40 and goals [58]
- THEN the answer MUST be 200 and `GET /api/v3/portfoliq/linked_items?filters=[{"portfolio":{"operator":"=","values":["1"]}}]` MUST list it

#### Scenario: Without the permission
- GIVEN a member of "Digital services" without "Manage linked items"
- WHEN Nextcloud puts a summary into it with their token
- THEN the answer MUST be 403 and nothing MUST be stored

#### Scenario: Only portfolios and programmes hold a linked project
- GIVEN the team workspace "Team Lyon"
- WHEN Nextcloud puts a summary with `portfolio` set to Team Lyon's id
- THEN the answer MUST be 422 with "Only a portfolio or a programme can hold a planninq project."

#### Scenario: A late retry does not overwrite a newer summary
- GIVEN a stored summary with `changedAt` 2026-12-30T10:00:00Z and status `on_track`
- WHEN a retry with `changedAt` 2026-12-30T09:00:00Z and status `at_risk` arrives
- THEN the stored status MUST stay `on_track`

#### Scenario: Planninq unlinks a project
- GIVEN the stored summary of "Omgevingsvisie"
- WHEN Nextcloud sends `DELETE /api/v3/portfoliq/linked_items/planninq/<uuid>` with a token that holds the permission
- THEN the answer MUST be 204 and the row MUST be gone

### Requirement: Linked planninq projects show in the portfolio views

Core's Portfolios page, the portfolio overview and the Goals page MUST show linked planninq projects as items of their portfolio or programme, marked "Planninq", with status, progress, owner and a link that opens the project in Nextcloud, money only for users who may view budgets, and "Last update <n> days ago" when the summary is more than 7 days old. Without any linked item nothing of this MUST show.

#### Scenario: A linked project on the Portfolios page
- GIVEN "Omgevingsvisie" linked into "Digital services" with status at risk
- WHEN a member of "Digital services" opens the Portfolios page
- THEN "Omgevingsvisie" MUST show under "Digital services" with the "Planninq" chip and status at risk
- AND its name MUST link to its planninq address

#### Scenario: A goal is moved by a planninq project
- GIVEN "Omgevingsvisie" names goal #58
- WHEN a member opens Goals
- THEN the card of #58 MUST show "Omgevingsvisie" under Moved by with the "Planninq" mark

#### Scenario: A stale item
- GIVEN the summary of "Omgevingsvisie" was last written 12 days ago
- WHEN the Portfolios page renders
- THEN its row MUST show "Last update 12 days ago"

#### Scenario: No planninq
- GIVEN an instance where no linked item exists
- WHEN the Portfolios page renders
- THEN no Source filter and no "Planninq" chip MUST show
