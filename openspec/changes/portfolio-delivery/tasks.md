## 1. Connection and settings
- [ ] 1.1 Delivery settings page (administrators): Forgejo address, web address, token, release manager, delivery token with rotation; environment variables win; masked secrets
- [ ] 1.2 Project attribute "Forgejo repository" with the migration from the settings hash; link from the Code tab for `edit_project`
## 2. Pages
- [ ] 2.1 Global and project Delivery overview with add-up per train, filter, insights; permission checks per action
- [ ] 2.2 Code, Pipelines with Run pipeline, Packages, Releases tabs; Forgejo errors as locale text
- [ ] 2.3 Development view on a work package and Start work; old `/development/:id` redirects
## 3. Deploys, tests and the API
- [ ] 3.1 Production deploy as a Decision with the release manager, through core's create service; poll answer
- [ ] 3.2 Test cases, plans (version and user ids, migration from names), manual runs, results, bug once
- [ ] 3.3 Pipeline API: secure compare, Rack::Attack throttle, 404 without token, deploys scoped; the action's paths fixed
## 4. Widgets, docs
- [ ] 4.1 Delivery widgets on Home and overviews; e2e per surface; locales en and nl; docs/user-guide.md "Delivery"; CHANGELOG
