# AGENTS.md

Instructions for AI coding agents working in this repository.

This is openproject-planniq, the business logic of the OpenProject twin. Its sister plugin openproject-thematiq holds the look. Read [docs/boundary.md](docs/boundary.md) before you add anything.

## Before you write code

1. The work starts from an approved OpenSpec change in the design repository (`OPschermen/design-system/openspec/changes/<name>/`). No change, no code.
2. Read the change: `proposal.md`, `design.md`, `tasks.md` and the spec deltas.
3. Open every screen the change names in the twin (`design-system/preview/screens/boards/<Screen>.html`, served by `OPschermen/server.py` on http://localhost:8000). The build follows the screens: layout, wording, order of fields and behaviour.
4. Read the ADRs the change links, in `design-system/docs/adr/`.

When the screen and the spec disagree, the screen wins: correct the spec in the design repository first. When OpenProject cannot do what the screen shows, stop and say so; the screen is changed and agreed again before you build something else.

## While you write code

- One change per branch: `feat/<change-name>`. When every test passes, merge it into `main` with `--no-ff` and push to `origin`; there is no pull request.
- Use OpenProject's own extension points: the plugin's `register` block, the menu API, view hooks, Primer view components, project custom fields and work package types. Prefer them to a core patch. A core patch needs an ADR and a checksum guard, as thematiq's `core_guard.rb` does.
- No colours, fonts, radii or sizes in this plugin. That is thematiq's.
- All text a user reads goes in `config/locales/`, in the words of the screen.
- Tests: a unit test for every rule, under plain Ruby where it can; `bin/test` and `bin/check-syntax` must pass.

## When the change is built

1. Compare the result with each named screen and list the differences in the merge commit.
2. Tick the tasks of the change in the design repository, and archive the change there with `openspec archive <name>`, so its specs describe what was built.

## Writing style

English, sentence case headings, no em-dashes, one claim per sentence. Comments say why, not what.
