## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). `portfolio-roadmaps` links the Gantt tab of Roadmaps to core's `/projects/<id>/gantt`. Core's Gantt is an Angular page; the plugin adds to it only through a view hook and its own script, never by changing core's components.

## The calculation (`Portfoliq::CriticalPath`, pure)

- Input: items (id, start, finish; days = finish − start + 1, calendar days) and links ([before, after] by id).
- Last = the latest finish of all items. For an item, latest finish = min over its followers of (their latest finish − their days), or Last when it has none. A cycle in the links stops at Last for the repeated item, so a cycle never loops.
- Critical = latest finish ≤ the item's own finish. Returned earliest first (start, finish, id).
- `for_project(project, user)`: the work packages of the project visible to the user with a due date; leave out those that have children; start = start date or due date; links = core's follows relations between them (`from` follows `to`, so `to` comes before `from`). Answers `{ ids:, count:, finish: }` with finish as ISO date.

Calendar days, as Gina built it; core's working days and non-working days are not used (named in the line under the toggle: "Counted in calendar days.").

## Endpoint and rights

- `GET /projects/:project_id/critical_path`, JSON. The project is found with `Project.visible`; without `view_work_packages` in it the answer is 403, a project the person cannot see 404. Only work packages from `WorkPackage.visible(user)` count, so a hidden work package never shows by id.
- Read only; no state changes.

## On the Gantt

- A view hook adds, on core's Gantt of a project (`/projects/<id>/gantt`), the meta tag `critical-path` with the endpoint and a toggle "Critical path". Switched on, the script fetches the endpoint, marks the rows and bars of the ids it gets (`data-work-package-id`), and shows the line "<n> work packages on the critical path, ending <date>" or "No critical path: no work packages with dates and follows relations yet."
- Marking uses the token for danger, never a fixed colour; the toggle is a button with `aria-pressed` and a keyboard path.
- With the plugin's core guard tripped for the Gantt page the hook adds nothing and core's Gantt is as before.

## Storage

Nothing is stored.

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/critical_path.rb`, the `critical_path` action of `app/controllers/planniq/roadmaps_controller.rb` and its route in `config/routes.rb`, the `critical-path` meta tag in `lib/open_project/planniq/widget_size_hooks.rb`, `seed_critical_path` in `demo.rb`. Her Gantt script that read the tag lived in her own thematiq; it is not in this repository, so the toggle and its script are new work.
