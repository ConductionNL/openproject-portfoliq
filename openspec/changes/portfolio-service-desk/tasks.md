## 1. Storage
- [ ] 1.1 Setup keys for the Service desk project, the six types and the service levels
- [ ] 1.2 `solved_by_id` to a core relation, with the data migration; extension table keyed by the work package
## 2. Portal and desk
- [ ] 2.1 Portal under `/service_desk/portal`: six forms, own requests, filing as the system user through core's create service with the requester recorded and the checks before it, filing limit, `#id` answer
- [ ] 2.2 `Portfoliq::Desk` in the instance's time zone; desk queues, filters, tiles, sort
- [ ] 2.3 Take it, Link, To Intake with the permission checks of design.md; e2e; locales en and nl; docs/user-guide.md "Service desk"; CHANGELOG
## 3. Votes
- [ ] 3.1 Table `portfoliq_desk_votes`; Vote and Take back my vote on open ideas in the portal; count kept in step
## 4. Mail
- [ ] 4.1 Setup keys `desk_mail_address`, `desk_mail_type`, `desk_mail_max_bytes`, `desk_mail_per_sender_hour`; `requester_email`
- [ ] 4.2 `Portfoliq::DeskMailHandler` in core's handler registry: new requests, requester mapping, spam, size, automatic and flood refusals, attachments, confirmation mail
- [ ] 4.3 Replies as comments for the requester and agents; tests with `.eml` fixtures; docs/user-guide.md "Service desk by e-mail" (IMAP and pipe set-ups, `unknown_user=accept`)
