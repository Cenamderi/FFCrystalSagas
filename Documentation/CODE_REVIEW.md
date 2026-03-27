# Fantasy United — Full Systems Code Review

> Generated 2026-03-27 · Branch: `Fantasy-United` · Covers all `.dm` files in `__Framework/`, `__Game/`, and legacy `Code/` root

---

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Signal System](#signal-system)
3. [Subscriptions (EventEmitter / Callback / Cooldown / Timer / Debounce)](#subscriptions)
4. [Stat System (StatSingle / StatPool / StatGroup)](#stat-system)
5. [Service Registry](#service-registry)
6. [Object Pool](#object-pool)
7. [Save System](#save-system)
8. [Logger](#logger)
9. [Container](#container)
10. [Connection Manager](#connection-manager)
11. [UI Framework (CSS / Themes / Hors Pattern)](#ui-framework)
12. [TurnCombat System](#turncombat-system)
13. [Ability System](#ability-system)
14. [Character Creation](#character-creation)
15. [Stats System (Mob)](#stats-system-mob)
16. [Crafting System](#crafting-system)
17. [Gathering System](#gathering-system)
18. [NPC System](#npc-system)
19. [Perk System](#perk-system)
20. [Trance System](#trance-system)
21. [Movement System](#movement-system)
22. [Legacy Code (Root-Level Flat Files)](#legacy-code)
23. [Cross-Cutting Issues](#cross-cutting-issues)
24. [Priority Bug List](#priority-bug-list)

---

## Architecture Overview

The codebase has two parallel layers:

- **Modern `__Framework/` + `__Game/`** — fully structured, documented, event-driven systems using `StatGroup`, `EventEmitter`, `Service`, typed vars, and data-driven datums.
- **Legacy `Code/*.dm` flat files** — older gameplay code (PerkDatabase, _RoleplayProject, Items, Map, Crafting, Gathering, Administration) using direct mob vars, switch-case content definitions, and minimal abstraction.

Both layers coexist. Several domains (crafting, gathering, NPC) have both a legacy file AND a modern `__Game/` equivalent running in parallel. This is the primary structural risk in the codebase.

**Entry point**: `RoleplayProject.dme` — includes all source files. Initialization runs through `__init.dm` → `world/New()` in `Code/world.dm` → `initializeGameSystems()` in `Code/__Game/GameInit.dm`.

---

## Signal System

**File:** `Code/datums/signals.dm`

Datum-level pub/sub system. Each `/datum` can register handlers on other datums via `register_signal(target, DSIG_..., "procname")`, emit via `raise_signal(DSIG_..., args...)`, and clean up via `cleanup_signals()`. Uses bi-directional tracking (`signals_lookup` on the target, `signals_hooked` on the registrant).

**Bug — `unregister_signal` infinite loop:**
```dm
// WRONG — recursive call uses sigtype (the list) instead of sig (the element)
for(var/sig as anything in sigtype)
    unregister_signal(target, sigtype)   // should be: unregister_signal(target, sig)
```

**Note:** Signal constants in `__DEFINES/signals.dm` only cover connection lifecycle. Combat/turn signals are redefined locally in `TurnCombat.Defines.dm`. All signal constants should be centralized.

---

## Subscriptions

**Files:** `Code/__Framework/Subscriptions/`

### EventEmitter
Pub/sub emitter pattern. `listen(cb)` registers, `cancel(cb)` removes, `notify(...)` fires all callbacks.

`notify()` uses double `spawn()` — one to return immediately, one per callback for async execution. Consequences:
- Callback execution order is non-deterministic.
- Exceptions inside callbacks are silently swallowed.
- You cannot write synchronous code that depends on a callback having completed after `notify()` returns.
- `clear()` uses `del callback` — violates project standards (Callback is a datum; should null the reference and let GC handle it).

### Callback
Wraps a proc path or (object + procname) pair. Invoked via `invoke(arglist(args))`. Mixes two invocation modes in one type without documentation. No null-safety on `source` before the `call()`.

### Cooldown
Time-based cooldown using `world.time`. `lengthen()`, `setDuration()`, `reduce()`, `refire()` are well-designed.

**Issue:** Arithmetic operators (`operator+`, `operator-`, etc.) return raw tick-count numbers, not `Cooldown` objects. `operator+(b)` returns `timeEnd + b` — the result is a number and can't be stored back as a `Cooldown`. These operators are misleading.

### Timer
Single-fire timer using `spawn()` + `sleep()`. If the Timer datum is GC'd or deleted while sleeping, the spawned proc still runs and will reference `canceled`/`listeners` on a dead object. No null-guard inside `time()`.

### Debouncer
Rate-limiting gate. `start()` marks execution beginning, `complete()` may sleep to enforce a minimum time, `ready()` polls state. `complete()` sleeping in-place is subtle — callers must be aware it will hold their thread. This is not documented.

---

## Stat System

**Files:** `Code/__Framework/Stat/`

Three-tier design: `StatSingle` (unbounded scalar) → `StatPool` (value/max pair with clamping) → `StatGroup` (base × modifier × multiplier + addition with reactive `currentValue`). All expose full arithmetic operator overloads and `EventEmitter`-based change subscriptions.

### StatGroup Bug — Inverted Guard in `setBase()`
```dm
setBase(value)
    if(!isNumber(value))
        return TRUE   // BUG: should return FALSE
    baseValue.setValue(value)
    updateCurrent()
    return TRUE
```
Silently returns success and does nothing when passed a non-number.

### StatPool Bug — Reversed Ratio in `setMaxValue(matchChange = TRUE)`
```dm
var/difference = oldMaxValue / newMaxValue   // BUG: backwards
value *= difference
```
If max increases from 100 → 200, `difference = 0.5` and current value halves. Should be `newMaxValue / oldMaxValue`.

### StatPool/StatGroup EventEmitter Leak on Save/Load
`valueEmitter`/`maxValueEmitter` on every `StatPool` and `StatSingle` are serialized to the savefile (they're not `tmp`). On load, old `Callback` objects inside those emitters may reference dead or wrong objects. All emitters on stat types should be `tmp` and rebuilt in `Read()`.

---

## Service Registry

**Files:** `Code/__Framework/Service/`

Singleton-by-type pattern with a `ServiceRegistry` global. `getService(type)` creates the service if it doesn't exist, using a `currently_creating` guard to prevent infinite recursion.

**`del()` violations:**
- `Service.New()` uses `spawn(1)` + `del(src)` to destroy a duplicate.
- `ServiceRegistry.removeService()` uses `del(services[serviceType])`.
Both should clear references and let GC handle cleanup.

**`getService()` logs via `SystemLog()` before the logger may be initialized** during very early world init.

---

## Object Pool

**Files:** `Code/__Framework/Pool/`

`Pool` manages reusable `atom/movable` objects. `checkoutObject()` returns from pool or creates new. `returnObject()` returns to pool. `cleanup()` prunes objects idle longer than `cleanupInterval`.

**`del()` violations in `Pool.Service.dm`:**
`addPool()` and `removePool()` both `del(pools[poolType])` — should clear reference and let GC handle `Pool` datums.

**`PoolService.getPool()` bad type check:**
```dm
getPool(poolType)
    if(!isPool(poolType))   // BUG: poolType is a /type path, not a Pool instance
        addPool(poolType, new poolType())
```
`isPool()` on a type path always returns `FALSE`, so `addPool()` is called on every `getPool()` invocation even when the pool already exists.

**`cleanup()` only prunes a prefix** — iterates from front and breaks on first non-expired object, leaving stale objects deeper in the list.

---

## Save System

**Files:** `Code/__Framework/Save/`

Robust player save system: atomic write via temp file, dual main + backup, emergency backup on failure, 3-attempt retry logic, periodic autosave every 5 minutes, per-player log file.

**`loadPlayer()` uses blocking `input()`** when asking about restoring a manual backup — this freezes the login thread for that player and could stall the world if many players are logging in simultaneously.

**`periodicSaveLoop()` holds a permanent reference to `client/src`** in a `while` loop. If the client somehow becomes unreachable before logout, this loop leaks.

**`saveExclusions` and manual saves:** `pixloc` is in `saveExclusions` (excluded from auto-save pass) but re-saved manually in `atom/movable.Write()`. This is correct but non-obvious; `pixloc` appears to be intentionally managed outside the default serialization.

**`WorldSave.System.dm`** handles `/datum/system` persistence via the `save_id` + versioned `Save()`/`Load()`/`Migrate()` lifecycle. `save_version` must be incremented on every format change.

---

## Logger

**File:** `Code/__Framework/Logger/Logger.dm`

Simple `text2file` logger with HTML-styled log levels (info/warn/error/debug). All vars are `tmp` (correct — loggers shouldn't be saved).

**Minor:** The full file path `"[savePath]/[fileName].[saveExtension]"` is re-concatenated on every `logRaw()` call. Should be cached in `New()` and only rebuilt when path components change.

---

## Container

**File:** `Code/__Framework/Container/Container.dm`

A typed list wrapper with a `bearer` reference. `+=`/`-=` operators delegate to `add()`/`remove()`. `bearer` is `tmp` (not persisted).

No iteration helpers (`find`, `filter`, `forEach`) — all consumers must iterate `contents` directly, leaking the internal list. Every consumer is coupled to the container's implementation detail.

---

## Connection Manager

**File:** `Code/__Framework/Connection/Connection.Manager.dm`

Central singleton (`global.connections`) that unifies the full player connection lifecycle via `EventEmitter` events: connect → enter world → loaded/created → exit world → disconnect. Also coordinates saves on disconnect.

**`handleClientDisconnect()` calls `P.session.cleanup()`** with no null check on `session`. If `session` was never assigned or was already cleaned up, this will error at runtime.

**Dual `isCharacterInitialized` initialization path:** Both `Connection.Manager.handlePlayerCreated()` and `client.setCharacterIsInitialized()` (in `Savefile.System.dm`) set this flag independently. One could fire without the other in edge cases.

---

## UI Framework

**Files:** `Code/__Framework/UI/` + `Code/__Game/UI/`

Browse-window HTML/CSS/JS rendered in BYOND panels (Hors Pattern). `CSS` global singleton (`/StyleManager`) provides all styles via procs. Five themes with CSS custom properties (`--color-accent`, `--color-panel`, etc.). `create_button()`, `create_table()`, `create_tabs()` generate HTML. JS functions must be exposed on `window.functionName` for BYOND `output()` calls.

**`ChroniclesUI` JS object name** is from the upstream ported project — should be renamed to `FantasyUnitedUI` or `GameUI`.

**`MainMenu.Bridge.dm`** + `MainMenu.Reactive.dm` + `MainMenu.Topic.dm` form the unified menu replacing all legacy `browse()` calls. `RefreshMainMenuTab(tab)` is the canonical way to update UI sections.

The new menu system needs to fully replace legacy winset calls in `testinghyperlinks.dm`, `Inventoryscreen.dm`, and the old `CharSheet.dm` pattern.

---

## TurnCombat System

**Files:** `Code/__Game/TurnCombat/`

The most complete and best-documented system in the codebase. Implements FFd20/Pathfinder 1e turn-based combat:

| File | Responsibility |
|---|---|
| `TurnCombat.Defines.dm` | All `#define` constants (states, teams, action types, signals) |
| `TurnCombat.Battle.dm` | Lifecycle manager — SETUP → INITIATIVE → ACTIVE → ENDED |
| `TurnCombat.TurnOrder.dm` | Initiative rolling, insertion sort, turn progression |
| `TurnCombat.Combatant.dm` | Per-mob state (action economy, AoO, flat-footed, status list) |
| `TurnCombat.Turn.dm` | Single-turn execution handler |
| `TurnCombat.Action.dm` | Action datum (melee, ranged, spell, etc.) |
| `TurnCombat.Resolution.dm` | d20 rolls, damage, crits, elemental, saving throws |
| `TurnCombat.StatusEffect.dm` | 20+ FFd20 conditions (Blinded, Paralyzed, Haste, Regen, etc.) |
| `TurnCombat.Utilities.dm` | Shared helpers (stat mod lookup, save lookup, resource check) |

### Bugs / Stubs

**`TurnBattle.Del()` uses `del`:**
```dm
del turnOrder
del currentTurn
```
Should be `turnOrder = null` / `currentTurn = null`.

**Elemental interactions are a stub:**
`resolveElementalInteraction()` always returns unmodified damage. The Fire↔Ice, Lightning↔Water wheel is defined but not connected to mob stats.

**AoO range checking is a stub:**
`checkAttacksOfOpportunity()` triggers AoOs against all enemies in the battle regardless of position. Proper grid distance checking is a `// TODO`.

**Flee always succeeds:**
`attemptFlee()` unconditionally calls `endBattle(BATTLE_OUTCOME_FLED)`. No DEX vs perception check implemented.

**Flat-footed AC calculation is incorrect:**
`effectiveFlatFootedAC = baseAC - dexMod`. If `armorClass.currentValue` already excludes DEX, this double-subtracts. Should be `baseAC` with DEX explicitly excluded from the AC pool, not subtracted again.

**`onCombatantKO` naming collision:**
`TurnBattle` has both `var/EventEmitter/onCombatantKO` and `proc/onCombatantKO(combatant)`. The proc calls `onCombatantKO.notify(...)` which works, but DM may mis-resolve the proc vs var reference in certain contexts.

---

## Ability System

**Files:** `Code/__Game/Abilities/`

`/obj/Ability` lives in mob contents (persists across saves — correct BYOND pattern). Mastery system: `experience` (0–100), `getMasteryFactor()` returns 0.5–1.0 bonus multiplier. `Ability.Job.dm` defines per-job archetype subtypes (category, grantingJob, scalingStat). Actual ability instances are in `Database/Jobs/` and `Database/Magic/`.

**Ability hierarchy gap:**
`Ability.Job.dm` defines empty archetypes (e.g. `/obj/Ability/Job/Viking`) but the per-job database files in `Database/Jobs/` still use the old `/obj/perk` pattern. Nothing actually extends `/obj/Ability/Job/Viking`. The new type hierarchy and the old perk database are not yet reconciled.

**`canAffordCosts()` / `payCosts()` called but not defined in `Ability.Base.dm`** — these must live in `TurnCombat.Utilities.dm`. Load order matters; if that file isn't compiled first this will error.

---

## Character Creation

**Files:** `Code/__Game/Character/Creation/`

`/datum/character_creation_controller` (global singleton) orchestrates creation via an abstracted dialogue layer (`say()`, `askChoice()`, `askText()`) designed to be swappable between blocking `alert()`/`input()` and a future browse-chat UI.

**Registry always falls back to legacy:**
`selectRace()` calls `getAvailableRaces()` — if the registry is empty it falls back to `selectRaceLegacy()`. The `Code/__Game/Data/Races/Races.dm` and `Code/__Game/Data/Jobs/Jobs.*.dm` files define schemas but don't appear to populate `global.race_registry` / `global.job_registry` with instances. The legacy switch-case path (`applyRaceLegacy`, `applyJobLegacy`) is always taken.

**`applyJobLegacy()` bypasses PerkManager:**
Every perk grant uses `M.contents += p1` directly, skipping `givePerk()` → `applyPerkEffects()`. Stat effects from perks are applied correctly but the centralized handler system is never triggered during character creation.

**Hardcoded ckey access lists:**
`Admin4.Find(M.ckey)`, `Cyborg.Find(M.key)`, `Albhed.Find(M.key)`, `Timemage.Find(M.key)`, etc. are old savefile-based access control lists embedded directly in character creation. These should be moved to the admin system.

**Equipment selection uses `createWeaponFromArchetype()` / `createArmorFromArchetype()`** — the modern factory path. This part is correctly migrated.

---

## Stats System (Mob)

**File:** `Code/__Game/Stats/Stats.Mob.dm`

Declares all `StatPool` (HP/MP/SP), `StatGroup` (STR/DEX/CON/INT/WIS/CHA, combat stats, saves, 17 skills), and `StatSingle` (currency, EP, RPP, AP) vars on `/mob`. Initialization lives in `Stats.Init.dm`.

**Skills as `StatGroup`** is correct for proficiency bonus support, but the `modifier` (proficiency multiplier) component likely starts at 1 for all skills and is never set during initialization.

**EventEmitter leak risk:** All `StatPool`/`StatGroup` emitter objects are non-`tmp` and serialize into the savefile. On load, old `Callback` listeners inside them may reference dead or mismatched objects. All emitters should be `tmp`.

---

## Crafting System

**Files:** `Code/__Game/Crafting/`

Tag-based system matching the design in `Craft Notes.txt`. Equipment rank (E–SS) determines tag capacity (3–21), ability slots (1–5), and materia slots (0–4). Tags are aggregated probabilistically when materials exceed the rank limit.

| Sub-system | File |
|---|---|
| Constants & rank config | `Crafting.Defines.dm` |
| Recipe data & registry | `Crafting.Recipe.dm` |
| Profession levels | `Crafting.Profession.dm` |
| Execution flow | `Crafting.Execution.dm` |
| Tag → bonus mapping | `Crafting.EquipBonuses.dm` |
| Ability pool selection | `Crafting.AbilityPool.dm` |
| Tag distribution math | `Crafting.TagAggregator.dm` |
| UI | `Crafting.UI.dm` |
| Weapon enhancement | `WeaponEnhancement/` (Enchanting, Gilding, Loring, Mastercrafting) |

**Dual-system problem:** `Code/Crafting.dm` (legacy) and `Code/__Game/Crafting/` (new) both exist. The legacy `UpdateCraft()` now stubs to `RefreshMainMenuTab("craft")` but legacy callers still exist throughout the codebase.

**`Crafting.TagAggregator.dm`** implements the random tag distribution when materials exceed rank limits — a core mechanic that requires thorough testing since the random selection can give non-intuitive results (e.g., equal-weight materials each get equal-chance representation but individual outcomes vary).

---

## Gathering System

**Files:** `Code/__Game/Gathering/`

Five gathering skills (Mining, Logging, Botany, Hunting, Fishing), five rarity tiers (Common–Legendary), three node richness levels, five tool tiers. All timing, yield, and depletion constants are parameterized in `Gathering.Defines.dm`.

**`MSG_GATHER_SUCCESS "You successfully gathered %ITEM%!"` uses `%ITEM%` as a substitution marker** (not DM's native `[var]` interpolation). Callers must manually substitute, which is error-prone. Should use a proc: `getGatherSuccessMsg(itemName)`.

**`MoogleGatherer.dm`** is a parallel gathering variant where the player's Moogle companion gathers on their behalf. It shares no base type with the main gathering flow — entirely separate code path.

**Dual-system problem:** `Code/Gathering.dm` (legacy Moogle box-based gathering) and `Code/__Game/Gathering/` (new node-based system) both exist. Daily limits (`maxnodes`) and profession levels span both systems.

---

## NPC System

**Files:** `Code/__Game/NPC/`

`NPC.Template.dm` is the standout piece: a data-driven datum defining all NPC stats/abilities. `spawnNpc(loc)` creates a mob from the template; `fromNpc(source)` reverse-engineers a template from an existing mob. `NPC.TemplateRegistry.dm` + `NPC.Factory.dm` complete the pattern.

**Template ability paths use `/obj/perk`** not `/obj/Ability`: `for(var/obj/perk/p in source.contents) if(p.isAbility) abilities += p.type`. The new ability hierarchy and old perk-based definitions are not reconciled — templates work with the old system.

**Monster definitions** (`Monster.ARank.dm` through `Monster.SRank.dm`) and summon definitions likely still extend `/mob/npc` directly, not via templates. The template system exists alongside direct mob definitions.

---

## Perk System

**Files:** `Code/__Game/Perks/`

`givePerk()` / `hasPerk()` / `getPerk()` / `removePerk()` in `PerkManager.dm`. `applyPerkEffects()` routes to named handlers via `PERK_HANDLERS[perkName]`. `applyStatBoosts()` correctly uses the `StatGroup`/`StatPool` operator API.

**`removePerk()` uses `del()`:**
```dm
/proc/removePerk(perkName, mob/target)
    var/obj/perk/perk = getPerk(perkName, target)
    del(perk)   // BUG: perk is /obj — must use perk.relocateToNull()
```

**The main database (`PerkDatabase.dm`, ~400KB)** is the largest file in the project and remains entirely in legacy format. `Code/__Game/Perks/Database/` is the migration target but is only partially populated.

`SummonManager.dm` manages summoned companion lifecycle driven by perks — a perk subsystem that is perk-dependent for initialization.

---

## Trance System

**Files:** `Code/__Game/Trance/`

The cleanest new system in the codebase. `TranceController` owns a `TranceGauge`, listens to gauge events via `Callback`, applies `StatGroup.addMultiplier()` for stat bonuses, and uses `EventEmitter`-based events (`onActivated`, `onDeactivated`, `onStateChanged`).

**`drainLoop()` has a race condition:**
```dm
proc/drainLoop()
    while(isDraining && state == TRANCE_STATE_ACTIVE)
        gauge.consume(drainAmount)
        sleep(TRANCE_DRAIN_TICK_INTERVAL)
```
If `Del()` runs and nulls `owner`/`gauge` while the `sleep()` is in progress, the next iteration will call `gauge.consume()` on a null reference. Needs a null guard at the top of each iteration.

**Multiplier stacking:** `applyStatBonuses()` adds `(physicalAttackMult - 1)` to `StatGroup.multiplier`. If another system modifies `multiplier` simultaneously, the trance removal via `subtractMultiplier()` will produce incorrect results. There's no stacking protection.

---

## Movement System

**Files:** `Code/__Game/Movement/`

Custom vector-based movement (not BYOND tile-step). `VectorMovement.Client.dm` handles input, `VectorMovement.Mob.dm` applies velocity, `VectorMovement.Tick.dm` runs the update loop, `VectorMovement.Utils.dm` provides math helpers. `BoundingBox.dm` + `Bounds.*.dm` handle collision detection.

The world idle loop in `__init.dm` (`funny_ticker_loop_to_make_debugger_work`) exists because this system is so lightweight that auxtools can't attach a debugger without a synthetic always-running loop — documented with a comment explaining the reasoning.

---

## Legacy Code

Root-level `Code/*.dm` flat files — functional but using older patterns:

| File | Size | Key Issues |
|---|---|---|
| `PerkDatabase.dm` | ~400KB | Mega-file, 8,954+ lines, all perk definitions in one place |
| `_RoleplayProject.dm` | ~13KB | Login, logout, world init, admin list, character creation remnants |
| `Administration.dm` | ~39KB | Admin tools, some `del()` usage, post-del var access |
| `Map.dm` | ~55KB | Turf definitions, some `for X in world` loops |
| `Crafting.dm` | ~66KB | Legacy crafting, coexists with `__Game/Crafting/` |
| `Items.dm` | ~36KB | Legacy items, mixed concerns |
| `Gathering.dm` | ~34KB | Legacy gathering, coexists with `__Game/Gathering/` |
| `Mobstats.dm` | ~13KB | Legacy flat stat vars (migrated to StatGroup/StatPool) |

The **dual-system problem** across Crafting, Gathering, NPC, and Items is the highest-risk ongoing maintenance issue. Until each legacy file is fully drained into its `__Game/` equivalent and removed, both systems run in parallel and inconsistencies compound.

---

## Cross-Cutting Issues

### Two Event Systems
The `/datum` signal system (`register_signal`/`raise_signal`) and the `EventEmitter`/`Callback` subscription system are both used with no documented rule for when to use which. Recommendation: use `EventEmitter` for pub/sub (many anonymous listeners), use `raise_signal` for known lifecycle hooks between coupled systems.

### `del()` Violations in Framework
Multiple occurrences in protected framework code: `Service.New()`, `ServiceRegistry.removeService()`, `Pool.Service.dm`, `TurnBattle.Del()`, `PerkManager.removePerk()`. These violate the project's own standards and should be addressed before the framework is considered stable.

### Character Creation Registry Not Populated
`Code/__Game/Data/Jobs/` and `Code/__Game/Data/Races/` define schema types but don't appear to register instances into `global.job_registry` / `global.race_registry`. The modern creation path is never exercised — the legacy switch-case is always taken.

### `isType()` vs `istype()` Inconsistency
Some code uses the project's `isType()` wrapper, some uses raw `istype()`. The standard requires wrappers — this needs to be consistently enforced.

### StatPool/StatGroup EventEmitter Serialization
`EventEmitter` and `Callback` objects inside `StatPool`/`StatGroup` are non-`tmp` and will serialize into savefiles. On load these old callback references may point to dead objects. All stat-system emitters must be marked `tmp`.

---

## Priority Bug List

| # | Severity | File | Issue |
|---|---|---|---|
| 1 | 🔴 Bug | `Code/datums/signals.dm` | `unregister_signal` list branch calls `unregister_signal(target, sigtype)` instead of `unregister_signal(target, sig)` — infinite loop |
| 2 | 🔴 Bug | `Code/__Framework/Stat/Stat.Group.dm` | `setBase()` returns `TRUE` when `!isNumber(value)` — inverted guard |
| 3 | 🔴 Bug | `Code/__Framework/Stat/Stat.Pool.dm` | `setMaxValue(matchChange=TRUE)` ratio is backwards (`oldMax / newMax` should be `newMax / oldMax`) |
| 4 | 🔴 Bug | `Code/__Framework/Pool/Pool.Service.dm` | `getPool()` calls `isPool(poolType)` on a type path, always `FALSE` — creates duplicate pools |
| 5 | 🟡 Risk | `Code/__Framework/Stat/*.dm` | All `EventEmitter` instances on stat objects are non-`tmp` and serialize to savefile — stale callback references on load |
| 6 | 🟡 Risk | `Code/__Game/Perks/PerkManager.dm` | `removePerk()` calls `del(perk)` on an `/obj` — must use `perk.relocateToNull()` |
| 7 | 🟡 Risk | `Code/__Framework/Service/Service.dm` | `Service.New()` and `ServiceRegistry.removeService()` use `del()` — project standard violation |
| 8 | 🟡 Risk | `Code/__Game/TurnCombat/TurnCombat.Battle.dm` | `Del()` uses `del turnOrder` / `del currentTurn` |
| 9 | 🟡 Risk | `Code/__Game/Trance/Trance.Controller.dm` | `drainLoop()` may access null `gauge` after `Del()` runs mid-sleep |
| 10 | 🟢 Gap | `Code/__Game/Character/Creation/` | Job/race registries never populated — legacy switch-case always used |
| 11 | 🟢 Gap | `Code/__Game/TurnCombat/TurnCombat.Resolution.dm` | Elemental interactions, flee check, and AoO range are all stubs |
| 12 | 🟢 Gap | `Code/__Game/Abilities/` | New `/obj/Ability` hierarchy exists but no ability instances extend it — all abilities still use `/obj/perk` |

---

*Fantasy United / Crystal Sagas Full Systems Review · Branch: Fantasy-United · Reviewed by Oz*
