## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). These five pages are core pages drawn again; they read core data only and write nothing of their own. They do not need the area's setup, except for the user attributes they read, which they find by setup key and skip when the key is missing.

## Which plugin owns which page

| Page | Owner | Why |
|---|---|---|
| Top bar, account menu, quick add (+), create dialog, Home, project menu, menu on Notifications | openproject-thematiq | already built there (`Shell::TopBar`, `Shell::AccountMenu`, `Shell::CreateDialog`, `Shell::Home`, `Shell::ProjectMenu`, change `shell-navigation`) |
| Account settings page, project Activity, project Members, the Notifications list, Administration overview | openproject-portfoliq (this change) | built by Gina in planniq; thematiq does not touch these actions |

No core action is prepended by both plugins. thematiq's `shell-navigation` draws the global menu and core's filters as pills on Notifications; this change replaces only the list in the page body and leaves core's menu to thematiq. thematiq maps `admin#index` to its `manage_design` permission; this change renders the overview for whoever reaches that action and shows them only the cards their rights cover.

## Overrides (ADR-146 Decision 9)

Each page is a module prepended to one core controller and installed from `config.to_prepare` through `install!`, which first checks `Portfoliq::CoreGuard` (SHA-256 of the core controller and the core view it replaces). The prepended action renders the plugin's view and returns; it calls `super` when the takeover is switched off, the guard tripped, `params[:classic]` is present, or the request is not HTML.

| Page | Core action | Guarded core files |
|---|---|---|
| Account settings | `MyController#account` | `app/controllers/my_controller.rb`, `app/views/my/account.html.erb` |
| Activity | `ActivitiesController#index` (with a project, not Atom) | `app/controllers/activities_controller.rb`, `app/views/activities/index.html.erb` |
| Members | `MembersController#index` | `app/controllers/members_controller.rb` |
| Notifications | `NotificationsController#index` (HTML, not a Turbo frame) | `app/controllers/notifications_controller.rb` |
| Administration overview | `AdminController#index` | `app/controllers/admin_controller.rb`, `app/views/admin/index.html.erb` |

Gina's code adds `before_action` callbacks through `include` on the core controllers and prepends `Notifications::Menu`; both go. The menu prepend is not replaced: core's menu stays.

Plugin setting `portfoliq_takeovers` (admin page of the plugin, "Pages drawn by Portfoliq" / "Pagina's van Portfoliq"): one switch per page, all on by default.

## Account settings

