## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md) and of Finances (`portfolio-finances` design.md, which owns the page, its tabs, the rows and the forecast). This change adds one tab and three tables.

## Who may see and change what

- The tab shows the contracts and open commitments of projects the person may see (`Project.visible`) and may view budgets of (`view_budgets`, or administrator). A project without a budget line still shows when it has a contract or an open order.
- Adding a contract, an invoice or an order, marking an invoice paid and marking an order invoiced need `edit_budgets` in that project, or administrator. Every write loads its record through the person's visible projects first (`Project.visible.find`, then the contract or order of that project), then checks `edit_budgets`; a record outside them answers 404, a record without the right 403.
- Writes are POST; every action answers by redirecting to the tab with a flash: "<name> is saved." or "That could not be saved: check the amount and the fields."

## Sums (`Portfoliq::Billing`, pure)

- Invoiced = sum of a contract's invoices. Paid = sum of the invoices with a paid date. Overdue = sum of the unpaid invoices whose due date is before today.
- To invoice: fixed price = contract value less invoiced (never below 0); time and material = the contract's unbilled amount, worked out from logged time (below).
- Committed per project = sum of its open commitments (no invoiced date).

## Time and material from logged time (Ruben, 31 Dec 2026)

### Which time counts

A time entry of core (`TimeEntry`) counts for a time and material contract when all hold:

- it is logged on the contract's project, or on a project below it that has no contract of its own;
- `spent_on` is on or after the contract's start date (`starts_on`) and on or before today;
- it is not a running timer (core's `ongoing` entries);
- its activity is not one the contract lists as not billable (`unbillable_activity_ids`, core's time entry activities, empty by default);
- when the project uses week approval (`portfolio-hours`), its week is approved;
- it is not billed yet (below).

### The rate

Selling rates, not core's cost rates: core's hourly rates (`HourlyRate`, `DefaultHourlyRate`) are what work costs the supplier and stay untouched; a customer pays the contract's rates. `portfoliq_contract_rates` (`contract_id` FK cascade, `user_id` or `role_id` (exactly one), `rate` decimal(12,2) > 0, `valid_from` date, timestamps) holds the contract's rate card. For an entry:

1. the person's own rate on the contract valid on `spent_on` (the row with the latest `valid_from` not after it);
2. else the highest rate valid on `spent_on` among the roles the person holds in the entry's project (core's `Member` roles) on the contract's rate card;
3. else the contract's default rate (`default_rate` on the contract, nullable).

An entry without any rate is not counted and shows under "Hours without a rate" (nl: "Uren zonder tarief") with the person and the hours, so nothing is billed at zero by accident.

### Amount, rounding and currency

- Hours are core's `hours` as logged (a decimal; no rounding to quarter hours).
- Amount per entry = hours × rate, computed with `BigDecimal` and rounded half up to the cent per entry; the unbilled amount and an invoice's amount are sums of those rounded entry amounts, so an invoice line and the total always agree.
- One currency per contract: `currency` (ISO 4217, default the instance's costs currency, `Setting.plugin_costs["costs_currency"]`, else EUR). Rates are in that currency; nothing is converted. Amounts show with core's number format and the currency's symbol.

### What counts as billed

- "Invoice the hours" (nl: "Uren factureren") on a time and material contract, for who may edit the project's budgets: choose an end date (default today); the plugin makes one invoice with the amount of every unbilled counting entry up to that date and, in the same transaction, one row per entry in `portfoliq_billed_time_entries` (`invoice_id` FK cascade, `time_entry_id` unique, `hours`, `rate`, `amount` as billed, timestamps). The invoice gets a number and due date from the form, as any invoice.
- An entry is billed while it has a row there. Deleting an invoice (only while unpaid) frees its entries again. A paid invoice cannot be deleted.
- An entry changed after it was billed (hours, date, activity or person) keeps its billed row and amount; the tab shows it under "Changed after billing" (nl: "Gewijzigd na facturering") with the difference, for a credit or an extra line by hand. An entry deleted after billing stays on the invoice.
- Unbilled = the sum of the amounts of counting entries without a billed row, plus `opening_unbilled` until the first invoice of hours.

### From Gina's data

Gina's contracts carry a typed `unbilled` amount. It becomes `opening_unbilled`: what was unbilled before time was logged in OpenProject. The first "Invoice the hours" adds it as its own line and sets it to 0.

## Screen

- On a time and material row: the unbilled amount with the hours behind it, "Invoice the hours", the rate card (person, role, rate, valid from; changed by who may edit budgets), and the lists "Hours without a rate" and "Changed after billing" when not empty.
- Card "Customer billing", note "Paid by the customer: invoiced and still to invoice". Table: project (opens it), customer, contract ("Fixed price, 3 milestones" or "Time and material"), contract value, invoiced, to invoice, overdue, next invoice (free text). Empty: "No customer contracts yet." Form "Add contract": project (of the projects the person may bill), customer, kind, milestones, value, next invoice.
- Card "Open invoices": number, customer, due (attention colour when overdue), amount, "Paid". Empty: "Every invoice is paid." Form "Add invoice": contract (by project), number, issued, due, amount.
- Card "Commitments", note "Orders placed but not yet invoiced; they count in the forecast, not yet in spent": order, supplier, project, amount, expected invoice, "Invoiced". Empty: "No open orders." Form "Add order".
- Amounts in euro with core's number format; colours only from tokens.

## Storage

Core has no object for a customer contract, an invoice or a purchase order: budgets are planned costs and cost entries are actual costs, neither has a customer, a due date or a paid date. So the three tables stay, keyed by core's project id:

- `portfoliq_contracts`: project_id (FK, cascade), customer, kind (`fixed` or `time`), milestones, value, `opening_unbilled` (was `unbilled`), `currency`, `starts_on`, `default_rate`, `unbillable_activity_ids` (integer array), next_invoice, timestamps.
- `portfoliq_contract_rates` and `portfoliq_billed_time_entries` as described under "Time and material from logged time"; core has no selling rate and no link from a time entry to an invoice.
- `portfoliq_invoices`: contract_id (FK, cascade), number, issued_on, due_on, amount (> 0), paid_on, timestamps.
- `portfoliq_commitments`: project_id (FK, cascade), number, supplier, amount (> 0), expected, invoiced_on, timestamps.

Data migration: the rename story (#54) renames `planniq_contracts`, `planniq_invoices` and `planniq_commitments` with their rows; this change renames `unbilled` to `opening_unbilled` and adds the new columns and tables (reversible).

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/billing.rb`, `app/models/planniq/contract.rb`, `invoice.rb`, `commitment.rb`, `db/migrate/20261105130000_planniq_billing.rb`, the billing actions of `app/controllers/planniq/money_controller.rb` (`add_contract`, `add_invoice`, `invoice_paid`, `add_commitment`, `commitment_invoiced`, `may_bill?`), `lib/open_project/planniq/finance_dashboard_page.rb` (`billing`, `billed_projects`), `lib/open_project/planniq/money_pages.rb` (commitments in the forecast), `app/views/planniq/money/_billing.html.erb`, `Demo.seed_billing` in `demo.rb`.

To change against her code: records are found by a bare `find` before the right is checked (load through visible projects instead); the time-and-material "Time" label sits outside the `kinds` keys; there is no `nl.yml`.
