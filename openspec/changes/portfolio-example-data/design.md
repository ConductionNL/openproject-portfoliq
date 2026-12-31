## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Needs the client's setup to have run; refuses otherwise. Lives in the demo gem `openproject-portfoliq-demo` (`demo/`, rules in `portfolio-simulations` design.md "The demo gem"), under `PortfoliqDemo::`.

## Loader

- `PortfoliqDemo::Examples.load!(set, today: Date.current)` reads `demo/lib/open_project/portfoliq_demo/examples/<set>.yml` and creates records through core's services (`Users::CreateService`, `Projects::CreateService`, `WorkPackages::CreateService`, `TimeEntries::CreateService`, version and sprint creation, budgets) as an administrator, so core's validations hold. Plugin records (stages, increments, guardrails, check-ins, approvals) through the plugin's models.
- Dates in the YAML are offsets in days from the anchor date (`d: -3`), turned into dates from `today`. Story points, statuses and relations are named, resolved after creation.
- Every record a set makes is tagged in a plugin setting `portfolio_examples_loaded` (`set => {projects: [ids], users: [ids]}`), so remove can archive projects and lock users it made, and loading a set twice is refused ("The example set region is already loaded.").
- The sets need an instance with a valid Enterprise token (portfolio workspaces, shared sprints, calculated fields). The token is never part of a set, the repository or an image: a demo or CI supplies it at runtime from a secret (an environment variable or mounted file read by OpenProject's own token import). Without one the loader stops with "The example sets need a valid OpenProject Enterprise token." and changes nothing.
- Users get example names and `@example.org` addresses, random passwords, no mail.
- Refuses on an instance with more than 20 non-example projects unless `force=true` is passed, to protect real instances.
- The button on the demo plugin's settings page shows only when `portfolio_examples` is on (a setting an operator sets through the environment `OPENPROJECT_PORTFOLIQ_EXAMPLES=true`), never by default.

## The sets

- `region`: as Gina's main world (boards OpPortfolios, OpProjects, OpPiPlanning, OpGoals): portfolios Digital region, Customer rollouts, Product, Internal; Workplace solution train with Workplace ART and Identity ART; Citizen ART, Grid ART; teams Lyon, Core, Identity, Kiel, Flensburg, Field, GIS; programme Data centre move Kiel with Server migration Kiel (PRINCE2) and Network migration; Records archive migration (PM²) with two subprojects; Northwind rollout Lyon (PM²-Agile, delivered by Team Lyon); Netzausbau Nord (Agifall); six goals with key results; PI 26.4 with objectives, dependencies and risks; requests and decisions as on OpIntake and OpDecisions; one week of hours.
- `ministry`: as the OpMin boards: a ministry portfolio, five phases with gates (core phases for the PM² migration programme), fifteen projects (identity, files, mail, chat, video, office), departments as portfolios, a registry of 131 work packages.
- `commission`: as the OpEc boards: generated from a compact description (directorates as portfolios, a mix of every way of working) to reach 50 portfolios and about 400 projects, for scale tests of core's Portfolios page and Timelines.

## The demo clock

Gina's `DemoClock` (`rake planniq:demo_refresh`) moves the planning dates of a seeded demo forward to this week. It belongs to the demo gem as `PortfoliqDemo::DemoClock`:

- The anchor week of every loaded set is stored in the setting `portfolio_examples_loaded` (`set => {week: <Monday>, ...}`). `refresh!` moves the planning dates of the records a set made (and only those, by their tagged ids) by the whole weeks between that Monday and this week's, so weekdays and weekly meetings stay. Moments that record what happened (created at, updated at, journals) stay.
- Columns: core's work package start and due dates, phase dates, sprint and version dates, meeting start of single meetings (a recurring meeting's occurrences stay with their series), time and cost entry dates, budget fixed dates, and the dated columns of the plugin's own tables that a set filled, read from one list in the demo gem. A column that does not exist on this instance is skipped.
- `rake portfoliq_demo:refresh` and a nightly job at 02:00 that runs only when `portfolio_examples` is on. One transaction per set; a failure leaves the set as it was and logs one line.

## Seeds other changes name

Other changes list `Demo.seed_*` in Gina's `demo.rb` as part of her code (billing, value streams, critical path, report settings, desk rows in `db/demo/service_desk.yml`, workflows, the Forgejo package seed). Those seeds become part of the sets here, in the demo gem; the client stories leave them out.

## Northwind

ConductionNL/workspace-demo's Northwind OpenProject image installs `openproject-portfoliq` and `openproject-portfoliq-demo` at pinned commits. It cannot load a set at build time, because the sets need the Enterprise token and the token never enters an image: on first start with a token supplied at runtime the image loads `region` and switches the clock on; without a token it logs one line and starts without example data.
