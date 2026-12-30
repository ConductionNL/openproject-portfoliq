## ADDED Requirements

### Requirement: Administrators see the standard roles and what each may do

The Roles page MUST be open to administrators only and MUST list the 24 standard roles in the groups Portfolio, Program, Project, Team and Other, each with the ways of working it fits, what it may do in plain words, the number of core permissions behind that, and who holds it, followed by the instance's other roles. A request by a user who is not an administrator MUST be refused before anything is read or written.

#### Scenario: A role and its holders
- GIVEN the standard role Release train engineer exists and Anke Petersen holds it in "ART Lyon"
- WHEN an administrator opens Roles
- THEN Release train engineer MUST show under Program with "Agile (SAFe, Scrum)" and "Given to Anke Petersen"

#### Scenario: Not an administrator
- GIVEN Kees is not an administrator
- WHEN he opens the Roles address or posts to Copy as custom role
- THEN the answer MUST be 403 and no role MUST be made

### Requirement: Standard roles are created once and remembered by key

"Create the standard roles" MUST create each missing standard role with its permissions through core's service, MUST adopt an existing role of the same name without changing its permissions, and MUST remember every role it made or adopted by key. Running it again MUST change nothing. A permission of the plugin that is not declared on the instance MUST NOT be granted and MUST show as coming with its area.

#### Scenario: An existing Developer role
- GIVEN the instance has a role Developer with only "View work packages"
- WHEN an administrator presses Create the standard roles
- THEN Developer MUST keep only "View work packages" AND the other standard roles MUST be created AND each MUST be stored by key

#### Scenario: Again
- GIVEN the standard roles were created
- WHEN an administrator presses Create the standard roles again
- THEN no role MUST be created or changed

### Requirement: A standard role can be copied to a custom role

Copy as custom role MUST create a role named "<name> (custom)", or with the next free number, with the same permissions, through core's service, and MUST open core's role editor on it.

#### Scenario: Copy Product owner
- GIVEN "Product owner (custom)" exists
- WHEN an administrator copies Product owner
- THEN a role "Product owner (custom 2)" with the same permissions MUST exist AND core's role editor MUST open on it

### Requirement: Administrators see the standard work package types by group

The Types page MUST be open to administrators only and MUST list the standard work package types in the groups Strategy, Agile, Every project, Classic and Logs, each with what it is, under what it sits, what it holds, its workflow and whether the instance has it. It MUST NOT show or store a letter key or ID prefix per type.

#### Scenario: Risk on the page
- GIVEN the instance has the type Risk made by the setup
- WHEN an administrator opens Types
- THEN Risk MUST show under Logs with its colour, "What may happen, with probability and impact" and the workflow Open, Mitigated, Closed, AND no ID prefix MUST show

### Requirement: An administrator makes, edits and deletes a custom type

New type MUST create a core type with the chosen name and colour, copy the workflow of the type it starts from, switch it on in the projects that have that type, and store its group, what it is, under and holds in an extension row keyed by the type's id. Delete MUST be refused while any work package has the type.

#### Scenario: A Permit type
- GIVEN the type Task is on in "Permits Kiel"
- WHEN an administrator makes the type Permit starting from Task in the group Classic
- THEN Permit MUST exist with Task's workflow AND be on in "Permits Kiel" AND its details MUST be stored by its type id

#### Scenario: A type in use
- GIVEN work package #812 has the type Permit
- WHEN an administrator deletes Permit
- THEN the type MUST stay AND the page MUST say "Permit has work packages, so it stays. Move them to another type first."

### Requirement: Gina's custom types move to the extension table

An instance that has Gina's custom types MUST keep every one of them, with its type, group, what, under and holds, after the migration, and MUST lose only the ID prefix. The migration MUST be reversible.

#### Scenario: Upgrade
- GIVEN an instance with two rows in the custom types table, each with a prefix
- WHEN `db:migrate` runs
- THEN `portfoliq_type_details` MUST hold both rows with their type ids and details AND no prefix column MUST remain
