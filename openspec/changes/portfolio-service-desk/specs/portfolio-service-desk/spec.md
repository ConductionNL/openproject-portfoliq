## ADDED Requirements

### Requirement: A request is a work package with a service level

A request MUST be a core work package of one of the types Incident, Access, Service request, Change, Idea and Question in the Service desk project, with an extension record keyed by the work package that holds the requester, the channel, the moment its service level is due and its votes. The work package that solves a request MUST be a core relation.

#### Scenario: Filed from the portal
- GIVEN Jan de Vries is signed in
- WHEN he sends the form Report a problem with the subject "Printer on floor 2 is down" and priority High
- THEN an Incident work package MUST exist in the Service desk project with Jan as requester and channel portal, due 4 working hours later, AND the portal MUST answer with its #id

#### Scenario: A subject is needed
- GIVEN the portal form
- WHEN it is sent without a subject
- THEN nothing MUST be filed and the portal MUST say what the request is about is missing

### Requirement: The portal shows a person only their own requests

Every signed-in person MUST be able to open the request portal, see the six forms with their service level, and see the requests they filed with their status. They MUST NOT see other people's requests there.

#### Scenario: Own requests
- GIVEN Jan filed two requests and Anke one
- WHEN Jan opens the portal
- THEN he MUST see his two requests and not Anke's

### Requirement: Service levels count working hours

The service level of a request MUST be the working hours of its type and priority, counted Monday to Friday from 8 to 17 in the instance's time zone. A request MUST be at risk when a quarter of its level or one hour is left, whichever is more, and breached when no time is left.

#### Scenario: Over a weekend
- GIVEN an Incident with priority Normal (16 working hours) filed on Friday at 15:00
- WHEN its due moment is worked out
- THEN it MUST be due on Tuesday at 13:00

#### Scenario: At risk, then breached
- GIVEN an Access request with priority High (2 working hours) and one hour left
- WHEN the desk renders
- THEN it MUST show "At risk" and "1 h left", AND once the hour has passed it MUST show "Breached"

### Requirement: The desk has queues for the people who work it

The service desk MUST be open only to administrators and members of the Service desk project. It MUST show the queues All open, Assigned to me, Unassigned, SLA at risk, SLA breached, Waiting for approval and Ideas with their counts, filters on type, priority and SLA state, and a row per open request with #id, subject, requester and channel, type, priority, SLA, assignee, status and the work package that solves it, sorted by time left.

#### Scenario: Not an agent
- GIVEN a user who is neither an administrator nor a member of the Service desk project
- WHEN they open the service desk
- THEN they MUST get 403

#### Scenario: The breached queue
- GIVEN two open requests, one breached 2 hours ago
- WHEN an agent opens the queue SLA breached
- THEN only that request MUST show, with "Breached 2 h ago"

### Requirement: Agents take, link and pass on requests

An agent who may edit work packages in the Service desk project MUST be able to take a request (assign it to themselves, through core's update service), link it to the work package that solves it by its #id (a core relation), and send an idea to Intake, which makes a Request work package related to the idea.

#### Scenario: Link by number
- GIVEN the request #301 and the work package #57 the agent can see
- WHEN the agent links #301 to 57
- THEN the desk MUST show "Solved in #57" and #57 MUST show the relation

#### Scenario: Unknown number
- GIVEN no work package #99999 the agent can see
- WHEN the agent links a request to it
- THEN the desk MUST say there is no work package with that number and nothing MUST change

#### Scenario: An idea to Intake
- GIVEN the idea #305 "Open data portal for permits" with 14 votes
- WHEN an agent presses To Intake
- THEN a Request work package with that subject MUST be made in Intake and related to #305
