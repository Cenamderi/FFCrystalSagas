# AGENTS.md

This file provides guidance to WARP (warp.dev) when working with code in this repository.

## Project Overview

Fantasy United (also called Crystal Sagas) is a Final Fantasy-themed roleplay game built in BYOND's Dream Maker (DM) language. The entry point is `RoleplayProject.dme`, which includes all source files. The game runs on a BYOND server.

## Build & Lint

**Compile** (requires BYOND installed):
```
dm.exe -compile RoleplayProject.dme
```
In VS Code with the Dream Maker extension, use the default build task (`Ctrl+Shift+B`) which runs `dm: build - RoleplayProject.dme`.

**Static analysis / lint** (requires SpacemanDMM):
```
dreamchecker
```
`SpacemanDMM.toml` in the repo root already points at `RoleplayProject.dme`. Run `dreamchecker` from the repo root. Warnings are reported for type violations, bad procs, and SpacemanDMM annotations.

**Debugger**: Configured in `__compile_options.dm`. When `BOOT_DEBUGGER_ENABLED` is defined, the game auto-connects to the auxtools debugger on launch. The `.vscode/launch.json` has a `Launch DreamSeeker` config for VS Code's BYOND debugger.

## Testing

Tests live in `Code/__Framework/Testing/`. They are in-game tests run inside BYOND — there is no CLI test runner. A `Test` session wraps `TestGroup` objects which hold individual `TestNode` results. Tests are invoked in-game by admins/developers. New tests should use the `Testing` datum infrastructure in that folder.

## Code Architecture

### Directory Layout

```
__DEFINES/          Compile-time macros, signal name constants, global var helpers
__Abstract/         Project standards docs (CODE_STANDARDS.md, PROJECT_STRUCTURE.md)
Code/
  __Framework/      Non-game tools/systems — DO NOT modify without explicit instruction
  __Game/           Game-specific features and implementations
    _DM/            Overrides/additions to native DM types (mob, client, atom, etc.)
    Abilities/      Ability base types and database by job/magic/weapon
    Character/      Character creation, stats init, actions
    Crafting/       Crafting system, recipes, weapon enhancement
    Data/           Content data — jobs, races, roles, starting towns
    Equipment/      Weapons, armor, archetypes, factory, registry
    Gathering/      Resource nodes, loot tables, gathering professions
    Materials/      Ore, cloth, leather, herb, wood material types
    Movement/       Vector movement, bounding box, bounds helpers
    NPC/            NPC templates, shopkeepers, monster/summon definitions
    Perks/          Perk manager, effect handlers, per-job perk databases
    Stats/          Stat helpers, mob stat initialization
    TurnCombat/     Turn-based combat: battle, turn order, resolution, combatants
    Trance/         Trance gauge and controller
    UI/             HUD, main menu, shop controller, character sheet
  datums/           Core datums: signals, abstract, serialization, weakref, prototype
  systems/          Singleton system datums with Save/Load/Restore lifecycle
  mob/              Mob overrides: inventory, stats, login, movement, status effects
  client/           Client overrides: chat, movement, viewport
  _HELPERS/         Utility procs for materials, math, types, view, time
  DiscordWebHook/   Discord webhook integration
  [Legacy flat files] Administration.dm, PerkDatabase.dm, Items.dm, Map.dm, etc.
                     These are being migrated into __Game/ over time.
```

### Key Architectural Patterns

**Signal System** (`Code/datums/signals.dm`): Event-driven cross-system communication. Signals are defined as `#define` constants in `__DEFINES/signals.dm`. Use `datum.register_signal(target, DSIG_..., "procname")` to subscribe, `datum.raise_signal(DSIG_..., args...)` to emit, and `cleanup_signals()` in destructors to avoid leaks. Always prefer signals over direct coupling between systems.

**System Datums** (`Code/systems/_system.dm`): Singleton, persistent systems use `/datum/system` with a defined lifecycle:
- `Construct()` — build from scratch (called before `Load()`)
- `Load(list/data)` — restore from savefile
- `Save()` → returns `list()` — called on world reboot
- `Shutdown()` — called after `Save()`
- `Migrate(blackboard, from_version)` — data migration between save versions
- `save_version` must be incremented on each save format change.

