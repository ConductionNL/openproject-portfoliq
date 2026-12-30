## Why

Gina drew five of OpenProject's own pages again for her twin: account settings (OpAccount), a project's activity (OpProjectActivity), a project's members (OpMembers), notifications (OpNotifications) and the administration overview (OpAdmin). She built all five in her planniq plugin, together with a create dialog for work packages. None of it is in a change yet, so nobody may build on it (epic #2, "Extra code that no story covers").

Ruben decided on 30 Dec 2026 to plan this code now: describe the behaviour as built, amended to our rules (ADR-146: core overrides only through a guarded prepend, permissions before the action, English and Dutch, "work package" and core's numeric #id).

## What Changes

- **Account settings** (`/my/account`): one page with Profile (first name, last name, e-mail, and the user attributes Job title, Location, Working time, Skills), and cards for Notifications, Appearance and accessibility, Security, and Language and time that summarise core's settings and link to core's pages for them. The profile saves through core's own form action.
- **A project's Activity**: pills that choose what shows (Work packages, Wiki, Spent time, News, Meetings, Project details, Documents) and per day a card with a row per event and up to three of its changes as sentences. The events are core's, from core's activity fetcher.
- **A project's Members**: pills per organisation (a user attribute Organisation) and Invited, a search on name and organisation, a table with name, organisation, roles, state (active or invited) and member since, "What a role allows", and for whoever may manage members: Edit roles (core's page), Invite a member, Add a group (core's dialogs), and Resend for an open invitation.
- **Notifications**: core's list drawn as OpNotifications draws it: one list by day (or by project, or by reason), each row with who did what, the text, the work package by #id and subject, and an action (Reply for a mention, Open otherwise). Core's menu and filters stay; openproject-thematiq draws them (shell-navigation). Marking read uses core's API.
- **Administration overview** (`/admin`): a card per area with what is set up there, each line a link to its page: Users and permissions, Work packages, Authentication, File storages, Code (only when `portfolio-delivery` is set up), Design (only with openproject-thematiq), Plugins. Someone with only some global administration rights sees only the cards and lines of those.
- Every takeover is a guarded `Module#prepend` on core's controller action (ADR-146 Decision 9). With a guard tripped, or with `?classic=1`, core's page renders. An administrator switches each takeover off under the plugin's settings.
- **Not taken over here: the create dialog.** openproject-thematiq already sends the quick add (+) to core's own create dialog with parent, assignee, priority and dates (`Shell::CreateDialog`, `Shell::CreateDialogFields`). Gina's second dialog (`NewWorkItemsController`, the `new_work_items` partials) is removed; what it does that thematiq's does not is listed in design.md as a request to thematiq.

## Enterprise features needed

None. Every page works on Community. Core's own Enterprise features on these pages (for example group sharing) stay as core draws them.

## Impact

- Code: `Portfoliq::AccountPage`, `Portfoliq::ActivityPage`, `Portfoliq::MembersPage`, `Portfoliq::NotificationsPage`, `Portfoliq::AdminOverview`, each with an `install!` behind `Portfoliq::CoreGuard`; `Portfoliq::MemberInvitesController`; views under `app/views/portfoliq/`.
- Removed: `Planniq::NotificationsController` (core's API marks read), `Planniq::NewWorkItemsController`, `NewWorkItemHooks` partials `new_work_items/dialog` and `new_work_items/head`, and the routes `new_work_item`, `new_work_item/options`, `notifications/:id/read`.
- Setup keys (`portfoliq_keys`) for the user attributes Organisation, Job title, Location, Working time and Skills.
- No tables.
