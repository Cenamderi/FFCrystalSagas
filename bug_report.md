# Fantasy United — Bug Report

> Branch: `Fantasy-United` · Started: 2026-03-27
> Systems are reviewed one at a time in order. Bugs are appended as each system is completed.

---

## Severity Legend

| Symbol | Meaning |
|---|---|
| 🔴 **BUG** | Confirmed incorrect behaviour — will cause wrong results or crashes |
| 🟡 **RISK** | Code that is legal but fragile — likely to break under certain conditions |
| 🟠 **STANDARD** | Violates the project's own coding standards (del, goto, naming, etc.) |
| 🔵 **STUB** | Feature that is intentionally or accidentally not implemented |
| 🟢 **NOTE** | Not a bug, but worth tracking for awareness |

---

## Systems Reviewed

---

## 1. Signal System
`Code/datums/signals.dm` · `Code/datums/datum.dm`

---

### SIG-01 🔴 BUG — `unregister_signal` infinite loop on list input
**File:** `Code/datums/signals.dm` line 31

```dm
/datum/proc/unregister_signal(datum/target, list/sigtype)
    if(islist(sigtype))
        for(var/sig as anything in sigtype)
            unregister_signal(target, sigtype)  // BUG: passes sigtype (the whole list), not sig (the element)
```

When a list of signal types is passed, the recursive call passes the full list `sigtype` again instead of the current element `sig`. This creates infinite recursion — every call immediately recurses with the same list, eventually causing a stack overflow. Should be `unregister_signal(target, sig)`.

---

### SIG-02 🔴 BUG — `cleanup_signals()` modifies `signals_hooked` during iteration
**File:** `Code/datums/signals.dm` lines 50–51

```dm
/datum/proc/cleanup_signals()
    for(var/datum/D as anything in signals_hooked)      // iterating signals_hooked
        unregister_signal(D, signals_hooked[D])         // which calls: signals_hooked -= target, signals_hooked = null
```

`unregister_signal` removes entries from `signals_hooked` and may null the list entirely. Modifying a list while DM is iterating it with `for(... in list)` causes unpredictable behaviour — entries can be skipped or the iterator can run past the end. Fix: copy before iterating.

```dm
// Fix:
var/list/copy = signals_hooked?.Copy()
for(var/datum/D as anything in copy)
    unregister_signal(D, copy[D])
```

---

### SIG-03 🔴 BUG — `cleanup_signals()` second loop modifies `signals_lookup` during iteration
**File:** `Code/datums/signals.dm` lines 52–55

```dm
for(var/sig as anything in signals_lookup)          // iterating signals_lookup
    var/list/datums = signals_lookup[sig]
    for(var/datum/D as anything in datums)
        D.unregister_signal(src, sig)               // modifies target.signals_lookup[sig] — which IS signals_lookup[sig]
```

`D.unregister_signal(src, sig)` calls `target.signals_lookup[sigtype] -= src` (where target is `src` here). This modifies the inner list `datums` which the second `for` is currently iterating. The outer loop also iterates `signals_lookup` which `unregister_signal` may also null. Same fix — copy both lists before iterating.

---

### SIG-04 🟡 RISK — `raise_signal()` iterates a live reference, not a copy
**File:** `Code/datums/signals.dm` lines 63–70

```dm
var/list/datums = signals_lookup?[sigtype]  // reference, not a copy
...
for(var/datum/D as anything in datums)
    call(D, proctype)(arglist(argv))         // if handler calls unregister_signal(), datums is modified mid-iteration
```

If any signal handler calls `unregister_signal()` on the same signal during processing (a valid pattern — e.g., a one-shot listener that removes itself after firing), the `datums` list will be modified while it's being iterated. This will cause handlers to be skipped. Fix: `var/list/datums = signals_lookup?[sigtype]?.Copy()`.

---

### SIG-05 🟡 RISK — `signals_lookup` and `signals_hooked` are serialized to savefiles
**File:** `Code/datums/datum.dm` lines 24–28

`signals_lookup` and `signals_hooked` are non-`tmp` vars on `/datum`. Any datum that is saved to a savefile (players, world objects) will serialize these lists — including the datum references they contain. On load, those datum references will point to new (different) instances, or to garbage if the target was not also saved. This silently breaks the signal graph after a save/load cycle.

Fix: Both vars should be declared `tmp` (or marked in `saveExclusions`). Signal registrations should be rebuilt as part of the datum's `Read()` hook.

---

### SIG-06 🟢 NOTE — `register_signal` warns on overwrite but doesn't prevent it
**File:** `Code/datums/signals.dm` line 14–16

```dm
if(target.signals_lookup[sigtype][src])
    stack_trace("overwriting [sigtype] on [target.type]; this is bad practice")
target.signals_lookup[sigtype][src] = procpath   // overwrites silently after warning
```

The warning fires but the overwrite still happens. If the intent is to prevent double-registration, it should `return` after the stack_trace. If overwriting is valid (replacing a handler), the warning is misleading. Intent needs to be clarified.

---

## 2. Subscriptions
`Code/__Framework/Subscriptions/` — EventEmitter, Callback, Cooldown, Timer, Debouncer

---

### SUB-01 🟠 STANDARD — `EventEmitter.clear()` uses `del` on datums
**File:** `Event.Emitter.dm` line 51

```dm
clear()
    for(var/Callback/callback in listeners)
        del callback      // forbidden — Callback is a datum
    listeners = list()
```

The project standard explicitly forbids `del()` for datums. Null the references instead and let GC handle cleanup:
```dm
clear()
    listeners = list()
```

---

### SUB-02 🟡 RISK — `EventEmitter.notify()` iterates `listeners` without a copy
**File:** `Event.Emitter.dm` lines 56–59

```dm
notify()
    spawn()
        for(var/Callback/callback in listeners)     // live reference — not copied
            spawn() callback.invoke(arglist(args))  // if invoke() sleeps, listeners can be modified mid-iteration
```

The outer `spawn()` runs immediately until it yields. The inner `spawn()` fires each callback. If any callback implementation sleeps (directly or through a call chain), control returns to the outer for-loop, and `listen()` or `cancel()` could modify `listeners` mid-iteration. Fix: capture a copy before iterating:
```dm
spawn()
    var/list/snapshot = listeners.Copy()
    for(var/Callback/callback in snapshot)
        spawn() callback.invoke(arglist(args))
```

---

### SUB-03 🟡 RISK — `EventEmitter.notify()` does not null-check `callback` before invoke
**File:** `Event.Emitter.dm` line 59

```dm
spawn() callback.invoke(arglist(args))
```

The inner `spawn()` defers execution. Between when the outer loop captures `callback` and when the inner spawn actually calls `invoke()`, `cancel()` or `clear()` may have removed or deleted that callback. There is no null/validity check before `invoke()`. If the callback datum was deleted, this will crash. A null check inside the spawned block is needed:
```dm
spawn()
    if(isCallback(callback))
        callback.invoke(arglist(args))
```

---

### SUB-04 🟠 STANDARD — `Callback.New()` uses `del src` on itself
**File:** `Callback.dm` line 17

```dm
New(procName, datum/source, procPath)
    ...
    else
        del src    // deletes itself in its own constructor
```

Deleting `src` inside `New()` with `del` is a standards violation and also causes the constructor to return a deleted object reference to the caller. The caller gets back a dead datum reference without knowing it. Should instead store a validity flag and return early, or use a factory proc that returns `null` on failure.

---

### SUB-05 🟡 RISK — `Callback.invoke()` duplicates type check but doesn't guard against GC'd `source`
**File:** `Callback.dm` lines 21–25

```dm
invoke()
    var/isValidType = istype(source, /datum) || istype(source, /client)
    if(istext(procName) && isValidType)
        return call(source, procName)(arglist(args))
```

`istype()` on a GC'd (soft-deleted) datum reference in some BYOND versions returns a truthy result for a brief window before the reference is cleaned up. If `source` has been GC'd but the reference hasn't been nulled, `call(source, procName)` may try to invoke a proc on a dead object. Should add a `if(source)` guard before `isValidType`.

---

### SUB-06 🟡 RISK — `Cooldown` arithmetic operators desync `duration` from `timeEnd`
**File:** `Cooldown.dm` lines 38–58

```dm
operator+=(b)           // modifies timeEnd
    timeEnd = timeEnd + b
operator-=(b)           // modifies timeEnd
    timeEnd = timeEnd - b
// ... *=, /= all modify timeEnd only

refire()                // uses duration — which was never updated
    timeEnd = world.time + duration
```

`lengthen()` and `reduce()` correctly update both `timeEnd` and `duration`. The arithmetic operators only update `timeEnd`. After using `+=` or `-=` to extend a cooldown, `duration` no longer reflects the actual cooldown length. Calling `refire()` will refire using the old pre-modification duration rather than the current one.

---

### SUB-07 🟡 RISK — `Timer.time()` runs in a spawned proc with no null-guard after sleep
**File:** `Timer.dm` lines 16–22

```dm
time(ticks)
    timeEnd = world.time + ticks
    sleep(ticks * world.tick_lag)   // yields here — Timer may be GC'd during sleep
    if(canceled) return FALSE       // accesses src.canceled — could crash if src is dead
    for(var/Callback/cb in listeners)
        cb.invoke()                 // accesses src.listeners — same risk
```

After `sleep()` resumes, there is no guard checking that `src` (the Timer datum) still exists. If all references to the Timer were released during the sleep period and it was GC'd, accessing `canceled` and `listeners` on a dead datum causes a runtime error. Fix: add a guard after sleep:
```dm
sleep(ticks * world.tick_lag)
if(!src || canceled) return FALSE
```

---

### SUB-08 🟡 RISK — `Debouncer.complete()` sleeps on the caller's thread without documentation
**File:** `Debouncer.dm` lines 27–31

```dm
complete()
    if(minTime && world.time < lastStart + minTime)
        var/difference = (lastStart + minTime) - world.time
        sleep(difference)     // blocks caller's thread
    isExecuting = FALSE
```

The `complete()` proc can sleep for an unbounded amount of ticks on the caller's thread. Nothing in the doc comment or type name signals this. Any caller that invokes `complete()` in a timing-sensitive proc (e.g., login, save, a combat round) will be silently held up. This needs prominent documentation or should be restructured to use `spawn()` internally.

---

### SUB-09 🟢 NOTE — `Cooldown.isFinished()` returns `TRUE` for a zero-duration cooldown immediately
**File:** `Cooldown.dm` line 13

```dm
isFinished()
    return world.time >= (timeEnd ? timeEnd : world.time)
```

If `timeEnd` is null or 0 (e.g., a `Cooldown` constructed with `Cooldown(0, 0)`), the expression evaluates to `world.time >= world.time` which is always `TRUE`. A just-created cooldown with zero seconds immediately reports as finished. This is arguably correct behaviour but may surprise callers who `new Cooldown(0)` expecting it to start a cooldown.

---

## 3. Stat System
`Code/__Framework/Stat/` — StatSingle, StatPool, StatGroup
`Code/__Framework/_Type/TypeChecks.Primitives.dm` + `TypeChecks.DM.dm`

---

### STAT-01 🔴 BUG — `isSavefile()` type check macro checks the wrong variable
**File:** `Code/__Framework/_Type/TypeChecks.DM.dm` line 26

```dm
#define isSavefile(value) istype(savefile, /savefile)   // BUG: checks global `savefile`, not `value`
```

