## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md) and of Finances (`portfolio-finances` owns the page, its rows, spent, forecast and the rights to see money). A report is a function of those rows; it stores nothing but its setting.

## The reports (`Portfoliq::FinanceReports`)

A report answers columns (key and format: euro, percent, hours, ratio, text), rows (name, sub line, values), the bar column, and figures (key, value, format). Each reads only the Finances rows of the person, the time entries of those projects, and the data named per report.

| Group | Reports |
|---|---|
| Budgets and forecasts | Costs per month by budget (last three months), Forecast against budget, Budget by funding type, Budget changes (work packages of type Change request with the cost line of their brief, by #id), Tolerances (fixed budgets: phase cost against budget and its cost tolerance) |
| Costs and hours | Cost per cost type, Hours and cost per person, Missing timesheets (people without hours in one of the last four weeks), Suppliers and contracts (open commitments) |
| Earned value and progress | Earned value per project (SPI, CPI), Progress against spend |
| Lean and agile | Lean budget per train, Team cost, Cost per feature, Epic spend against the lean business case, Capacity allocation |
| Invoicing and income | Invoiceable hours, Invoices and receivables, Margin per customer project, Cash flow next quarter |
| Compliance and audit | Bookings after period close (hours booked after the 5th of the next month), Cost rates per person, Year-end accruals |

Tolerances reads core phases and the phase extension `portfoliq_phase_details` of `portfolio-stages-and-logs` (budget per phase, forecast, cost tolerance), not Gina's `planniq_stages`. Budget changes shows core's #id, not a letter key. The income reports show "Nothing to show for this report yet." while there is no contract (`portfolio-billing-and-contracts`).

## Rights

- The tab and every report need `view_budgets` in at least one project; rows come only from projects the person may view budgets of, exactly as Finances.
- Setting the owner and schedule is instance-wide state, so it needs administrator rights or the global permission `manage_portfoliq_finance_reports` (declared once in the engine, held by no role until granted). Gina's rule ("edit budgets in any project") is not enough. The action is a PATCH, answers 403 without the right and 404 for an unknown report key.
- The owner select lists active, non-built-in users.

## The round (`Portfoliq::ReportRound`, `ReportRoundJob`)

- `due?(schedule, today, sent_on)`: weekly on Mondays, monthly on the 1st, never when it already went today.
- `run!`: for each setting with an owner and a schedule that is due: skip an owner who is not active; work the report out as the owner (`User.execute_as`); mail it; set last run and last sent. A report with nothing in it still goes, saying "0 rows in the report."
- The mail (in the owner's language): subject "Report: <name>", the figures as "label: value" lines, "<n> rows in the report.", and the link `<host>/finances?tab=reports&report=<key>`. Opening a report on the page also sets its last run.
- Cron `0 6 * * *`.

## Storage

Core has no place for a report's owner, schedule and last run, so one small table stays:

- `portfoliq_report_settings`: report (unique key), owner_id (FK users, nullify), schedule (`""`, `weekly`, `monthly`), last_run_at, last_sent_on.

Data migration: the rename story (#54) renames `planniq_report_settings` with its rows.

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/finance_reports.rb`, `report_round.rb`, `app/mailers/planniq/report_mailer.rb`, `app/views/planniq/report_mailer/report.html.erb` and `report.text.erb`, `app/workers/planniq/report_round_job.rb`, `app/models/planniq/report_setting.rb`, `db/migrate/20261107110000_planniq_report_settings.rb`, the `report_setting` action and the reports branch of `finances` in `app/controllers/planniq/money_controller.rb`, `app/views/planniq/money/_reports.html.erb`, the cron job in `engine.rb`, the report settings in `demo.rb`.

To change against her code: the owner and schedule are set with a project permission (needs the global one); Tolerances reads `planniq_stages`; Budget changes shows letter keys (`ItemKeys.of`); there is no `nl.yml`.
