## ADDED Requirements

### Requirement: An administrator switches the portfolio area on and sets it up

The plugin's own admin page "Portfolio planning" MUST have a switch, off by default, and a button "Set up portfolio planning" for administrators. The setup MUST create, only where missing, the project attributes Way of working, Level, Delivers for and Owner and the work package types Epic, Feature and User story, and MUST remember each by id in `portfoliq_keys`. An existing attribute of the same name and a fitting format MUST be adopted; one with another format MUST stop that key with a message and change nothing. Nothing of the area MUST show while the switch is off or the setup has not run. The area MUST NOT patch or bypass OpenProject's licence checks.

#### Scenario: First setup
- GIVEN an instance without the attributes Way of working and Level
- WHEN an administrator switches Portfolio planning on and presses "Set up portfolio planning"
- THEN the attributes Way of working (nine values) and Level (five values) MUST exist and the page MUST list them as made

#### Scenario: Run twice
- GIVEN the setup has run
- WHEN the administrator runs it again
- THEN nothing new MUST be created and the page MUST say every item was found

#### Scenario: A renamed attribute keeps working
- GIVEN the setup made "Way of working" and an administrator renamed it to "Methode"
- WHEN a project with the value Scrum renders in the project switcher
- THEN it MUST still show the kind "Scrum team"

#### Scenario: A clash
- GIVEN a text attribute named "Way of working" exists
- WHEN the administrator runs the setup
- THEN the setup MUST say that an attribute of that name has another format and MUST NOT change it

#### Scenario: Switched off
- GIVEN the setup has run and the switch is off
- WHEN a user opens Projects and presses New project
- THEN core's own New project form MUST open

### Requirement: A way of working switches on its modules once

When a project gets a way of working for the first time, through the New project dialog or by setting the attribute, the modules of that way's preset MUST be switched on, and a journal note MUST say so. Changing the way of working later MUST NOT switch any module off. A module the instance lacks MUST be skipped.

#### Scenario: A Scrum team gets its modules
- GIVEN an existing project "Team Lyon" without a way of working
- WHEN a project admin sets Way of working to Scrum
- THEN backlogs, boards, wiki, meetings and time tracking MUST be on in "Team Lyon"

#### Scenario: A later change switches nothing off
- GIVEN "Team Lyon" was set up as Scrum
- WHEN its way of working changes to Kanban
- THEN backlogs MUST still be on and the settings MUST say that changing the way of working switches nothing off

### Requirement: New project asks what, how and then the details

While the area is on, New project MUST open a dialog with three sections: what you create (Portfolio, Project, Team, Subproject, Simple project; Project selected), how it will work (only the ways that fit the choice), and the details that follow from the choice. When the selected way no longer fits, the first fitting way MUST be selected. A summary MUST list the modules the way switches on, and the button MUST say what it creates. The foot MUST offer "Use the full form", which opens core's form.

#### Scenario: Default
- GIVEN a user who may add projects
- WHEN they press New project on Projects
- THEN the dialog MUST open with Project selected, the ways Waterfall, PRINCE2, PM², PM²-Agile and Agifall offered, and the button "Create project"

#### Scenario: A team
- GIVEN the dialog is open
- WHEN the user picks Team
- THEN only Scrum and Kanban MUST show, Scrum selected, the details MUST ask for a release train, Delivers for and members, and the button MUST say "Create team"

#### Scenario: A portfolio
- GIVEN the dialog is open
- WHEN the user picks Portfolio
- THEN only SAFe and "Project portfolio or programme" MUST show, and the details MUST ask for the Level (Portfolio, Programme, Solution train)

#### Scenario: A subproject from its parent
- GIVEN a user on the overview of "Records archive migration" presses New subproject
- WHEN the dialog opens
- THEN Subproject MUST be selected with "Records archive migration" as parent and "Copy the members of the parent project" ticked

#### Scenario: The summary
- GIVEN the user picked Team and Scrum
- WHEN the summary renders
- THEN it MUST list the backlog with sprints, the board, the wiki, meetings and time tracking

### Requirement: New project creates an ordinary project with its level and way of working

Submitting the dialog MUST create an OpenProject workspace through core's create service (core's type portfolio or program for those levels, else project) (or copy service with a template), with the chosen parent, Level and Way of working, apply the preset, add the members, and open the new project's overview with a message naming what was made. When the template has core's project creation wizard on, the new project MUST open on that wizard. Core's validation errors MUST show next to their fields. Users without the right to add a project (or a subproject to the parent) MUST be refused.

