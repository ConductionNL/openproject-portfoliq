## Why

The portfolio pages only show what they can do with data in them. Gina built three worlds: a state portfolio (Digital Schleswig-Holstein, with Customer rollouts, Product and Internal), a Ministry of Digital Affairs moving to open source (boards OpMin*) and the European Commission with 58 portfolios using every way of working at once (boards OpEc*). Ruben decided on 30 December 2026 that these become **example data sets**, not board families with their own fonts and page colours: one look for every OpenProject page, the organisation's name from the token set, and the data loadable into an instance for demos and for testing the pages at scale.

## What Changes

- **In the demo gem, not the client plugin** (Ruben, 31 Dec 2026): the example sets, their loader and the demo clock ship in `openproject-portfoliq-demo` (folder `demo/`, see `portfolio-simulations` design.md "The demo gem"). A client instance has none of it.
- An administrator task `rake portfoliq_demo:example[<set>]` (and a button on the demo plugin's settings page, behind the setting `portfolio_examples`) that loads one example set into an empty instance through core's services: users (placeholder names, no real people), projects with levels and ways of working, versions, sprints, work packages with types, points, relations, time entries, budgets, stages, PIs, goals, check-ins, requests and decisions.
- Three sets: `region` (the state portfolio: three portfolios, a solution train with two release trains, seven teams, a programme with two projects, PM², PRINCE2 and Agifall projects), `ministry` (a ministry with five migration phases with gates, fifteen projects, departments as portfolios) and `commission` (many portfolios, every way of working, for scale: 50 portfolios, 400 projects).
- Dates are relative to the day the set loads (the boards' 12 October 2026 becomes "today"), so the data is never stale.
- `rake portfoliq_demo:example:remove[<set>]` archives what a set made.
- **The demo clock**: `rake portfoliq_demo:refresh` (and a nightly job on demo instances) moves every planning date a set made forward to the current week in whole weeks, so a demo that runs for months never looks stale.

## Not taken from Gina's design

- Her ministry boards' system font, 14 px and white page: every page keeps the one look (Lato, grey ground, 15 px) from the token set.
- Separate board families per organisation in the design system: the boards stay one family; the data differs.
- Real organisations' names and logos as branding: the sets use the organisation names only as example data text, never their logos.

## Impact

- `demo/lib/open_project/portfoliq_demo/examples/` with one YAML per set and a loader, `PortfoliqDemo::DemoClock`; no tables. Gina's `demo.rb`, `demo_clock.rb`, `ministry_seed.rb`, `people_seed.rb`, `package_seed.rb`, `db/demo/` and the `demo_*` Rake tasks leave the client gem.
