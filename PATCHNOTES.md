# Fantasy United — Patch Notes

**Branch:** `Fantasy-United` | **Auditor:** Oz | **Date:** 2026-03-27

---

## Patch 2 — 2026-03-27

### Security

**CHAT-01 — Hardcoded Discord webhook URL removed**
- **File:** `Code/PlayerCommands.dm`
- The live Discord webhook URL was hardcoded in source. It has been removed.
- URL is now loaded at runtime from `Config/discord_webhook.txt` (excluded from git).
- Copy `Config/discord_webhook.txt.example` to `Config/discord_webhook.txt` and paste your URL.
- **⚠️ The old webhook URL is compromised — regenerate it before going live.**

---

### Economy / Exploits

**XREF-05 — Gil creation exploit via Moogle shop (Gil Dupe)**
- **File:** `Code/Gathering.dm`
- `moogleadjust` was set to `1.2`, meaning sellers received 120% of the sale price. Every transaction created Gil from nothing.
- Fixed: `moogleadjust = 1.0`.

**XREF-06 / SH-1 — Item quantity duplication on partial shop purchase (Item Dupe)**
- **Files:** `Code/Gathering.dm` (Moogle shop), `Code/Playershops.dm` (shoptable)
- When a buyer purchased a partial stack, `copyatom()` was called after the shop's quantity was decremented. The buyer received the post-decrement shop quantity instead of the quantity they paid for.
- Fixed: copy is now made before decrement and `no.amount` is set explicitly to the purchased quantity.

---

### Crashes

**XREF-02 — Fast Travel crashes server if destination flag has no turf**
- **File:** `Code/Fast Travel.dm`
- A missing turf for a Destinationflag previously called `CRASH()`, killing the server.
- Fixed: graceful `alert()` and `return` with an informative message.

**XREF-03 — Fast Travel crashes if player cancels destination input**
- **File:** `Code/Fast Travel.dm`
- `canAfford()` and turf lookup were called before the null check on the player's destination selection.
- Fixed: null check (`if(place == null) return`) now runs first.

**XREF-07 / GR-13 / SH-3 — Remove Stock crashes if player cancels input**
- **Files:** `Code/Gathering.dm`, `Code/Playershops.dm`
- Cancelling the Remove Stock item selection returned null, which was immediately accessed without a null check.
- Fixed: `if(!choice) return` added to both files.

---

### Admin Tools

**ADMIN-02 — `CreateFastTravel()` blocked admins of level 2+, allowed level 0/1**
- **File:** `Code/Administration.dm`
- `if(adminlv > 1) return` was inverted — only non-admins and level 1 could use the tool.
- Fixed: `if(adminlv < 2) return`.

**ADMIN-03 — `WorldAnnounce()` audit logged undefined variable instead of the message**
- **File:** `Code/Administration.dm`
- `AuditLog(text)` referenced an undeclared variable `text` (logs null). The announcement parameter is `m`.
- Fixed: `AuditLog(m)`.

**XREF-10 — Admin report solved panel columns 2 and 3 never display**
- **File:** `Code/Administration.dm`
- In the admin report DblClick handler, columns 2 (Solved By) and 3 (Solve Date) of the solved reports grid used `row2` as the cell index. `row2` was never incremented in the solved block — it only counted active reports. Both columns always targeted row 0.
- Fixed: changed `current-cell=2,[row2]` and `current-cell=3,[row2]` to use `[row]`.

---

### Debug / Cleanup

**XREF-01 / PC-2 — `testobj()` and `testperks()` debug verbs accessible to all players**
- **File:** `Code/PlayerCommands.dm`
- Both verbs were defined on the base mob type with no admin check.
- Fixed: removed both verbs entirely.

**XREF-04 / FT-2 — Fast Travel deducted Gil after teleport, not before**
- **File:** `Code/Fast Travel.dm`
- `spendMoney()` was called after `force_move()`. An error during the move could result in free travel.
- Fixed: `spendMoney()` now runs before `force_move()`.

**GR-14 — Remove Money broadcast showed bare variable name instead of amount**
- **File:** `Code/Gathering.dm`
- Broadcast message used `[storedmon]` (resolved to src context but less explicit).
- Fixed: changed to `[src.storedmon]` for clarity.

**GR-16 / SH-10 — Typos in Remove Stock prompt and shop sign**
- **Files:** `Code/Gathering.dm`, `Code/Playershops.dm`
- "Choose an ian item" → "Choose an item to reacquire."
- Shop sign showed blank owner. Fixed: now shows `[shopowner]` name.

---

## Patch 1 — 2026-03-27

*Initial audit and documentation pass: AGENTS.md, full code review, and comprehensive bug report covering 83 bugs across 28 systems.*

---

**Total bugs documented:** 96 (83 original + 10 XREF + 3 newly identified)
**Total bugs fixed this branch:** 16
