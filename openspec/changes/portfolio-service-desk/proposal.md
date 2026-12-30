## Why

A municipality or a department runs projects and also answers requests: an incident, a request for access, a question, an idea. When those arrive by mail and spreadsheet, nobody sees the service level running out or which project solves a request. Gina built a service desk into planniq (her board OpServiceDesk and ADR 0033): a portal where every signed-in person files a request, and a desk with queues and SLA times for the people who work it. Ruben decided on 30 December 2026 to plan her extra code. This change describes the service desk as Gina built it, amended to our rules.

## What Changes

- **Requests are work packages**: of the types Incident, Access, Service request, Change, Idea and Question, in a Service desk project the setup makes. Each has a small extension record: who asked (a user, or a name for a caller without an account), the channel (portal, mail, phone), when its service level is due, and its votes.
- **Request portal** (nl: "Aanvraagportaal"): every signed-in person picks one of six forms (Report a problem, Ask for access, Ask for a service, Propose a change, Share an idea, Ask a question), each showing its service level, and sees their own requests with their status. A filed request answers with its `#id`.
- **Service desk** (global menu, nl: "Servicedesk"), for administrators and members of the Service desk project: queues All open, Assigned to me, Unassigned, SLA at risk, SLA breached, Waiting for approval and Ideas with counts; filters on type, priority and SLA state; a row per request with #id, subject, requester and channel, type, priority, SLA (time left or breached ago), assignee, status and the work package that solves it; tiles SLA breached, Unassigned and Ideas with their votes.
- **Service levels in working hours**: per type and priority (Incident High 4 h, Normal 16 h, Low 40 h, and so on), counted Monday to Friday, 8 to 17 in the instance's time zone. At risk when a quarter of the level or one hour is left, whichever is more; breached when none is left.
- **Actions**: Take it (assign to me), Link to the work package that solves it (a core relation), To Intake (an idea becomes a Request work package in `portfolio-intake-and-decisions`, related to the idea).

## Enterprise features needed

None.

## Impact

- Table `portfoliq_desk_requests` (renamed from `planniq_desk_requests` by #54), keyed by the work package; its `solved_by_id` column moves to a core work package relation (see design.md).
- Setup keys for the Service desk project, the six types and their service levels.
- `Portfoliq::Desk` (pure), `Portfoliq::DeskPage`, `Portfoliq::ServiceDeskController`.
