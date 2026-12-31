## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). `portfolio-hierarchy` owns levels, the All tab on core's Portfolios page (its Value stream filter) and the portfolio overview frame; `portfolio-pi-planning` owns PIs, objectives and their scores; `portfolio-intake-and-decisions` owns WSJF; `portfolio-finances` owns the lean budget and its guardrails per train. This change joins them by the label.

## The labels

- Setup (`ValueStreams.seed!`, safe to run again): a project custom field "Value stream" (list, for all projects, not required, in the area's attribute section) and a work package custom field "Value stream" (list, for all, filterable, enabled for every type); each gets every option of the other, in one order. Their ids are stored as setup keys `stream_field` and `stream_wp_field`; fields are always found by stored id, never by name.
- The setup ships no labels; the six organisation labels Gina seeded (Digital workplace, Citizen services, Grid and infrastructure, Corporate services, Customs for traders, Health data for citizens) are example data (`portfolio-example-data`).
- Labelled types: Epic, Capability, Feature, Enabler (type names from the setup's type keys).
- Inherited label (rows and filter of the All tab on core's Portfolios page): a project's own label, else the label of the nearest ancestor that has one; none gives "No value stream" (nl: "Geen waardestroom").

## The portfolio's trains

For a portfolio workspace that has release trains or solution trains below it (levels of `portfolio-hierarchy`), the overview shows under the frame:

- **Release trains**: per train its name (opens it), value stream chip (with the hint "A value stream is a label on trains and epics"), core project status, PI progress, and budget: spent of its guardrail amount from the portfolio's lean budget for this year (`portfolio-finances`), "–" without one. PI progress = closed of the features, enablers and capabilities of the train and its teams that are due inside the train's current PI (a core version with the PI extension, `portfolio-pi-planning`), in percent; "–" without any.
- **Teams**: cards per team under those trains: name, train, current sprint with planned points of capacity (load state colour from tokens), the first three members with their roles; a link to Resources.
- **Epics**: the open epics in the portfolio and below, ranked by WSJF (core's calculated field, `portfolio-intake-and-decisions`), each with core's #id, subject, project, value stream chip and "WSJF 6.2" or "–"; a link to the Portfolio kanban.
- **Hierarchy**: portfolio, its trains, their teams, each a link.
- **Flow**: velocity (sum of the teams' velocity), features in progress (features and enablers neither New nor closed), predictability (actual of planned business value of the committed PI objectives, in percent; "–" without scored objectives).

Only work packages and projects the person may see count. Money shows only with `view_budgets` in the portfolio.

## Value stream pages

Ruben decided on 31 Dec 2026 to build Gina's per-label pages (boards OpValueStream and its four views), which she had removed on 8 November 2026 in favour of the portfolio overview. Both stay: the portfolio overview shows all of a portfolio's trains; a value stream's page shows one label across portfolios.

- **List** `/value_streams` (global menu item "Value streams" under Portfolios, nl: "Waardestromen"): every option of the project field with the trains that carry it, the labels in use first; a label opens its page. Only projects the person may see.
- **A value stream** `/value_streams/:key` (`key` = the label in lower case with dashes; an unknown key answers 404). Its trains are the projects carrying the label; its portfolio is the nearest portfolio workspace above its first train. When the person may see that portfolio, the page opens inside it: core's project menu of the portfolio shows, its items Overview, Work packages, Boards, Backlogs and Gantt lead to the label's views (through the menu links openproject-thematiq draws), and the badge "Value stream · <label>" heads the page. Without a visible portfolio the five views are tabs.
- **Overview**: the label's trains with status, PI progress, predictability and their share of the label's guardrail (`portfolio-finances`, matched by label, money only with `view_budgets`), the teams as cards, the goals of the portfolio, the flow (as on the portfolio overview), and a hierarchy of portfolio, trains and teams.
- **Work packages**: the label's work in sections Goals (Goal, Key result), Epics (Epic, Capability, Feature, Enabler) and Risks, with a pill per section; each row #id, type, subject, status, owner, release train and when. The label's work: epics, capabilities, features and enablers in its trains and teams that carry no other label, and those elsewhere that carry this one.
- **Boards**: the label's work as cards in the columns of the portfolio kanban's steps (Backlog, Analyzing, Implementing, Validating, Done, by the status mapping of `portfolio-intake-and-decisions`), each card with #id, subject, type, assignee and train. Read only; a card opens the work package.
- **Backlogs**: the open epics ranked by WSJF with its four parts, and the open features, enablers and capabilities in core's backlog order.
- **Roadmaps**: per train its PIs with their iterations and the label's work by due date in them, the milestones of the portfolio and of each train, today as a line; "PI planner" opens the first train's planner, "+ Milestone" opens core's create dialog in the portfolio for who may add work packages there.
- `Portfoliq::ValueStreamsController`: `require_login`, every query through `Project.visible` and `WorkPackage.visible`, no write. Menu links and badge copy in English and Dutch; core's #id, never letter keys.

## Home blocks

- **Flow metrics**: for the first portfolio with trains the person is a member of: the flow figures and "<done> of <total> features done".
- **Epics**: the first eight epics of that portfolio with their label chip.
Both register through openproject-thematiq's Home block registry and hide when the person is in no such portfolio.

## Storage

Nothing of its own: two core custom fields and their options, values in core's custom values. No data migration: Gina's code already stores labels this way; the rename story (#54) moves the setup keys to the portfoliq settings.

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/value_streams.rb`, `app/views/planniq/portfolios/_trains.html.erb`, the portfolio branch of `lib/open_project/planniq/project_overview.rb`, `streams_of` in `portfolios_page.rb`, `stream` in `project_rows.rb`, `load_flow_metrics` and `load_epics` in `home_widgets.rb`, the value stream seed in `demo.rb`.

Her per-label pages: `load`, `find`, `list`, `menu_item`, `section_of`, `roadmap`, `work_items`, `cards`, `milestones` and the constants `TABS`, `MENU`, `BOARD_STEPS`, `SECTIONS`, `WORK_TYPES` in `value_streams.rb` are still there; the controller, routes and views she removed in commit c020322 are in that commit's parent (`git show c020322^:app/controllers/planniq/value_streams_controller.rb`, `app/views/planniq/value_streams/index.html.erb`, `show.html.erb`, `_views.html.erb`, the two routes in `config/routes.rb`, test `test/e2e/specs/value-streams.spec.js`). Bring them back under the portfoliq names. To change against her code: `load` sends private methods (`PiPages.send(:team_card)`): use public ones; the menu links go through openproject-thematiq's documented menu link hook. The train budget looks up a guardrail by the value stream label and finds none on the portfolio overview: match the guardrail by train. Epics show letter keys (`ItemKeys.of`): show core's #id. `seed!` ships the organisation labels: move them to example data. Fields are created by name where no stored id exists: keep the stored id as the only lookup after setup.
