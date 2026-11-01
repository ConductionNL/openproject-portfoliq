# openproject-planniq

An OpenProject plugin with the business logic of the OpenProject twin: what the twin's screens show and OpenProject does not have. Solution and release trains with long-lived Scrum and Kanban teams, projects with a level and hierarchy rules, value streams as labels, lean budgets with guardrails, goals with key results, PI planning, intake, workflows, a service desk, Reports, Decisions and delivery from Forgejo next to the plan.

The instance runs OpenProject with an Enterprise token, every feature on ([ADR 0038](https://github.com/Giplat/OPschermen/blob/main/docs/adr/0038-build-for-an-enterprise-instance.md)). Where OpenProject Enterprise has a feature itself (portfolios and programs, resource management), planniq uses it and adds only what the twin shows beyond it.

Planniq has no look of its own. The look comes from its sister plugin [openproject-thematiq](https://github.com/ConductionNL/openproject-thematiq): one design, one shell, shared with Nextcloud. [docs/boundary.md](docs/boundary.md) says what goes where.

**Status: skeleton.** The plugin registers itself in OpenProject and reports its health. It has no features yet. Each feature is built from an approved OpenSpec change in the design repository and follows the screens that change names.

## Where the work comes from

The work happens in three steps, in this order:

1. **Design.** Clickable screens in the twin, `design-system/screens-src/zuiddrecht/Op*.dc.html`, agreed with the product owner.
2. **Spec.** An OpenSpec change in `design-system/openspec/changes/`, which names the screens and describes what a person sees and can do.
3. **Build.** Here, for business logic; in thematiq, for the look. The build follows the screens. A pull request names the change and the screens it builds.

The decisions behind this are in `design-system/docs/adr/`, from [0011](https://github.com/Giplat/OPschermen/blob/main/docs/adr/0011-design-then-spec-then-build.md) on. The two plugins are split by [ADR 0015](https://github.com/Giplat/OPschermen/blob/main/docs/adr/0015-two-plugins-thematiq-and-planniq.md).

## Try it locally with Docker

You need Docker with Compose and about 4 GB of free memory. It is for trying the plugin out, not for production: it runs without HTTPS and only your own machine can reach it.

```bash
git clone https://github.com/Giplat/planniq.git openproject-planniq
cd openproject-planniq
docker compose -f docker/compose.yml up -d --build
```

Open <http://localhost:8082> and sign in as `admin` with password `admin`; OpenProject asks for a new password. **Administration**, then **Plugins**, lists "Planniq" with its version.

With thematiq next to it, as the screens are meant to be seen, clone thematiq next to this checkout under the name `openproject-thematiq` and start the second profile. It opens on port 8083:

```bash
git clone https://github.com/Giplat/thematiq.git ../openproject-thematiq
docker compose -f docker/compose.yml --profile both up -d --build openproject-both
```

Stop it and keep the data with `docker compose -f docker/compose.yml down`; add `-v` to remove its volumes.

## What it was tested on

OpenProject 17.9.1, community edition, on the official Docker image pinned by digest, the same release thematiq is tested on. Both plugins move to a new OpenProject release together.

## Checks

| Command | What it checks | Needs |
|---|---|---|
| `bin/test` | The unit tests, under plain Ruby | Docker and the OpenProject image |
| `bin/check-syntax` | Every Ruby file, locale and template compiles | Docker and the OpenProject image |
| `rake planniq:health` | Inside OpenProject: which planniq, OpenProject and thematiq run | A running instance |

## Where things live

| Path | What it holds |
|---|---|
| `lib/open_project/planniq/engine.rb` | The Rails engine and the plugin registration |
| `lib/open_project/planniq/compatible.rb` | The OpenProject releases the plugin was tested on |
| `lib/open_project/planniq/health.rb`, `lib/tasks/planniq.rake` | The health report and its command |
| `app/`, `db/migrate/` | Models, controllers, views and migrations, as features are built |
| `config/locales/` | All text a user reads |
| `docker/` | The development image, alone or with thematiq |
| `test/` | The unit tests, run with `bin/test` |

## Licence

[EUPL-1.2](LICENSE), as openproject-thematiq.
