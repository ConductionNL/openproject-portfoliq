## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Both pages are the plugin's own pages in core's admin layout, not takeovers: core's role list (`/admin/roles`) and type list (`/types`) stay as they are, and each plugin page links to them ("OpenProject's list" / "Lijst van OpenProject"). No core file is prepended.

## Access

`Portfoliq::AdminController < ApplicationController`, `layout "admin"`, `before_action :require_admin` on every action (ADR-146 Decision 6: a write to instance-wide state). Writes are POST, PATCH and DELETE with core's CSRF protection. Menu items `portfoliq_admin_roles` (under core's "Users and permissions") and `portfoliq_admin_types` (under core's "Work packages"), each `if: ->(_) { User.current.admin? }`.

Routes: `GET /admin/portfoliq/roles`, `POST /admin/portfoliq/roles/standard` (create the missing standard roles), `POST /admin/portfoliq/roles/:id/copy`, `GET /admin/portfoliq/types`, `POST /admin/portfoliq/types`, `PATCH /admin/portfoliq/types/:id`, `DELETE /admin/portfoliq/types/:id`. Gina's `admin/role_overview` and `admin/type_overview` paths, and the older `admin/roles` and `admin/types` redirects in her routes, go; #54 redirects the planniq paths it renames.

## Roles

- The table of standard roles lives in `Portfoliq::Admin::ROLES` (pure Ruby, tested without Rails): group, English name, the ways it fits, and its abilities as keys (`view_project`, `edit_attributes`, `manage_members`, `add_work`, `plan_sprints`, `view_budgets`, ...). `Portfoliq::Admin::PERMISSIONS` maps each key to core permissions. A key that maps to a plugin permission names it; when that permission is not declared on this instance (its change is not built), the key adds nothing and the page says "Comes with <area>" next to it.
- The 24 roles: Portfolio (Portfolio owner, Portfolio manager (PMO), Business owner, Epic owner), Program (Program manager, Solution train engineer, Release train engineer, Product or solution manager, System or solution architect), Project (Project manager, Hybrid project manager, Steering committee or board member, Project assurance, Business manager, Team manager, Project team member), Team (Product owner, Scrum master or team coach, Developer), Other (Administrator, Finance controller, Customer, Supplier or light user, Reader). Dutch names come from `nl.yml`; the role is created in the instance's default language.
- "Create the standard roles" (nl: "Standaardrollen aanmaken"): for each role without a key in `portfoliq_keys` (`role.<key>`), adopt a `ProjectRole` of that name if one exists (its permissions untouched) or create it with its permissions through core's `Roles::CreateService`; store the key. Safe to run again. The page lists what it made and what it adopted.
- "Copy as custom role": a `ProjectRole` named "<name> (custom)", then "(custom 2)" and so on, with the same permissions, made through core's service; then core's role editor opens on it with the flash "<name> was made. Change its permissions in OpenProject's role editor."
- "Given to": the names of the users who hold the role in any project, at most ten, then "and <n> more".
- The steering committee and project board cards of `portfolio-ways-of-working` and `portfolio-stages-and-logs` match roles by name; once a role has a key they match by key first.

## Types

- `Portfoliq::Admin::TYPES`: group, name, what it is, under, holds, and the workflow's statuses, for: Strategy (Goal, Key result, Request), Agile (Epic, Capability, Feature, User story, Impediment, Retrospective action), Every project (Task, Bug, Milestone, Service request), Classic (Deliverable), Logs (Risk, Issue, Decision, Change request). Gina's "ID format" and "example" columns (G-n, KR-n.n and so on) go: a work package is shown by core's numeric #id. Each row shows the instance's type of that setup key, or of that name when no key exists, with its colour, or "Not on this instance" (nl: "Niet op deze installatie").
- The setup of the changes that need a type creates it and stores its key; this page does not create standard types.
- New type: `WorkPackageTypes::CreateService` with name, colour, `copy_workflow_from` the chosen type and `enabled_in_new_projects`; then the type is switched on in every project that has the source type; then a `portfoliq_type_details` row. When the detail row does not save, the type is destroyed again and the form shows the errors.
- Edit: name and colour through core's `WorkPackageTypes::UpdateService`, the details on the extension row.
- Delete: refused with "<name> has work packages, so it stays. Move them to another type first." while any work package has the type; otherwise the type is taken out of its projects and destroyed through core, and the detail row goes with it (foreign key cascade).

## Storage

- `portfoliq_type_details`: `type_id` (unique, FK to `types`, `ON DELETE CASCADE`), `group` string not null (`strategy`, `agile`, `every`, `classic`, `logs`, `custom`), `what` string, `under` string, `holds` string, timestamps. One row per type made on this page; the standard types' descriptions are in code.
- Migration from Gina's table: after #54 has renamed `planniq_custom_types` to `portfoliq_custom_types`, one reversible migration renames it to `portfoliq_type_details`, removes the unique index on `prefix` and the `prefix` column (the down migration restores the column empty, so it can be rolled back but the prefixes are not kept), and keeps every row and its `type_id`.
- Roles: core `ProjectRole` only, remembered by key.

## Gina's code

Start from (planniq names until #54): `lib/open_project/planniq/admin.rb`, `admin_pages.rb`, `app/controllers/planniq/admin_controller.rb`, `app/models/planniq/custom_type.rb`, `app/views/planniq/admin/roles.html.erb`, `types.html.erb`, migration `20261106170000_planniq_custom_types.rb`, the admin menu items in `engine.rb`, routes `admin/role_overview` and `admin/type_overview`, locale keys `planniq.admin.roles` and `planniq.admin.types`. `CustomType`'s prefix validation reads `ItemKeys`, which #55 removes; this change removes the dependency.
