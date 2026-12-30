## Why

A team that plans in OpenProject keeps its code, pipelines and releases in Forgejo, and today the two do not know of each other: a work package does not show its branch or pull request, a production deploy is approved in a chat, and a release's test plan lives in a spreadsheet. Gina built this into planniq (her boards OpDelivery, OpCode, OpPipelines, OpPackages, OpTests and the work package's Development tab, her ADRs 0013 and 0032). Ruben decided on 30 December 2026 to plan her extra code instead of dropping it. This change describes Delivery as Gina built it, amended to our rules.

## What Changes

- **Forgejo connection**: an administrator links one Forgejo (address, web address, token) and names the release manager in the plugin's settings. The token comes from the settings or an environment variable and is never committed. Without a connection every Delivery page says so and nothing raises.
- **A project's repository**: a project administrator links the project to a Forgejo repository (`owner/name`).
- **Delivery across projects** (global menu, nl: "Oplevering"): every release train, team, project and subproject the person can see, in the order of Projects, with open pull requests, pipeline state, alerts, test pass rate, deploy cadence, next release and the version in each environment; a release train adds up its teams. Tabs Overview, Releases, Code, Pipelines, Packages and Tests, and a filter on a train or program. Insights: deploys waiting for approval, projects with failed tests, deploys this week.
- **A project's Delivery** (project menu, after Work packages; not on programs, solution trains or simple projects): the same overview for the project and the projects under it, and the repository's own tabs Code (branches, pull requests with their work package, recent commits, clone address), Pipelines (Forgejo's runs, Run pipeline, the version per environment, deploys waiting for approval), Packages (Forgejo's registry with what pipelines reported: run, commit, release, alerts, components, licences and findings), Tests (test plans, suites, cases, manual runs, results) and Releases (core versions with their deploys).
- **Development of a work package**: its branch, pull requests and pipeline runs from Forgejo, the test results that opened it as a bug, and Start work, which makes the branch `op-<id>-<first words of the subject>` from the repository's default branch.
- **Production waits for approval**: a pipeline reports a deploy; one to production makes a Decision work package with the release manager as approver (`portfolio-intake-and-decisions`), and the pipeline's approval step (the Forgejo action `openproject/approval`, shipped in `forgejo/`) polls until it is approved or rejected.
- **Test results from a pipeline**: a pipeline reports results by suite and title; unknown cases are created, and a failed case opens a Bug work package once.
- **Delivery widgets** for Home and a project's overview: overview, teams, releases, pull requests, pipelines and tests, reading the same data as the pages.
- **The pipeline API** (`/delivery_api/...`) accepts only the delivery token, compared in constant time, throttled per source, and answers 404 while no token is configured.

## Enterprise features needed

None. Delivery works on OpenProject Community; it uses the approval chain of `portfolio-intake-and-decisions` for production deploys.

## Impact

- Tables `portfoliq_deploys`, `portfoliq_package_versions`, `portfoliq_test_plans`, `portfoliq_test_cases`, `portfoliq_test_runs`, `portfoliq_test_results` (renamed from Gina's `planniq_*` by #54; `portfoliq_test_plans` gains `version_id` and `sign_off_user_id`, see design.md). The per-project repository moves from the plugin settings to a project attribute.
- Permissions `view_portfoliq_delivery` (project) and the existing core permissions `view_work_packages`, `edit_work_packages` and `edit_project` for the actions; plugin settings for Forgejo and the delivery token (administrators only).
- `Portfoliq::Delivery`, `Portfoliq::Packages` (pure), `Portfoliq::DeliveryPages`, `Portfoliq::DeliveryWidgets`, `Portfoliq::DeliveryController`, `Portfoliq::PipelineController`; the Forgejo action under `forgejo/openproject-approval`; demo scripts under `docker/`.
