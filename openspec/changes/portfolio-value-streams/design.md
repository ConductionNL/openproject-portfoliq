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

## Home blocks

- **Flow metrics**: for the first portfolio with trains the person is a member of: the flow figures and "<done> of <total> features done".
- **Epics**: the first eight epics of that portfolio with their label chip.
Both register through openproject-thematiq's Home block registry and hide when the person is in no such portfolio.

## Storage

Nothing of its own: two core custom fields and their options, values in core's custom values. No data migration: Gina's code already stores labels this way; the rename story (#54) moves the setup keys to the portfoliq settings.

## Gina's code

Under the name planniq until #54: `lib/open_project/planniq/value_streams.rb`, `app/views/planniq/portfolios/_trains.html.erb`, the portfolio branch of `lib/open_project/planniq/project_overview.rb`, `streams_of` in `portfolios_page.rb`, `stream` in `project_rows.rb`, `load_flow_metrics` and `load_epics` in `home_widgets.rb`, the value stream seed in `demo.rb`.

To change against her code: `load`, `find`, `list`, `menu_item`, `section_of`, `roadmap`, `work_items`, `cards`, `milestones` and the constants `TABS`, `MENU`, `BOARD_STEPS`, `SECTIONS`, `WORK_TYPES` belong to per-label pages that no route reaches: remove them. The train budget looks up a guardrail by the value stream label and finds none on the portfolio overview: match the guardrail by train. Epics show letter keys (`ItemKeys.of`): show core's #id. `seed!` ships the organisation labels: move them to example data. Fields are created by name where no stored id exists: keep the stored id as the only lookup after setup.
