## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Builds on `portfolio-global-modules` (the boards across projects at `/boards/all` and Reports) and on the overview frame of `portfolio-ways-of-working`. Home's blocks, their order and Simplified mode are `portfolio-home`'s; the dragged sizes of this change apply on Home too.

## Core grids first

Core keeps three kinds of widget grid (`Grids::Grid`): My page (one per person), a project's Overview (one per project, edited by whoever has `manage_overview`), and boards (`Boards::Grid`, per project). They stay the store for what they hold:

- My page stays core's grid; thematiq's Home renders it (`portfolio-home`).
- A project's Overview keeps core's grid as the project's shared layout below the frame. The plugin's widgets are not added to core's grid: core renders its grid widgets in its Angular frontend from a fixed registry, and core has no per-person layout of a project's overview. So "My widgets" is a section of its own between the frame and core's grid, stored per person and project.
- Project boards stay core's `Boards::Grid`. A saved board across projects has no core equivalent (core's boards belong to one project and have columns by status, assignee, version, subproject, parent or manual only), so it is the plugin's own row.
- Report dashboards have no core equivalent (core's grids have no type for a dashboard across projects), so they are the plugin's own rows.

## Dragged sizes

- `widget_resize.js` (plugin asset) finds elements with `data-resizable="<key>"` and gives each a corner handle. The handle is a button ("Resize <title>" / "Grootte van <title> wijzigen"): arrow keys change width and height by one step (a column of a grid, or 10 % of a column without a grid, and 40 px), Escape cancels, Enter keeps. A menu entry "Reset size" (nl: "Standaardgrootte") removes the person's size.
- A size has any of: `span` 1 to 24 columns, `width` 10 to 100 %, `height` 40 to 2400 px; anything else is dropped. At most 200 keys per page; keys up to 120 characters; the page is the path plus `?tab=` when a tab is open, up to 255 characters.
- `PUT /widget_sizes` (`Portfoliq::WidgetSizesController#update`, `require_login`): writes only the signed-in person's row. An empty size removes the key; an empty page removes the row.
- The sizes reach the page in the head (`view_layouts_base_html_head`, a `meta` element with the JSON and the address), so a widget has its size before it shows.
- Gina's hook also emits the Gantt critical path address; that belongs to `portfolio-critical-path`, not here.

## My widgets on a project's overview

- `Portfoliq::ProjectWidgets` (pure): the catalogue of widget keys with a category and default size, what each kind of project offers, and the start set per kind: portfolio (project health, strategic goals, lean budget), train (project health, PI objectives, PI features), team (project health, current sprint, burndown), staged (project health, stages, earned value), phased adds Phases, simple (work table, overdue, members), other (project health, milestones, risks). The kind comes from the project's level and way of working (`portfolio-ways-of-working`).
- A widget whose area is not on in the project, or whose change is not built, is not offered (for example the delivery widgets need `portfolio-delivery`, goals need `portfolio-goals`). Each widget shows only what the person may see (`visible` scopes, `view_budgets` for money).
- Add widget opens a picker by category; ticking and Close keeps exactly the ticked ones. A widget added later sits under the others until moved. Drag to reorder (and keyboard: Move up, Move down in the widget's menu), size from the four sizes, rename (up to 80 characters), remove.
- Routes: `PUT /projects/:project_id/my_widgets/layout`, `POST /projects/:project_id/my_widgets`, `POST /projects/:project_id/my_widgets/text`. `before_action :find_project` with `Project.visible`, and `authorize` with `view_project`. Each writes only the signed-in person's row.
- Widgets the frame or core's grid already show are not repeated by default.
- The sprint board and meetings calendar widgets (`Portfoliq::WidgetBoards`) and the burndown and velocity charts (`Portfoliq::WidgetCharts`) are pure and tested without Rails. Status names that drive columns (On hold, In progress, In development, In review) are found by setup key once the setup has keys for them, not by name.

## Text widget

The widget Text (nl: "Tekst") holds the person's own text about the project, up to 20,000 characters, rendered through core's formatter (no raw HTML). Empty removes it. Only the person sees it.

## Saved boards

- On `/boards/all`, after the default tabs, a tab per saved board the person sees: their own, the ones shared with everyone, the ones shared with them. Starred boards also show in the person's Saved list of the global menu.
- Settings: scope `all`, `mine` or `p<project id>` (a project the owner may see), cards `work_packages` or `projects`, columns by and lanes by a field (work packages: status, type, assignee, project, team, train, portfolio, PI, version, priority, due; projects: project status, kind, way of working, portfolio; lanes also "none"), row style (side or bar), dependencies on or off, a filter (per facet the values switched off, at most 20 facets and 100 values), hidden columns and rows.
- Every person sees on a saved board only the work packages and projects they may see themselves (`visible` scopes); a board shows no more because its owner sees more.
- Owner: Save, rename, star, share with everyone, share with people, link, Delete. Someone it is shared with as editor: Save (scope, columns, lanes, filter), not the name, sharing or star. Viewer: sees it. Every write checks this on the server and answers 403 otherwise.
- Routes: `POST /saved_boards`, `PATCH /saved_boards/:id`, `PATCH /saved_boards/:id/share`, `DELETE /saved_boards/:id`, `require_login`; the board is loaded through `SavedBoard.visible_to(User.current)`.
- Sharing a default tab (All projects, My work and the others) with a person saves it as a board owned by the sharer with the current settings and adds the person; there is no second kind of share.

## Board links

- Link mode `off` (default), `contributors` or `public`.
- Contributors: `GET /shared_boards/:token` asks to sign in, then adds the person as editor and opens the board. They see only what they may see.
- Public: only when an administrator switched on "Allow public board links" (plugin setting `portfoliq_public_board_links`, off by default; nl: "Openbare bordlinks toestaan"). The page is read only, without an account, and shows the cards the owner sees at that moment, with #id, subject, type, status, project and assignee name only. Switching the setting off makes every public link answer 404 at once, and the owner's link mode shows "Public links are off on this instance".
- The controller is a public endpoint (ADR-146 Decision 7): it carries `# public-endpoint: shared board links`, answers GET and HEAD only, stores only a SHA-256 digest of the token (the token is shown once when made, and again only by making a new one), compares with `ActiveSupport::SecurityUtils.secure_compare`, is throttled per source (a `Rack::Attack` rule of the plugin), and answers 404 for an unknown token, a board whose link is off, or public links switched off.

## Saved report dashboards

- On Reports: the person's dashboards, the ones shared with everyone, and the ones shared with a project they can see; starred first. A dashboard has a name (up to 120 characters), widgets in order with a size and an own title, and optionally a project whose figures it shows.
- New dashboard, Add widget, drag to reorder and size (saved on every change), Save (marks the moment), Save as (a copy of one's own), star, share, Delete.
- Share with everyone: administrators only. Share with a project's members: users with `edit_project` in that project. Edit and delete: the owner or an administrator. Every action loads the dashboard through `visible_to` and checks this before it acts.
- The same table carries the finance dashboards of `portfolio-finances` (column `area`); this change specifies only the Reports ones.

## Storage

| Table | Keyed by | Columns |
|---|---|---|
| `portfoliq_widget_sizes` | `user_id` + `page` (unique) | `sizes` jsonb |
| `portfoliq_project_layouts` | `project_id` + `user_id` (unique), FKs cascade | `layout` jsonb (key, size, title, tail), `text` text |
| `portfoliq_saved_boards` | id; `user_id` owner (FK cascade) | name, scope, cards, columns_by, lanes, row_style, dependencies, filters jsonb, shared, favourite, link_mode, `token_digest` |
| `portfoliq_saved_board_members` | `saved_board_id` + `user_id` (unique), FKs cascade | role (`view`, `edit`) |
| `portfoliq_dashboards` | id; `user_id`, `project_id` optional (FKs cascade) | name, area, shared, layout jsonb |

Migration from Gina's tables, after #54 has renamed `planniq_*` to `portfoliq_*` (one reversible migration each, with a migration test):

- `portfoliq_project_texts` → the `text` column of `portfoliq_project_layouts` (a layout row is made where only a text existed); the table is dropped.
- `portfoliq_board_shares` → for each share, a saved board owned by `from_user` with the scope and fields read from its `tab` and `query`, and the receiver as member with its role; the table is dropped.
- `portfoliq_saved_boards.share_token` → `token_digest` (SHA-256 of the token, so existing links keep working); `link_mode` `flat` becomes `public`, `members` becomes `contributors`. Public links stay closed until an administrator allows them.
- `portfoliq_saved_boards.cards` `items` becomes `work_packages`.
- `portfoliq_widget_sizes`, `portfoliq_dashboards`, `portfoliq_saved_board_members`: kept as they are.
- Starred dashboards: the ids under core's user preference key `planniq_starred` move to `starred_dashboards` in `portfoliq_person_settings`, and the preference key is removed.
- Gina's `planniq_home_layouts` is `portfolio-home`'s (Home blocks and Simplified mode); it is not migrated here.

## Gina's code

Start from (planniq names until #54): `lib/open_project/planniq/widget_sizes.rb`, `widget_size_hooks.rb`, `widget_boards.rb`, `widget_charts.rb`, `project_widgets.rb`, `board_fields.rb`, the saved board parts of `agile_pages.rb`, `reports.rb`, `reports_page.rb`; controllers `widget_sizes_controller.rb`, `project_widgets_controller.rb`, `saved_boards_controller.rb`, `shared_boards_controller.rb`, `board_shares_controller.rb`, the dashboard actions of `reports_controller.rb`; models `widget_size.rb`, `project_layout.rb`, `project_text.rb`, `saved_board.rb`, `saved_board_member.rb`, `board_share.rb`, `dashboard.rb`; views `app/views/planniq/overviews/_widgets.html.erb`, `shared_boards/show.html.erb`, the saved board partials under `app/views/planniq/boards/`; migrations `*_planniq_widget_sizes`, `*_planniq_project_layouts`, `*_planniq_project_texts`, `*_planniq_saved_board*`, `*_planniq_board_shares`, `*_planniq_dashboards`, `*_planniq_dashboard_area`.

Gina's flat link renders the board as its owner without an account (`User.execute_as(owner)`) and finds the board by the plain token; both change as above.
