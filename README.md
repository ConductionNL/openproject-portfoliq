# openproject-portfoliq

An OpenProject plugin for portfolio planning on the **Community edition**: ways of working (Scrum, Kanban, SAFe, Waterfall, PRINCE2, PM², PM²-Agile, Agifall), levels from portfolio to team on OpenProject's own project tree, a steering page for portfolios, roadmaps and timelines, hours with weekly approval, Home blocks and a Simplified mode, pages across projects, and later stages, PI planning, goals, finances, intake and decisions.

People see it as "Portfolio planning". It stores everything in OpenProject's own objects (projects, work packages, versions, sprints, time entries, budgets, meetings, wiki pages) and adds a table only where OpenProject has no place for the data.

**Status: specified, not built yet.** The specs are in [`openspec/changes/`](openspec/changes/); the work is planned as stories under the epic in this repository's issues.

## Community edition only

The plugin runs on OpenProject 17.9.x Community edition. It never reads, calls or works around OpenProject's Enterprise token, and it does not unlock or restyle Enterprise features. What OpenProject sells as Enterprise is left out, or built under the plugin's own name and data; each change says which.

## Works with openproject-thematiq

The look and the shell (top bar, menu, project kinds, the merged Home) come from [openproject-thematiq](https://github.com/ConductionNL/openproject-thematiq). This plugin draws only with OpenProject's own Primer components and sets no colours or fonts. Without openproject-thematiq every page still works in OpenProject's stock look; only the Home blocks, Simplified mode and the kind icons switch off.

## Installation

Not released yet. Once it is, add it next to openproject-thematiq in `Gemfile.plugins` of your OpenProject image:

```ruby
group :opf_plugins do
  gem "openproject-portfoliq", git: "https://github.com/ConductionNL/openproject-portfoliq.git", branch: "main"
end
```

then rebuild the image, run the migrations, and switch the area on under Administration, Portfolio planning.

## In het Nederlands

openproject-portfoliq is een OpenProject-plugin voor portfolioplanning op de **Community-editie**: werkwijzen, niveaus van portfolio tot team, een stuurpagina voor portfolio's, roadmaps en tijdlijnen, uren met weekgoedkeuring, blokken op Home en een eenvoudige modus, en later etappes, PI-planning, doelen, financiën, aanvragen en besluiten. De plugin gebruikt alleen de objecten van OpenProject zelf, raakt het Enterprise-token nooit aan en krijgt zijn uiterlijk van openproject-thematiq.

## Licence

EUPL-1.2
