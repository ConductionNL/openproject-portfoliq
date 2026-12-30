## Why

A finance controller or a portfolio manager wants the same figures every Monday or every first of the month without opening Finances, and the organisation wants each standard report to have someone who answers for it. Gina built a library of 23 saved reports on Finances (her board OpFinances, Reports), each with an owner and a schedule, and a daily round that mails a due report to its owner with its figures and a link. `portfolio-finances` specifies the budgets, Finances and the lean budget but not this library. Ruben decided on 30 Dec 2026 to plan her further modules now; this change specifies the reports and their mails as built, amended to our rules.

## What Changes

- **Reports** (nl: "Rapportages"), a tab of Finances: the reports in six groups (Budgets and forecasts, Costs and hours, Earned value and progress, Lean and agile, Invoicing and income, Compliance and audit), each with its name, a note, and its owner, schedule and last run when set.
- **One report**: tiles with its figures, bars of its main column for the top ten rows, and a table of every row, for the projects the person may view budgets of. "All reports" goes back.
- **Owner and schedule** (nl: "Eigenaar", "Planning"): Not scheduled, Every Monday, On the 1st of the month; set by administrators and holders of the global permission "Manage finance reports".
- **The round**: every day at 06:00 each report that is due goes by mail to its owner, worked out as that owner (so it holds only what the owner may see), with its figures, the number of rows and a link to the whole report. A report goes at most once a day.

## Enterprise features needed

None. The Lean and agile reports read the lean budget of `portfolio-finances`, which needs `portfolio_management`; without it they show "Nothing to show for this report yet."

## Impact

- Table `portfoliq_report_settings`; `Portfoliq::FinanceReports` (the 23 reports), `Portfoliq::ReportRound` (due, run), `Portfoliq::ReportMailer` (HTML and text), `Portfoliq::ReportRoundJob` (cron 06:00); a new global permission `manage_portfoliq_finance_reports`.
- Reads data of `portfolio-finances`, `portfolio-billing-and-contracts` (income reports, suppliers), `portfolio-stages-and-logs` (tolerances, earned value) and `portfolio-hours`.
