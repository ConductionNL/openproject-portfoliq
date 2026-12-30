# openproject-portfoliq

An OpenProject plugin for portfolio planning on OpenProject **with an Enterprise token**: ways of working (Scrum, Kanban, SAFe, Waterfall, PRINCE2, PM², PM²-Agile, Agifall), levels from portfolio to team on OpenProject's own project tree, a steering page for portfolios, roadmaps and timelines, hours with weekly approval, Home blocks and a Simplified mode, pages across projects, stages, PI planning, goals, finances, intake and decisions.

People see it as "Portfolio planning". It stores everything in OpenProject's own objects (projects, work packages, versions, sprints, time entries, budgets, meetings, wiki pages) and adds a table only where OpenProject has no place for the data.

**Status: built, under review against the specs.** The code was built by Gina as the plugin `openproject-planniq` and brought into this repository with its full history. It is not a skeleton: it has 40 controllers, 45 migrations, 46 unit test files and a Playwright suite. The specs are in [`openspec/changes/`](openspec/changes/), and the stories under the epic in this repository's issues review and finish the code against them.

## The name: planniq, for now

The code still carries its first name. The gem is `openproject-planniq`, the engine `OpenProject::Planniq`, the tables start with `planniq_` and the routes with `/planniq`. The rename to portfoliq (gem, engine, tables with a migration, routes, locale keys and docs) is a story of its own under the epic, so that nothing moves before the code is reviewed.

## Builds on OpenProject Enterprise

The plugin runs on OpenProject 17.9.x with an Enterprise token (Premium). It uses OpenProject's own Enterprise features where they do the job: portfolio and program workspaces, the project creation wizard, customised life cycle phases, baseline comparison, calculated values, resource management, shared and parallel sprints, read-only statuses, time entry restrictions and the Gantt PDF export. It never patches or bypasses OpenProject's licence checks. Without a valid token, administrators see a clear notice and the parts that need Enterprise step aside.

The licence key is a secret. It is never committed, never baked into an image and never written into an issue: supply it at runtime, through OpenProject's own token import, from an environment variable or a mounted file.

## Works with openproject-thematiq

The look and the shell (top bar, menu, project kinds, the merged Home) come from [openproject-thematiq](https://github.com/ConductionNL/openproject-thematiq). This plugin draws only with OpenProject's own Primer components and sets no colours or fonts. [docs/boundary.md](docs/boundary.md) says what goes where.

## Try it locally with Docker

You need Docker with Compose and about 4 GB of free memory. It is for trying the plugin out, not for production: it runs without HTTPS and only your own machine can reach it.

```bash
git clone https://github.com/ConductionNL/openproject-portfoliq.git
cd openproject-portfoliq
docker compose -f docker/compose.yml up -d --build
```

Open <http://localhost:8082> and sign in as `admin` with password `admin`; OpenProject asks for a new password. **Administration**, then **Plugins**, lists "Planniq" with its version.

To see it with thematiq next to it, as the screens are meant to be seen, clone thematiq next to this checkout under the name `openproject-thematiq` and start the second profile. It opens on port 8083:

```bash
git clone https://github.com/ConductionNL/openproject-thematiq.git ../openproject-thematiq
docker compose -f docker/compose.yml --profile both up -d --build openproject-both
```

Stop it and keep the data with `docker compose -f docker/compose.yml down`; add `-v` to remove its volumes.

## Installation

Not released yet. Once it is, add it next to openproject-thematiq in `Gemfile.plugins` of your OpenProject image:

```ruby
group :opf_plugins do
  gem "openproject-planniq", git: "https://github.com/ConductionNL/openproject-portfoliq.git", branch: "main"
end
```

then rebuild the image, run the migrations, add your Enterprise token under Administration, Enterprise edition, and switch the area on under Administration. After the rename the gem is called `openproject-portfoliq`.

## Checks

| Command | What it checks | Needs |
|---|---|---|
| `bin/test` | The unit tests, under plain Ruby | Docker and the OpenProject image |
| `bin/check-syntax` | Every Ruby file, locale and template compiles | Docker and the OpenProject image |
| `rake planniq:health` | Inside OpenProject: which planniq, OpenProject and thematiq run | A running instance |

## Where things live

| Path | What it holds |
|---|---|
| `openspec/changes/` | The specs for the portfolio area |
| `lib/open_project/planniq/engine.rb` | The Rails engine and the plugin registration |
| `lib/open_project/planniq/compatible.rb` | The OpenProject releases the plugin was tested on |
| `lib/open_project/planniq/health.rb`, `lib/tasks/planniq.rake` | The health report and its command |
| `app/`, `db/migrate/` | Models, controllers, views and migrations |
| `config/locales/` | All text a user reads |
| `docker/` | The development image, alone or with thematiq |
| `test/` | The unit tests, run with `bin/test` |

## Credits

The plugin was designed and built by Gina ([@Giplat](https://github.com/Giplat)), from 1 to 16 November 2026. Their commits keep their authorship in this repository's history.

## In het Nederlands

openproject-portfoliq is een OpenProject-plugin voor portfolioplanning op OpenProject **met een Enterprise-token**: werkwijzen, niveaus van portfolio tot team, een stuurpagina voor portfolio's, roadmaps en tijdlijnen, uren met weekgoedkeuring, blokken op Home en een eenvoudige modus, etappes, PI-planning, doelen, financiën, aanvragen en besluiten. De code is gebouwd door Gina als de plugin planniq en wordt nu tegen de specs nagelopen; de naam verandert later in portfoliq. De plugin gebruikt de objecten en Enterprise-functies van OpenProject zelf, omzeilt nooit een licentiecontrole en krijgt zijn uiterlijk van openproject-thematiq. De licentiesleutel is geheim en komt nooit in de repository, een image of een issue.

## Licence

[EUPL-1.2](LICENSE), as openproject-thematiq.
