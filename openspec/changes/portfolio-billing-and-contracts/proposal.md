## Why

A supplier or a shared service that bills its work needs to know, per project, what the customer pays, what is invoiced, what is paid, what is overdue and what is still to invoice, and which orders it placed itself that will cost money before they are invoiced. OpenProject has budgets, costs and time entries, but nothing about the customer side or about orders placed. Gina built this as the Billing tab of Finances (her board OpFinances, Billing), with contracts, invoices and commitments. Ruben decided on 30 Dec 2026 to plan her further modules now; this change specifies her billing as built, amended to our rules.

## What Changes

- **Billing and commitments** (nl: "Facturatie en verplichtingen"), a tab of Finances (`portfolio-finances`), for people who may see budgets of at least one project.
- **Customer billing**: one contract per customer project: customer, kind (fixed price in milestones, or time and material), contract value, invoiced, to invoice, overdue and the next invoice. "Add contract" for who may edit that project's budgets.
- **Time and material from logged time** (Ruben, 31 Dec 2026): the unbilled amount of a time and material contract is worked out from core's time entries: hours × the contract's selling rate for the person or their role, per entry rounded to the cent, in the contract's currency. "Invoice the hours" makes an invoice of the unbilled entries up to a date and marks them billed; nobody types an unbilled amount.
- **Open invoices**: every unpaid invoice with number, customer, due date (overdue in the attention colour) and amount; "Paid" marks it paid today; "Add invoice" adds one to a contract.
- **Commitments**: orders placed and not yet invoiced: order number, supplier, project, amount, expected invoice; "Invoiced" closes one; "Add order". Open commitments count in the project's forecast on Finances, not yet in spent.
- The income reports of Finances (Invoices and receivables, Margin per customer project, Invoiceable hours, Cash flow next quarter, Year-end accruals) and Suppliers and contracts read this data; they are specified in `portfolio-report-mails`.

## Not in this change

- A link to a finance or invoicing system (sending invoices, reading payments): later, after Ruben's go.
- Contracts on more than one project, or more than one contract per project.

## Enterprise features needed

None.

## Impact

- Tables `portfoliq_contracts`, `portfoliq_invoices`, `portfoliq_commitments`, `portfoliq_contract_rates`, `portfoliq_billed_time_entries` (core has no place for a customer contract, an invoice or a purchase order); renamed from Gina's `planniq_*` tables by the rename story.
- `Portfoliq::Billing` (pure sums), routes under `/finances/contracts`, `/finances/invoices`, `/finances/commitments`; the Billing tab partial; locale keys `portfoliq.money.billing.*` in English and Dutch.
- `portfolio-finances`: the forecast of a project adds its open commitments.
