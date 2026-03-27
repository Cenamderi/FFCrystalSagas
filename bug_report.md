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
