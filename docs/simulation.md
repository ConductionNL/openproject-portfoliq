# The simulation server

A separate OpenProject, with the same two plugins, where a person plays a project by a method: in the real tool, with a
clock that moves faster and feedback on what is really in the project. See ADR 0041.

## Start one

From the planniq checkout, with the thematiq checkout next to it:

```bash
docker compose -f docker/compose.yml --profile simulation up -d openproject-simulation
```

It runs on port 8088 (`PLANNIQ_SIMULATION_PORT`), with its own database. `SIMULATION_SERVER=1` is what turns simulations
on; on any other OpenProject they do not exist: no menu item and no addresses.

A trainer is an administrator, or anyone with the global role Simulation trainer:

```bash
docker compose -f docker/compose.yml exec openproject-simulation bash -lc 'cd /app && bundle exec rake planniq:simulation_setup'
```

## How it works

- A **scenario** is a file in `config/simulations`: a plan, events on fixed days with choices, and checks. It holds no
  code. Write it in your own words: no text from a method's guide.
- A **run** is one person's simulation: a private project of its own, of which that person is the only member.
- The **clock** moves by moving the dates of that project back, so "today" is right on every page and everyone can be on
  a day of their own.
- A **check** compares a fact of the project (`Simulation::FACTS`) with a value, on its day. It looks at what is really in
  the project, however the person got it there.
- A run nobody touched for 30 days goes, with its project (`Planniq::SimulationSweepJob`).

## Add a scenario

Copy a file in `config/simulations`, name it after its `key`, and run `sh bin/test`: the tests refuse a scenario with an
unknown fact, an unknown operator, a check after the end or an event without choices. A new fact goes in
`Simulation::FACTS` and `SimulationRuns.facts_of`.

## Before it goes outside

Points and feedback are our own. Have a certified expert read each scenario before it is used as evidence, and claim no
recognition by an institute. Production needs HTTPS, backups, monitoring and an agreement on participants' personal data.
