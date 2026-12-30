## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). A request is a core work package, so core's lists, filters, notifications, comments and attachments work on it unchanged. The plugin adds the portal, the desk page with its queues, and the service level clock.

## Gina's code (planniq names until #54)

- `lib/open_project/planniq/desk.rb` (rules, pure), `desk_page.rb` (loader, portal, links, intake, seed)
- `app/controllers/planniq/service_desk_controller.rb`; views `app/views/planniq/service_desk/index.html.erb`, `portal.html.erb`
- Model `Planniq::DeskRequest`; migration `*_planniq_desk_requests.rb`; demo rows in `db/demo/service_desk.yml` loaded by `demo.rb`
- Tests `test/desk_test.rb`, `test/e2e/specs/service-desk.spec.js`

## Storage

| Gina's data | Decision | Why |
|---|---|---|
| The request itself | a core work package of one of the six plugin-created types in the Service desk project (as built) | Core holds it. |
| `planniq_desk_requests` (requester, requester name, channel, due at, votes) | stays as `portfoliq_desk_requests`, 1:1 with the work package, keyed by `work_package_id` (unique) | Core has no requester-without-account, channel or service level deadline with a time of day. |
| `planniq_desk_requests.solved_by_id` | a core relation "relates to" from the request to the solving work package, labelled "Solved in" on the desk | Core holds relations and shows them on both work packages. Migration: one relation per filled column, then drop the column. |

## What changes against Gina's code

- **Names**: `Portfoliq::`, table `portfoliq_desk_requests`, locale keys `portfoliq.desk.*`. A request shows as `#123`; Gina's `SD-123` key goes (no letter keys). "Work package", never "work item".
- **Routes**: `/service_desk`, `/service_desk/portal` (Gina's `/portal` redirects there, so the plugin does not claim a generic top-level path), `POST /service_desk/:id/assign`, `/link`, `/intake`.
- **Authorisation (ADR-146 decision 6)**: the portal needs `require_login`; it shows only the person's own requests. The desk and its actions need an agent: an administrator or a member with `view_work_packages` in the Service desk project; Take it and Link need `edit_work_packages` there; To Intake needs `add_work_packages` in the project of the Request. A request is found through the Service desk project's visible work packages, never by a bare id.
- **Writes through core services**: filing uses `WorkPackages::CreateService` as the requester (the portal grants `add_work_packages` through a role the setup gives every signed-in user in the Service desk project, or the plugin creates as the system user and records the requester; the choice is the setup's "Portal role"), Take it uses `WorkPackages::UpdateService`, not `update_columns`, so the change is journalled and notified. To Intake's description comes from a locale key.
- **Time zone**: working hours are counted in the instance's default time zone (`Setting.user_default_timezone`, else UTC), not always in UTC.
- **Service levels**: the hours per type and priority are the setup's defaults as Gina set them; the setup keeps them as one setting so an administrator can change them later (no page in this change).

## Service level clock (`Portfoliq::Desk`, pure)

- Due at = filed at + the level's working hours (Monday to Friday, 8 to 17). A priority other than High, Normal or Low counts as Normal.
- Left = working hours from now to due, negative after it. State: breached when left ≤ 0; at risk when left ≤ max(1, level / 4); else on time. Words: "3 h left", "30 min left", "Breached 2 h ago".
- Queues of a request: open; mine (assignee is me); unassigned; at risk; breached; approval (an approval chain of `portfolio-intake-and-decisions` is pending on it); ideas (type Idea). Closed requests drop out. Rows sort by time left, then newest.

## Not in this change

Mail intake (channel mail) and phone entry by an agent: the channels exist in the data and the demo, but no inbox reads mail and no form takes a phone call yet. Votes show on ideas, but no one can cast one yet; a vote action is a question for Ruben (see the story).
