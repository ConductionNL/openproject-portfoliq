## 0. The demo gem
- [ ] 0.1 `demo/openproject-portfoliq-demo.gemspec`, `OpenProject::PortfoliqDemo::Engine`, own test runner; compose profiles `simulation` and `demo`; release builds both gems
- [ ] 0.2 Client test: nothing the client gemspec packs comes from `demo/`, mentions `PortfoliqDemo` or is a simulation, example or seed file; Gina's simulation files leave the client

## 1. Engine
- [ ] 1.1 `PortfoliqDemo::Simulation` pure with tests: problems over every shipped scenario, due, passed, waiting, score, coverage
- [ ] 1.2 The switch `PORTFOLIQ_SIMULATION_SERVER` (old name read for one release); 404 everywhere when off
- [ ] 1.3 `PortfoliqDemo::SimulationRuns`: start, advance, choose, stop, facts by setup type keys; table `portfoliq_simulation_runs`
## 2. Pages
- [ ] 2.1 Library, run cockpit, bar; own-run lookups; request tests for 404 on another person's run
- [ ] 2.2 Method coverage and Trainer; permission `view_portfoliq_simulation_runs`, Rake task `portfoliq_demo:simulation_setup`
## 3. Clean-up and docs
- [ ] 3.1 Sweep job at 03:00, only on a simulation server
- [ ] 3.2 en and nl keys, nl blocks in the scenarios; e2e on a simulation server; demo/docs/simulation.md; CHANGELOG