**Global Registries**: Content is registered into global lists at init. The `GLOBAL_VAR`, `GLOBAL_LIST_EMPTY`, `GLOBAL_DATUM_INIT` macros in `__DEFINES/_globals.dm` declare them. Access with `global.race_registry`, `global.job_registry`, `global.equipment_registry`, etc. All are populated by `initializeGameSystems()` in `Code/__Game/GameInit.dm`.

**Data-Driven Content**: Jobs, races, roles, equipment, monsters, and abilities are defined as `/datum` subtypes in `Code/__Game/Data/` and `Code/__Game/Abilities/Database/`. The schema types (`Job.Schema.dm`, `Race.Schema.dm`, etc.) define the structure; instance files fill in content values.

**UI (Hors Pattern)**: Browse-based HTML/CSS/JS rendered inside BYOND windows. The `CSS` global singleton (`/StyleManager` in `Code/__Framework/UI/css_library.dm`) provides all styling via procs (`CSS.get_theme_css(client)`, `CSS.buttons()`, `CSS.table()`, etc.). HTML is generated with `create_button()`, `create_table()`, `create_tabs()` helpers. JavaScript functions must be exposed on `window.functionName` for BYOND to call them via `output(params, "window:function")`. Always include `CSS.get_theme_css(client)` first in any window template so CSS variables are defined before component styles.

**SpacemanDMM Annotations** (`__spaceman_dmm.dm`): Use the macros for proc contracts:
- `RETURN_TYPE(/type)` — declare return type
- `SHOULD_CALL_PARENT(TRUE)` — require `..()` call
- `PRIVATE_PROC(TRUE)` / `PROTECTED_PROC(TRUE)` — access modifiers
- `SHOULD_NOT_SLEEP(TRUE)` — forbid sleeping

**Object Lifecycle**: For `atom/movable` objects, use `.relocateToNull()` instead of `del()` to allow GC. For datums, clear all references and let GC handle it. Only use `del()` for circular references that GC cannot resolve.

### Protected Directory

**`Code/__Framework/`** must not be modified unless explicitly asked. This code is foundational — mistakes cascade across the whole codebase.

## Coding Standards

Naming:
- `camelCase` — vars and procs
- `Pascal_Snake_Case` — verbs (for BYOND command-line readability)
- `UPPER_CASE` — `#define` constants only
- Boolean vars/procs must use auxiliary verbs: `isFlying`, `hasItem`, `shouldReset`, `didFly`

Variables:
- Always type vars with full type path: `var/obj/item/Weapon/Melee/sword`
- Use `var/list/name` and `var/alist/name` for lists
- Prefer `var/Type/x = new()` over `var/Type/x = new /Type()`
- Use `TRUE`/`FALSE`, never `1`/`0` for booleans

Type checking:
- Create and use type constructor procs: `/proc/Foo() return new /Foo()`
- Create `isXxx()` wrapper procs rather than inline `istype()` calls
- Prefer `isnum(x)` / `istext(x)` over truthiness checks

Control flow:
- Use early returns to avoid nesting: invert conditions and `return` at the top
- No `goto` or labels
- No constant lists inside procs — declare them as globals

Cross-system communication:
- Use signals for cross-system events, not direct proc calls
- Use registries/events when a feature needs to respond to changes in another system
- No pre-emptive code (YAGNI) — implement only what the current feature needs

New files in `Code/__Game/` should follow the component naming pattern: `FeatureName.Structure.dm` (e.g., `TurnCombat.Battle.dm`, `Crafting.Recipe.dm`). When adding new includes, register them in `RoleplayProject.dme` under the `BEGIN_INCLUDE`/`END_INCLUDE` block.

## Legacy Code Context

Most flat `.dm` files in `Code/` root (e.g., `PerkDatabase.dm`, `_RoleplayProject.dm`, `Items.dm`, `Map.dm`) are legacy and are actively being migrated into `Code/__Game/`. When working in legacy files, be aware they may use patterns that violate current standards (`del()`, `goto`, untyped vars, `0`/`1` booleans, deeply nested ifs). Use `#warn` comments for violations that cannot be addressed immediately.
