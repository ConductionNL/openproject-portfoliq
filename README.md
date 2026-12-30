# openproject-portfoliq

An OpenProject plugin for portfolio planning on OpenProject **with an Enterprise token**: ways of working (Scrum, Kanban, SAFe, Waterfall, PRINCE2, PM², PM²-Agile, Agifall), levels from portfolio to team on OpenProject's own project tree, a steering page for portfolios, roadmaps and timelines, hours with weekly approval, Home blocks and a Simplified mode, pages across projects, and later stages, PI planning, goals, finances, intake and decisions.

People see it as "Portfolio planning". It stores everything in OpenProject's own objects (projects, work packages, versions, sprints, time entries, budgets, meetings, wiki pages) and adds a table only where OpenProject has no place for the data.

**Status: specified, not built yet.** The specs are in [`openspec/changes/`](openspec/changes/); the work is planned as stories under the epic in this repository's issues.

## Builds on OpenProject Enterprise

The plugin runs on OpenProject 17.9.x with an Enterprise token (Premium). It uses OpenProject's own Enterprise features where they do the job: portfolio and program workspaces, the project creation wizard, customised life cycle phases, baseline comparison, calculated values, resource management, shared and parallel sprints, read-only statuses, time entry restrictions and the Gantt PDF export. It never patches or bypasses OpenProject's licence checks. Without a valid token, administrators see a clear notice and the parts that need Enterprise step aside.

The licence key is a secret. It is never committed, never baked into an image and never written into an issue: supply it at runtime, through OpenProject's own token import, from an environment variable or a mounted file.

## Works with openproject-thematiq

The look and the shell (top bar, menu, project kinds, the merged Home) come from [openproject-thematiq](https://github.com/ConductionNL/openproject-thematiq). This plugin draws only with OpenProject's own Primer components and sets no colours or fonts. Without openproject-thematiq every page still works in OpenProject's stock look; only the Home blocks, Simplified mode and the kind icons switch off.

## Installation

Not released yet. Once it is, add it next to openproject-thematiq in `Gemfile.plugins` of your OpenProject image:

```ruby
group :opf_plugins do
  gem "openproject-portfoliq", git: "https://github.com/ConductionNL/openproject-portfoliq.git", branch: "main"
end
```

then rebuild the image, run the migrations, add your Enterprise token under Administration, Enterprise edition, and switch the area on under Administration, Portfolio planning.

## In het Nederlands

openproject-portfoliq is een OpenProject-plugin voor portfolioplanning op OpenProject **met een Enterprise-token**: werkwijzen, niveaus van portfolio tot team, een stuurpagina voor portfolio's, roadmaps en tijdlijnen, uren met weekgoedkeuring, blokken op Home en een eenvoudige modus, en later etappes, PI-planning, doelen, financiën, aanvragen en besluiten. De plugin gebruikt de objecten en Enterprise-functies van OpenProject zelf, omzeilt nooit een licentiecontrole en krijgt zijn uiterlijk van openproject-thematiq. De licentiesleutel is geheim en komt nooit in de repository, een image of een issue.

## Licence

EUPL-1.2
