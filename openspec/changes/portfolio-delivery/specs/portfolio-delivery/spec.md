## ADDED Requirements

### Requirement: An administrator links Forgejo

An administrator MUST be able to link one Forgejo instance (address, web address, token) and name the release manager on the plugin's Delivery settings page. The Forgejo token and the delivery token MUST show masked, a secret field left empty MUST keep the stored value, and `PORTFOLIQ_FORGEJO_TOKEN` and `PORTFOLIQ_DELIVERY_TOKEN` in the environment MUST win over the settings. No secret MUST be committed, written into an image or logged. While Forgejo is not linked, every Delivery page MUST say so and MUST NOT raise.

#### Scenario: Not linked yet
- GIVEN no Forgejo address or token is set
- WHEN a member opens the Delivery of "Northwind rollout Lyon"
- THEN the page MUST say Forgejo is not linked yet and that an administrator links it in the settings

#### Scenario: Only administrators
- GIVEN a user who is not an administrator
- WHEN they open the Delivery settings page
- THEN they MUST get 403

#### Scenario: A secret stays when left empty
- GIVEN a stored Forgejo token
- WHEN an administrator saves the settings with the token field empty
- THEN the stored token MUST stay

### Requirement: A project links its repository

A user who may edit the project MUST be able to link the project to a Forgejo repository (`owner/name`), kept as the project attribute "Forgejo repository". A user without that permission MUST NOT be able to change it.

#### Scenario: Link a repository
- GIVEN the project administrator of "Northwind rollout Lyon"
- WHEN they link `northwind/northwind-rollout-lyon`
- THEN the Code tab MUST show that repository's branches, pull requests and recent commits

#### Scenario: A member cannot link
- GIVEN a member with only "View work packages"
- WHEN they send a link request for the project
- THEN they MUST get 403 and the attribute MUST NOT change

### Requirement: Delivery shows every delivering project in one overview

Delivery in the global menu MUST list the release trains, teams, projects and subprojects the person can see, in the order of Projects, with open pull requests, pipeline state, alerts, tests passed, deploy cadence, next release, deploys, the version per environment and the deploys waiting for approval; a release train without its own repository MUST add up its teams. It MUST offer the tabs Overview, Releases, Code, Pipelines, Packages and Tests and a filter on a train or program. Portfolios, solution trains and programs MUST NOT have a Delivery row of their own. A project's Delivery MUST show the same for the project and the projects under it.

#### Scenario: A failing pipeline
- GIVEN the newest run of the workflow "checks" of the repository of "Northwind rollout Lyon" failed
- WHEN a member opens Delivery
- THEN the row MUST show "1 failing"

#### Scenario: Cadence
- GIVEN production deploys on 1, 8, 15 and 22 December
- WHEN Delivery renders
- THEN the cadence MUST read "Weekly"

#### Scenario: A train adds up its teams
- GIVEN the release train "Atlas" has no repository and its teams have 3 and 2 open pull requests
- WHEN Delivery renders
- THEN the row of "Atlas" MUST show 5 open pull requests

#### Scenario: What a person cannot see
- GIVEN a project the user is not a member of
- WHEN they open Delivery
- THEN that project MUST NOT appear

### Requirement: A project's repository tabs

