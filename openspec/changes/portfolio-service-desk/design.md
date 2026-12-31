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
| `planniq_desk_requests` (requester, requester name, channel, due at, votes) | stays as `portfoliq_desk_requests`, 1:1 with the work package, keyed by `work_package_id` (unique), plus `requester_email` for a mail requester without an account; `votes` becomes a count kept in step with `portfoliq_desk_votes` | Core has no requester-without-account, channel or service level deadline with a time of day; the work package's author is the system user. |
| who voted for an idea (not in Gina's data) | `portfoliq_desk_votes`: `desk_request_id` (FK cascade), `user_id` (FK cascade), unique pair, timestamps | One vote per person needs the person; core has no votes. Gina's demo counts stay as the starting count. |
| `planniq_desk_requests.solved_by_id` | a core relation "relates to" from the request to the solving work package, labelled "Solved in" on the desk | Core holds relations and shows them on both work packages. Migration: one relation per filled column, then drop the column. |

## What changes against Gina's code

- **Names**: `Portfoliq::`, table `portfoliq_desk_requests`, locale keys `portfoliq.desk.*`. A request shows as `#123`; Gina's `SD-123` key goes (no letter keys). "Work package", never "work item".
- **Routes**: `/service_desk`, `/service_desk/portal` (Gina's `/portal` redirects there, so the plugin does not claim a generic top-level path), `POST /service_desk/:id/assign`, `/link`, `/intake`.
- **Authorisation (ADR-146 decision 6)**: the portal needs `require_login`; it shows only the person's own requests. The desk and its actions need an agent: an administrator or a member with `view_work_packages` in the Service desk project; Take it and Link need `edit_work_packages` there; To Intake needs `add_work_packages` in the project of the Request. A request is found through the Service desk project's visible work packages, never by a bare id.
- **Writes through core services**: filing uses `WorkPackages::CreateService` as OpenProject's system user (`User.system`) and records the requester on the extension record (Ruben, 31 Dec 2026). Nobody gets a role in the Service desk project for filing. Because the system user passes core's permission checks, the plugin checks first, before the create call: the person is signed in and active, the desk is set up, the form's type is one of the six, and the person is under the filing limit (20 requests an hour per person, a `Rack::Attack` rule of the plugin). The journal of the new work package carries the note "Filed for <name> through the request portal" (nl: "Ingediend voor <naam> via het aanvraagportaal"), so core's activity shows who asked. Take it uses `WorkPackages::UpdateService`, not `update_columns`, so the change is journalled and notified. To Intake's description comes from a locale key.
- **Time zone**: working hours are counted in the instance's default time zone (`Setting.user_default_timezone`, else UTC), not always in UTC.
- **Service levels**: the hours per type and priority are the setup's defaults as Gina set them; the setup keeps them as one setting so an administrator can change them later (no page in this change).

## Service level clock (`Portfoliq::Desk`, pure)

- Due at = filed at + the level's working hours (Monday to Friday, 8 to 17). A priority other than High, Normal or Low counts as Normal.
- Left = working hours from now to due, negative after it. State: breached when left ≤ 0; at risk when left ≤ max(1, level / 4); else on time. Words: "3 h left", "30 min left", "Breached 2 h ago".
- Queues of a request: open; mine (assignee is me); unassigned; at risk; breached; approval (an approval chain of `portfolio-intake-and-decisions` is pending on it); ideas (type Idea). Closed requests drop out. Rows sort by time left, then newest.

## Votes on ideas

- The portal lists the open ideas of the Service desk project (subject, #id, votes, status) under "Ideas", newest and most voted first, with Vote (nl: "Stem") or, once voted, Take back my vote (nl: "Trek mijn stem in").
- `POST /service_desk/ideas/:id/vote` and `DELETE` the same, `require_login`; the idea is found among the open work packages of type Idea in the Service desk project, else 404. One vote per person (unique row); voting twice changes nothing; a closed idea answers 422 "Voting is closed for this idea.". The count and the row change in one transaction.
- The desk's Ideas queue and tile show the count; To Intake carries the count into the Request's description.

## Requests by e-mail

### How mail reaches OpenProject

The plugin reads no mailbox. Core's incoming mail handling does: either core's IMAP polling (the operator sets core's incoming mail settings or the `IMAP_*` environment of the OpenProject image) or the mail server piping each mail into core's mail handler (`rake redmine:email:read`, or core's `extra/mail_handler/rdm-mailhandler.rb` posting to core's mail handler endpoint with core's API key). Both end in core's `IncomingEmails::DispatchService`, which already ignores mail from OpenProject's own sender addresses, marks automatic mail (`Auto-Submitted`, `X-Auto-Response-Suppress`), finds the sending user by address and ignores inactive users.

- For senders without an account the operator sets core's option `unknown_user=accept` on the desk's mailbox; core then hands the mail on with the anonymous user, and the desk handler files it as the system user (below). With core's default (`ignore`) only senders with an account reach the desk. docs/user-guide.md "Service desk by e-mail" shows both set-ups.
- Setup keys: `desk_mail_address` (the address people write to, for example `servicedesk@example.org`; empty means mail intake is off), `desk_mail_type` (default the type Service request), `desk_mail_max_bytes` (default 10 MB), `desk_mail_per_sender_hour` (default 10).

### The handler

`Portfoliq::DeskMailHandler` (a subclass of core's `IncomingEmails::Handlers::Base`), registered from `config.to_prepare` with `IncomingEmails::DispatchService.register_handler`, so core asks it first. No core file is prepended. Its `handles?(email, reference:, automated_email:)` answers true only when mail intake is on and either:

- the mail has no object reference and `desk_mail_address` is in its To, Cc or Delivered-To (a new request), or
- its reference points to a work package of the Service desk project (a reply to a request).

Every other mail goes on to core's own handlers unchanged.

### A new request

- Refused, logged once and not filed: automatic mail (core's flag); a mail the receiving server marked as spam (`X-Spam-Flag: YES` or `X-Spam-Status: Yes`; the plugin scores nothing itself); a raw mail larger than `desk_mail_max_bytes`; the eleventh and later mail of one sender address within an hour.
- Requester: the active user whose mail address matches the sender (core's `User.find_by_mail`); otherwise the display name and address of the `From` header in `requester_name` and `requester_email`. A mail from an address that belongs to a locked user is refused, as core does.
- Filed with `WorkPackages::CreateService` as the system user in the Service desk project: type `desk_mail_type`, priority Normal, subject from the mail's subject (cut to 255 characters; "Request by e-mail" when empty, nl: "Verzoek per e-mail"), description from core's cleaned plain text body (core's `cleaned_up_text_body`, so quoted history and signatures go as core strips them). Channel mail, due at from the service level of that type and priority, counted from the moment the handler runs.
- Attachments through core's `add_attachments`, so core's ignored file names and maximum attachment size hold; an attachment core refuses is left out and named in the journal note.
- Journal note "Received by e-mail from <name> <address>" (nl: "Per e-mail ontvangen van <naam> <adres>").
- A confirmation mail to the sender with the #id, the subject and the service level, sent through core's mailer with `Auto-Submitted: auto-replied`, never for a refused mail, at most once per sender per hour. Its References header carries core's work package reference, so a reply comes back to this request.

### A reply

- A reply that references a request adds a comment to it with core's `AddWorkPackageNoteService` as the system user, the comment opening with "<name> wrote by e-mail:" and the cleaned body, and its attachments as above. A reply from someone who is neither the requester (by user or address) nor a member of the Service desk project is refused and logged: only the requester and agents talk on a request.
- A reply to a closed request reopens nothing; it adds the comment and the desk shows it in the request's row as "New reply".

## Not in this change

Phone entry by an agent: the channel exists in the data and the demo, but no form takes a phone call yet.
