## 1. Guarded takeovers
- [ ] 1.1 `Portfoliq::CoreGuard` entries for the five core controllers and views; `install!` per page as a prepend, with the fallback to `super` (guard, switch, `classic=1`, non-HTML); a test that a changed checksum installs nothing
- [ ] 1.2 Plugin setting `portfoliq_takeovers` with one switch per page on the plugin's admin page

## 2. Account and Activity
- [ ] 2.1 Setup keys for Job title, Location, Working time, Skills; Account settings page saving through core's form; cards linking core's pages; read-only e-mail for identity provider users
- [ ] 2.2 Activity page on core's fetcher: pills, day cards, changes as sentences, #id and subject

## 3. Members
- [ ] 3.1 Setup key for Organisation; Members page with pills, search, roles, state, member since, What a role allows
- [ ] 3.2 Resend: route, `authorize` with `manage_members`, member of the project, open invitation; request test for 403

## 4. Notifications and Administration
- [ ] 4.1 Notifications list by day, project or reason on core's filter parameters; read through core's API; no Nextcloud groups; `Notifications::Menu` prepend and `NotificationsController` of the plugin removed
- [ ] 4.2 Administration overview cards and lines per permission, recent changes

## 5. Create dialog
- [ ] 5.1 Remove the plugin's create dialog, controller, partials and routes; file a request on openproject-thematiq for what its dialog lacks

## 6. Done
- [ ] 6.1 en and nl locale keys under `portfoliq.`; e2e per page with a check specific to it; docs/user-guide.md "Pages drawn by Portfoliq"; CHANGELOG
