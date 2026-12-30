# What goes where: thematiq or planniq

The OpenProject twin is built in two plugins. This page says which one a piece of work belongs in. The decision is [ADR 0015](https://github.com/Giplat/OPschermen/blob/main/docs/adr/0015-two-plugins-thematiq-and-planniq.md) in the design repository.

## The rule

- **thematiq is how it looks.** Tokens, the geometry layer, the shell (top bar, app menu, account menu, project menu), the house style of OpenProject's own pages and components. It knows nothing of portfolios or trains.
- **planniq is what it does.** Data, rules, permissions, pages and widgets with content of their own. It draws with OpenProject's own components (Primer view components and core's CSS classes) and so takes thematiq's look without naming it.

A test: if the work still makes sense in an OpenProject without portfolios, it is thematiq's. If it still makes sense in an OpenProject with the stock look, it is planniq's.

## Examples from the twin

| Screen or part | Plugin | Why |
|---|---|---|
| Top bar, apps menu with external apps (Nextcloud, Element, BigBlueButton) | thematiq | Shell |
| Tabs on every page that can be moved and keep their order | thematiq | A behaviour of a shared component, not of content |
| Insights behind the sparkle, the AI disclosure | planniq, drawn in thematiq's style | The advice is content; the panel is a component |
| Portfolio level (trains, teams, projects), value stream label, parent rules | planniq | Data and rules |
| Portfolios and programs, resource management | OpenProject Enterprise, extended by planniq | OpenProject's own feature (ADR 0038); planniq adds what the twin shows beyond it |
| Train, team and project pages, PI planning, lean budget, goals, intake | planniq | Pages and data OpenProject lacks |
| Reports, Decisions, workflow editor, service desk | planniq | Modules OpenProject lacks |
| Delivery: code, pipelines, packages, tests from Forgejo | planniq | An integration |
| Global Boards, Timelines and Finances across projects | planniq | Queries across projects |
| The colour of a status chip | thematiq | A token |

## Thematiq's components on planniq's pages

Thematiq builds the shared parts of the twin's pages once (change `components`, its `docs/components.md`); planniq's
pages render them and add no list styles of their own:

- `Thematiq::Components::ListTableComponent`: the ID first, each level 34 px in, folding parents and groups, sorting
  that keeps children under their parent.
- `Thematiq::Components::FilterComponent`: the funnel filter, in the browser or as a GET form.
- `Thematiq::Components::InsightsToggleComponent`, `InsightsComponent`, `InsightTileComponent`: insights behind the sparkle.
- `Thematiq::Components::ViewPillsComponent`: saved views as pills.
- Portraits for people and movable tabs need nothing from planniq.

A page checks `defined?(Thematiq::Components::ListTableComponent)` and falls back to plain markup without thematiq
(Projects does). The look of planniq's own markup, with class names prefixed `planniq-`, lives in thematiq's
`stylesheets/components/20-planniq-pages.css`.

## What planniq may not do

- Write CSS that sets colours, fonts, radii or sizes. It uses OpenProject's components and classes, or a CSS variable thematiq defines. A new visual need goes to thematiq as a component first.
- Depend on thematiq at runtime. Planniq works in a stock OpenProject; it only looks as designed with thematiq next to it.
- Touch thematiq's settings, tables or shell overrides.

## What thematiq may not do

- Hold data or rules of the twin's planning: no portfolio, train, budget or goal.
- Read planniq's tables. When the shell needs something of planniq, such as a menu entry, planniq adds it through OpenProject's menu API and thematiq styles it.
