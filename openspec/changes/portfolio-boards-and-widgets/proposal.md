## Why

Gina's twin lets every person shape what they look at: drag any widget, card or tile to a size, pick their own widgets on a project's overview with a text of their own, build boards across projects and save them, share a board with people or by a link, and save and share report dashboards (her ADRs 0022 and 0039; boards OpOverviewWidgets, OpWidgets, OpProjectOverview, OpBoards, OpReports). She built it all in planniq. The existing changes stop short of it: `portfolio-global-modules` draws the boards across projects and Reports without saving anything ("No saved dashboards in this change"), and `portfolio-ways-of-working` puts a frame above core's overview grid without personal widgets. Epic #2 lists this code under "Widgets everywhere, dragged sizes, saved and shared boards".

Ruben decided on 30 Dec 2026 to plan this code now, as built and amended to our rules.

## What Changes

- **Dragged sizes**: every widget, card and tile marked resizable can be dragged by its corner, or sized from the keyboard, to a width and height; the size is kept per person and per page (tab included) and lies over what the page draws. "Reset size" puts it back.
- **My widgets on a project's overview** (nl: "Mijn widgets"): a section between the overview frame and core's grid with widgets the person chose from "Add widget", offered by what the project is (portfolio, train, team, staged, phased, other), with a start set per kind, in four sizes (a third, half, two thirds, full), in their own order and with their own title. Core's grid below stays the project's shared layout, edited as core allows.
- **Text widget**: a text of the person's own about the project, written in place.
- **Saved boards** on the boards across projects (`/boards/all`, `portfolio-global-modules`): New board and Save as new board keep a board with its scope (all projects, my work, one project), cards (work packages or projects), columns by a field, swimlanes by a field, row style, dependencies, filter and hidden columns and rows; Save, star, share with everyone, Delete. A saved board is a tab of the page.
- **Sharing a board** with people as viewer or editor, and by link: off, for contributors (sign in and you are added as editor), or a read-only public page when an administrator allows public board links. Sharing a default tab with someone saves it as a board first.
- **Saved report dashboards** on Reports (`portfolio-global-modules`): New dashboard, Add widget, drag to reorder and size, Save as, star, share with everyone or with the members of a project, Delete.

## Enterprise features needed

None.

## Impact

- Tables, each for data core has no place for: `portfoliq_widget_sizes` (person and page), `portfoliq_project_layouts` (person and project: widgets and text, extension keyed by core's project and user ids), `portfoliq_saved_boards`, `portfoliq_saved_board_members`, `portfoliq_dashboards`. Gina's `planniq_board_shares` and `planniq_project_texts` are folded in and dropped. Data migration in design.md.
- Stars of dashboards move from a key in core's user preferences to `portfoliq_person_settings` (`portfolio-home`).
- `Portfoliq::WidgetSizes`, `Portfoliq::ProjectWidgets`, `Portfoliq::WidgetBoards`, `Portfoliq::WidgetCharts`, `Portfoliq::BoardFields` (pure), controllers `WidgetSizesController`, `ProjectWidgetsController`, `SavedBoardsController`, `SharedBoardsController`, the dashboard actions of `ReportsController`; the script `widget_resize.js`.
