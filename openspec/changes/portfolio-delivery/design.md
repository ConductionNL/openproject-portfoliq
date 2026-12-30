## Context

Part of the portfolio area (rules in `portfolio-ways-of-working` design.md). Forgejo holds the code, the pipelines and the package registry; OpenProject holds the plan. The plugin reads Forgejo's REST API (`/api/v1`) with one instance token and keeps only what Forgejo does not know: deploys and their approval, what a pipeline reported about a package version, and test plans, cases, runs and results.

Core OpenProject has GitHub and GitLab integrations that show pull requests on a work package. Forgejo is neither, and its webhooks differ, so the plugin reads Forgejo on demand instead of receiving webhooks. When core gains a generic Git integration, the Code and Development parts move onto it.

## Gina's code (planniq names until #54)

- `lib/open_project/planniq/delivery.rb` (rules, pure), `packages.rb` (pure), `delivery_pages.rb` (Forgejo client and loaders), `delivery_widgets.rb`, `package_seed.rb` (demo registry)
- `app/controllers/planniq/delivery_controller.rb`, `pipeline_controller.rb`; views `app/views/planniq/delivery/`, widgets `app/views/planniq/home/widgets/_delivery_*.html.erb`
- Models `Planniq::Deploy`, `PackageVersion`, `TestPlan`, `TestCase`, `TestRun`, `TestResult`; migrations `*_planniq_delivery.rb`, `*_planniq_package_versions.rb`, `*_planniq_test_plans.rb`
- `forgejo/openproject-approval/action.yml`, `docker/forgejo-setup.sh`, `docker/forgejo-runner-setup.sh`, the Forgejo service in `docker/compose.yml`
- Tests `test/delivery_test.rb`, `test/packages_test.rb`, `test/e2e/specs/delivery.spec.js`, `delivery-widgets.spec.js`

## What changes against Gina's code

