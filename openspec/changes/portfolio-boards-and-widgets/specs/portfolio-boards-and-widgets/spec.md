## ADDED Requirements

### Requirement: A person sizes widgets by dragging or from the keyboard

Every element marked resizable MUST offer a corner handle that sizes it by dragging and, when focused, with the arrow keys. The size MUST be kept per person and per page, tab included, MUST be limited to whole numbers within the allowed ranges, and MUST be written only to the signed-in person's own record. Reset size MUST put the element back as the page draws it.

#### Scenario: A wider burndown
- GIVEN Anke drags the Burndown widget on the overview of "Team Lyon" to 8 columns
- WHEN she opens the overview again the next day
- THEN the Burndown widget MUST be 8 columns wide for her AND for other members as the page draws it

#### Scenario: From the keyboard
- GIVEN the resize handle of Velocity has focus
- WHEN Anke presses the right arrow twice and Enter
- THEN Velocity MUST be two steps wider and the size MUST be kept

#### Scenario: Out of range
- GIVEN a request with height 99999
- WHEN it reaches the widget sizes address
- THEN the height MUST NOT be stored

### Requirement: A person keeps their own widgets on a project's overview

A project's overview MUST show a section My widgets between the overview frame and core's grid, with the widgets the person chose, offered by what the project is and by the areas that are on, starting with the start set of its kind. The person MUST be able to add, remove, reorder, resize and rename them, and the layout MUST be theirs alone. Core's grid MUST stay the project's shared layout. A widget MUST show only what the person may see.

#### Scenario: A team's start set
- GIVEN Ruben opens the overview of "Team Lyon" of level Team for the first time
- WHEN it renders
- THEN My widgets MUST show Project health, Current sprint and Burndown AND core's grid MUST show below as before

#### Scenario: Only my layout
- GIVEN Anke removes Burndown from My widgets on "Team Lyon"
- WHEN Ruben opens the same overview
- THEN Ruben MUST still see Burndown

#### Scenario: Not offered without its area
- GIVEN "Server migration Kiel" has no Delivery
- WHEN a member opens Add widget
- THEN no delivery widget MUST be offered

### Requirement: The Text widget holds the person's own text

The Text widget MUST keep a text of the person's own per project, rendered through core's formatter, visible only to that person. Saving it empty MUST remove it.

#### Scenario: A private note
- GIVEN Anke writes "Ask Kees about the archive" in her Text widget on "Server migration Kiel"
- WHEN Ruben opens the same overview
- THEN Ruben MUST NOT see her text

### Requirement: A person saves boards across projects

On the boards across projects a person MUST be able to save a board with its scope, cards, columns by a field, swimlanes, row style, dependencies, filter and hidden columns and rows, open it as a tab, save changes, star it, share it with everyone and delete it. Only the owner MUST rename, share or delete it; an editor MUST be able to save its settings; every write MUST be checked on the server. Every person MUST see on a saved board only the work packages and projects they may see.

#### Scenario: A board by train
- GIVEN Anke builds a board of all projects with columns by status and swimlanes by train
- WHEN she saves it as "Lyon by train"
- THEN a tab "Lyon by train" MUST open with those settings AND keep them on her next visit

#### Scenario: A viewer cannot delete
- GIVEN "Lyon by train" is shared with Kees as viewer
- WHEN Kees sends a delete for it
- THEN the answer MUST be 403 and the board MUST stay

#### Scenario: Less to see
- GIVEN "Lyon by train" is shared with everyone and Kees is not a member of "Team Kiel"
- WHEN Kees opens it
- THEN no work package of "Team Kiel" MUST show

### Requirement: A board is shared with people and by link

The owner MUST be able to share a saved board with people as viewer or editor, and to set its link to off, for contributors, or public. A contributor link MUST require signing in and then add the person as editor. A public link MUST work only while an administrator allows public board links, a setting that MUST be off on a new instance, MUST be read only, MUST show only number, subject, type, status, project and assignee name of the cards, and MUST answer 404 when the token is unknown, the link is off or public links are not allowed. Tokens MUST be stored as a digest, compared in constant time, and the link MUST be throttled per source and answer GET and HEAD only. Sharing a default tab with a person MUST save it as a board of the sharer first.

#### Scenario: Contributor link
- GIVEN "Lyon by train" has a contributor link
- WHEN Jan, signed out, opens it
- THEN he MUST be asked to sign in AND after signing in MUST be an editor of the board AND see only what he may see

#### Scenario: Off on a new instance
- GIVEN a new instance where nobody changed the plugin's settings
- WHEN the owner of "Lyon by train" opens the link choices
- THEN Public MUST show as not available with "Public links are off on this instance" AND the setting "Allow public board links" MUST be off

#### Scenario: Public links not allowed
- GIVEN "Lyon by train" has a public link and the administrator has not allowed public board links
- WHEN anyone opens the link
- THEN the answer MUST be 404

#### Scenario: Public link allowed
- GIVEN the administrator allowed public board links
- WHEN someone without an account opens the public link of "Lyon by train"
- THEN the board MUST show read only with #id, subject, type, status, project and assignee name of each card AND nothing else of the work packages

### Requirement: Report dashboards are saved and shared

Reports MUST let a person make dashboards with widgets in order, size and title, save them, save a copy as their own, star them, and share them with everyone (administrators only) or with the members of a project (users who may edit that project). Only the owner or an administrator MUST change or delete a dashboard, checked before the action. A dashboard shared with a project MUST show only to users who can see that project.

#### Scenario: Shared with a project
- GIVEN Anke may edit "ART Lyon" and shares her dashboard "Lyon flow" with its members
- WHEN Kees, a member of "ART Lyon", opens Reports
- THEN "Lyon flow" MUST be in his list AND he MUST NOT be able to change or delete it

#### Scenario: Save as
- GIVEN Kees opens "Lyon flow"
- WHEN he presses Save as and names it "My flow"
- THEN "My flow" MUST be his own dashboard with the same widgets

### Requirement: Gina's board and widget data is kept

An instance with Gina's data MUST keep, after the migrations, every person's sizes, overview widgets and texts, saved boards with their members, shares of default boards (as saved boards), dashboards and stars of dashboards. Existing board links MUST keep working with their token, and public ones only once an administrator allows public board links. The migrations MUST be reversible.

#### Scenario: A shared default board
- GIVEN Anke shared the tab All projects with Kees as editor before the upgrade
- WHEN `db:migrate` runs
- THEN a saved board of Anke with those settings MUST exist with Kees as editor AND the share table MUST be gone
