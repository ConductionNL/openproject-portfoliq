# OpenProject object guide

Shared page · every project

The one idea to remember: everything is a project. A portfolio, a solution train, a release train, a Scrum team, a program and a project are all the same OpenProject object. One custom field, Portfolio level, gives each of them a label, and that label decides what the page shows and what you can do there. A value stream is the exception: a label on trains, epics and features, not a project.

## 1 Everything is a project

OpenProject has one container: the project. A portfolio, a solution train, a release train, a Scrum team, a program, a project and a subproject are all projects with the custom field Portfolio level. The label decides the overview, the menu and the attributes. A value stream is not a project: it is a label on trains, epics and features. The first four live long and have no finish date; the last three are temporary, with a start, a finish and a budget.

| Label | Project management | Lives for | Example |
|---|---|---|---|
| Portfolio | Agile, waterfall and PM² side by side | Long-lived | Digital Schleswig-Holstein |
| Solution train | Agile (SAFe Large Solution) | Long-lived | Workplace solution train |
| Release train | Agile (SAFe) | Long-lived | Workplace ART |
| Scrum team | Agile (Scrum or Kanban) | Long-lived | Team Lyon |
| Program | Waterfall or PM² | Temporary | Data centre move Kiel |
| Project | Waterfall, PM², PM²-Agile or Agifall | Temporary | Server migration Kiel |
| Subproject | Waterfall or PM², like its project | Temporary | Scanning and indexing |

## 2 The ladder: three branches

Below the portfolio the tree splits three ways. Agile: solution train, release train, Scrum team, all long-lived, each labelled with the value stream it serves. Classic: program, project, subproject, all temporary. Agifall: the classic structure, delivered in sprints by a Scrum team from a release train. Strategy sits in the portfolio as work items of the types Goal and Key result.

## 3 Teams: projects end, teams stay

Your home team is where you belong in the organisation (Delivery and projects, Platform, Field and data, Web and UX, Management, External). A Scrum team is a project with the label Scrum team: multidisciplinary, long-lived, without a budget or finish date, and part of a release train. A team never sits under a project; it delivers for a project through work items, which stay in the project while the team pulls them into its backlog.

## 4 Ways of working

The project attribute Way of working says how a project runs. Each project explains its own on the wiki page Ways of working.

| Way of working | Kind | Used for |
|---|---|---|
| SAFe, SAFe Large Solution | Agile | Portfolios, solution and release trains |
| Scrum, Kanban | Agile | Scrum teams |
| Waterfall (PRINCE2), PM² | Classic | Projects and programs |
| PM²-Agile, Agifall | Hybrid | Projects with classic governance and agile delivery |

## 5 Money

Agile funds the portfolio with one lean budget, with a guardrail per value stream; trains draw a share and teams only show their cost. Waterfall and PM² fund each project or program with a fixed budget and a baseline, released phase by phase at the gates. Hybrid projects keep the fixed budget; the team stays cost only.

## 6 Work items

Every piece of work is a work item in exactly one project, with a type and a status. Each type lives at its own level, and parent and child connect them from goal to sprint.

| Type | Lives in | What it is |
|---|---|---|
| Goal, Key result | Portfolio | Strategy and how it is measured |
| Epic | Portfolio | A large piece of work, ranked by WSJF, with a value stream label |
| Feature | Release train | Fits in one program increment |
| Story, Task, Bug | Scrum team or project | Fits in one sprint or one step of a plan |
| Milestone | Any project | A date to hit |
| Risk, Gate | Projects | ROAM risks and decision points |

## 7 Fields, categories and labels

Standard fields are the same on every work item. Custom fields add more, such as WSJF on an epic; on a project they are called project attributes. A category sorts work items inside one project. A label is the Portfolio level of a project, from a fixed list; Value stream is a label on trains, epics and features.

## 8 Time: releases, sprints and PIs

Releases say what ships when and are the one thing work items are planned into; the instance does not use versions. Sprints are the rhythm of a Scrum team, program increments the rhythm of a release train. Classic projects add phases or stages with gates, and milestones.

## 9 People and roles

Permission roles decide what you may do in a project and are given per project. Job roles, such as product owner, release train engineer or project manager, describe what you are in a way of working; they are shown on the Ways of working page and the overview.

## 10 Views across everything

The global menu looks across all projects: Projects, Portfolios, Goals, Work items, Boards, Timelines, Finances, Resources, People, Releases, Service desk, Reports, Workflows and News. Saved views, dashboards and the favourites star bring you back to what you use most.

## 11 Cheat sheet

Where to start for the most common tasks.

| I want to | Do this |
|---|---|
| Start temporary work | Green + → Project, pick Waterfall, PM², PM²-Agile or Agifall |
| Start a team | Green + → Project → Scrum team, pick Scrum or Kanban and a release train |
| Have a team work on my project | Create the work items in the project; the team pulls them in |
| Know how a project works | Wiki → Ways of working |
