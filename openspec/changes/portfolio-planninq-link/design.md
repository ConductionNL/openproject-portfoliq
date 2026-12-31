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

Goals belong to OpenProject because planninq has no goal object, and because a goal's progress is worked out from key results that OpenProject work moves. Planninq projects name goals; they do not hold them.

**The one shared value** (Ruben, 31 Dec 2026): the Current value of a key result. Its structure (subject, parent goal, Start value, Target value, Unit, status) stays OpenProject's; only Current value can be written from planninq, and only for a key result of a goal that a linked planninq project names.

## Sync direction

- All traffic goes from Nextcloud to OpenProject over API v3 with the OAuth token of integration_openproject for one person. The plugin never calls Nextcloud (same rule as the shared bar).
- **Read** (planninq pulls): goals and portfolios, on opening the link dialog and once an hour for the copies planninq keeps.
- **Write** (planninq pushes): a key result's Current value, at once, when a planninq project manager updates it (with that person's token); and the summary of a linked project, when the project, its newest status report or its finance lines change, debounced to one call per project per five minutes, and once a day as a full refresh.
- The background runs on planninq's side use the token of the person who made the link (`linkedBy`). When that token is gone or refused (401), planninq marks the link "Reconnect needed" and stops; there is no admin token and no technical user.

## API (OpenProject side)

All endpoints sit in API v3 (Grape, `lib/api/v3/portfoliq/`), accept any authentication API v3 accepts, act as `User.current`, answer `application/hal+json`, and use API v3's error format. Without a valid Enterprise token or with the portfolio area off they answer 404. A missing permission answers 403, an unknown or invisible id 404 (never 403, so ids do not leak).

### `GET /api/v3/portfoliq/goals`

- Filters (API v3 filter syntax): `portfolio` (core project id), `status` (`on_track`, `at_risk`, `off_track`, `planned`), `updatedAt` (`>=` a time, for incremental reads).
- Lists work packages of type Goal from `WorkPackage.visible(User.current)`; requires `view_work_packages` in the goal's project (checked through the visible scope).
- Element: `{"_type": "PortfoliqGoal", "id": 58, "subject": "...", "progress": 62, "status": "at_risk", "startDate": "2026-01-01", "dueDate": "2027-12-31", "owner": {"name": "..."}, "portfolio": {"id": 1, "name": "Digital services"}, "keyResults": [{"id": 59, "subject": "...", "start": 0, "target": 2000, "current": 1240, "unit": "users", "progress": 62, "currentMeasuredAt": "2026-12-20T14:02:11Z", "currentSource": "openproject", "writable": true}], "latestCheckIn": {"date": "2026-12-20", "status": "at_risk", "note": "..."}, "updatedAt": "...", "_links": {"self": {"href": "/api/v3/work_packages/58"}, "html": {"href": "/work_packages/58"}}}`.
- `writable` on a key result is true when the user may edit work packages in its project; `currentMeasuredAt` and `currentSource` come from `portfoliq_key_result_measures` (null before the first measurement).
- Progress and status come from `Portfoliq::GoalProgress` and the latest check-in, the same as the Goals page; the endpoint does not compute anything of its own.

### `PATCH /api/v3/portfoliq/key_results/{id}`

- Body: `{"current": 1310, "measuredAt": "2026-12-31T09:30:00Z", "basedOn": "2026-12-20T14:02:11Z", "source": "planninq", "externalId": "<planninq project uuid>", "note": "Counted from the roll-out list"}`. `current` is a number; `note` is optional, at most 500 characters; any other attribute (start, target, unit, subject, status) answers 422 "Only the current value of a key result can be changed from Nextcloud.".
- The key result is found in `WorkPackage.visible(User.current)` among work packages of the setup's Key result type; otherwise 404. The linked item `(source, externalId)` must exist and name the key result's goal in its `goals`; otherwise 422 "This planninq project does not name the goal of this key result.". The write itself goes through `WorkPackages::UpdateService` as `User.current`, so core's `edit_work_packages` and workflow decide; a refusal answers 403.
- `measuredAt` is when the value was measured or entered in planninq (not when the request was sent); one more than five minutes in the future answers 422. `basedOn` is the `currentMeasuredAt` planninq last read for this key result.

