## Why

A portfolio manager glancing at a project's overview wants one sign of how it is doing, and what weighs on it, before reading the figures. Gina built a Project health widget (her board OpProjectOverview): a plant that stands tall when the project does well and wilts when it does not, with a score from 0 to 100 and the factors that lower it. She also built `rake planniq:health`, which tells an administrator which plugin, OpenProject and thematiq versions run. The two share a name and nothing else. Ruben decided on 30 Dec 2026 to plan her further modules now; this change specifies both as built, amended to our rules.

## What Changes

- **Project health** (nl: "Projectgezondheid"), a widget on the overview of every project, train, team and portfolio, first by default: a plant in five states (Thriving, Healthy, Thirsty, Wilting, Withered), the score out of 100, a note per state and up to four factors with what each takes off.
- **The score**: 100 less penalties for the project status, the share of open work packages that are overdue, the forecast over budget, missed milestones and open high risks, over the project and its active subprojects, from what the person may see.
- **Without the right to see budgets** the money factor is left out and the widget says "Budget not counted".
- **`rake portfoliq:health`** (administrators on the server): the plugin version, the running OpenProject version and whether it is a tested release, and the openproject-thematiq version or "not installed". It reads no database and is never offered over HTTP.

## Enterprise features needed

None. High risks use the Rating field of `portfolio-stages-and-logs` (`calculated_values`); without it the risk factor is left out.

## Impact

- `Portfoliq::ProjectHealth` (pure score and states; facts from core), the health widget partial and its styles (tokens only, with a still state for `prefers-reduced-motion`), `Portfoliq::Health` and the Rake task. No tables.
