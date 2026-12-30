## ADDED Requirements

### Requirement: The critical path is worked out from dates and follows relations

The critical path of a project MUST be the leaf work packages with a due date, visible to the person, whose latest finish (going back from the project's latest finish through the follows relations, less the duration of each follower) is on or before their own finish. A work package already too late MUST count as critical. A parent MUST NOT count. A cycle of relations MUST NOT loop. Nothing MUST be stored.

#### Scenario: A chain and a side branch
- GIVEN #10 (1 to 5 May), #11 follows #10 (6 to 15 May), #12 follows #11 (16 to 20 May), and #13 (6 to 8 May) follows #10 with nothing after it
- WHEN the critical path is worked out
- THEN it MUST be #10, #11 and #12 and MUST NOT hold #13

#### Scenario: Already too late
- GIVEN #20 must finish by 9 May for its follower #21 to start on time, and #20 finishes 12 May
- WHEN the critical path is worked out
- THEN #20 MUST be on it

#### Scenario: A hidden work package
- GIVEN #30 on the critical path is in a project part the person may not see
- WHEN the person asks for the critical path
- THEN #30 MUST NOT be in the answer

### Requirement: Core's Gantt offers the critical path

Core's Gantt of a project MUST offer a toggle "Critical path", off by default and kept in the URL. On, the critical work packages MUST be marked in the danger colour in the table and the chart, with the line "<n> work packages on the critical path, ending <date>". The toggle MUST be operable by keyboard. With the core guard tripped, the Gantt MUST be core's own without the toggle.

#### Scenario: Switch it on
- GIVEN the project "Data centre move Kiel" with a chain of follows relations
- WHEN its project manager switches on Critical path on the Gantt
- THEN the work packages of the chain MUST be marked and the line MUST name their count and the end date

#### Scenario: Nothing to show
- GIVEN a project without work packages with dates
- WHEN Critical path is switched on
- THEN the line MUST read "No critical path: no work packages with dates and follows relations yet."

### Requirement: The critical path endpoint checks the project

`GET /projects/:project_id/critical_path` MUST answer JSON with the ids, their count and the finish date for a person with "View work packages" in the project, 403 for a person who may see the project without that permission, and 404 for a project the person cannot see.

#### Scenario: Without the permission
- GIVEN a member of "Data centre move Kiel" without "View work packages"
- WHEN they ask for its critical path
- THEN the answer MUST be 403
