## ADDED Requirements

### Requirement: Finances has a library of reports

Finances MUST have a tab Reports listing the reports in the groups Budgets and forecasts, Costs and hours, Earned value and progress, Lean and agile, Invoicing and income, and Compliance and audit, each with its name and note, and its owner, schedule and last run when set. Opening one MUST show its figures as tiles, bars of its main column for the top ten rows and a table of every row, worked out only from the projects the person may view budgets of. A report without rows MUST say "Nothing to show for this report yet."

#### Scenario: Forecast against budget
- GIVEN a controller who may view budgets of "Grid portal" (budget 100,000, forecast 112,000) and not of "Depot Nord"
- WHEN they open the report "Forecast against budget"
- THEN "Grid portal" MUST be a row with forecast share 112 % and "Depot Nord" MUST NOT be a row

#### Scenario: Tolerances from core phases
- GIVEN the open phase Build of "Server migration Kiel" with a budget of 200,000, a forecast of 230,000 and a cost tolerance of 10 %
- WHEN a controller opens "Tolerances, fixed budgets"
- THEN the row "Server migration Kiel, Build" MUST show a deviation of 15 % against a tolerance of 10 %

### Requirement: A report has an owner and a schedule set by finance managers

A report MUST have at most one owner and a schedule: not scheduled, every Monday, or on the 1st of the month. Only administrators and holders of the global permission "Manage finance reports" MUST be able to set them; anyone else MUST get 403, and an unknown report MUST answer 404.

#### Scenario: Schedule a report
- GIVEN a user with "Manage finance reports"
- WHEN they set the owner of "Invoices and receivables" to Maren and the schedule to Every Monday
- THEN the report MUST list "Maren · Every Monday" in the library

#### Scenario: A project budget editor
- GIVEN a user who may edit budgets in a project but holds no global permission
- WHEN they patch the schedule of a report
- THEN the answer MUST be 403 and the setting MUST NOT change

### Requirement: Due reports go to their owner by mail

Every day at 06:00 each report with an active owner and a schedule due that day MUST be mailed to its owner, in the owner's language, worked out as the owner so that it holds only what the owner may see, with its figures, its number of rows and a link to the whole report. A report MUST NOT go twice on one day. A report whose owner is not active MUST NOT go.

#### Scenario: Monday
- GIVEN "Invoices and receivables" with owner Maren, schedule Every Monday, last sent last Monday
- WHEN the round runs on Monday
- THEN Maren MUST get the mail "Report: Invoices and receivables" with its figures and the link to the report
- AND a second run that day MUST NOT send it again

#### Scenario: Not Monday
- GIVEN the same report
- WHEN the round runs on a Tuesday
- THEN no mail MUST go

#### Scenario: What the owner may see
- GIVEN owner Maren may view budgets of "Grid portal" only
- WHEN her scheduled "Forecast against budget" goes
- THEN its row count MUST count "Grid portal" only