- **Names**: `Portfoliq::`, tables `portfoliq_*`, locale keys `portfoliq.delivery.*`, permission `view_portfoliq_delivery`. A work package shows as `#123`, never a letter key (`ItemKeys` is removed by #55); "work package", never "work item".
- **Routes**: `/delivery`, `/projects/:project_id/delivery` (overview; `?tab=code|pipelines|packages|tests|releases` for the repository's own pages), `/work_packages/:id/development` (Gina's `/development/:id` redirects there), the pipeline API under `/delivery_api/`. Gina's action posts to `/planniq/api/deploys`, a path no route answers (the old-path redirect is GET only): the action uses `/delivery_api/deploys` and `/delivery_api/deploys/:id`.
- **Connection settings**: Gina connects Forgejo only through `DeliveryPages.connect!` from a Rails runner. An administration page "Delivery" under the plugin settings edits the Forgejo address, web address, release manager (a user picker, not a login string) and shows the token and delivery token masked; a secret field left empty keeps the stored one. `PORTFOLIQ_FORGEJO_TOKEN` and `PORTFOLIQ_DELIVERY_TOKEN` in the environment win over the settings. The delivery token can be rotated; the new one is shown once.
- **Project repository**: the `forgejo_repos` hash in the plugin settings becomes a project attribute "Forgejo repository" (text, set up by the setup), so it is versioned with the project and readable through core's API. Migration: for each entry, write the attribute of that project, then drop the hash.
- **Authorisation (ADR-146 decision 6)**: every action keeps its explicit check: read needs `view_work_packages` in the project, Start work, test cases, plans, runs, results and Run pipeline need `edit_work_packages`, linking the repository needs `edit_project`, the settings need `require_admin`. Global Delivery lists only `Project.visible`. Records are found through the project (`TestRun.where(project:).find`), never by a bare id.
- **Pipeline API (ADR-146 decision 7)**: `secure_compare` stays; a `Rack::Attack` throttle per source IP (60 requests a minute) is added; with no delivery token configured the API answers 404, not 401. `show_deploy` answers only deploys of a project, and the API never echoes an exception.
- **Writes through core services**: the Decision and Bug work packages are made with `WorkPackages::CreateService` as the system user, not `save!(validate: false)`, so journals and notifications run; their subjects and descriptions come from locale keys in the instance's default language.
- **Errors leak nothing**: Forgejo failures are logged with the path and the class, and pages show the locale text for the error code.

## Storage

| Gina's table | Decision | Why |
|---|---|---|
| `planniq_deploys` | stays as `portfoliq_deploys` (project, version, environment, state, run address, decision work package) | Core has no deploy. The approval itself is a core work package of type Decision with the plugin's approval chain. |
| `planniq_package_versions` | stays as `portfoliq_package_versions` | Facts a pipeline reports about Forgejo's registry; core has no place for them. |
| `planniq_test_cases`, `planniq_test_runs`, `planniq_test_results` | stay as `portfoliq_test_*` | A pipeline reports hundreds of results a day; as work packages they would flood lists, journals and notifications. A failed result links to a core Bug work package. |
| `planniq_test_plans` | stays as `portfoliq_test_plans`, with `release` (a name) replaced by `version_id` (core version) and `sign_off` (a login) by `sign_off_user_id` | The release is a core version and the person a core user. Migration: match the release name to a version of the project, the login to a user; unmatched values are kept in a note column and logged. |
| settings `forgejo_repos` | project attribute "Forgejo repository" | Core holds per-project values. |

## Development tab

Core shows integrations on a work package as tabs (GitHub, GitLab) from its Angular frontend. The plugin adds "Development" next to them when the work package's project has a linked repository, through the work package tab extension point if core offers one to plugins, else as a link in the work package's details through a view hook; the page itself is server rendered. Branch name: `op-<id>-<subject slug>`, ASCII, at most 40 characters of slug. A branch, pull request or run belongs to a work package when its branch is `op-<id>...` or its title holds `#<id>` or `OP-<id>`.

## Pages

- Overview row: project with its level, repository, open pull requests, pipeline (failing with count, running, healthy, none), alerts, tests passed, cadence (twice a week, weekly, every 2 weeks, monthly; from the gaps between production deploys), next release (the first core version from today), deploys, version per environment (development, test, production), waiting deploys. Rows with a repository or pull requests first.
- Forgejo answers are cached for a minute per path; Start work and Run pipeline read uncached and drop the cache they change.
- Pipeline state from Forgejo: the newest run per workflow; any failure is failing, any running or waiting is running, else healthy; without runs, the last test run decides.
- Test plan row: per plan and per suite, from each case's last result: failing when any failed, in progress when any not run or blocked, else passed; pass rate over all cases. Automated = share of cases whose last result came from a pipeline. Open bugs = failed results whose bug is open.
- Packages: Forgejo lists the owner's packages; a project shows those its repository reported. A card per package (type, latest version, count, pull command for container and Helm), a line per version (run, commit, release, environments it runs in, alerts, published), and the insides (components, licences, findings) of the newest version that has them.

## Approval of a production deploy

1. The pipeline posts `{project, version, environment, run_url}`. Development and test deploys are done at once. Production is `waiting` and gets a Decision work package "Deploy <version> to production" in the project, status Waiting, with the release manager as the chain's only approver.
2. The action polls `GET /delivery_api/deploys/:id` every 30 seconds (at most 24 hours): `waiting`, `approved` or `rejected`, from the chain's state. On approved the deploy is done; on rejected or changes asked it is stopped.
3. Approving in Decisions is the only way; the deploy shows under Pipelines, Approvals with a link to the Decision.

## Demo

`docker/forgejo-setup.sh` makes a Forgejo user with a random password, a token for the plugin, the demo repository with a branch and pull request, and the connection; `docker/forgejo-runner-setup.sh` registers a runner. Neither writes a secret into a file. The package seed publishes demo container images, Helm charts and generic packages to Forgejo's registry. They belong to the example data (`portfolio-example-data`) and run only on demand.