`isSavefile(x)` always checks whether the global `savefile` variable is a savefile, completely ignoring the `value` argument passed to it. Should be `istype(value, /savefile)`.

---

### STAT-02 🔴 BUG — `isVector()` type check macro checks the wrong variable
**File:** `Code/__Framework/_Type/TypeChecks.DM.dm` line 30

```dm
#define isVector(value) istype(vector, /vector)   // BUG: checks global `vector`, not `value`
```

Same pattern as STAT-01. `isVector(x)` always checks the global `vector` var instead of the argument. Should be `istype(value, /vector)`.

---

### STAT-03 🔴 BUG — `StatGroup.setBase()` inverted guard returns `TRUE` on invalid input
**File:** `Stat.Group.dm` lines 59–64

```dm
setBase(value)
    if(!isNumber(value))
        return TRUE    // BUG: should return FALSE — silently reports success on bad input
    baseValue.setValue(value)
    updateCurrent()
    return TRUE
```

When a non-number is passed, the function returns `TRUE` (success) and changes nothing. Every caller that checks the return value is misled. Should be `return FALSE`.

---

### STAT-04 🔴 BUG — `StatPool.setMaxValue(matchChange=TRUE)` applies ratio in wrong direction
**File:** `Stat.Pool.dm` lines 74–77

```dm
if(matchChange)
    var/difference = oldMaxValue / newMaxValue   // BUG: backwards
    value *= difference
```

If max HP increases from 100 → 200 (e.g., a level-up), `difference = 100/200 = 0.5` and current HP is halved. The intent is to scale current HP proportionally when max HP changes. The formula should be `newMaxValue / oldMaxValue`. Also missing a zero-guard: if `newMaxValue == 0` this divides by zero.

---

### STAT-05 🟡 RISK — `StatPool.valueEmitter` and `maxValueEmitter` are not `tmp` — serialized to savefile
**File:** `Stat.Pool.dm` lines 29–30

```dm
EventEmitter/valueEmitter        // no `tmp` keyword — will be saved
EventEmitter/maxValueEmitter     // no `tmp` keyword — will be saved
```

Compare to `StatSingle.dm` line 21: `tmp/EventEmitter/valueEmitter` which is correctly marked `tmp`. For `StatPool`, both emitters will be serialized into player savefiles along with any `Callback` objects registered as listeners. After a save/load cycle, those Callback objects point to stale datum references from the previous session. All listeners on StatPool events are silently broken after load.

---

### STAT-06 🟡 RISK — `StatSingle.valueEmitter` is `tmp` but no `Read()` hook reinitializes it after load
**File:** `Stat.Single.dm` line 21, `Stat.Group.dm` (all StatSingle members)

`StatSingle.valueEmitter` is correctly `tmp` (not saved). However, BYOND's savefile restore (`savefile >> object`) does NOT call `New()`. So after loading a StatSingle from a savefile, `valueEmitter` is `null` (it was `tmp` — excluded from save). Any code that calls `setValue()`, `addValue()`, or `removeValue()` (which all call `valueEmitter.notify()`) will crash with a null reference.

Fix: implement a `Read(savefile/sav)` hook on `StatSingle` that reinitializes the emitter:
```dm
StatSingle/Read(savefile/sav)
    ..(sav)
    valueEmitter = EventEmitter()
```

---

### STAT-07 🟡 RISK — `isTruthyNumber` requires strictly positive — `setModifier(0)` silently fails
**File:** `TypeChecks.Primitives.dm` line 3, used throughout Stat.Group.dm

```dm
#define isTruthyNumber(value) (isnum(value) && ((value) > 0))
```

`isTruthyNumber(0)` is `FALSE`. Methods that use this guard — `setModifier()`, `setMultiplier()`, `addMultiplier()`, `subtractMultiplier()`, `addBase()`, `subtractBase()` — will silently do nothing if passed `0`. Attempting to zero out a stat modifier (`setModifier(0)`) to disable a stat buff is impossible through these procs. `setAddition()` correctly uses `isNumber()` instead. This inconsistency needs documentation at minimum, and a dedicated guard proc (`isValidStatValue`) that allows 0 for setters but not adders.

---

### STAT-08 🟠 STANDARD — `StatSingle.operator--` uses `isnum` instead of `isNumber` wrapper
**File:** `Stat.Single.dm` line 92

```dm
operator--(i)
    ...
    if(!isnum(i) && value != currentValue)   // `isnum` (built-in)

operator++(i)
    ...
    if(!isNumber(i) && value != currentValue) // `isNumber` (project wrapper)
```

Inconsistency between `operator++` (uses `isNumber`) and `operator--` (uses `isnum`). Should use the project's `isNumber` wrapper throughout.

---

### STAT-09 🟡 RISK — `StatPool.addValue()` with `hasLimit=FALSE` only ever increases `maxValue`
**File:** `Stat.Pool.dm` lines 48–50

```dm
addValue(addition)
    ...
    value += addition
    valueEmitter.notify()
    if(!hasLimit)              // when no limit: maxValue tracks value
        maxValue = value
        maxValueEmitter.notify()
```

`removeValue()` decreases `value` but does NOT update `maxValue` when `hasLimit=FALSE`. So for an unlimited pool, `maxValue` is only ever increased (by `addValue`) and never decreased (by `removeValue`). `maxValue` effectively becomes a high-water mark. If callers use `maxValue` to represent "current maximum capacity", this is a silent logic error.

---

---

## 4. Service Registry
`Code/__Framework/Service/Service.dm` · `Service.Registry.dm`

---

### SVC-01 🟠 STANDARD — `Service.New()` uses `del(src)` on a datum
**File:** `Service.dm` lines 15–16

```dm
New()
    var/Service/existingService = serviceRegistry.getService(type)
    if(isService(existingService))
        spawn(1)
            del(src)    // forbidden — Service is a datum
        return existingService
```

Datums should not be cleaned up with `del()`. The `spawn(1)` also introduces a 1-tick window where the duplicate instance still exists. Since no external references are held (caller gets `existingService` back from `New()`), simply allowing GC is sufficient.

---

### SVC-02 🟠 STANDARD — `ServiceRegistry.removeService()` uses `del()` on a datum
**File:** `Service.Registry.dm` line 66

```dm
removeService(serviceType)
    if(isService(services[serviceType]))
        del(services[serviceType])    // forbidden
```

Should be `services -= serviceType` (or `services[serviceType] = null`) and let GC handle the Service datum.

---

### SVC-03 🟡 RISK — `getService()` logs errors before the logger may be initialized
**File:** `Service.Registry.dm` line 23

```dm
if(!ispath(serviceType, /Service))
    SystemLog("GENERAL", "ERROR", "getService - serviceType is not a Service subtype: [serviceType]")
```

Services can be initialized very early in world startup. If `SystemLog` depends on `global.logger` and `getService()` is called before `initializeGameSystems()` has set up the logger, this call will fail silently or crash. Needs a logger null-guard or should fall back to `world.log`.

---

### SVC-04 🟢 NOTE — calling `new /SomeService()` directly creates two instances, one immediately deleted
**File:** `Service.dm` + `Service.Registry.dm`

When external code calls `new /FooService()` directly (instead of via `getService()`), the following happens:
1. `Service.New()` calls `getService(/FooService)` — getService creates a SECOND instance internally
2. getService stores the second instance and returns it
3. Service.New() receives the second instance as `existingService`, schedules `del(src)` (the first instance)
4. Caller receives the second instance

Two allocations happen for every direct `new /SomeService()` call. The pattern should be documented with a strong warning that all services should be obtained via `getService()`, not `new`.

---

## 5. Object Pool
`Code/__Framework/Pool/Pool.dm` · `Pool.Service.dm` · `Pooled.Movable.dm`

---

### POOL-01 🔴 BUG — `PoolService.getPool()` destroys and recreates the pool on every call
**File:** `Pool.Service.dm` lines 7–9

```dm
getPool(poolType)
    if(!isPool(poolType))          // poolType is a TYPE PATH, not a Pool instance
        addPool(poolType, new poolType())
    return pools[poolType]
```

`isPool(poolType)` calls `istype(poolType, /Pool)`. In BYOND, `istype()` with a type path as the first argument checks if the path is an instance — it is not, so this returns FALSE. Therefore `!isPool(poolType)` is always TRUE, and `addPool()` is always called. `addPool()` then finds the existing pool (`isPool(pools[poolType])` returns TRUE for the actual instance), calls `del(pools[poolType])` to destroy it, and stores a brand new empty pool.

**Every call to `getPool()` destroys the existing pool and all objects in it.** Any object that was checked out from the pool is now in a pool that has been deleted. The object pool system cannot function correctly with this bug.

Fix: check for an existing pool instance in `pools[poolType]` rather than checking the type path:
```dm
getPool(poolType)
    if(!isPool(pools[poolType]))
        addPool(poolType, new poolType())
    return pools[poolType]
```

---

### POOL-02 🟠 STANDARD — `PoolService.addPool()` and `removePool()` use `del()` on Pool datums
**File:** `Pool.Service.dm` lines 15, 21

```dm
addPool(poolType, pool)
    if(isPool(pools[poolType]))
        del(pools[poolType])    // Pool is a datum — forbidden

removePool(poolType)
    if(isPool(pools[poolType]))
        del(pools[poolType])    // Pool is a datum — forbidden
```

Same standard violation as SVC-02. Clear the reference and let GC handle it.

---

### POOL-03 🟡 RISK — `Pool.cleanup()` only prunes expired objects from the front of the list
**File:** `Pool.dm` lines 90–97

```dm
cleanup()
    while(objects.len && isTruthyNumber(cleanupInterval))
        var/atom/movable/object = objects[1]
        if(world.time - object.lastUsed > cleanupInterval)
            objects.Cut(1)
            object.relocateToNull()
        else
            break      // stops as soon as it finds a non-expired object at index 1
```

