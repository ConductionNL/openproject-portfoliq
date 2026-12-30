## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md) and of Finances (`portfolio-finances` design.md, which owns the page, its tabs, the rows and the forecast). This change adds one tab and three tables.

## Who may see and change what

- The tab shows the contracts and open commitments of projects the person may see (`Project.visible`) and may view budgets of (`view_budgets`, or administrator). A project without a budget line still shows when it has a contract or an open order.
- Adding a contract, an invoice or an order, marking an invoice paid and marking an order invoiced need `edit_budgets` in that project, or administrator. Every write loads its record through the person's visible projects first (`Project.visible.find`, then the contract or order of that project), then checks `edit_budgets`; a record outside them answers 404, a record without the right 403.
- Writes are POST; every action answers by redirecting to the tab with a flash: "<name> is saved." or "That could not be saved: check the amount and the fields."

## Sums (`Portfoliq::Billing`, pure)

- Invoiced = sum of a contract's invoices. Paid = sum of the invoices with a paid date. Overdue = sum of the unpaid invoices whose due date is before today.
- To invoice: fixed price = contract value less invoiced (never below 0); time and material = the contract's unbilled amount.
- Committed per project = sum of its open commitments (no invoiced date).

## Screen

- Card "Customer billing", note "Paid by the customer: invoiced and still to invoice". Table: project (opens it), customer, contract ("Fixed price, 3 milestones" or "Time and material"), contract value, invoiced, to invoice, overdue, next invoice (free text). Empty: "No customer contracts yet." Form "Add contract": project (of the projects the person may bill), customer, kind, milestones, value, next invoice.
- Card "Open invoices": number, customer, due (attention colour when overdue), amount, "Paid". Empty: "Every invoice is paid." Form "Add invoice": contract (by project), number, issued, due, amount.
- Card "Commitments", note "Orders placed but not yet invoiced; they count in the forecast, not yet in spent": order, supplier, project, amount, expected invoice, "Invoiced". Empty: "No open orders." Form "Add order".
- Amounts in euro with core's number format; colours only from tokens.

## Storage

Core has no object for a customer contract, an invoice or a purchase order: budgets are planned costs and cost entries are actual costs, neither has a customer, a due date or a paid date. So the three tables stay, keyed by core's project id:

- `portfoliq_contracts`: project_id (FK, cascade), customer, kind (`fixed` or `time`), milestones, value, unbilled, next_invoice, timestamps.
- `portfoliq_invoices`: contract_id (FK, cascade), number, issued_on, due_on, amount (> 0), paid_on, timestamps.
- `portfoliq_commitments`: project_id (FK, cascade), number, supplier, amount (> 0), expected, invoiced_on, timestamps.

Data migration: none beyond the rename story (#54), which renames `planniq_contracts`, `planniq_invoices` and `planniq_commitments` with their rows.

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/billing.rb`, `app/models/planniq/contract.rb`, `invoice.rb`, `commitment.rb`, `db/migrate/20261105130000_planniq_billing.rb`, the billing actions of `app/controllers/planniq/money_controller.rb` (`add_contract`, `add_invoice`, `invoice_paid`, `add_commitment`, `commitment_invoiced`, `may_bill?`), `lib/open_project/planniq/finance_dashboard_page.rb` (`billing`, `billed_projects`), `lib/open_project/planniq/money_pages.rb` (commitments in the forecast), `app/views/planniq/money/_billing.html.erb`, `Demo.seed_billing` in `demo.rb`.

To change against her code: records are found by a bare `find` before the right is checked (load through visible projects instead); the time-and-material "Time" label sits outside the `kinds` keys; there is no `nl.yml`.
