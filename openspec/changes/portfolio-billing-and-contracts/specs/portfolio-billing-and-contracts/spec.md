## ADDED Requirements

### Requirement: Finances has a Billing tab with contracts, invoices and commitments

Finances MUST have a tab "Billing and commitments" for people who may view budgets in at least one project. It MUST list the contract of every project the person may see and view budgets of, with customer, kind, contract value, invoiced, to invoice, overdue and next invoice; every unpaid invoice with number, customer, due date and amount; and every open commitment with order, supplier, project, amount and expected invoice. A project MUST show when it has a contract or an open order, with or without a budget line.

#### Scenario: A fixed price contract
- GIVEN the project "Grid portal" has a fixed price contract of 120,000 with the customer "Stadtwerke Kiel" and invoices of 40,000 (paid) and 30,000 (unpaid, due yesterday)
- WHEN a user who may view budgets of "Grid portal" opens the Billing tab
- THEN the contract row MUST read invoiced 70,000, to invoice 50,000 and overdue 30,000
- AND the 30,000 invoice MUST be in Open invoices with its due date in the attention colour

#### Scenario: Time and material
- GIVEN a time and material contract with an opening unbilled amount of 0 and unbilled counting time entries worth 8,400
- WHEN the tab renders
- THEN to invoice MUST read 8,400

#### Scenario: No budget right
- GIVEN a member of "Grid portal" without "View budgets"
- WHEN they open Finances
- THEN the contract of "Grid portal" MUST NOT show

### Requirement: Only who may edit a project's budgets changes its billing

Adding a contract, an invoice or an order, invoicing the hours, changing a contract's rates, marking an invoice paid and marking an order invoiced MUST need "Edit budgets" in that project or administrator rights, MUST load the record through the projects the person may see, and MUST be a POST. A record of a project the person cannot see MUST answer 404, one they may see without the right 403.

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

### Requirement: Time and material is billed from logged time

The unbilled amount of a time and material contract MUST be the sum, over the counting time entries not yet billed, of hours times the contract's rate for the person on that date, else the highest rate of their roles in the project, else the contract's default rate, each entry rounded half up to the cent in the contract's currency. Counting entries MUST be the entries on the contract's project and the projects below it without a contract of their own, from the contract's start up to today, not running, not of an activity the contract excludes, and of an approved week where week approval is used. An entry without a rate MUST NOT count and MUST be listed as hours without a rate. "Invoice the hours" MUST make one invoice of the unbilled counting entries up to a date and mark each as billed with its amount, and an entry MUST count as billed while it is on an invoice.

#### Scenario: Person and role rates
- GIVEN a time and material contract on "Grid portal" in EUR with the role rate Developer 95.00 and the person rate for Anke 110.00
- AND Anke, a Developer, logged 7.5 hours and Jan, a Developer, logged 3.25 hours this week
- WHEN the tab renders
- THEN unbilled MUST read 825.00 + 308.75 = 1,133.75

#### Scenario: Rounding per entry
- GIVEN a rate of 97.50 and two entries of 0.33 hours
- WHEN the unbilled amount is worked out
- THEN each entry MUST count 32.18 and the sum MUST be 64.36

#### Scenario: No rate
- GIVEN Kees logged 4 hours on "Grid portal" and the contract has no rate for him, his roles or a default
- WHEN the tab renders
- THEN his 4 hours MUST NOT count AND MUST show under "Hours without a rate"

#### Scenario: Invoice the hours
- GIVEN unbilled entries worth 1,133.75 up to 31 December
- WHEN a user with "Edit budgets" presses "Invoice the hours" with end date 31 December, number "2026-050" and a due date
- THEN an invoice "2026-050" of 1,133.75 MUST exist AND unbilled MUST read 0.00 AND those entries MUST count as billed

#### Scenario: Changed after billing
- GIVEN Anke's billed entry of 7.5 hours at 110.00
- WHEN she changes it to 8 hours
- THEN the invoice MUST keep 825.00 AND the entry MUST show under "Changed after billing" with a difference of 55.00

#### Scenario: Excluded activity
- GIVEN the contract excludes the activity "Internal meeting" AND Jan logged 2 hours of it
- WHEN the tab renders
- THEN those 2 hours MUST NOT count

### Requirement: Open commitments count in the forecast

An open commitment (no invoiced date) MUST add its amount to its project's forecast on Finances and MUST NOT count in spent. Marking it invoiced MUST take it out of the forecast and the Commitments list.

#### Scenario: An order placed
- GIVEN "Grid portal" has spent 60,000 with a forecast of 100,000 and an open order of 12,000 from "Racks Nord"
- WHEN Finances renders
- THEN its forecast MUST read 112,000 and its spent 60,000
