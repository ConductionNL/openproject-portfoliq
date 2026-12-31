## ADDED Requirements

### Requirement: A request is a work package with a service level

A request MUST be filed by the plugin as OpenProject's system user after the plugin checked the person is signed in, active and under the filing limit, and MUST be a core work package of one of the types Incident, Access, Service request, Change, Idea and Question in the Service desk project, with an extension record keyed by the work package that holds the requester, the channel, the moment its service level is due and its votes. The work package that solves a request MUST be a core relation.

#### Scenario: Filed from the portal
- GIVEN Jan de Vries is signed in
- WHEN he sends the form Report a problem with the subject "Printer on floor 2 is down" and priority High
- THEN an Incident work package MUST exist in the Service desk project, authored by the system user, with Jan as requester and channel portal, due 4 working hours later, AND the portal MUST answer with its #id

#### Scenario: No role needed in the desk project
- GIVEN Jan is not a member of the Service desk project
- WHEN he files a request from the portal
- THEN it MUST be filed AND Jan MUST still not be a member of the Service desk project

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

### Requirement: A mail to the desk's address becomes a request

When mail intake is on, a mail that core's incoming mail handling receives with the desk's address in To, Cc or Delivered-To and no object reference MUST become a request of the desk's mail type with channel mail, filed as the system user, with the requester mapped from the sender (the active user with that address, else the sender's name and address), the subject and cleaned body of the mail, its attachments within core's limits, and a confirmation mail with its #id. Automatic mail, mail the receiving server marked as spam, mail larger than the size limit and mail beyond the per-sender hourly limit MUST NOT be filed. The plugin MUST NOT read a mailbox itself and MUST NOT change how core handles any other mail.

#### Scenario: A citizen without an account writes in
- GIVEN mail intake is on with the address servicedesk@example.org AND no user has the address p.jansen@example.net
- WHEN core receives a mail from "Piet Jansen <p.jansen@example.net>" to servicedesk@example.org with the subject "Parking permit not received"
- THEN a Service request "Parking permit not received" MUST exist with requester "Piet Jansen", requester address p.jansen@example.net and channel mail
- AND Piet MUST get one mail with its #id

#### Scenario: A colleague with an account
- GIVEN Jan de Vries has an active account with the address jan@example.org
- WHEN core receives a mail from jan@example.org to servicedesk@example.org
- THEN the request MUST have Jan as requester AND show in his portal list

#### Scenario: An out-of-office reply
- GIVEN a mail to servicedesk@example.org with the header `Auto-Submitted: auto-replied`
- WHEN core receives it
- THEN no request MUST be filed AND no confirmation MUST be sent

#### Scenario: Marked as spam
- GIVEN a mail to servicedesk@example.org with the header `X-Spam-Flag: YES`
- WHEN core receives it
- THEN no request MUST be filed

#### Scenario: Too large
- GIVEN the size limit of 10 MB and a mail of 14 MB
- WHEN core receives it
- THEN no request MUST be filed and one log line MUST name the sender and the size

#### Scenario: A flood from one sender
- GIVEN p.jansen@example.net sent 10 mails to the desk in the last hour
- WHEN an eleventh arrives
- THEN it MUST NOT be filed

#### Scenario: Other mail is core's
- GIVEN a mail to projects@example.org that core files as a work package in "Team Lyon"
- WHEN core receives it with the desk handler registered
- THEN core MUST handle it as before

### Requirement: Replies by e-mail land on the request

A reply that references a request of the Service desk project MUST be added to it as a comment by the system user, opening with the sender's name, when the sender is the requester or a member of the Service desk project, and MUST be refused otherwise.

#### Scenario: The requester answers
- GIVEN the request #340 filed by mail from p.jansen@example.net
- WHEN Piet replies to its confirmation with "My postcode is 1234 AB"
- THEN #340 MUST get the comment "Piet Jansen wrote by e-mail:" followed by that text

#### Scenario: A stranger answers
- GIVEN the request #340
- WHEN a mail from someone@else.example references #340
- THEN no comment MUST be added

### Requirement: People vote for ideas

Every signed-in person MUST be able to vote once for an open idea of the Service desk project in the portal and to take the vote back; the idea MUST be looked up among the open ideas of the Service desk project before the vote is stored, and a closed idea MUST refuse votes.

#### Scenario: One vote each
- GIVEN the open idea #305 with 14 votes
- WHEN Anke votes for it twice
- THEN it MUST have 15 votes

#### Scenario: Taking a vote back
- GIVEN Anke voted for #305 and it has 15 votes
- WHEN she takes her vote back
- THEN it MUST have 14 votes

#### Scenario: A closed idea
- GIVEN the idea #306 is closed
- WHEN Anke votes for it
- THEN the answer MUST say voting is closed and the count MUST stay
