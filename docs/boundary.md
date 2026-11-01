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
| Portfolio level (Scrum team, project, subproject), parent rules | planniq | Data and rules |
| Classic project and Scrum team pages | planniq | Pages with content of their own |
| Reports and Decisions | planniq | Community modules with content of their own |
| Workflow editor, service desk | neither: OpenProject Enterprise | Greyed with a lock without a token (ADR 0033) |
| Portfolios, programs, solution and release trains, PI planning, value stream label, lean budget with guardrails, goals and key results, intake, resource management | neither: OpenProject Enterprise | Greyed with a lock without a token (ADR 0016); thematiq styles the locked state |
| Delivery: code, pipelines, packages, tests from Forgejo | planniq | An integration |
| Global Boards, Timelines and Finances across projects | planniq | Queries across projects |
| The colour of a status chip | thematiq | A token |

## What planniq may not do

- Write CSS that sets colours, fonts, radii or sizes. It uses OpenProject's components and classes, or a CSS variable thematiq defines. A new visual need goes to thematiq as a component first.
- Depend on thematiq at runtime. Planniq works in a stock OpenProject; it only looks as designed with thematiq next to it.
- Touch thematiq's settings, tables or shell overrides.

## What thematiq may not do

- Hold data or rules of the twin's planning: no portfolio, train, budget or goal.
- Read planniq's tables. When the shell needs something of planniq, such as a menu entry, planniq adds it through OpenProject's menu API and thematiq styles it.
