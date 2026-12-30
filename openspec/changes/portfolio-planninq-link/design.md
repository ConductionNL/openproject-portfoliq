## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). The Nextcloud side, its schemas and its screens are in ConductionNL/planninq, change `openproject-portfoliq-link`. Both changes describe the same contract; this design is the home of the API definition, and planninq's design links to it.

## Who owns what

| Object | Owner (source of truth) | The other side keeps |
|---|---|---|
| Portfolio, programme, train, project hierarchy | OpenProject (core workspaces, `portfolio-hierarchy` levels) | planninq: a reference (`openproject.projectId`, name, `syncedAt`) on its `projectPortfolio` |
| Goal, key result, check-in | OpenProject (`portfolio-goals`: work packages of types Goal and Key result, `portfoliq_check_ins`) | planninq: goal references on its `project` (`id`, subject, progress, status, `syncedAt`) |
| Planninq project, its tasks, phases, finance lines, risks, status reports | planninq (OpenRegister) | OpenProject: one summary row per linked project in `portfoliq_linked_items` |
| Who is a portfolio manager in planninq | planninq (`projectPortfolio.managers`) | nothing |
| Who may see an OpenProject portfolio | OpenProject (membership, roles) | nothing |

Goals belong to OpenProject because planninq has no goal object, and because a goal's progress is worked out from key results that OpenProject work moves; a second goal store in planninq would need two-way sync of measures. Planninq projects name goals; they do not hold them.

## Sync direction

- All traffic goes from Nextcloud to OpenProject over API v3 with the OAuth token of integration_openproject for one person. The plugin never calls Nextcloud (same rule as the shared bar).
- **Read** (planninq pulls): goals and portfolios, on opening the link dialog and once an hour for the copies planninq keeps.
- **Write** (planninq pushes): the summary of a linked project, when the project, its newest status report or its finance lines change, debounced to one call per project per five minutes, and once a day as a full refresh.
- The background runs on planninq's side use the token of the person who made the link (`linkedBy`). When that token is gone or refused (401), planninq marks the link "Reconnect needed" and stops; there is no admin token and no technical user.

## API (OpenProject side)

All endpoints sit in API v3 (Grape, `lib/api/v3/portfoliq/`), accept any authentication API v3 accepts, act as `User.current`, answer `application/hal+json`, and use API v3's error format. Without a valid Enterprise token or with the portfolio area off they answer 404. A missing permission answers 403, an unknown or invisible id 404 (never 403, so ids do not leak).

### `GET /api/v3/portfoliq/goals`

- Filters (API v3 filter syntax): `portfolio` (core project id), `status` (`on_track`, `at_risk`, `off_track`, `planned`), `updatedAt` (`>=` a time, for incremental reads).
- Lists work packages of type Goal from `WorkPackage.visible(User.current)`; requires `view_work_packages` in the goal's project (checked through the visible scope).
- Element: `{"_type": "PortfoliqGoal", "id": 58, "subject": "...", "progress": 62, "status": "at_risk", "startDate": "2026-01-01", "dueDate": "2027-12-31", "owner": {"name": "..."}, "portfolio": {"id": 1, "name": "Digital services"}, "keyResults": [{"id": 59, "subject": "...", "start": 0, "target": 2000, "current": 1240, "unit": "users", "progress": 62}], "latestCheckIn": {"date": "2026-12-20", "status": "at_risk", "note": "..."}, "updatedAt": "...", "_links": {"self": {"href": "/api/v3/work_packages/58"}, "html": {"href": "/work_packages/58"}}}`.
- Progress and status come from `Portfoliq::GoalProgress` and the latest check-in, the same as the Goals page; the endpoint does not compute anything of its own.

### `GET /api/v3/portfoliq/linked_items`

- Filter `portfolio` (core project id) or `source` and `externalId`. Lists rows whose portfolio or programme the user may see (`Project.visible`). Money fields only with `view_budgets` in that project, else omitted.

### `PUT /api/v3/portfoliq/linked_items/{source}/{externalId}`

- `source` is `planninq` (the only value in this change; the column exists so another Nextcloud app can follow); `externalId` is the planninq project uuid.
- Body: `{"portfolio": 1, "name": "Omgevingsvisie", "status": "on_track|at_risk|off_track|not_set", "progress": 40, "budget": 120000.0, "spent": 48000.0, "currency": "EUR", "owner": "Anke Petersen", "startDate": "...", "finishDate": "...", "goals": [58, 61], "url": "https://cloud.example.org/apps/planninq/#/projects/<uuid>", "changedAt": "..."}`.
- Requires `manage_linked_items` in the target portfolio or programme (`authorize_in_project`). The target must be a workspace of core's type portfolio or program, else 422 "Only a portfolio or a programme can hold a planninq project.".
- Creates or replaces the row (idempotent). `goals` keeps only ids of Goal work packages the caller can see; others are dropped silently and listed in the answer's `droppedGoals`. `url` must be `https`, else 422.
- A `changedAt` older than the stored one is ignored (answer 200 with the stored row), so a late retry cannot overwrite a newer summary.
- Moving a project to another portfolio is a PUT with the new `portfolio`; the caller needs the permission in both the old and the new one.

### `DELETE /api/v3/portfoliq/linked_items/{source}/{externalId}`

- Requires `manage_linked_items` in the row's portfolio. Answers 204; an unknown row 404.

### Throttling

PUT and DELETE are throttled per user (60 a minute) with a `Rack::Attack` rule the plugin registers (ADR-146 Decision 7).

## Data

`portfoliq_linked_items`: `id`, `project_id` (the portfolio or programme, FK cascade), `source` (string), `external_id` (string, unique with `source`), `name`, `status`, `progress` (integer 0 to 100), `budget`, `spent` (decimal, nullable), `currency`, `owner_name`, `start_date`, `finish_date`, `goal_ids` (integer array), `url`, `changed_at`, `pushed_by_id` (user), timestamps. When the portfolio is deleted the rows go with it; planninq learns it from the 404 on its next push.

## Views

- **Portfolios page** (core's page as extended by `portfolio-hierarchy`): a linked item is a row under its portfolio or programme, after the OpenProject children, with a "Planninq" chip instead of a level, the ID column showing "-", the name linking to `url` in the same tab, status, budget bar (with `view_budgets`) and owner. Filter "Source" (OpenProject, Planninq) appears once any linked item exists.
- **Portfolio overview frame**: the items tile counts linked items; the need-attention tile counts linked items at risk or off track.
- **Goals**: "Moved by" adds a chip per linked item that names the goal, with the "Planninq" mark, linking to `url`.
- **Stale**: an item with `updated_at` more than 7 days ago shows "Last update 12 days ago" (nl: "Laatst bijgewerkt 12 dagen geleden") in the attention colour. Nothing deletes a stale row automatically.
- Copy (en / nl): "Planninq", "Linked from Nextcloud" / "Gekoppeld vanuit Nextcloud", the 422 messages above with their Dutch forms in `nl.yml`.

## Fails soft

- No planninq or no link made: no rows, no Source filter, no chip. Nothing in the plugin depends on Nextcloud being reachable.
- Planninq goes away: rows stay and turn stale; an administrator removes them with the Rake task `portfoliq:linked_items:prune[source,days]`.
- The plugin's API absent or 404 (older plugin, area off, no token): planninq hides the OpenProject section (its own change).

## Not in this change

- Writing goals or key result measures from planninq (a key result moved by a planninq measure). A later change can add `PATCH` on a key result's Current value once the measure exists on the planninq side.
- Showing OpenProject work packages inside planninq.
- Matching people between the systems: the owner is a display name.
