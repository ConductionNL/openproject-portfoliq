## Why

A portfolio administrator has to know which roles and which work package types a waterfall, agile or hybrid portfolio needs, and core's role and type lists do not say. Gina drew two administration pages for it (OpAdminRoles, OpAdminTypes, her ADRs 0035 and 0036) and built them in planniq: the standard roles in five groups with what each may do, and the standard work package types in five groups with what each is, where it sits and what it holds. She also let an administrator make a type of their own with that description. No change covers this code yet (epic #2, "Page takeovers beyond the specs": admin types).

Ruben decided on 30 Dec 2026 to plan it now, as built and amended to our rules: core's roles and types are the store, the plugin keeps only what core has no place for, keyed by the core id; no letter keys (Gina's ID prefix per type goes, core's numeric #id stays).

## What Changes

- **Roles** (nl: "Rollen") under Administration, at `/admin/portfoliq/roles`: the 24 standard roles in the groups Portfolio, Program, Project, Team and Other, each with the ways of working it fits (waterfall, agile, hybrid or all), what it may do in plain words grouped by area (project, work, agile, logs, money, collaborate, code, portfolio), how many of core's permissions that is, and who holds it. Below: the instance's other roles. Actions: "Create the standard roles" makes the missing ones with their permissions (an existing role of that name keeps its own), and "Copy as custom role" makes "<name> (custom)" with the same permissions and opens core's role editor.
- **Types** (nl: "Typen") under Administration, at `/admin/portfoliq/types`: the standard work package types in the groups Strategy, Agile, Every project, Classic and Logs, each with what it is, under what it sits, what it holds and its workflow, and whether the instance has it (with core's colour). Custom types: "New type" with name, colour, the type it starts from (its workflow is copied and it is switched on in the projects that have that type), group, what it is, under and holds; edit; delete only while no work package has the type.
- Plugin permissions without a core equivalent (plan a PI, decide, score requests, manage goals) are the ones the other portfolio changes declare; a standard role gets each once its change has declared it.

## Enterprise features needed

None.

## Impact

- Table `portfoliq_type_details` (extension of core's `types`, one row per type made here), replacing Gina's `planniq_custom_types` without its `prefix` column. Data migration in design.md.
- Roles and types the plugin creates are remembered in `portfoliq_keys` (`portfolio-ways-of-working`), never found by name afterwards.
- `Portfoliq::Admin` (pure: groups, permission words, copy names), `Portfoliq::AdminPages`, `Portfoliq::AdminController`; menu items under core's Users and permissions and Work packages groups.
