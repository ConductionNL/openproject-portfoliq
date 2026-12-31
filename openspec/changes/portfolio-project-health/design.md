## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). The widget is one of the project overview widgets; where widgets are placed, sized and saved is the widgets change of this round, and the overview frames are `portfolio-ways-of-working`. Status is core's project status; money is `portfolio-finances`; risks and their rating are `portfolio-stages-and-logs`.

## The score (`Portfoliq::ProjectHealth.score`, pure)

Facts of the project and its active subprojects, from what the person may see: status, open work packages, overdue open work packages, budget, forecast, missed milestones (open milestones due before today), high risks (open work packages of the setup's Risk type with a Rating of 6 or more, that is High and at least Medium).

| Factor | Penalty |
|---|---|
| Status | on track 0, finished 0, not started 5, requested 5, at risk 22, off track 40, discontinued 50, none 10 |
| Overdue work | share overdue × 60, at most 25 |
| Over budget | (forecast − budget) / budget × 100, 0 to 20; left out without `view_budgets` in the project |
| Missed milestones | 6 each, at most 15 |
| High risks | 5 each, at most 15; left out without the Rating field |

Score = 100 less the penalties, 0 to 100. State: 80 and up Thriving, 62 Healthy, 44 Thirsty, 26 Wilting, below Withered. The factors that cost anything are listed largest first, at most four.

Gina's code counted a risk high at probability × impact ≥ 15 on a 1 to 5 scale and read her own risk fields; our Logs rate risks 1 to 3 in core's calculated field, so the threshold is 6 on that field.

## Widget

- An SVG plant with `role="img"` and the label "Project health: <state>, <score> of 100"; state, score, note and factors as text beside it. Colours from tokens per state; the sway stops under `prefers-reduced-motion`.
- Notes: Thriving "Everything is on course: on track, in time and within budget.", Healthy "Doing well, with a thing or two to watch.", Thirsty "Needs attention before it gets worse.", Wilting "Several things are going wrong at once.", Withered "In trouble: act now."
- Default first widget on the overview of every kind of project.
- Ruben, 31 Dec 2026: Gina's plant stays as the picture, always with the state as visible text beside it and still under reduced motion; the text, not the picture, carries the meaning.

## Plugin check (`Portfoliq::Health`, `rake portfoliq:health`)

- Lines: "openproject-portfoliq <version>", "OpenProject <version>" with ", not a tested release" when the running version is not in the tested list (`Compatible::TESTED`, which follows `.github/openproject-image` per ADR-146), or "not running"; "openproject-thematiq <version>" or "not installed".
- Reads no database. A Rake task, where printing is the interface (ADR-146 Decision 8). No route, no page.

## Storage

Nothing is stored.

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/project_health.rb`, `app/views/planniq/overviews/_health.html.erb`, the `project_health` entry of `lib/open_project/planniq/project_widgets.rb`, `lib/open_project/planniq/health.rb`, `lib/open_project/planniq/compatible.rb`, the `health` task in `lib/tasks/planniq.rake`.

To change against her code: the money factor is counted for people who may not see budgets; high risks read her own probability and impact on a 1 to 5 scale; `Compatible::TESTED` says 17.9.1 while CI runs 17.9.12.
