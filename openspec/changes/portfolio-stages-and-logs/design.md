## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Stages are core's `Project::Phase` records of the phase definitions the setup made; the plugin reads them and never writes them (core's life cycle settings and gates do).

## Money per phase

- A phase's budget is the core `Budget` of the project whose subject equals the phase's name (case-insensitive); the overview's "Add a budget per phase" links to core's new budget form with the subject filled. A phase without one counts 0 and is marked "No budget".
- A phase's progress is the closed share of the work packages whose start date falls in the phase (estimated hours as weight when every one has an estimate, else by count).

## Earned value (`Portfoliq::EarnedValue`, pure)

- BAC = sum of phase budgets. PV = for each phase, budget × share of its duration gone by today. EV = sum of budget × progress. AC = actual costs of the project from core's costs module up to today. SV = EV − PV, CV = EV − AC, SPI = EV / PV, CPI = EV / AC ("n/a" when the divisor is 0), EAC = BAC / CPI.
- Shown only to users with `view_budgets`. SPI or CPI below 0.95 in the attention colour, below 0.85 in the danger colour.

## Frames

- **stages** (waterfall, prince2): a phase strip (done, current, coming) with "Next gate: <name> on <date>", tiles (current phase, budget and forecast at completion, SPI, CPI, open logs count), the earned value table, tolerances of the current phase: time (forecast end = phase start + elapsed / progress; out when past its finish + Time tolerance days) and cost (phase AC against its budget × (1 + Cost tolerance %)). A tolerance forecast out shows "Forecast out" and "An exception report goes to the project board." (nl: "Er gaat een afwijkingsrapport naar de stuurgroep."). The project board card lists members by the role names Executive, Senior user, Senior supplier, Project manager, Project assurance. "Edit stages" opens core's life cycle settings of the project, for users who may edit them.
- **agifall**: the phase strip; the current phase's sprints (backlogs sprints with a start date inside the phase); tiles phase time (days left), phase cost (AC in the phase period against its budget), current sprint, velocity (average done points of the last three closed sprints); a burndown of the phase: points left of the work packages in the phase's sprints per day, the ideal line to the phase finish, and the forecast date = today + points left / velocity per day (calendar days; velocity per day is the average of the last three closed sprints divided by their length in days), against the phase finish and its time tolerance.
- **programme** (core's workspace type program): its child projects: ID, name, way of working, current phase, SPI, CPI (with `view_budgets`), budget, finish (last phase finish). No sprints.

## Logs

- Project menu item "Logs" (PRINCE2 projects: "Registers"), last in the group Collaborate, for projects whose way of working is Waterfall, PRINCE2, PM², PM²-Agile, Agifall, and for programs and portfolios; never for trains and teams.
- Tabs Risks, Issues, Decisions, Changes: work packages of the matching type in the project and its subprojects. Risks: #id, subject, owner, likelihood and impact in words (Low, Medium, High), rating (core's calculated field), ROAM, response (first line of the description), review date (due date). Issues: owner, priority, status, due. Decisions and Changes: owner, status, decide by; one that waits links to Decisions (`portfolio-intake-and-decisions`).
- Heat map: 3 by 3 of likelihood against impact, the #ids of open risks in each cell, coloured from the token set's status colours by rating.
- "New risk" (and the others) opens core's new work package form with the type set.