`returnObject()` appends objects to the back of the list. Older objects are at the front. The cleanup assumes the list is ordered oldest-first and stops at the first non-expired object. If a recently-returned object is at index 1 (which shouldn't happen if returns are chronological, but could if `returnObject()` is called out of order), NO objects are pruned even if there are stale ones at index 2+. All stale pool entries beyond index 1 can never be cleaned up.

---

### POOL-04 🟢 NOTE — `Pool.createObject(isActive=TRUE)` silently returns `null`
**File:** `Pool.dm` lines 55–57

```dm
createObject(isActive = FALSE)
    ...
    if(isActive)
        objects += object
        return null    // caller gets null, object is added to pool internally
```

The return `null` when `isActive=TRUE` is undocumented. A caller that does `var/obj = pool.createObject(isActive=TRUE)` gets null with no error. The parameter should be renamed to something clearer (e.g., `addToPool`) and the null return must be documented.

---

### POOL-05 🟢 NOTE — `Pool.cleanup()` uses `isTruthyNumber(cleanupInterval)` — a zero interval disables cleanup entirely
**File:** `Pool.dm` line 91

```dm
while(objects.len && isTruthyNumber(cleanupInterval))
```

`isTruthyNumber(0)` is FALSE (since isTruthyNumber requires > 0). A `Pool` with `cleanupInterval = 0` will never clean up any objects. If a subtype intends to clean up immediately (interval = 0 = "always expired"), it can't. Should be `isNumber(cleanupInterval)` with a separate check for meaningful interval.

---

### STAT-10 🟢 NOTE — `StatGroup` local var `currentValue` in `operator++`/`operator--` shadows the member var
**File:** `Stat.Group.dm` lines 139–161

```dm
operator++(i)
    var/currentValue = baseValue.value   // local var shadows member var `currentValue` (the StatSingle)
    addBase(1)
    if(!isNumber(i) && baseValue.value != currentValue)
        currentValue = baseValue.value
    return currentValue
```

The local variable `currentValue` has the same name as the member `StatSingle/currentValue`. While this is legal in DM (local scope takes precedence), it is confusing and a maintenance hazard. The local var shadows the member var inside these two procs. Recommend renaming the local var to `previousBase` or similar.

---

## 6. Save System
`Code/__Framework/Save/` — Savefile.System.dm, WorldSave.System.dm, IconPersistence.dm

---

### SAVE-01 🔴 BUG — `IconPersistence.dm` `Write()`/`Read()` are dead code — overridden by `Savefile.System.dm`
**File:** `IconPersistence.dm` lines 19, 62; `Savefile.System.dm` lines 379, 403

Both `IconPersistence.dm` and `Savefile.System.dm` define `atom/movable/Write(savefile/sav)` and `atom/movable/Read(savefile/sav)`. In DM, when two files define the same proc on the same type, the **last included** wins. From `.dme` order, `Savefile.System.dm` is included after `IconPersistence.dm`. Therefore `Savefile.System.dm`'s versions override `IconPersistence.dm`'s completely.

All icon persistence logic (custom icon caching, hash-based icon saving, standard icon path saving) is silently skipped on every save and load. The entire icon cache system (`cached_icons`, `getIconHash()`, `saveIconCache()`, `loadIconCache()`) is non-functional.

---

### SAVE-02 🔴 BUG — `getIconHash()` includes `world.realtime` — same icon never hits cache
**File:** `IconPersistence.dm` line 107

```dm
proc/getIconHash(icon/I)
    var/hash = "[I]_[length(I)]_[world.realtime]"   // world.realtime changes every second
```

Because `world.realtime` is different each time `getIconHash()` is called, the same icon will never generate the same hash twice. `cached_icons[hash]` will never find an existing entry. Every call to `Write()` adds a new entry to `cached_icons`, the cache grows indefinitely, and no cache hit ever occurs. (This is also moot due to SAVE-01, but the hash function is broken independently.)

---

### SAVE-03 🔴 BUG — `IconPersistence.World.dm` and `Service.Registry.dm` both define `world/New()`
**File:** `IconPersistence.World.dm` lines 4–7; `Service.Registry.dm` lines 3–6

Both files define:
```dm
world
    New()
        ..()           // one file
        serviceRegistry = new /ServiceRegistry()   // other file
```

DM uses the last included definition. Whichever file is included SECOND overwrites the first. One of them loses its `New()` logic entirely. If `Service.Registry.dm` is last, the `serviceRegistry` is initialized but `loadIconCache()` is never called. If `IconPersistence.World.dm` is last, the icon cache loads but `serviceRegistry` is never initialized (world crash on first `getService()` call). Both behaviors are wrong. These should be combined into a single `world/New()` or each should call a named proc from the other.

---

### SAVE-04 🔴 BUG — `loadGameDataArchive()` cannot update the caller's list variable
**File:** `WorldSave.System.dm` lines 105–135

```dm
/proc/loadGameDataArchive(archiveName, list/dataList, legacyKey = null)
    ...
    sav[archiveName] >> dataList    // replaces local dataList with loaded data
    ...
    return TRUE
```

In BYOND DM, `sav[key] >> var` REPLACES `var` with the loaded data (a new list). Since `dataList` is a function parameter, this only updates the local copy of the reference. The caller's variable (e.g., `perklist`, `weplist`) is **not** updated. All loaded data is discarded when the proc returns, and the caller's list remains unchanged.

Fix: Pass the list by returning it (change return type to `list`), or accept a path to a global var and assign it explicitly.

---

### SAVE-05 🔴 BUG — `Loadworld()` alias only loads objects, not bans or archives
**File:** `WorldSave.System.dm` line 392

```dm
/proc/Loadworld()
    loadWorldObjects()   // BUG: doesn't load bans or archives
```

Compare to `loadWorld()` which calls `loadBans()`, `loadAllArchives()`, then `loadWorldObjects()`. The `Loadworld()` alias (used by legacy code for backward compatibility) silently skips loading bans and game data archives. Any legacy `Loadworld()` call leaves the server in a state with no bans loaded and no perks/weapons/recipes/materials initialized.

---

### SAVE-06 🟡 RISK — `loadPlayer()` uses blocking `input()` on corrupt save recovery
**File:** `Savefile.System.dm` lines 218–231

```dm
var/loadBackup = input(src, "All save files appear corrupted. Attempt to load manual backup? ...") as anything in list("Yes", "No")
```

This blocks the calling thread (login flow) until the player responds. If multiple players hit a corrupted save simultaneously, all their login threads are held waiting for input. This also holds the BYOND process and can delay other logins. Should be restructured to continue login without blocking (e.g., route the player to a lobby state and prompt asynchronously).

---

### SAVE-07 🟡 RISK — `saveWorldObjects()` uses a world-wide `for(var/obj/A in world)` loop
**File:** `WorldSave.System.dm` line 257

```dm
for(var/obj/A in world)    // iterates ALL objects in the world
    if(A.Savable != 1)
        continue
```

Scanning all world objects is a performance concern on a large map. The project's own standards flag `for(... in world)` loops as deprecated in favour of global lists. A `GLOBAL_LIST_BOILERPLATE(savable_objects, /obj/savable)` or similar would be the correct approach.

---

### SAVE-08 🟡 RISK — Duplicate `WORLD_PATH` and `WORLD_SAVE_PATH` constants for the same value
**File:** `Savefile.Defines.dm` line 4; `WorldSave.System.dm` line 8

```dm
// Savefile.Defines.dm
#define WORLD_PATH "Data/World"

// WorldSave.System.dm
#define WORLD_SAVE_PATH "Data/World"
```

Two different `#define` constants map to the identical string. If one is changed without updating the other, save and load paths diverge silently. Should be a single constant used everywhere.

---

### SAVE-09 🟡 RISK — `periodicSaveLoop()` holds a permanent reference to `client/src` in a background loop
**File:** `Savefile.System.dm` lines 74–87

```dm
proc/periodicSaveLoop()
    set waitfor = FALSE
    spawn()
        sleep(periodicSaveInterval)
        while(isClient(src) && ...)
            ...
            sleep(periodicSaveInterval)
```

The spawned proc captures `src` (the client). If the client disconnects but `src` is not properly cleaned up before the next sleep cycle checks `isClient(src)`, the proc may run one more cycle. More critically, the proc holds a reference to the client datum, which keeps it alive in memory until the loop terminates. In a clean disconnect this is fine, but in a crash/edge-case disconnect scenario this could leak.

---

### SAVE-10 🟢 NOTE — `atom/movable.Read()` declares coordinate vars without types
**File:** `Savefile.System.dm` line 406

```dm
var _x, _y, _z    // no type declaration
```

Project standards require typed vars. Should be `var/num _x` or at minimum `var/x`. Minor but inconsistent with standards.

---

## 7. Logger
`Code/__Framework/Logger/` — Logger.dm, Logger.System.dm, LoggerStubs.dm

---

### LOG-01 🔴 BUG — `Color.dm` is a third file defining `world/New()` — extends SAVE-03
**File:** `Output/Color.dm` lines 3–6

```dm
world
    New()
        ..()
        Color = Color()
```

This is a third `world/New()` definition joining those in `Service.Registry.dm` and `IconPersistence.World.dm`. Only the last one in `.dme` include order actually runs. Two of the three never execute. See SAVE-03 for details. The `Color` singleton, `serviceRegistry`, and `loadIconCache()` cannot ALL be initialized from their own `world/New()` overrides simultaneously.

---

### LOG-02 🟡 RISK — `logger_system.logFile` is initialized but never used
**File:** `Logger.System.dm` line 67, 73

```dm
var/tmp/logFile
...
logFile = file("[logDirectory]/[logFileName]")   // set in New()
```

`writeRaw()` constructs the path again from strings: `"[logDirectory]/[logFileName]"`. The `logFile` var is dead code. If `logFileName` is ever changed at runtime (if such a feature were added), the cached `logFile` and the concatenated path would diverge silently.

---

### LOG-03 🟡 RISK — `logger_system.maxFileSize` is defined but log rotation is never implemented
**File:** `Logger.System.dm` line 64

```dm
var/maxFileSize = 10485760   // 10MB — never checked
```

`maxFileSize` is declared with a sensible default but nothing in `writeRaw()` or `writeLog()` checks file size or rotates the file. On a long-running server, `game.log` grows without bound.

---

### LOG-04 🟢 NOTE — `Color.dm` contains Dragon Ball-themed color vars from the upstream ported project
**File:** `Output/Color.dm`

Vars like `Ki_Blue`, `Ki_Gold`, `Faction_Saiyan`, `Faction_Namekian`, `Energy_Kamehameha`, `SciFi_Glow`, `Cooking_Background` etc. are clearly from the Dragon Ball / Chronicles project this framework was ported from. These don't belong in Fantasy United and add noise to the Color singleton. Should be culled down to FF-relevant colors.

---

## 8. Container System
`Code/__Framework/Container/`

---

### CON-01 🔴 BUG — `Container.Datum.getContainer()` returns `FALSE` instead of `null` on miss
**File:** `Container.Datum.dm` lines 65–68

```dm
getContainer(name)
    if(!hasContainer(name))
        return FALSE    // BUG: returns 0, not null
    return containers[name]
```

`FALSE` is 0, not a null reference. A caller that does `var/Container/c = getContainer("inventory")` when the container doesn't exist gets `c = 0`. Any subsequent `c.add(item)` or `c += item` will crash trying to call a proc on a non-datum. Should return `null` so callers can do `if(!c) return`.

---

### CON-02 🟠 STANDARD — `Output.cleanupOutputs()` and `Output.New()` use `del` on datums
**File:** `Output.dm` lines 38, 57

```dm
cleanupOutputs()
    for(var/name in outputs)
        var/Output/output = outputs[name]
        del output     // forbidden

Output/New(...)
    ...
    del src            // forbidden
```

Same standard violation as Callback.New(). Should null references instead of deleting.

---

### CON-03 🔴 BUG — `Output.outputTextWithColor()` always returns FALSE without outputting anything
**File:** `Output.dm` lines 117–118

```dm
outputTextWithColor(text, _color)
    return outputToControl(text, color = _color)    // BUG: missing required second positional arg
```

`outputToControl(text, _controlName, _formatStart, _formatEnd, color, useRaw)` requires `_controlName` as its second positional argument. Calling `outputToControl(text, color = _color)` passes `text` as first arg and leaves `_controlName` as null. `outputToControl` immediately returns FALSE due to `!istext(_controlName) || !length(_controlName)`. The method NEVER outputs anything. Fix:
```dm
outputTextWithColor(text, _color)
    return outputToControl(text, controlName, color = _color)
```

---

### CON-04 🟡 RISK — `Output.getOutput()` outputs "FAILED" to the mob on failure — debug leak
**File:** `Output.dm` line 43

```dm
getOutput(name)
    if(!istext(name) || !length(name) || !outputs[name])
        src << "FAILED"    // debug output leaking to player
        return FALSE
```

Failure of `getOutput()` prints "FAILED" to the player's screen. This is debug output that was never removed. Should be replaced with a logger call or silently return null.

---

### CON-05 🟠 STANDARD — `Queue.pop()` and `Queue.deleteNode()` use `del()` on QueueNode datums
**File:** `Queue.dm` lines 113, 186

```dm
pop()
    ...
    spawn() del(node)     // forbidden

deleteNode(...)
    ...
    spawn() del(node)     // forbidden
```

`QueueNode` is a datum. Should null all references to `node` and let GC handle it.

---

### CON-06 🟡 RISK — `Queue` lock pattern has a race condition between check and set
**File:** `Queue.dm` lines 64–69, 94–99

```dm
push(value)
    while(isLocked)
        sleep(world.tick_lag)    // yields — other procs can run here
    isLocked = TRUE              // but between the while exit and this line, another proc may have run
```

In BYOND's cooperative multithreading, code can yield inside `sleep()`. If two procs both exit the `while(isLocked)` loop in the same tick (both observed `isLocked = FALSE`), both will set `isLocked = TRUE` and proceed simultaneously. The lock is not actually exclusive. The correct pattern is to set `isLocked = TRUE` BEFORE sleeping and use a condition variable approach, or use BYOND's `spawn(1)` gating.

---

### CON-07 🟡 RISK — `Queue.onPush` / `onPop` emitters are not `tmp` — serialize to savefile
**File:** `Queue.dm` lines 11–12

```dm
EventEmitter/onPush     // no `tmp` keyword
EventEmitter/onPop      // no `tmp` keyword
```

If a Queue is stored inside a datum that is saved, these emitters and their Callback listeners will be serialized. Stale references on load. Should be `tmp`.

---

## 9. Connection Manager
`Code/__Framework/Connection/Connection.Manager.dm` · `Switch.Mob.dm`

---

### CONN-01 🟡 RISK — `handleClientDisconnect()` calls `P.session.cleanup()` with no null check
**File:** `Connection.Manager.dm` lines 75–76

```dm
if(P.session)
    P.session.cleanup()    // null check IS present — but only checks P.session itself
```

The null check exists (`if(P.session)`), so this is safer than it looked. However: if `P.session.cleanup()` itself raises an unhandled exception (e.g., the session datum was deleted but `P.session` still holds a stale reference), the entire `handleClientDisconnect()` would throw before reaching the save call on line 80. Player data would NOT be saved on disconnect. The cleanup should be wrapped in a `try/catch`.

---

### CONN-02 🟡 RISK — `handlePlayerCreated()` sets `P.isCharacterInitialized` on the mob; `Savefile.System.dm` sets it on the client
**File:** `Connection.Manager.dm` line 119; `Savefile.System.dm` line 70

```dm
// Connection.Manager.dm
P.isCharacterInitialized = TRUE    // set on mob/player

// Savefile.System.dm
proc/setCharacterIsInitialized()
    isCharacterInitialized = TRUE  // called on client
```

Two different objects track `isCharacterInitialized`: the `mob/player` (set by `Connection.Manager`) and the `client` (set by `setCharacterIsInitialized()`). The `periodicSaveLoop()` and `onDisconnectSave()` in `Savefile.System.dm` check `client.isCharacterInitialized`. If the connection manager sets it on the mob but `Savefile.System` checks it on the client, the save loop may never start if `setCharacterIsInitialized()` is not also called.

---

### CONN-03 🔴 BUG — `Switch.Mob.dm` uses magic number `99` to filter lobby images instead of a named constant
**File:** `Switch.Mob.dm` line 46

```dm
for(var/image/I in client.images)
    if(I.layer >= 99)  // Lobby images are layer 99
        client.images -= I
```

`__DEFINES/character.dm` defines `HUD_LAYER = 999` and `HUD_PLANE = 99`. The comment says "layer 99" but `HUD_LAYER` is 999. Using the raw number 99 is ambiguous — it could refer to `HUD_PLANE` (a plane value, not a layer) or just be wrong. This might be removing the wrong images or failing to remove all lobby images. Should use the named constant to make intent explicit.

---

## 10. UI Framework
`Code/__Framework/UI/` — css_library.dm, utils/js_library.dm, utils/html_components.dm
`Code/__Framework/Lib/Events/EventScheduler.dm`

---

### UI-01 🔴 BUG — `forms()` CSS proc contains a stray `}` — invalid CSS generated
**File:** `css_library.dm` lines 451–458

```dm
proc/forms()
    return {"
    .form-col {
        flex: 1;
    }

    }         // <— BUG: stray closing brace
    "}
```

An extra `}` appears after the last valid CSS rule in `forms()`. This closes nothing but produces syntactically invalid CSS. Any browser (including BYOND's embedded renderer) will either discard the entire `forms()` block or behave unpredictably from that point onward. The `.form-control`, `.form-row`, and `.form-col` styles may not render at all.

---

### UI-02 🔴 BUG — `Color` singleton may be null when CSS procs are first called
**File:** `css_library.dm` line 22; `Output/Color.dm` lines 3–6

```dm
var/StyleManager/CSS = new/StyleManager()  // created at global init, before world/New()

// Later, in some browser window:
CSS.base()  // references Color.UI_Text, Color.UI_Background, etc.
```

The `Color` singleton (`Color.dm`) is initialized in `world/New()`. If `css_library.dm`'s `CSS` object has any CSS procs called BEFORE `world/New()` runs (e.g., during world setup), or if `Color.dm`'s `world/New()` is overridden (see LOG-01), `Color` is null and any `[Color.UI_Text]` interpolation crashes. All CSS generation is broken if the `Color` singleton isn't initialized. This is a side-effect of LOG-01.

---

### UI-03 🟡 RISK — `create_form_field()` does not escape HTML special characters in `value`
**File:** `html_components.dm` line 204

```dm
<input type="[type]" id="[id]" class="form-control" value="[value]" ...>
```

If `value` contains double quotes or HTML entities (e.g., `"`, `<`, `>`), the generated HTML breaks. For example, a player with `name = "Player"Name"` would produce malformed HTML. Input from player-controlled data (names, descriptions) must be HTML-escaped before use in form fields.

---

### UI-04 🟡 RISK — `create_badge()` generates CSS classes that don't exist for most styles
**File:** `html_components.dm` line 245

```dm
create_badge(text, style = "")
    var/style_class = style ? " bg-[style]" : ""
    return "<span class=\"badge[style_class]\">[text]</span>"
```

`utils()` only defines `bg-dark`, `bg-light`, `bg-accent`, `bg-success`. Calling `create_badge("!", "warning")` generates `bg-warning` which has no CSS definition. Badges with `style = "primary"`, `"warning"`, `"error"`, or `"info"` are rendered without any background color.

---

### UI-05 🟢 NOTE — Library files still use the upstream project name "Chronicles"
**File:** `css_library.dm` line 4; `js_library.dm` line 4, 194

`css_library.dm` is titled "Chronicles CSS Library". The JS object is named `ChroniclesUI`. These are leftovers from the Chronicles project this framework was ported from. Should be renamed to reflect Fantasy United.

---

### UI-06 🟢 NOTE — Debug `console.log` left in `initSortableTables()`
**File:** `js_library.dm` line 317

```js
console.log('Setting up sort for column:', col);
```

Production JavaScript code should not contain `console.log`. In BYOND's HTML renderer this outputs to the browser console (if available) and is noise. Should be removed.

---

### UI-07 🟡 RISK — `EventScheduler.__loop()` idles for 10x tick_lag — events may fire up to 9 ticks late
**File:** `EventScheduler.dm` lines 289–291

```dm
if(!src.__scheduled_events || !length(src.__scheduled_events))
    sleep(world.tick_lag * 10)   // 10-tick idle sleep
    continue
```

When the scheduler has no events, it sleeps for 10 ticks. If an event is scheduled during this idle window (e.g., from an external proc), the scheduler won't fire it until the 10-tick sleep ends. Events scheduled to fire in 1–9 ticks will be delayed. The scheduler is NOT tick-accurate during idle periods.

---

### UI-08 🟡 RISK — `__Trigger.New()` returns without `del src` on invalid arguments
**File:** `EventScheduler.dm` lines 330–336

```dm
__Trigger
    New(E, insertTime, ticks, priority)
        if(!isEvent(E) || !isnum(insertTime) || !isnum(ticks))
            return    // BUG: returns null-ish but the datum was already created
        ...
```

When validation fails, `New()` returns early without initializing any vars. The `__Trigger` datum exists in memory with all-null state. The caller (`schedule()`) stores `new(E, ...)` in `__trigger_mapping` — if the trigger is null/bad, `__trigger_mapping[E] = T` stores a broken trigger. This will cause `cancel()` and `reschedule()` to behave incorrectly for that event.

---

### CONN-04 🟢 NOTE — All `EventEmitter` vars on `connection_manager` are not `tmp`
**File:** `Connection.Manager.dm` lines 15–30

```dm
var/EventEmitter/onClientConnected
var/EventEmitter/onClientDisconnecting
...  // all 6 emitters without `tmp`
```

`connection_manager` is initialized as a global datum via `GLOBAL_DATUM_INIT`. Global datums are generally not saved to player savefiles, so this is low-risk in practice. However, if the datum were ever serialized (e.g., accidentally included in a world save), all listener callbacks would serialize with stale references. Marking them `tmp` would be safer and consistent with the rest of the framework.

---

## 11. TurnCombat System
`Code/__Game/TurnCombat/`

---

### TC-01 🔴 BUG — `TurnHandler.endTurn()` causes `advanceToNextTurn()` to `del` itself mid-execution
**File:** `TurnCombat.Turn.dm` lines 113–120; `TurnCombat.Battle.dm` lines 192–193

```dm
// TurnHandler.endTurn() calls:
battle.advanceToNextTurn()

// Which does:
advanceToNextTurn()
    if(currentTurn)
        del currentTurn    // currentTurn IS the TurnHandler that called endTurn()
    currentTurn = null
    ...
```

`TurnHandler.endTurn()` calls `battle.advanceToNextTurn()` which immediately calls `del currentTurn`. Since `currentTurn` is the `TurnHandler` that is currently executing `endTurn()`, this deletes the datum mid-execution. In BYOND, continuing to execute code after `del src` is undefined behavior and typically causes runtime errors or corrupted state.

Fix: `advanceToNextTurn()` should not `del` the handler directly. Either use `spawn(1)` to defer deletion, or restructure so the battle advances asynchronously after `endTurn()` returns.

---

### TC-02 🔴 BUG — `floor()` macro rounds to nearest, not toward negative infinity — stat modifiers below 10 are wrong
**File:** `__DEFINES/character.dm` line 43; used in `TurnCombat.Utilities.getStatModFromMob()`

```dm
#define floor(x) round(x)    // BUG: round() rounds to nearest, not floor
```

`getStatModFromMob()` uses `floor((statValue - 10) / 2)`. For a stat of 9: `(9-10)/2 = -0.5`. `round(-0.5) = 0`, but `floor(-0.5) = -1`. Per D&D/FFd20 rules, a stat of 9 gives a -1 modifier, not 0. Any combatant or monster with a stat below 10 has their modifier incorrectly rounded to 0. All negative modifiers (for stats 1-9) are zeroed out, making low-stat enemies mechanically stronger than designed.

Fix: Replace `#define floor(x) round(x)` with `#define floor(x) (round((x) - 0.5))` or use `round(x, 1)` with truncation logic.

---

### TC-03 🟡 RISK — Player turns have no timeout — a disconnected player freezes the battle forever
**File:** `TurnCombat.Turn.dm` lines 97–100

```dm
if(!combatant.isPlayerControlled)
    processAITurn()
// Player turns wait for submitAction() calls from the UI
// (no timeout, no disconnect check)
```

If a player disconnects during their turn, `enterMainPhase()` simply returns and waits. The battle is permanently stuck at that player's turn. No timeout, no idle check, no forfeit-on-disconnect logic exists. Needs a `Timer` or periodic check to skip/forfeit disconnected players after N seconds.

---

### TC-04 🟡 RISK — Status effect checks use fragile name string literals
**File:** `TurnCombat.Action.dm` lines 113–114

```dm
if(user.hasStatusEffect("Silenced") && mpCost > 0)
    return FALSE
if(user.hasStatusEffect("Paralyzed") || user.hasStatusEffect("Petrified"))
    return FALSE
```

`hasStatusEffect()` matches by `effect.name` string. If the status effect's name is renamed or has a typo (`"Paralyzed"` vs `"Paralysed"`), these checks silently stop working. Should use type paths: `user.hasStatusEffectOfType(/datum/TurnStatusEffect/Paralyzed)` via a separate lookup proc.

---

### TC-05 🟡 RISK — Every `Move` action triggers AoOs from ALL enemies in battle regardless of grid position
**File:** `TurnCombat.Action.dm` line 261; `TurnCombat.Battle.dm` checkAttacksOfOpportunity

```dm
/datum/TurnAction/Move
    provokesAoO = TRUE     // triggers checkAttacksOfOpportunity
```

`checkAttacksOfOpportunity()` iterates all active enemies and triggers an AoO from each (see also TC stub in battle review). With no distance/adjacency check, moving provokes a free attack from every single enemy in the entire battle. In a 5v1 encounter, one Move action gives all 5 enemies a free attack. This makes movement unusable.

---

### TC-06 🟠 STANDARD — `TurnBattle.Del()` and `advanceToNextTurn()` use `del` on datums
**File:** `TurnCombat.Battle.dm` lines 82–88, 192–193

```dm
Del()
    del turnOrder
    del currentTurn

advanceToNextTurn()
    if(currentTurn)
        del currentTurn
```

Both `TurnOrder` and `TurnHandler` are datums. Should null references instead.

---

### TC-07 🟠 STANDARD — AI uses hardcoded `baseDamage = 5` — all AI mobs deal identical damage
**File:** `TurnCombat.Turn.dm` lines 226–227

```dm
var/datum/TurnAction/MeleeAttack/attack = new()
attack.baseDamage = 5  // TODO: Get from mob's equipped weapon
```

Every AI mob deals exactly 5 base damage per attack regardless of stats, equipment, or rank. A D-rank goblin and an S-rank dragon would deal the same base damage. Marked `// TODO` but significant.

---

### TC-08 🟥 STUB — Elemental resistance/weakness wheel not implemented
**File:** `TurnCombat.Resolution.dm` — `resolveElementalInteraction()`

The function always returns unmodified damage with a `// TODO: Check defender's elemental resistances/weaknesses` comment. The Fire↔Ice, Lightning↔Water wheel is fully defined in `__DEFINES/combat.dm` but nothing reads mob elemental affinities.

---

### TC-09 🟥 STUB — Flee check always succeeds
**File:** `TurnCombat.Battle.dm` — `attemptFlee()`

```dm
attemptFlee()
    // TODO: Flee check (DEX vs enemy perception, etc.)
    endBattle(BATTLE_OUTCOME_FLED)
```

Flight is always successful. Any party can escape any encounter with 100% certainty.

---

### TC-10 🟥 STUB — AoO range check not implemented
**File:** `TurnCombat.Battle.dm` — `checkAttacksOfOpportunity()`

See TC-05. Range is acknowledged as not implemented with a `// TODO` comment.

---
### TC-11 🟢 NOTE — `TurnBattle.onCombatantKO` name collision between var and proc
**File:** `TurnCombat.Battle.dm`

Both `var/EventEmitter/onCombatantKO` and `proc/onCombatantKO(combatant)` share the same name. DM resolves this contextually but in some edge cases or future refactors this could cause ambiguity.

---

## 12. Stats System (Mob)
`Code/__Game/Stats/Stats.Init.dm` · `Stats.Helpers.dm` · `Stats.Mob.dm`

---

### MSTAT-01 🔴 BUG — `initializeStatsWithValues()` skips values of 0 due to truthiness checks
**File:** `Stats.Init.dm` lines 77–121

```dm
if(values["hp"])        // 0 is falsy — hp=0 is skipped
    health.setMaxValue(values["hp"])
    health.setValue(values["hp"])
```

Every value check uses `if(values["key"])`. If a key exists with value `0` (e.g., `hp=0` for a dead mob, `str=0` for a crippled enemy), the value is silently ignored and the default is kept instead. Should use `if(!isnull(values["key"]))` to distinguish "not set" from "set to zero".

---

### MSTAT-02 🟡 RISK — Calling `initializeStats()` on an existing mob orphans listener callbacks
**File:** `Stats.Init.dm` line 70 (`initializeStatsWithValues` calls `initializeStats` first)

`initializeStats()` creates brand new `StatPool`/`StatGroup`/`StatSingle` objects for every stat. Any code that registered callbacks on the old stat objects (e.g., the HUD listening for health changes) now has stale callbacks on dead objects. The new stat objects have no listeners. Should check if stats are already initialized before recreating them, or call `clearListeners()` on all old stats before replacing.

---

### MSTAT-03 🟡 RISK — `repairStatGroup()` doesn't clear listeners before replacing internal StatSingles
**File:** `Stats.Helpers.dm` lines 342–347

```dm
stat.baseValue = StatSingle(baseVal)   // old baseValue's listeners are now orphaned
stat.currentValue = StatSingle(baseVal)
...
```

Existing callbacks registered on the old `StatSingle` objects inside the `StatGroup` are not cleared before replacement. Those callbacks now hold references to dead `StatSingle` datums that will never fire again. Should call `stat.clearListeners()` before replacing internals.

---

### MSTAT-04 🟢 NOTE — All stat modifier procs use the broken `floor()` macro
**File:** `Stats.Helpers.dm` lines 120, 125, 130, etc.

All 6 ability modifier procs (`getStrengthMod()` etc.) use `floor((score - 10) / 2)`. This inherits TC-02 — stats below 10 give a 0 modifier instead of negative. Same fix applies.

---

## 13. Ability System
`Code/__Game/Abilities/`

---

### AB-01 🟡 RISK — `damageType` and `scalingStat` set as strings in subtype files, but constants elsewhere
**File:** `Ability.Magic.dm` lines 10–11; `Ability.Weapon.dm` lines 10–11

```dm
// Ability.Magic.dm
damageType = "magical"     // string
scalingStat = "INT"        // string

// Ability.Base.dm
var/damageType = DAMAGE_TYPE_PHYSICAL   // numeric constant
var/scalingStat = STAT_STRENGTH          // string constant via #define
```

`Ability.Base.dm` declares `damageType` as a numeric `DAMAGE_TYPE_*` constant. The magic and weapon subtypes override it with plain strings (`"magical"`, `"physical"`). Any code that compares `ability.damageType == DAMAGE_TYPE_MAGICAL` (numeric: 1) against `"magical"` (string) will always fail. The numeric vs string mismatch means elemental damage routing in `TurnCombat.Resolution` won't work correctly for magic abilities since `resolveElementalInteraction()` uses numeric constants.

---

### AB-02 🟡 RISK — `Ability.Magic.Black.Aero` uses `"Aero"` element but elemental system uses `"Wind"`
**File:** `Ability.Magic.dm` line 41; `TurnCombat.StatusEffect.dm` uses element constants

`element = "Aero"` while the game's internal name is `DAMAGE_TYPE_WIND` and status effects use `associatedElement = DAMAGE_TYPE_WIND`. Any direct string comparison of `ability.element` against `"Wind"` fails for Aero spells. `normalizeDamageType("aero")` does correctly resolve to `DAMAGE_TYPE_WIND`, but all string-based element checks would miss Aero. Needs consistent naming — either standardize on "Wind" or add "Aero" as an alias in all element-checking code.

---

### AB-03 🟡 RISK — `Ability.Magic.Arcane` element `"Arcane"` is not defined in any elemental system
**File:** `Ability.Magic.dm` line 80

```dm
/obj/Ability/Magic/Arcane
    element = "Arcane"
```

`__DEFINES/combat.dm` defines elemental types: Physical, Magical, True, Fire, Ice, Lightning, Water, Wind, Earth, Holy, Dark. "Arcane" is not among them. `normalizeDamageType("arcane")` maps to `DAMAGE_TYPE_MAGICAL`, but "Arcane" as a named element string won't match any resistance/weakness entries.

---

### AB-04 🟥 STUB — New `/obj/Ability` hierarchy exists but no actual abilities populate it
**File:** `Ability.Job.dm`, `Ability.Magic.dm`, `Ability.Weapon.dm`, `Database/`

All type archetypes (`/obj/Ability/Job/Viking`, `/obj/Ability/Magic/Black/Fire`, etc.) exist as empty shells with classification vars set. The `Database/` folder files (`BlackMagic.dm`, `Jobs/BeastMaster.dm`, etc.) still define abilities as old `/obj/perk` subtypes. Nothing extends `/obj/Ability/Magic/Black/Fire` with actual spell definitions. The entire new ability hierarchy is unpopulated scaffolding.

---

## 14. Character Creation
`Code/__Game/Character/Creation/`

---

### CC-01 🔴 BUG — Al-Bhed players get stuck — creation advances to removed `ROLE` step
**File:** `CharacterCreation.Dialogue.dm` lines 293–298

```dm
if(participant:race == "Al-Bhed")
    participant:job = "Machinist"
    currentStep = CREATION_STEP_ROLE   // BUG: role step was removed
    spawn(5)
        showStep()                      // showStep() has no case for CREATION_STEP_ROLE
    return
```

`showStep()` has a comment `// Role step removed` and no case for `CREATION_STEP_ROLE`. When an Al-Bhed player selects their race, the flow advances to the role step, `showStep()` is called, no case matches, nothing happens, and character creation silently freezes. Al-Bhed players cannot complete character creation.

---

### CC-02 🔴 BUG — `handleCreationNameInput()` uses blocking `input()` inside a Topic handler
**File:** `CharacterCreation.Dialogue.dm` line 716

```dm
/mob/player/proc/handleCreationNameInput()
    ...
    var/charName = input(src, "What is your character's name?", "Character Name") as text|null
```

This proc is called from `Topic()` which runs per-player. The blocking `input()` holds the Topic thread. While this typically works in BYOND, it completely defeats the purpose of the async browse-chat UI that this system was designed around. More critically: if the player has the browse-chat window open while this blocking input pops up, the two input mechanisms conflict. Should use the browse-chat text input instead.

---

### CC-03 🟡 RISK — `spawn()` delays in dialogue steps don't null-check `participant`
**File:** `CharacterCreation.Dialogue.dm` lines 220–221, 268–269, 439–440

```dm
spawn(5)
    showStep()   // if participant disconnected during these 5 ticks, this crashes
```

Several dialogue steps use `spawn(5)` or `spawn(3)` delays before advancing. If the player disconnects during the delay, `participant` (captured in `src.participant`) is a stale reference. `showStep()` would call `sayMoogle()` which accesses `participant.client` on a potentially dead object.

---

### CC-04 🟡 RISK — Choice `href` buttons use `\ref[participant]` — stale after mob switch
**File:** `CharacterCreation.Dialogue.dm` line 537

```dm
{"<a href='?src=\ref[participant];creation_choice=...'>"}
```

BYOND `\ref` encodes a unique in-session reference to the datum. If the player's mob is replaced (e.g., a savefile load replaces the mob during creation somehow), all rendered choice buttons would send `Topic()` to the OLD mob reference. Subsequent clicks would fail silently.

---

### CC-05 🟠 STANDARD — Dialogue uses `:` soft type access extensively
**File:** `CharacterCreation.Dialogue.dm` lines 215, 282, 293, 294, 406, etc.

```dm
participant:created = 1        // soft access — not typed
participant:ChangeBase()       // soft proc call
participant:race == "Al-Bhed"  // soft var read
participant:weapontypes += ... // soft list access
```

The `:` operator in DM bypasses type safety and suppresses compile-time errors. If any of these vars/procs don't exist on the actual mob type, they silently fail at runtime. All should use `.` with properly typed vars and procs added to `/mob/player`.

---

### CC-06 🟡 RISK — `Equipment.Registry.getAvailableEquipment()` returns equipment the player is NOT proficient with
**File:** `Equipment.Registry.dm` lines 85–90

```dm
getAvailableEquipment(mob/player/P)
    for(var/eqName in equipment)
        if(!(eq.weaponType in P.weapontypes))   // returns only equipment NOT in proficiency list
            available += eq
```

The check `!(eq.weaponType in P.weapontypes)` returns equipment the player does NOT already have. The name `getAvailableEquipment` implies the opposite — what the player CAN use. This is either a naming bug or a logic bug. If used during character creation to show "what you can still pick", the logic is correct but the name is misleading. If used to show "what equipment works for your character", it's completely wrong.

---

## 15. Crafting System
`Code/__Game/Crafting/`

---

### CRAFT-01 🔴 BUG — `TagAggregator.addMaterial()` and `Crafting.Execution.collectTagsFromMaterials()` expect incompatible `craftTags` formats
**File:** `Crafting.TagAggregator.dm` lines 43–57; `Crafting.Execution.dm` lines 140–144

```dm
// TagAggregator expects strings:
for(var/tagEntry in mat.craftTags)
    if(findtext(tagEntry, ":"))
        var/list/parts = splittext(tagEntry, ":")
        tagId = parts[1]
        tagValue = text2num(parts[2])

// Crafting.Execution expects datums:
for(var/datum/craft_tag/originalTag in mat.craftTags)
    var/datum/craft_tag/tagCopy = new(originalTag.tagId, originalTag.value, ...)
```

The two systems that process `mat.craftTags` have completely incompatible expectations. One iterates it as strings (`"tagId:value"`), the other as `/datum/craft_tag` objects. Only one path can work correctly for a given material. The crafting system will produce incorrect or crashing results depending on which executor is used.

---

### CRAFT-02 🔴 BUG — `applyTagBonusToItem()` silently does nothing for most legacy items
**File:** `Crafting.Execution.dm` lines 338–393

```dm
if(CRAFT_TAG_ATTACK)
    if(equipment.vars["attackPower"])   // var must exist with THIS exact name
        equipment.vars["attackPower"] += bonus
    else if(equipment.vars["damage"])
        equipment.vars["damage"] += bonus
```

Tag bonuses are applied via dynamic var access by string. Each tag type checks for a specific var name on the item (`"defense"`, `"magicDefense"`, `"attackPower"`, `"hpBonus"`, etc.). Legacy items from `Code/Items.dm` and `Code/__Game/Equipment/` use different var names. If the item doesn't have a var with the exact expected name, the `if(equipment.vars["..."])` returns null (falsy) and the bonus is silently discarded. Crafted items with tags will show the crafted description but have no mechanical effect.

---

### CRAFT-03 🔴 BUG — Material consumption uses `del()` on `atom/movable`
**File:** `Crafting.TagAggregator.dm` line 207

```dm
for(var/obj/item/material/mat in materials)
    if(mat.loc == crafter)
        del(mat)    // BUG: atom/movable must use relocateToNull()
```

Standards violation. Should be `mat.relocateToNull()`.

---

### CRAFT-04 🟡 RISK — `craft_recipe.canCraft()` never checks profession level
**File:** `Crafting.Recipe.dm` lines 48–53

```dm
canCraft(mob/crafter, list/selectedMaterials)
    // Check profession (if implemented on mob)
    // For now, allow all crafting
    return checkRequirements(selectedMaterials)
```

The `profession` field on every recipe is defined but never enforced. Any player can craft any recipe regardless of their crafting profession level. The Weaponsmith-only recipes can be made by a level 1 Tailor. `getAvailableRecipes()` also returns all recipes with no filtering.

---

### CRAFT-05 🟡 RISK — `tag_aggregator.getPreview()` calls `resolvePool()` which is random — preview changes on each call
**File:** `Crafting.TagAggregator.dm` lines 109–116

```dm
getPreview()
    preview["resolved"] = resolvePool()   // random result — different every time
```

`resolvePool()` uses `shuffle()` for random tag selection. `getPreview()` calls it, meaning the preview is different every time it's called. If the crafting UI shows a preview before confirming, the displayed result won't match the actual result. The random selection should happen once at craft time, not during preview.

---

### CRAFT-06 🟡 RISK — Rolled ability names are hardcoded strings with no type backing
**File:** `Crafting.Execution.dm` lines 199–283

```dm
return list(
    "Sharp Edge I",
    "Heavy Strike I",
    ...
)
```

Crafted equipment abilities are plain strings. They are stored as strings in the item's `craftedAbilities` list but no `/obj/perk` or `/obj/Ability` type with that name exists. There is no mechanism to convert `"Sharp Edge I"` into a usable ability for the player. The ability system is incompletely connected to the crafting system.

---

### CRAFT-07 🟥 STUB — No crafting recipes exist above D-rank — only E/D rank content
**File:** `Crafting.Recipe.dm`

All weapon/armor recipes produce EQUIP_RANK_E equipment. Only `focus_sword`, `gunblade`, and `tower_shield` produce D-rank. No recipes exist for C, B, A, S, or SS ranks. The rank system is fully defined but 5 of 7 ranks have no craftable content.

---

### CRAFT-08 🟥 STUB — Profession check in recipes is a stub
**File:** `Crafting.Recipe.dm` line 506

```dm
getAvailableRecipes(mob/crafter)
    // For now, return all recipes
    // Later can filter by profession perks
    return global.craft_recipes.Copy()
```

---

## 16. Gathering System
`Code/__Game/Gathering/`

---

### GATH-01 🔴 BUG — `GATHER_PROF_SIFTING` has no `skillToGatheringProfession()` mapping — sifting nodes use mining skill
**File:** `Gathering.Profession.dm` lines 26, 245–257

`GATHER_PROF_SIFTING = "Sifting"` is defined but `skillToGatheringProfession()` has no case for it, falling back to `return GATHER_PROF_MINING`. Any sifting resource node will check the player's Mining profession level instead of Sifting. Similarly, `Gathering.Defines.dm` does not define `GATHERING_SKILL_SIFTING`. The Sifting skill is an orphan.

---

### GATH-02 🔴 BUG — `clearAllSpawnedResources()` uses `del()` on `atom/movable`
**File:** `ResourceSpawner.dm` line 606

```dm
for(var/obj/resource_marker/node in spawnedNodes)
    del(node)   // BUG: atom/movable must use relocateToNull()
```

---

### GATH-03 🟡 RISK — `spawnResourceType()` only checks minimum node distance 20% of the time
**File:** `ResourceSpawner.dm` line 563

```dm
if(prob(20) && isTooCloseToNodes(T, config.nodeType))   // skipped 80% of the time
    continue
```

For performance, the distance check is skipped 80% of the time. This means most node placements never verify the minimum spacing. Nodes can cluster together, defeating the purpose of `RESOURCE_MIN_DISTANCE`.

---

### GATH-04 🟡 RISK — `saveNodes()` deletes the old save before writing the new one — non-atomic
**File:** `ResourceSpawner.dm` lines 234–236

```dm
fdel(RESOURCE_SAVE_PATH)      // existing save is now gone
text2file(jsonData, RESOURCE_SAVE_PATH)   // if this fails, data is permanently lost
```

If `text2file` fails after `fdel` succeeds (disk full, permissions, exception), the entire resource save is permanently lost and the server regenerates all nodes from scratch on the next boot. Should use atomic write (write to temp, then rename) like the player save system does.

---

### GATH-05 🟢 NOTE — `resource_spawn_debug` is `TRUE` by default — production logging is noisy
**File:** `ResourceSpawner.dm` line 42

```dm
GLOBAL_VAR_INIT(resource_spawn_debug, TRUE)
```

Debug logging is enabled by default. Every turf cache build and node spawn logs verbose output to `world.log`. Should be `FALSE` for production.

---

### GATH-06 🟢 NOTE — `buildTurfCache()` iterates all world turfs — very slow on the large map
**File:** `ResourceSpawner.dm` line 342

```dm
for(var/turf/T in world)
```

`NeoWorldofTerra.dmm` is 26MB. A world loop over all turfs at startup (even with batched `sleep(1)` every 500) will take significant real time. The batching helps avoid the infinite loop detection but doesn't make it fast.

---

## 17. Equipment System
`Code/__Game/Equipment/Equipment.Factory.dm`

---

### EQUIP-01 🟠 STANDARD — `createWeaponFromArchetype()` and `createArmorFromArchetype()` use `del()` on atom/movable
**File:** `Equipment.Factory.dm` lines 328, 343

```dm
if(!weapon.archetypeId)
    del(weapon)    // /obj/item/crafted_weapon is atom/movable
    return null
```

Should be `weapon.relocateToNull()`.

---

### EQUIP-02 🟡 RISK — `applyTagBonus()` creates dynamic vars via `vars["key"]` assignment
**File:** `Equipment.Factory.dm` lines 142–148

```dm
if(!vars["poisonChance"])
    vars["poisonChance"] = 0
vars["poisonChance"] += bonus * 5
```

Status effect chances are stored as dynamically-created vars on the item. These vars have no type declaration, no default value, and no documentation. Any system that checks `weapon.poisonChance` with typed access would get a compile error. Combat system must use `vars["poisonChance"]` string access throughout, which bypasses type safety and is error-prone.

---

## 18. Materials System
`Code/__Game/Materials/`

---

### MAT-01 🟡 RISK — `Material.Click()` uses two `for(... in world)` loops on every click
**File:** `Material.dm` lines 105–113

```dm
for(var/obj/playershops/shoptable/a in world)    // world loop
for(var/obj/playershops/Moogle/a in world)        // world loop
```

Every time a player clicks a material item, two world-wide loops run to check if it's in a shop. Should use global lists (`all_playershops`, etc.) instead.

---

### MAT-02 🟠 STANDARD — `Material.Click()` uses `usr` in a non-verb proc
**File:** `Material.dm` lines 103–121

`Click()` uses `usr` directly (the mob that clicked). The project standard forbids `usr` outside of verbs. `Click()` should pass the user explicitly or receive them as a parameter.

---

## 19. Perks System
`Code/__Game/Perks/`

---

### PERK-01 🔴 BUG — Many perk handlers apply resource value before increasing max — addition is silently clamped to 0
**File:** `PerkEffectHandlers.dm` lines 298–303 (and many other handlers)

```dm
// handleLciePerk() — WRONG ORDER:
target.health += 80               // addValue(80) — clamped if value == maxValue
target.health?.addMaxValue(80)    // maxValue increased AFTER
```

A mob at full health (`value == maxValue`, which is common) will have `addValue(80)` immediately clamped to 0 (no room). Then `addMaxValue(80)` increases the ceiling, but the mob stays at the old value — 80 HP below their new maximum. The correct order is ALWAYS: `addMaxValue()` first, then `addValue()`/`+=`.

This incorrect order appears throughout `handleLciePerk()`, parts of `applyGenericPerkStats()`, and several other handlers. `handleNecromancerPerk()` correctly uses the right order. The rest should be audited.

---

### PERK-02 🟠 STANDARD — `handleNecromancerPerk()` uses `del()` on mob/npc/Summons
**File:** `PerkEffectHandlers.dm` line 65

```dm
for(var/mob/npc/Summons/summon in target.contents)
    if(summon.summon && !summon.scholarsum)
        del(summon)   // mob is atom/movable — should use relocateToNull()
```

---

### PERK-03 🟡 RISK — Perk requirement functions return `TRUE` on failure — inverted semantics
**File:** `PerkRequirements.dm` lines 13, 86, 113, 133

```dm
// @return TRUE if requirements NOT met, FALSE if met (legacy behavior)
/proc/checkPerkStatRequirement(...) as num
```

All requirement check procs return `TRUE` = fail, `FALSE` = pass. This is opposite to normal conventions where `TRUE` = success. Every caller must correctly invert logic. If any caller forgets, they allow purchase when requirements aren't met or block when they are. The doc comments warn about this but it's a persistent footgun.

---

### PERK-04 🟡 RISK — Perk rank counter vars (`t2s`, `t3s`, etc.) desync if perks are granted without `updatePerkRankTracking()`
**File:** `PerkRequirements.dm` lines 220–246

Perk tier limits are enforced by mob vars `t1s`, `t2s`, ..., `t6s`, `babs`, `cabs`, `aabs`, `sabs`. These counters are only incremented via `updatePerkRankTracking()`. Any code that grants a perk without calling this proc (e.g., character creation using `M.contents += perk` directly, bypassing `givePerk()`) leaves the counters wrong. Players could buy unlimited perks of a capped rank.

---

### PERK-05 🟠 STANDARD — `applyGenericPerkStats()` is a 200+ line switch statement with hardcoded perk names
**File:** `PerkEffectHandlers.dm` lines 364–583

This is the exact legacy pattern the `PERK_HANDLERS` registry was built to replace. Many perks are still handled by the switch instead of being added to the registry. The registry is underused.

---

## 20. Movement System
`Code/__Game/Movement/`

---

### MOVE-01 🟡 RISK — `world/Tick()` sets global `usr` before each client tick
**File:** `VectorMovement.Tick.dm` lines 17–19

```dm
for(var/client/c)
    if((usr = c.mob))    // sets global usr
        c.Tick()
usr = null               // reset after loop
```

Setting `usr` globally is a known DM anti-pattern. Any code running during `c.Tick()` that checks `usr` will see this mob. If `Tick()` spawns a proc that yields, `usr` could have already been reassigned to the next client by the time the spawn resumes. The `usr = null` cleanup happens OUTSIDE the loop so `usr` is correct for each `Tick()` call but not for spawned procs.

---

### MOVE-02 🟢 NOTE — `VectorMovement.Mob.Step()` calls `step(src, vector)` — BYOND 516+ only
**File:** `VectorMovement.Mob.dm` line 85

```dm
return step(src, dir)   // dir is a /vector object
```

BYOND's built-in `step()` proc traditionally takes a direction constant (NORTH, SOUTH, etc.). Passing a `/vector` as the direction requires BYOND 516+ vector movement support. The comment confirms this is intentional ("BYOND 516+ native vector type"). If the server runs on a BYOND version below 516, this would silently fail. Version requirement should be documented in build config.

---

## 21. Trance System
`Code/__Game/Trance/`

---

### TRANCE-01 🟠 STANDARD — `cleanupTrance()` uses `del tranceController`
**File:** `Trance.Mob.dm` line 47

```dm
cleanupTrance()
    del tranceController    // TranceController is a datum
    tranceController = null
```

Should call `tranceController.Destruct()` (which calls `cleanup_signals()`) then null the reference.

---

### TRANCE-02 🟡 RISK — `tranceController` is not `tmp` — serializes with stale emitters on save/load
**File:** `Trance.Mob.dm` line 15

```dm
var/datum/TranceController/tranceController = null   // not tmp
```

The `TranceController` (and its nested `TranceGauge`, and all their `EventEmitter` vars) are non-`tmp`. When the mob is saved, the full controller state serializes. On load, emitter Callback objects reference dead objects from the previous session. Trance events would break after any reboot. `tranceController` should be `tmp` and reinitialized on load.

---

### TRANCE-03 🟡 RISK — `hasTranceCapability = FALSE` by default — may never be enabled for players
**File:** `Trance.Mob.dm` line 18

```dm
var/hasTranceCapability = FALSE
```

All mobs default to no trance capability. There is no visible location in the codebase where `hasTranceCapability = TRUE` is set for player characters. If this is never set to TRUE, the `Trance()` verb always shows "You cannot use Trance" and the entire trance system is unreachable by players.

---

## 22. Game UI (MainMenu, HUD, CommandPanel, Shop)
`Code/__Game/UI/`

---

### GAMEUI-01 🔴 BUG — `spawnstation` action spawns a crafting station with no admin check — accessible to all players
**File:** `MainMenu.Topic.dm` line 243; `CommandPanel.dm` line 262

```dm
if("spawnstation")
    new/obj/crafting_station/universal(mob.loc)    // no admin check
    chatTo(mob, "Spawned a Universal Crafting Station...", "ooc")
```

This appears in both `MainMenu.Topic.dm` and `CommandPanel.dm`. Any player can click this button and spawn an unlimited number of crafting stations anywhere on the map. This is clearly a debug feature that was left accessible to all. Needs an `if(!isAdmin()) return` guard.

---

### GAMEUI-02 🟡 RISK — Multiple files define `client/Topic()` — only the last compiled wins
**File:** `MainMenu.Topic.dm` line 291; potentially other files

```dm
/client/Topic(href, list/href_list)
    . = ..()
    ...
```

Same conflict as the `world/New()` issue (SAVE-03). Multiple files defining the same proc means only the last-included one runs. `MainMenu.Topic.dm` defines `client/Topic()`. If any other file also defines it, one is silently lost. All `client/Topic()` handlers should be merged into a single file or properly chained.

---

### GAMEUI-03 🟡 RISK — Debug buttons in `CommandPanel.dm` visible to all players
**File:** `CommandPanel.dm` lines 182–188

```dm
<h2>🔧 Debug / Test</h2>
    <a ... action=test_attack>Test Attack (Select Target)</a>
    <a ... action=combat_status>Combat Status</a>
    <a ... action=force_save>Force Save</a>
```

All players see the debug section including "Test Attack (Select Target)". These should be hidden unless the client has admin access (`if(isAdmin(src))`). Combat debug tools are especially risky if exploitable.

---

### GAMEUI-04 🟡 RISK — `MainMenu.Topic.dm`: `useitem` action stubs `// TODO: I.Use(mob)` — item use silently does nothing
**File:** `MainMenu.Topic.dm` lines 79–81

```dm
if("useitem")
    // TODO: I.Use(mob) - implement when item system is ready
    chatTo(mob, "Item use not yet implemented for menu system.", "ooc")
```

Clicking "Use Item" from the menu tells the player it's not implemented. This is a prominent gap that will confuse players who try to use consumables from the inventory.

---

## 23. Legacy Infrastructure (`mob/`, `systems/`, `world/`)

---

### INFRA-01 🔴 BUG — `_ticker.dm.shutdown_systems()` calls `sys.Construct()` instead of `sys.Shutdown()`
**File:** `Code/systems/_ticker.dm` lines 53–55

```dm
/datum/ticker/proc/shutdown_systems(silent)
    ...
    for(var/datum/system/sys in systems)
        sys.Construct()    // BUG: should be sys.Shutdown()
```

On server shutdown, every system gets rebuilt from scratch instead of being shut down. `sys.Shutdown()` is called after `Save()` in the intended lifecycle. This means: any cleanup logic in `Shutdown()` never runs, and systems may re-initialize state that has already been saved, potentially corrupting or double-writing save data.

---

### INFRA-02 🔴 BUG — `world/Error()` skip logic has inner if/else conditions swapped
**File:** `Code/world/error.dm` lines 29–34

```dm
if(global.runtime_skipping[identifier] > world.time)
    // Skip period is STILL ACTIVE (end time in future)
    global.runtime_skipping[identifier] = 0   // BUG: resets the skip
    dump_skip = TRUE
else
    // Skip period has ELAPSED (end time in past)
    skipping = TRUE   // BUG: sets skipping to TRUE when we should STOP skipping
```

The convention is: `runtime_skipping[identifier] > 0` means a skip end time is stored. `> world.time` means the end time is in the FUTURE — skip is still active. The inner if (future) should set `skipping = TRUE`, and the else (past, skip elapsed) should reset and set `dump_skip = TRUE`. The conditions are swapped, meaning:
- Errors WITHIN the skip window are dumped (not skipped)
- Errors AFTER the skip window ends are skipped

This effectively inverts the spam suppression logic.

---

### INFRA-03 🔴 BUG — `_RoleplayProject.dm` legacy `Play()` still gives all materials from `materiallist` at character creation
**File:** `Code/_RoleplayProject.dm` lines 197–199

```dm
for(var/obj/item/b in materiallist)
    var/obj/item/a = copyatom(b)
    usr.contents += a    // gives ALL materials to new character
```

Legacy character creation still gives every item in `materiallist` to new players. If this path is ever triggered (via the legacy `Play()` proc called from `PlayGame/Click()`), new characters receive the entire materials database as starting inventory. This appears to be debug code never removed.

---

### INFRA-04 🟠 STANDARD — `_RoleplayProject.dm` uses `0` for booleans, `usr` in procs, and world-loops
**File:** `Code/_RoleplayProject.dm` lines 8, 9, 170

```dm
waterwalking=0   // should be FALSE
retaliate=0      // should be FALSE
for(var/obj/Eye/e in world)  // world loop — should use global list
    if(e.owner==usr.ckey)    // usr in proc
```

Multiple compounding standards violations in the god-file that haven't been addressed during migration.

---

## 24. Chat System (Legacy)
`Code/Chat.dm` · `Code/PlayerCommands.dm`

---

### CHAT-01 🔴 SECURITY — Discord webhook URL hardcoded in source code
**File:** `Code/PlayerCommands.dm` line 48

A live Discord webhook URL is hardcoded directly in the source. Anyone who reads the file can post arbitrary messages to the game's Discord server. **Revoke this webhook immediately and replace with a URL loaded from a config file or environment variable.**

---

### CHAT-02 🟡 RISK — `ChatLog()` and `AuditLog()` if/else branches are identical — `fexists()` check does nothing
**File:** `Chat.dm` lines 16–19, 37–39

```dm
if(fexists(outputFile))
    outputFile << "..."
else
    outputFile << "..."    // IDENTICAL to the if branch
```

Both branches write the same content. BYOND's `<<` on a file path creates the file if it doesn't exist. The `fexists()` check is always redundant.

---

### CHAT-03 🟡 RISK — `Adminlog()` silently drops logs if mob has no client
**File:** `Chat.dm` lines 22–28

```dm
if(src.client)    // logs nothing if mob has no client
```

Admin actions are only logged if the acting mob has a client. Brief disconnects or TGS restarts could silently swallow audit log entries.

---

### CHAT-04 🟠 STANDARD — `testobj()` and `testperks()` debug verbs available to all players
**File:** `Code/PlayerCommands.dm` lines 15–24

These verbs are not gated behind an admin check. Any player can trigger them. Should be removed or guarded with `if(!isAdmin()) return`.

---

### CHAT-05 🟢 NOTE — `Who()`, `Races()`, `AdminMessage()`, `Mute()`, `Boot()`, `Ban()` all use world loops
**File:** `Chat.dm` + `Administration.dm`

All player iteration uses `for(var/mob/M in world)`. Should use `global.Players`.

---

## 25. Administration System (Legacy)
`Code/Administration.dm`

---

### ADMIN-01 🔴 BUG — `ManageAdmins()` uses `return` instead of `continue` — exits on first non-client mob
**File:** `Administration.dm` lines 390–393

```dm
for(var/mob/M in world)
    if(!M.client)
        return   // BUG: exits the entire proc, not just this iteration
    M.adminlv = input(...)
```

The first NPC or clientless mob in the world causes the proc to exit. No admins are ever managed. Should be `continue`.

---

### ADMIN-02 🔴 BUG — `CreateFastTravel()` blocks admins of level > 1, allows level 0 and 1
**File:** `Administration.dm` lines 173–174

```dm
if(adminlv>1)
    return    // BUG: blocks higher admins, allows level 0/1 players
```

Should be `if(adminlv < 1) return`.

---

### ADMIN-03 🟡 RISK — `Boot()` sets `dude.loc = null` but doesn't disconnect the client
**File:** `Administration.dm` line 461

```dm
dude.loc = null    // removes mob from map but client stays connected
```

The booted player remains connected, can still chat and interact. Should terminate the client connection.

---

### ADMIN-04 🔴 BUG — `WorldAnnounce()` logs undefined variable `text` instead of `m`
**File:** `Administration.dm` lines 157–158

```dm
WorldAnnounce(m as message)
    ...
    if(usr.tempeventmin)
        AuditLog(text)    // BUG: 'text' is not defined, should be 'm'
```

Audit log receives null instead of the announcement content.

---

### ADMIN-05 🟡 RISK — `Edit()` verb silently demotes admin after displaying data
**File:** `Administration.dm` lines 504–506

```dm
usr << browse(Edit, ...)    // shows data first
if(usr.adminlv > 3)
    if(usr.ckey != "neogeo123" && ...)
        usr.adminlv = 3    // demotes AFTER data is visible
```

The security check fires after the sensitive data is already shown. Also silently demotes admin level as a side effect of viewing data, which is confusing.

---

## 26. Factions System (Legacy)
`Code/Factions.dm`

---

### FACTIONS-01 🔴 BUG — `FactionFounder.DblClick()` uses `return` inside the faction loop — only first `Factionholder` receives the faction
**File:** `Factions.dm` lines 68–141

```dm
for(var/obj/Factionholder/a in world)
    a.contents += faction
    var/fname = input(usr, ...) as text
    faction.name = fname
    ...
    return   // BUG: exits after processing only the FIRST Factionholder
```

The developer's own comment says `// IDK why it loops`. The `return` at line 141 exits the entire `DblClick()` proc after the first `Factionholder` iteration. If more than one `Factionholder` exists in the world, the faction is only added to the first one. The player is prompted for a name inside the loop, then the proc exits. On the second iteration it would prompt again — hence the `return` to prevent the loop. The real fix is to move the `input()` call BEFORE the loop, and `break` instead of `return`.

---

### FACTIONS-02 🟢 NOTE — All faction iteration uses world loops
**File:** `Factions.dm` lines 10, 16, 68

`for(var/obj/Faction/a in world)`, `for(var/mob/b in world)`, `for(var/obj/Factionholder/a in world)` — should all use global registries.

---

## 27. Party System (Legacy)
`Code/Party.dm`

---

### PARTY-01 🟠 STANDARD — `LeaveParty()` uses `del a` on `/obj/Party` (atom/movable)
**File:** `Party.dm` line 120

```dm
if(a.totalmembers==0)
    del a    // /obj/Party is atom/movable — must use a.relocateToNull()
```

---

### PARTY-02 🟡 RISK — Party leader stored by mob `name`, not `key` — breaks if character is renamed
**File:** `Party.dm` line 37

```dm
newparty.leader = usr.name    // stores name, not key
```

Party leader is checked via `if(usr == src.leader)` in `DblClick()`. Since `leader` is a name string but `usr` is a mob, this comparison will NEVER be TRUE (comparing a mob object to a string). The "Change Leader" option is probably always inaccessible. Should store the mob's `key` instead of `name`, and compare with `usr.key == src.leader`.

---

### PARTY-03 🟢 NOTE — All party iteration uses world loops
**File:** `Party.dm` lines 44, 56, 80, 97, 101, 114, 131, 135

All `for(var/obj/Party in world)` and `for(var/mob in world)` should use global registries.

---

## 28. Cross-System Issues

---

### CROSS-01 🔴 BUG — At least four files define `world/New()` — only one can run
**Files:** `Service.Registry.dm`, `IconPersistence.World.dm`, `Color.dm`, and potentially others

In DM, when multiple files define the same proc on the same type, the last-included file wins. Only ONE `world/New()` executes. The `serviceRegistry`, `loadIconCache()`, and `Color = Color()` initializations are defined in three different `world/New()` blocks. Two of the three are silently discarded. Which one runs depends entirely on `.dme` include order. The fix is a single `world/New()` in one file that calls named init procs.

---

### CROSS-02 🔴 BUG — Two event systems with no documented rule for when to use which
**Files:** `Code/datums/signals.dm` vs `Code/__Framework/Subscriptions/Event.Emitter.dm`

Both systems are used throughout the codebase. `raise_signal` / `register_signal` and `EventEmitter` / `Callback` serve overlapping purposes. No rule governs which to use. New code may pick either, creating inconsistency. Recommended split: EventEmitter for pub/sub (anonymous many-to-one), raise_signal for lifecycle hooks between known coupled systems.

---

### CROSS-03 🔴 BUG — Dual-system problem: 4 domains have both a legacy file and a new `__Game/` equivalent
**Files:** Crafting.dm vs `__Game/Crafting/`, Gathering.dm vs `__Game/Gathering/`, Items.dm vs `__Game/Items/`, NPC.dm vs `__Game/NPC/`

Both systems compile and run simultaneously. Content from the legacy systems coexists with the new systems. Until legacy files are fully emptied and removed, any bug in one system may silently interact with the other.

---

### CROSS-04 🟡 RISK — `del()` used in protected `__Framework/` code throughout

Violations found in: `Service.New()`, `ServiceRegistry.removeService()`, `Pool.Service.addPool()`, `Pool.Service.removePool()`, `TurnBattle.Del()`, `Queue.pop()`, `Queue.deleteNode()`, `EventEmitter.clear()`, `Callback.New()`, `Output.New()`, `Output.cleanupOutputs()`.

All framework code should use `relocateToNull()` for atom/movable types and reference nulling + GC for datums.

---

### CROSS-05 🟡 RISK — Signal lists and EventEmitter objects on non-`tmp` vars serialize with stale references

The following non-`tmp` objects on `/datum` and `/mob` will be saved into savefiles and load with dead/stale datum references:
- `datum.signals_lookup` and `datum.signals_hooked` (SIG-05)
- `StatPool.valueEmitter` / `maxValueEmitter` (STAT-05)
- `mob.tranceController` (TRANCE-02)
- `Queue.onPush` / `onPop` (CON-07)
- `TranceGauge.onValueChanged` / `onThresholdReached` / `onDepleted`

Fix: All emitter vars should be `tmp`. Reinitialize them in each type's `Read()` hook.

---

### CROSS-06 🟡 RISK — `floor()` macro broken for negative numbers — all stats below 10 give zero modifier
**File:** `__DEFINES/character.dm` line 43 (TC-02)

`#define floor(x) round(x)` rounds to nearest, not toward negative infinity. All ability modifier calculations for stats < 10 produce 0 instead of negative values. This affects every combat roll, saving throw, and skill check in the entire game. Affects `getStatModFromMob()`, `getStrengthMod()`, `getDexterityMod()`, and all 6 ability modifier procs in `Stats.Helpers.dm`.

---

### CROSS-07 🟡 RISK — Perk handlers apply resource values before increasing max — stat boosts silently lost on full characters
**File:** `PerkEffectHandlers.dm` (PERK-01)

Multiple perk handlers call `target.health += 80` before `target.health?.addMaxValue(80)`. On a mob at full health, `addValue(80)` is clamped to 0. The player gets the expanded maximum but not the HP they're supposed to receive from the perk. Correct order is always `addMaxValue()` first.

---

### CROSS-08 🟥 STUB — Character creation registries populated but new creation paths disconnected

The `CharacterData.Init.dm` file DOES populate `global.race_registry` and `global.job_registry`. However, `CharacterCreation.Controller.selectRace()` falls back to `selectRaceLegacy()` when the registry path doesn't fully apply races (the schema `apply()` proc has issues with how stat mods are applied via string key access). The browse-chat dialogue system `CharacterCreation.Dialogue.dm` bypasses the registry entirely and hardcodes its own race/job lists. These three code paths need to converge on a single flow.

---

### CROSS-09 🟥 STUB — Elemental system defined but not wired to anything

Damage types (Fire, Ice, Lightning, Water, Wind, Earth, Holy, Dark) are fully defined in `__DEFINES/combat.dm`. Status effects have `associatedElement` fields. The elemental wheel (Fire↔Ice, Lightning↔Water) is documented in `Documentation/FFD20_COMBAT_REFERENCE.md`. But `resolveElementalInteraction()` in TurnCombat is a stub, mob stats have no elemental resistance vars, and ability damage types use inconsistent string vs. numeric constants (AB-01). The entire elemental system is defined on paper but not connected.

---

### CROSS-10 🟥 STUB — New `/obj/Ability` type hierarchy has no content — PerkDatabase is the only functional ability system

The modern `Code/__Game/Abilities/` hierarchy (`/obj/Ability/Job/Viking`, `/obj/Ability/Magic/Black/Fire`, etc.) exists as empty classification shells. All actual game abilities live in `Code/PerkDatabase.dm` as `/obj/perk` subtypes. Until the PerkDatabase content is migrated to the new hierarchy, the Ability system is entirely disconnected from gameplay.

---

*Fantasy United / Crystal Sagas · Full Bug Report · Branch: Fantasy-United · Reviewed by Oz · 2026-03-27*
*Total findings: 150+ issues across 28 system sections*