#### Scenario: Create a Scrum team
- GIVEN the user picked Team, Scrum, the name "Team Lyon" and the release train "Workplace ART"
- WHEN they press "Create team"
- THEN a project "Team Lyon" MUST exist under "Workplace ART" with Level Team and Way of working Scrum, its backlog MUST be on, and the overview MUST say "Scrum team Team Lyon is ready"

#### Scenario: Create a portfolio
- GIVEN an instance with a valid Enterprise token that allows portfolio management
- WHEN the user creates a Portfolio "Digital services" with the level Portfolio
- THEN a workspace of core's type portfolio MUST exist

#### Scenario: Missing name
- GIVEN the name is empty
- WHEN the user presses the create button
- THEN the dialog MUST stay open with core's error at Name and keep every other choice

### Requirement: A PM² project's overview starts with its phases and steering committee

The overview of a project with the way of working PM² or PM²-Agile MUST start with a frame showing core's project phases in their order with their dates, state and gates, the current phase and the next gate, and a steering committee card with the members holding the roles Project owner, Business manager, Solution provider and Project manager, a role without members showing "Nobody yet". Core's grid and sidebar MUST stay below the frame. The frame MUST NOT edit phases or phase definitions. A project without active phases MUST say so.

#### Scenario: Executing
- GIVEN "Northwind rollout Lyon" has Way of working PM²-Agile, its Executing phase runs today and Delivers for says "Team Lyon"
- WHEN a member opens its overview
- THEN the frame MUST mark Executing as current, show the next gate "Ready for Closing" with its date and say it is delivered in sprints by Team Lyon

#### Scenario: Missing role
- GIVEN nobody in "Records archive migration" holds the role Business manager
- WHEN its overview renders
- THEN the steering committee MUST show Business manager with "Nobody yet"

#### Scenario: No phases
- GIVEN a PM² project whose phases are all switched off
- WHEN its overview renders
- THEN the frame MUST say that the project has no phases yet and where to switch them on

#### Scenario: Guard tripped
- GIVEN the checksum of core's overview component differs
- WHEN any overview renders
- THEN core's overview MUST show without the frame

### Requirement: Every project explains its way of working in its wiki

A project created through the dialog MUST get a wiki page "Ways of working" written from the template of its way of working, and the page "OpenProject object guide". A project without the page MUST offer "Add the Ways of working page" on its overview frame to whoever may edit its wiki. An existing page of that title MUST never be overwritten.

#### Scenario: A Scrum team's page
- GIVEN "Team Lyon" was created as a Scrum team
- WHEN a member opens Wiki, Ways of working
- THEN the page MUST show the Scrum roles, the Scrum events, the definition of done and links to the backlog and the board

#### Scenario: A PM² project's gates
- GIVEN "Records archive migration" was created as a PM² project
- WHEN a member opens Ways of working
- THEN the page MUST name the gates Ready for Planning, Ready for Executing and Ready for Closing

#### Scenario: Not overwritten
- GIVEN a project already has a wiki page "Ways of working" written by its team
- WHEN its project admin presses "Add the Ways of working page"
- THEN the existing page MUST stay as it is and the message MUST say it already exists

### Requirement: Without a valid Enterprise token the area says so and nothing breaks

When OpenProject reports that an Enterprise feature a part needs is not allowed, administrators MUST see one notice naming the feature and linking to core's Enterprise page, other users MUST see the page without that part (or "This page is not available." when the page needs it whole), and no page MUST fail. The plugin MUST NOT patch or bypass the licence check, and the licence key MUST NOT appear in the repository, an image, an issue or a log.

#### Scenario: No token
- GIVEN an instance whose Enterprise token was removed
- WHEN an administrator opens core's Portfolios page
- THEN the page MUST show the notice naming `portfolio_management` with the link to core's Enterprise page, and MUST NOT raise an error

#### Scenario: A member without a token
- GIVEN the same instance
- WHEN a member opens New project
- THEN the dialog MUST offer no Portfolio card and MUST still create projects and teams

#### Scenario: Stored data stays
- GIVEN check-ins and week submissions were stored while the token was valid
- WHEN the token expires and is renewed
- THEN all of them MUST still be there

### Requirement: A way of working brings its phases

With customised life cycle phases allowed, the setup MUST make phase definitions for PRINCE2, Waterfall and Agifall, and applying a way of working MUST activate its phase definitions in the project, once. PM² MUST use core's default phases.

#### Scenario: A PRINCE2 project
- GIVEN the setup has run with customised phases allowed
- WHEN a project is created with the way PRINCE2
- THEN its life cycle MUST hold Starting up, Initiating, Delivery stage 1, Delivery stage 2 and Closing
