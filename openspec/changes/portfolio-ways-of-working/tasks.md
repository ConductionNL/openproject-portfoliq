## 1. The area and its setup
- [ ] 1.1 Setting `portfolio_enabled`, the plugin skeleton (engine, gemspec, Docker image with both plugins, README) and its admin page with switch and hint (en, nl)
- [ ] 1.2 Migration `portfoliq_keys`; `Portfoliq::Keys`; `Portfoliq::Setup.run!` (attributes, values, types, adopt or stop on clash), result list
- [ ] 1.3 `Portfoliq.enabled?`; project module `portfoliq` with `view_portfoliq`, `manage_ways_of_working`
- [ ] 1.4 register a Way of working resolver in openproject-thematiq's project-kinds extension point (needs that story in openproject-thematiq); `Portfoliq::Level.of(project)`
- [ ] 1.5 Unit tests: setup idempotent, clash, rename, no EnterpriseToken reference (grep test)

## 2. Presets
- [ ] 2.1 `WaysOfWorking::PRESETS`, `apply(project)` once, journal note, skip missing modules
- [ ] 2.2 Hook on project attribute change (first value), settings hint
- [ ] 2.3 Unit tests per preset; e2e: set Scrum on a project, backlogs on

## 3. New project dialog
- [ ] 3.1 Route `/projects/start`, controller, Primer dialog, Turbo frame for sections 2 and 3
- [ ] 3.2 Guarded link override of core's New project targets; "Use the full form"
- [ ] 3.3 Create through core services, template copy, members, preset, flash; refusals
- [ ] 3.4 en and nl copy as in design.md; e2e for every scenario; axe on the dialog

## 4. Overview frame
- [ ] 4.1 Guarded prepend of `Overviews::ShowComponent`, frame registry per way of working
- [ ] 4.2 Phases frame from `Project::Phase`, next gate, tiles; steering committee by role names
- [ ] 4.3 e2e: PM²-Agile, missing role, no phases, guard tripped

## 5. Ways of working page
- [ ] 5.1 Templates `config/portfolio/ways_of_working/<key>.{en,nl}.md` for all ten keys, object guide en and nl
- [ ] 5.2 Write on create; overview button; never overwrite
- [ ] 5.3 docs/user-guide.md "Ways of working"; CHANGELOG