A project with a linked repository MUST have the tabs Code (branches, pull requests with the work package they name, recent commits, clone address), Pipelines (Forgejo's runs, Run pipeline, the version per environment, deploys and approvals), Packages (each package with its latest version and pull command, each version with its run, commit, release, environments and alerts, and the insides of the newest version that has them), Tests and Releases (core versions with their deploys). Run pipeline MUST need "Edit work packages" and MUST start the repository's first workflow on its default branch.

#### Scenario: A pull request names its work package
- GIVEN a pull request titled "Keep folder links on rename (#57)"
- WHEN a member opens Code
- THEN the pull request MUST link to #57's Development

#### Scenario: Run pipeline
- GIVEN the repository has `.forgejo/workflows/checks.yml` that can be started by hand
- WHEN a member who may edit work packages presses Run pipeline
- THEN Forgejo MUST start the workflow and the page MUST say its run shows in a moment

#### Scenario: Forgejo cannot be reached
- GIVEN Forgejo does not answer
- WHEN a member opens Code
- THEN the page MUST say Forgejo cannot be reached and MUST NOT raise

### Requirement: A work package shows its development

A work package in a project with a linked repository MUST have a Development view with its branch, pull requests and pipeline runs from Forgejo and the test results that opened it as a bug. Start work MUST make the branch `op-<id>-<first words of the subject>` from the repository's default branch, MUST need "Edit work packages" in its project, and MUST keep a branch that exists.

#### Scenario: Start work
- GIVEN the work package #57 "Folder link breaks on rename" in a project with a repository
- WHEN a member who may edit it presses Start work
- THEN Forgejo MUST have the branch `op-57-folder-link-breaks-on-rename` and the page MUST say it is ready

#### Scenario: No repository
- GIVEN a work package in a project without a repository
- WHEN a member presses Start work
- THEN the page MUST say the project has no repository yet

### Requirement: A production deploy waits for approval

A deploy that a pipeline reports to production MUST wait until the release manager approves it: it MUST make a Decision work package in the project with the release manager as approver, and the pipeline's approval step MUST hear `waiting` until the decision is made, then `approved` or `rejected`. Deploys to development and test MUST be done at once.

#### Scenario: Approved
- GIVEN a pipeline reported version 2.4.0 to production of "Northwind rollout Lyon"
- WHEN the release manager approves the Decision "Deploy 2.4.0 to production"
- THEN the next poll MUST answer `approved` and production MUST show 2.4.0

#### Scenario: Rejected
- GIVEN a production deploy waits
- WHEN the release manager rejects its Decision
- THEN the next poll MUST answer `rejected` and the deploy MUST show as stopped

### Requirement: Tests are planned, run and reported

Members who may edit work packages MUST be able to add test cases in suites, make test plans of suites for a release (a core version) with who signs off by when, start manual runs and record Pass, Fail or Blocked per case. A pipeline MUST be able to report results by suite and title, creating unknown cases. A failed case MUST open a Bug work package once and link it. Tests MUST show per plan and suite the cases, passed, failed, blocked and not run, the state (failing, in progress, passed), the share run by a pipeline and the open bugs.

#### Scenario: A failure opens a bug
- GIVEN the case "Login with a citizen account" in a manual run
- WHEN a member marks it Fail
- THEN a Bug work package "Test failed: Login with a citizen account" MUST be made, linked from the result, and the page MUST name its #id

#### Scenario: A plan's state
- GIVEN a plan whose suites hold 10 cases, 8 passed and 2 not run
- WHEN Tests renders
- THEN the plan MUST read "In progress" and "8 of 10 cases passed"

### Requirement: The pipeline API is hardened

The pipeline API MUST accept only the delivery token as a bearer token, compared in constant time, MUST be throttled per source, MUST answer 404 while no delivery token is configured and 401 for a wrong token, and MUST never return an exception's message.

#### Scenario: Wrong token
- GIVEN a configured delivery token
- WHEN a request to `/delivery_api/deploys` carries another token
- THEN it MUST get 401 and nothing MUST be stored

#### Scenario: No token configured
- GIVEN no delivery token in the settings or the environment
- WHEN any request reaches `/delivery_api/test_results`
- THEN it MUST get 404

### Requirement: Delivery widgets agree with the pages

The Delivery widgets (overview, teams, releases, pull requests, pipelines, tests) on Home and on a project's overview MUST read the same data as the Delivery pages, on a project for the project and the projects under it the person can see, and MUST say so when they have nothing.

#### Scenario: Releases widget
- GIVEN a project with the coming version 3.0 and the shipped version 2.4 deployed to production
- WHEN its overview shows the releases widget
- THEN 3.0 MUST come first and 2.4 MUST show production as its furthest environment
