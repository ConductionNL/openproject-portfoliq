## ADDED Requirements

### Requirement: Example data ships only in the demo gem

The example sets, their loader and the demo clock MUST ship only in the demo gem `openproject-portfoliq-demo`; an instance with only the client gem MUST offer no example task, button, setting or job.

#### Scenario: A client instance
- GIVEN an OpenProject with only the gem `openproject-portfoliq`
- WHEN an administrator lists the Rake tasks and opens the plugin's settings
- THEN no `portfoliq_demo:` task and no example data button MUST exist

### Requirement: Example sets load through core's services

With the demo gem installed, an administrator MUST be able to load an example set (region, ministry or commission) into an instance where the setup has run, through core's services, with dates relative to the day of loading, example users only, and a record of what it made. Loading a set twice MUST be refused. An instance with more than 20 other projects MUST be refused without force. The admin page button MUST show only when the operator turned examples on.

#### Scenario: Load the region set
- GIVEN an empty instance with the setup done
- WHEN an administrator runs the task with region
- THEN core's Portfolios page MUST show the portfolio "Digital region" with its solution train, release trains and teams, and Team Lyon's sprint MUST run today

#### Scenario: No token
- GIVEN an instance without a valid Enterprise token
- WHEN the task runs with region
- THEN it MUST stop with the message about the Enterprise token and change nothing

#### Scenario: Twice
- GIVEN the region set is loaded
- WHEN the task runs again with region
- THEN it MUST say the set is already loaded and change nothing

#### Scenario: A real instance
- GIVEN an instance with 120 projects of its own
- WHEN the task runs without force
- THEN it MUST refuse

### Requirement: An example set can be removed

The remove task MUST archive the projects and lock the users a set made, and nothing else.

#### Scenario: Remove
- GIVEN the ministry set is loaded next to a real project "Intranet"
- WHEN the administrator removes the ministry set
- THEN its projects MUST be archived and "Intranet" MUST be untouched

### Requirement: One look for every set

Every page MUST look the same whichever set is loaded: the font, ground and sizes come from the token set; the organisation's name in the top bar comes from the token set and the instance title, never from the data set.

#### Scenario: Ministry data
- GIVEN the ministry set is loaded under the token set conduction-new
- WHEN a user opens core's Portfolios page
- THEN the page MUST use the token set's font and ground, not a system font or a white page

### Requirement: The demo clock keeps a demo current

The demo clock MUST move the planning dates of the records a loaded set made forward by whole weeks from the set's anchor week to the current week, MUST leave records it did not make and moments that record what happened untouched, and MUST run nightly only when example data is switched on.

#### Scenario: Three weeks later
- GIVEN the region set loaded on Monday 7 December 2026 with Team Lyon's sprint from 7 to 18 December AND a real project "Intranet" with a milestone on 10 December
- WHEN the clock runs on Wednesday 30 December 2026
- THEN Team Lyon's sprint MUST run from 28 December to 8 January AND the milestone of "Intranet" MUST stay on 10 December
