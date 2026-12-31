## Why

Two Conduction products plan work: this plugin on OpenProject (portfolios, programmes, trains, projects, goals with key results) and the Nextcloud app planninq (projects, tasks, boards, phases, finance lines, risks and status reports in OpenRegister, grouped into planninq portfolios). An organisation that runs both wants one portfolio view and one set of goals: a planninq project that serves a strategic goal must show up in the OpenProject portfolio that steers it, and the planninq project must be able to say which goal it moves.

Ruben decided on 30 Dec 2026 to plan that link now (it was an open question on epic #2, answered "not now" at the time). This change specifies the OpenProject side; the Nextcloud side is the change `openproject-portfoliq-link` in ConductionNL/planninq.

## What Changes

- **One owner per object, with one shared value.** OpenProject owns the portfolio structure (core portfolio and program workspaces and the levels of `portfolio-hierarchy`) and the goals with their key results, their start, target and unit, and their check-ins (`portfolio-goals`). Planninq owns its projects, tasks, phases, money and status reports. Each side shows the other's objects as a read-only copy with the time it was last refreshed.
- **A key result can follow a planninq figure** (Ruben, 31 Dec 2026): a planninq project manager binds a key result to one figure of the project (share of done tasks, done tasks, closed phases, spent), and planninq's push job keeps its Current value up to date. A manual edit ends the binding.
- **Key result progress goes both ways** (Ruben, 31 Dec 2026). The Current value of a key result is the one value both sides write: people in OpenProject as today, and a planninq project manager from planninq for a key result of a goal the project names. Each value carries the moment it was measured; the newest measurement wins, a write based on a value that changed meanwhile is refused with the newer value, and every change is a journal entry on the key result that says who and from where.
- **Nextcloud drives every call.** As with the shared bar (openproject-thematiq `launchpad-shell-integration`), the plugin MUST NOT open a connection to Nextcloud. Planninq reads goals and portfolios from OpenProject and writes a summary of each linked planninq project into OpenProject, with the person's own integration_openproject OAuth token.
- **API v3 endpoints** under `/api/v3/portfoliq/`: `goals` (read, with key results, the progress the plugin works out and when each key result's value was last measured), `key_results/{id}` (PATCH of the Current value only) and `linked_items` (planninq writes, deletes and lists summaries of its projects placed in an OpenProject portfolio or programme). Portfolios and programmes are read through core's own API v3 project endpoints; the plugin adds no endpoint for them.
- **Linked items in the portfolio views**: core's Portfolios page as extended by `portfolio-hierarchy` and the portfolio overview list a linked planninq project as an item of its portfolio, marked "Planninq", with status, progress, budget and spent (money only for `view_budgets`), its owner and a link that opens it in Nextcloud. A goal's "Moved by" counts linked planninq projects that name the goal.
- **Stale and gone**: an item not refreshed for 7 days shows "Last update <n> days ago"; planninq deleting or unlinking a project removes it; a portfolio or goal removed in OpenProject answers 404 to planninq, which shows the link as gone.
- **Fails soft**: without planninq nothing changes (no linked items exist, no column or chip shows). Without a valid Enterprise token or with the portfolio area switched off, the endpoints answer 404 and the views show the notice of `portfolio-ways-of-working`.

## Enterprise features needed

`portfolio_management` (portfolio and program workspaces as the targets of a link), `calculated_values` (key result progress, read through `portfolio-goals`).

## Impact

- Table `portfoliq_linked_items` (core has no place for a summary of an object that lives in another system), keyed by the core project id of the portfolio or programme it sits in.
- Permission `manage_linked_items` (project permission, module portfolio; granted to no role until an administrator does).
- `lib/api/v3/portfoliq/` Grape endpoints and representers; `Portfoliq::LinkedItems` (query and stale rule); additions to the Portfolios page rows, the portfolio overview frame and `Portfoliq::GoalProgress` "Moved by".
- Builds on `portfolio-hierarchy`, `portfolio-goals` and `portfolio-ways-of-working`. Code waits for the rename (#54): names here are the final `portfoliq` names.