### Conflict rule: the newest measurement wins, a stale base is refused

Each key result keeps when its Current value was last measured (`currentMeasuredAt`): the `measuredAt` of the last accepted planninq write, or the time of the journal in which someone changed Current value in OpenProject. On a PATCH:

1. `measuredAt` older than or equal to the stored `currentMeasuredAt`: nothing changes; the answer is 409 with the stored value, `currentMeasuredAt` and who set it. A late retry or an old measurement never overwrites a newer one.
2. `basedOn` older than the stored `currentMeasuredAt` (someone changed the value after planninq last read it): nothing changes; 409 as above. Planninq shows the newer value and lets the person decide again; a lost update is visible, never silent.
3. Otherwise the value is written, `currentMeasuredAt` becomes `measuredAt`, and the answer is 200 with the key result as `GET goals` shows it.

This is last write wins per key result, ordered by the moment of measurement rather than arrival, with optimistic concurrency on top. Both sides keep an audit entry:

- OpenProject: the update is a core journal on the key result with the note "Current value 1,240 → 1,310, from planninq project Omgevingsvisie: <note>" (nl: "Huidige waarde 1.240 → 1.310, vanuit planninq-project Omgevingsvisie: <notitie>"), so core's activity and the goal's history show who, when and from where.
- Planninq: its own audit trail (change `openproject-portfoliq-link` in planninq).

`currentMeasuredAt` is a plugin column, not a core field: `portfoliq_key_result_measures` (`work_package_id` unique FK cascade, `measured_at`, `source` (`openproject` or `planninq`), `external_id`, `user_id`, timestamps). A change of Current value in OpenProject's own form or API updates the row through the plugin's subscription to core's work package journal event, with `measured_at` the journal's time.

### Bound key results: a planninq figure moves a key result (Ruben, 31 Dec 2026)

A key result can be **bound** to a figure of one linked planninq project, so planninq's push job keeps its Current value up to date without anyone typing it.

**Figures** (the only values a binding can name; planninq computes them, OpenProject stores the number as is):

| Figure | Value | Unit hint |
|---|---|---|
| `tasksDonePercent` | share of the project's tasks that are done, 0 to 100, whole percent | % |
| `tasksDoneCount` | number of done tasks | tasks |
| `phasesDoneCount` | number of closed phases | phases |
| `spent` | sum of spent on the project's finance lines, in the project's currency | money |

`spent` can only be bound by someone who reads the project's finance lines in planninq (planninq's D4); OpenProject shows the key result's value as any other, so the binder decides that the amount may be seen by whoever sees the key result, and planninq says so in the bind dialog. No conversion between units: the binder picks a figure that fits the key result's Start, Target and Unit; planninq shows the key result's unit beside the figure.

**Who binds: a project owner or manager in planninq** who may edit the key result in OpenProject (`writable`). Reasons: the figure lives in planninq and every call goes from Nextcloud to OpenProject with the binder's own token (the plugin never calls Nextcloud), so the binder is also whose token the pushes use; OpenProject would otherwise need to know planninq's figures and projects. In OpenProject anyone who may edit the key result sees the binding and can **unbind** it; nobody binds from OpenProject.

**Endpoints**

