## 1. Engine and storage
- [ ] 1.1 `Portfoliq::Flow` as built with its tests; tables renamed; Nextcloud settings dropped with a migration
- [ ] 1.2 Triggers from core's events (`OpenProject::Notifications`), no callbacks in core classes; guarded prepend only where no event exists
## 2. Actions and runs
- [ ] 2.1 Adapter: conditions, approvals through the chain, actions through core's services as the system user with the workflow note; recursion limit
- [ ] 2.2 Nextcloud folder through core's file storage; Element connector masked, environment wins
- [ ] 2.3 Daily round (waits, dates, budgets, PI and sprint ends) once per target; runs page; Test run
## 3. Pages
- [ ] 3.1 List, builder, palette, step settings, draft, delete with the permission checks; e2e; locales en and nl; docs/user-guide.md "Workflows"; CHANGELOG
