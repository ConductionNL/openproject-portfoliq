## Why

OpenProject runs every project the same way: one overview, one set of modules, one New project form. A municipality or ministry runs Scrum teams, release trains, PM² and PRINCE2 projects side by side, and each needs its own modules, its own frame on the overview and an explanation of how that project works. Gina designed this in her fork of the design system (boards OpCreateProject, OpProjectPm2, OpProjectOverview, OpWaysOfWorking and its siblings, her ADRs 0012, 0024, 0025, 0034) on an OpenProject instance with an Enterprise token. This change re-specifies it for OpenProject 17.9 **with an Enterprise token**, as the first change of a separate OpenProject plugin for portfolio planning (Ruben, 30 Dec 2026: build forward on OpenProject's Enterprise features). Nothing of her fork is copied: the pool cannot read it, so everything it needs is written here.

It is the first change of the area because it gives value on its own: a project gets the right modules, a New project dialog that asks what, how and then the details, an overview that starts with its method's frame, and a Ways of working page in its wiki.

## The plugin's identity

This change starts **openproject-portfoliq**, a separate OpenProject plugin next to openproject-thematiq (Ruben, 30 Dec 2026), in the public repository ConductionNL/openproject-portfoliq. People see it as "Portfolio planning" (nl: "Portfolioplanning"); the plugin's name is not used in addresses or page copy. It is not the fleet's Nextcloud app planninq.

- **Gem**: `openproject-portfoliq`; Rails engine `OpenProject::Portfoliq::Engine`, `engine_name :openproject_portfoliq`, registered with OpenProject as `openproject-portfoliq`, shown to people as "Portfolio planning" (nl: "Portfolioplanning"). Ruby namespace `OpenProject::Portfoliq`, code under `lib/open_project/portfoliq/`, tables prefixed `portfoliq_`, settings in `Setting.plugin_openproject_portfoliq`.
- **Licence and home**: EUPL-1.2, a public ConductionNL repository, branch `main`, the same skeleton as openproject-thematiq (`bin/test`, `bin/check-syntax`, `docker/`, `script/check-core.rb`, OpenSpec in `openspec/`).
- **Builds forward on OpenProject Enterprise**: built and tested on OpenProject 17.9.x from the same pinned image digest as openproject-thematiq, with an Enterprise token (Premium). Where OpenProject Enterprise has a feature that does the job (portfolio and program workspaces, the project creation wizard, customised life cycle phases, baseline comparison, calculated values, hierarchy fields, resource management and the team planner, multiple active sprints, sprint sharing, read-only work packages, time entry restrictions, Gantt PDF export), the plugin uses it instead of data of its own; each story names the Enterprise features it needs. The plugin never patches or bypasses OpenProject's licence checks; it only asks core, read only, whether a feature is allowed. Clients need an Enterprise licence.
- **The licence key is a secret**: never committed, never baked into a public image, never written into an issue or a log. A demo or the CI supplies it at runtime (an environment variable or a mounted file that OpenProject's own token import reads). Without a valid token the plugin shows administrators a clear notice and keeps every page from crashing (see the requirement on a missing token).
- **Look and shell come from openproject-thematiq.** This plugin draws with OpenProject's own Primer components and core classes and sets no colours, fonts, radii or sizes; openproject-thematiq styles them and renders the shell (top bar, fixed menu with pills, project kinds, merged Home). The dependency is soft: the gemspec does not require openproject-thematiq, both are listed in `Gemfile.plugins`, and every page works with OpenProject's stock look when openproject-thematiq is absent. Only three things need it and switch off without it: the Home blocks and Simplified mode (`portfolio-home`), and the kind icon on rows. openproject-thematiq never reads this plugin's tables.
- **Extension points this plugin needs in openproject-thematiq** (each a small story there, before the story here that uses it): a resolver hook in `project-kinds` for the Way of working attribute; a block registry on the merged Home; an app menu filter for Simplified mode.
- **Core overrides** follow openproject-thematiq's rule: a `Module#prepend` that calls `super`, guarded by a checksum of the core file it leans on, switching itself off with a log line when the file differs. This plugin carries its own guard (`lib/open_project/portfoliq/core_guard.rb`, `script/check-core.rb`) until the guard is shared.

The boundary test (Gina's ADR 0015, kept): work that still makes sense in an OpenProject without portfolios belongs in openproject-thematiq; work that still makes sense with OpenProject's stock look belongs here.

## What Changes

- **The portfolio area**: an administrator switch "Portfolio planning" (nl: "Portfolioplanning") on the plugin's own admin page (Administration, Portfolio planning), off by default. While it is off nothing of the area shows, and the plugin behaves as today.
- **Set up portfolio planning**: one administrator action that creates, where missing, the project attributes "Way of working" and "Level", the work package types and fields the area uses, and remembers each by id, so an administrator can rename them later. It never changes an existing attribute's values without asking.
- **Ways of working as presets**: each way of working (Scrum, Kanban, SAFe, Waterfall, PRINCE2, PM², PM²-Agile, Agifall, Task list) switches on its project modules once, when a project gets it.
- **New project** (nl: "Nieuw project"): a three-step dialog. 1. What do you create (Portfolio, Project, Team, Subproject, Simple project); 2. How will it work (only the ways that fit the choice); 3. the details that follow. A summary lists the modules it switches on, and the button says what it makes ("Create Scrum team").
- **The overview follows the way of working**: PM² and PM²-Agile projects get a frame on top of the overview with core's project phases and their gates and the steering committee; Scrum and Kanban teams get a sprint block (built in `portfolio-hierarchy`).
- **Ways of working page**: a wiki page per project explaining its method (roles, cadence, artefacts, gates or definition of done, the modules it uses), and the shared page "OpenProject object guide".

Out of this change, in later changes of the area: the levels' rules and pages (`portfolio-hierarchy`), the stages of Waterfall, PRINCE2 and Agifall (`portfolio-stages-and-logs`).

## Not taken from Gina's design

- Taken as she built it: a portfolio and a programme are OpenProject's own workspace types (`portfolio_management`); the plugin's Level attribute only holds what OpenProject lacks (solution train, release train, team, project, subproject). A way of working that needs its own phases gets them as customised life cycle phase definitions (`customize_life_cycle`), made by the setup.
- Taken after all (Ruben, 30 Dec 2026): the extra modules in her code are planned as their own changes: `portfolio-delivery`, `portfolio-service-desk`, `portfolio-workflows`, `portfolio-billing-and-contracts`, `portfolio-simulations`, `portfolio-report-mails`, `portfolio-roles-and-types`, `portfolio-critical-path`, `portfolio-boards-and-widgets`, `portfolio-value-streams`, `portfolio-project-health`, and the link with the Nextcloud app planninq in `portfolio-planninq-link`. Her drawn core pages (Account settings, project Activity and Members, Notifications, the Administration overview) moved to openproject-thematiq, change `page-takeovers` (Ruben, 31 Dec 2026).
- Her letter keys (T-455, F-412) and the word "work item" are not taken: OpenProject's "work package" and numeric #id stay.
- Her blue OpenProject bar, the ministry's system font and the 90 % zoom are not taken: one look, Lato, grey ground, 15 px, from the token sets.

## Impact

- The new plugin's skeleton (engine, gemspec, Docker image with both plugins, `bin/test`, README with installation), then `lib/open_project/portfoliq/` (namespace `OpenProject::Portfoliq`), controller `Portfoliq::ProjectsController` (New project), `Portfoliq::Setup`, `Portfoliq::WaysOfWorking`, `Portfoliq::OverviewFrame`.
- One migration: table `portfoliq_keys` (stable key to record id).
- Guarded core parts: `Overviews::ShowComponent` (frame on top), core's new project link (leads to the dialog).
- Needs one extension point in openproject-thematiq: `project-kinds` asks a registered resolver for the Way of working attribute before it looks for the name, and this plugin registers `Portfoliq::Keys` there. openproject-thematiq never reads this plugin's tables.
