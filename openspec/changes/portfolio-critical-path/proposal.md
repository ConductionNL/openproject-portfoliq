## Why

A project manager of a classic project needs to know which work packages cannot slip a day without moving the end of the project. OpenProject's Gantt draws dates and follows relations but has no critical path. Gina worked it out from the dates and the follows relations and showed it on her Gantt board (OpGantt). `portfolio-roadmaps` left it out ("The critical path Gina computes for the Gantt: not in this change"); Ruben decided on 30 Dec 2026 to plan her further modules now. This change adds it, as built and amended to our rules.

## What Changes

- **Critical path** on core's Gantt of a project (nl: "Kritiek pad"): a toggle next to core's Gantt views. On, the critical work packages are marked in the danger colour in the table and the chart, with the line "<n> work packages on the critical path, ending <date>". Off by default; the choice is kept in the URL.
- **The rule**: going back from the latest finish of the project, a work package's latest finish is the latest start of what follows it, less one day; a work package with no room left, or already too late, is critical. Only leaf work packages with a due date count (a parent takes its dates from its children); a missing start counts as its due date.
- **An endpoint** `GET /projects/:project_id/critical_path` answering JSON `{ ids, count, finish }` from the work packages the person may see, for the toggle and for openproject-thematiq's Gantt chips.
- It reads only core data: work package dates, parents and follows relations. Nothing is stored.

## Enterprise features needed

None.

## Impact

- `Portfoliq::CriticalPath` (pure), the `critical_path` action, a view hook on core's Gantt page that adds the toggle and its script, and the `critical-path` meta tag with the endpoint address. openproject-thematiq's Gantt chips (shell-navigation) may show the toggle as a chip when the tag is present; that is a story there.
- `portfolio-roadmaps` keeps core's Gantt untouched apart from this toggle.
