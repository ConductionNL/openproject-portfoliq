## 1. API
- [ ] 1.1 `GET /api/v3/portfoliq/goals` with filters, representer and request tests (visible scope, 404 without token or area)
- [ ] 1.2 Table `portfoliq_linked_items`, permission `manage_linked_items`, `PUT`, `DELETE`, `GET /api/v3/portfoliq/linked_items` with request tests for 403, 404, 422 and the late `changedAt`; Rack::Attack rule
- [ ] 1.3 `PATCH /api/v3/portfoliq/key_results/{id}`: Current value only, linked item must name the goal, `UpdateService` as the user, the conflict rule with 409, journal note; table `portfoliq_key_result_measures` kept in step with core's journal event; `currentMeasuredAt` in `GET goals`

## 2. Views
- [ ] 2.1 Linked items as rows on the Portfolios page and in the portfolio overview tiles; Source filter; stale marker
- [ ] 2.2 Goals "Moved by" counts linked items; Rake task `portfoliq:linked_items:prune`
## 3. Docs
- [ ] 3.1 docs/user-guide.md "Linking planninq"; API reference in docs/; CHANGELOG; e2e with a pushed fixture row
