## ADDED Requirements

### Requirement: Finances has a Billing tab with contracts, invoices and commitments

Finances MUST have a tab "Billing and commitments" for people who may view budgets in at least one project. It MUST list the contract of every project the person may see and view budgets of, with customer, kind, contract value, invoiced, to invoice, overdue and next invoice; every unpaid invoice with number, customer, due date and amount; and every open commitment with order, supplier, project, amount and expected invoice. A project MUST show when it has a contract or an open order, with or without a budget line.

#### Scenario: A fixed price contract
- GIVEN the project "Grid portal" has a fixed price contract of 120,000 with the customer "Stadtwerke Kiel" and invoices of 40,000 (paid) and 30,000 (unpaid, due yesterday)
- WHEN a user who may view budgets of "Grid portal" opens the Billing tab
- THEN the contract row MUST read invoiced 70,000, to invoice 50,000 and overdue 30,000
- AND the 30,000 invoice MUST be in Open invoices with its due date in the attention colour

#### Scenario: Time and material
- GIVEN a time and material contract with an unbilled amount of 8,400
- WHEN the tab renders
- THEN to invoice MUST read 8,400

#### Scenario: No budget right
- GIVEN a member of "Grid portal" without "View budgets"
- WHEN they open Finances
- THEN the contract of "Grid portal" MUST NOT show

### Requirement: Only who may edit a project's budgets changes its billing

Adding a contract, an invoice or an order, marking an invoice paid and marking an order invoiced MUST need "Edit budgets" in that project or administrator rights, MUST load the record through the projects the person may see, and MUST be a POST. A record of a project the person cannot see MUST answer 404, one they may see without the right 403.

#### Scenario: Mark an invoice paid
- GIVEN the unpaid invoice "2026-041" of "Grid portal" and a user with "Edit budgets" there
- WHEN they press Paid
- THEN the invoice MUST carry today as paid date and leave Open invoices
- AND the tab MUST say "2026-041 is saved."

#### Scenario: Without the right
- GIVEN a user who may view but not edit the budgets of "Grid portal"
- WHEN they post an invoice to its contract
- THEN the answer MUST be 403 and no invoice MUST be added

#### Scenario: A project the person cannot see
- GIVEN a user who is not a member of "Grid portal"
- WHEN they post "Paid" for one of its invoices
- THEN the answer MUST be 404

### Requirement: Open commitments count in the forecast

An open commitment (no invoiced date) MUST add its amount to its project's forecast on Finances and MUST NOT count in spent. Marking it invoiced MUST take it out of the forecast and the Commitments list.

#### Scenario: An order placed
- GIVEN "Grid portal" has spent 60,000 with a forecast of 100,000 and an open order of 12,000 from "Racks Nord"
- WHEN Finances renders
- THEN its forecast MUST read 112,000 and its spent 60,000