- `PUT /api/v3/portfoliq/key_results/{id}/binding` with `{"source": "planninq", "externalId": "<uuid>", "figure": "tasksDonePercent"}`: the same lookups and checks as the PATCH (visible Key result, linked item names its goal, `edit_work_packages` through core's contract); an unknown figure 422. One binding per key result: a PUT for another project answers 409 "This key result is already bound to <name>." unless the caller unbinds first. Journal note on the key result: "Bound to the share of done tasks in planninq project Omgevingsvisie" (nl: "Gekoppeld aan het aandeel afgeronde taken in planninq-project Omgevingsvisie").
- `DELETE /api/v3/portfoliq/key_results/{id}/binding` (planninq or the unbind button in OpenProject, `edit_work_packages`): removes it, journal note "Unbound from planninq project Omgevingsvisie".
- A bound value is written with the PATCH, adding `"figure": "tasksDonePercent"`; `basedOn` is not needed for a bound write. The write is accepted only when the key result is bound to that `(source, externalId, figure)`, else 409 "This key result is not bound to this figure.", and only when `measuredAt` is newer than the stored one (the newest-measurement rule holds for bound writes too).
- `GET goals` adds per key result `binding`: `{source, externalId, projectName, figure, boundBy, boundAt}` or null.

**Bound versus manual: a manual edit unbinds.** A bound key result does not refuse manual edits; a person who changes Current value by hand (in OpenProject's form or API, or through planninq's Update) ends the binding in the same moment, with the journal note "Unbound: Current value changed by hand by <name>". Why this and not read-only: making the value read-only in OpenProject would need a guarded prepend on core's work package form and API contract for one field, the person who knows better (a recount, a correction) would be blocked by a number computed elsewhere, and an unbinding is visible in the journal and in planninq at the next push, which answers 409 and shows the binding as ended. Planninq hides Update on a bound key result and offers "Unbind and set by hand" instead, so the choice is explicit there; in OpenProject the key result shows "Set by planninq: share of done tasks in Omgevingsvisie" above the field, with Unbind. The subscription to core's journal event that keeps `portfoliq_key_result_measures` in step also does the unbinding: a Current value change whose journal is not the plugin's own bound write unbinds.

**How often**: bound values travel with the push job of planninq's D3: when a figure of a project with bindings changes it is queued like a summary change, debounced to one push per project per five minutes, and the daily refresh sends every bound figure. A push writes only when the figure's value differs from the key result's Current value, so an unchanged figure adds no journal.

**Journal and audit**: a bound write is made as the binder (their token, `User.current`), through `WorkPackages::UpdateService`, with the note "Current value 40 → 45, from the share of done tasks in planninq project Omgevingsvisie (bound by Anke Petersen)" (nl: "Huidige waarde 40 → 45, vanuit het aandeel afgeronde taken in planninq-project Omgevingsvisie (gekoppeld door Anke Petersen)"). `portfoliq_key_result_measures.source` is `planninq_bound`. Planninq records each bound push in its own audit log.

**When the link lapses**

- The binder's token is refused (401): planninq stops all pushes of that portfolio (`reconnect`, as for summaries). The binding stays in OpenProject; after 7 days without a bound write the key result shows "Last measured by planninq 12 days ago" (nl: "Laatst gemeten door planninq 12 dagen geleden") in the attention colour.
- The binder loses the right to edit the key result (403 on a push): planninq marks the binding "needs a new owner" and stops pushing it; another owner or manager rebinds (PUT replaces the binder).
- The project is unlinked or deleted (`DELETE linked_items`), or its summary no longer names the key result's goal: OpenProject removes the bindings of that linked item in the same request, journal note "Unbound: planninq project Omgevingsvisie no longer moves this goal". The last value stays.
- The key result, its goal or the portfolio is removed in OpenProject: the push gets 404 and planninq drops the binding.
- The plugin's prune task (`portfoliq:linked_items:prune`) removes bindings with the rows it prunes.

Storage: `portfoliq_key_result_bindings` (`work_package_id` unique FK cascade, `linked_item_id` FK cascade, `figure`, `bound_by_id` user, `bound_at`, timestamps).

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

PUT, PATCH and DELETE are throttled per user (60 a minute) with a `Rack::Attack` rule the plugin registers (ADR-146 Decision 7).

## Data

`portfoliq_key_result_measures` is described under the conflict rule above.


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

- Writing goals, key result structure or check-ins from planninq; only a key result's Current value is written.
- Showing OpenProject work packages inside planninq.
- Matching people between the systems: the owner is a display name.