- Profile: first name, last name, e-mail, then the user attributes Job title, Location, Working time and Skills (setup keys `job_title`, `location`, `working_time`, `skills`; created by the setup as `UserCustomField` text fields when missing, an existing one of the same name and format adopted). Saved through core's `my/account` update action, so core's validation and permissions hold.
- E-mail is read only with the note "Managed by your sign-in provider" (nl: "Beheerd door je inlogdienst") when the user signs in through an identity provider (core's `identity_url` set); otherwise core's field.
- Cards with a summary and a Change link to core's page: Notifications (on or off for Mentions, Work packages assigned to me, Date alerts, News of my projects and teams, Every change in my projects, from the user's global `NotificationSetting`), Appearance and accessibility (`/my/interface`), Security (`/my/password`, `/my/access_tokens`, sessions), Language and time (`/my/locale` or core's settings page).
- Gina's copy "Comes from Keycloak" and "work items" are replaced as above.

## Activity

- Pills: Work packages, Wiki, Spent time, News, Meetings, Project details, Documents, each only when the module is on; they set core's own `event_types` parameters, so core's fetcher and permissions decide.
- Per day a card titled with the day ("Today" for today), a row per event: the kind, the title (a work package as "#123 subject"), "By <name> at <time>", and up to three changes from the journal as plain sentences (core's `render_detail(html: false)`).
- The period is core's (`from`, `to`); Previous and Next move it as core's page does. At most 60 events per page.

## Members

- Rows: the project's direct user members (`Member.where(project:, entity_id: nil)`), sorted by name. Organisation from the user attribute with setup key `organisation` (a list or text `UserCustomField` "Organisation" / "Organisatie").
- Pills: All, one per organisation with its count, Invited. Search matches every word in name and organisation. Filter and search are in the URL.
- "What a role allows": a short text per standard role group from `portfolio-roles-and-types`, with a link to the Roles page for administrators.
- Edit roles, Invite a member and Add a group open core's own pages and dialogs. Shown only with `manage_members` in the project.
- Resend: POST `/projects/:project_id/members/:user_id/resend` (`Portfoliq::MemberInvitesController#resend`), `before_action :find_project` and `authorize` with `manage_members`; the member must belong to that project and be invited; core's `UserInvitation.reinvite_user` sends it. Flash "A new invitation went to <name>." or "No invitation could go to <name>."

## Notifications

- The list: the person's notifications that core shows in the centre (`read_ian` not null), newest first, at most 200, honouring core's filter parameters (`filter=reason` with core's reason names, `filter=project`), plus `group_by` = day (default), project or reason.
- A row: unread marker, the actor's avatar or initials, a title from the reason ("Anke mentioned you", "Anke assigned you", "Due today", "Anke set it to in progress", "Anke commented", "Anke updated it"), the text (the comment, up to 200 characters, or the subject; for a date alert "<subject> is due on <day>"), "#<id> <subject>", the project and what it was (date alert, status, comment), and the action Reply (mention) or Open.
- Mark as read and Mark all as read call core's API (`POST /api/v3/notifications/:id/read_ian`, `POST /api/v3/notifications/read_ian`), so no controller of the plugin's own.
- Gina's empty "From Nextcloud" groups (files, calendar, talk) are not drawn: nothing fills them yet.

## Administration overview

- Cards, each only with its lines that exist on this instance: Users and permissions (active users and open invitations, groups, roles), Work packages (types, statuses, workflows), Authentication (sign-in providers by name or "Passwords", session limit), File storages (the first Nextcloud host or "Not connected", project folders), Code (Forgejo host and repositories, only when `portfolio-delivery` is configured), Design (the active design system, only with openproject-thematiq), Plugins (Portfoliq, Thematiq, Backlogs on or off).
- Under the cards: the five latest changes administrators and people with global roles made to projects ("<who> changed <project> at <time>").
- An administrator sees every card. Someone else who reaches `admin#index` sees only the lines their global permissions cover (`manage_user`, `create_user` for users; `manage_placeholder_user` for placeholders; the global permissions other portfoliq changes declare, for their own lines); with none, core's page renders.

## Create dialog: what goes to openproject-thematiq

Gina's dialog offers the work packages of the project and its ancestors as possible parents, leaving out the register types (Risk, Issue, Decision, Change request, Impediment, Retrospective action, Service request), and preselects the person as assignee when they may be assigned. Where thematiq's `Shell::CreateDialogFields` lacks this, it is a request on ConductionNL/openproject-thematiq, not code here. The types are found by setup key, never by name.

## Gina's code

Start from (planniq names until #54): `lib/open_project/planniq/account_page.rb`, `activity_page.rb`, `members_page.rb`, `notifications_page.rb`, `admin_overview.rb`, `new_work_item_hooks.rb`; `app/controllers/planniq/member_invites_controller.rb`, `notifications_controller.rb`, `new_work_items_controller.rb`; views `app/views/planniq/account/`, `activity/`, `members/`, `notifications/`, `admin/overview.html.erb`, `new_work_items/`; routes `members/:user_id/resend`, `notifications/:id/read`, `new_work_item`, `new_work_item/options`; locale keys `planniq.account`, `planniq.activity`, `planniq.members`, `planniq.notifications`, `planniq.admin.overview`, `planniq.new_work_item`.

`new_work_item_hooks.rb` also renders three partials that are not in this change: `new_projects/global` (the New project dialog, `portfolio-ways-of-working`), `work_item_pane/pane` (a click on a work package opens it on the right) and `project_icons/icons` (a project's way of working as an icon before its name). They need their own decision.

## Storage

No tables. The user attributes are core `UserCustomField`s found by setup key.
