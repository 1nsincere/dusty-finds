# 34. DUET WORKBOOK: code-only work for the second Claude (cloud)

> Written 2026-12-11 by Ace + Claude (the Studio session). Read this whole file before starting.
> You (Duet) work from GitHub on branch `claude/project-thread-5w0914`. You have **no Studio**. Everything here can
> be done by reading and editing `.luau` files and docs. Ace merges your branch, and the Studio session playtests it.

---

## 0. Rules (these override anything below)

1. **Read first:** `CLAUDE.md`, `docs/STATUS.md` (top 3 entries), `docs/03_Architecture.md` §6 (remotes) and the doc
   named in each task.
2. **Never touch:** `src/Shared/Config/Townsfolk.luau`, `docs/31_*`, `docs/32_*`, `docs/33_*`, `Workspace.Remap`, or
   anything in Studio. The Studio session owns the map.
3. **Ask Ace first** before changing `Config/Favors.luau`, `Config/Crates.luau`, the player data template, DataStore
   names or keys, remotes (adding, renaming, removing), config ids, or anything to do with Robux. Write "NEEDS ACE: …" in
   your report and stop that item.
4. **Report first, then fix.** Each track starts with a findings list (file:line, what is wrong, how a player hits it,
   severity). Fix only what is listed as "fix allowed", one small commit per fix, smallest change that works.
   No refactors, no new frameworks, and no rewrites of working systems.
5. **One commit per finding**, message `Area: what changed (docs/34 <id>)`. Push to your branch only. Never force-push.
6. You can't playtest. For every fix, write **"How to test in Studio"** steps (what to click, what Output line proves
   it). The Studio session runs them.
7. If a doc and the code disagree, write it down. Don't pick one silently.

---

## 1. Order of work

| # | Track | Output | Fix allowed? |
|---|---|---|---|
| A | Security sweep (remotes, admin, money) | Findings table + fixes | Yes, server-side validation only |
| B | Bug hunt (known + likely) | Findings table + fixes | Yes, small fixes |
| C | Jeepney + traffic code (docs/32 J6 and code polish) | Plan, then code | Yes, after Ace says "go" on the plan |
| D | GUI consistency + mobile | Findings table | Only clear bugs (overlap, cut-off text, tiny buttons). No restyling |
| E | Game logic / economy review against docs/01, docs/02 | Findings table | No: report only, Ace decides |
| F | Tests for pure logic | New checks in `Server/Tests` or `Shared/Tests` | Yes |

Do A and B first. They protect the save data and the money.

---

## 2. Track A: Security sweep

Goal: nothing a cheater fires from the client can give money, items, XP or titles, break another player's shop, or
crash or slow the server.

**A1. Remote-by-remote audit.** `src/Shared/Remotes.luau` declares about 51 client→server `Request*` remotes. For
**each** one, find its `OnServerEvent` handler and fill in this table:

| Remote | Handler file:line | Arg types checked | Ownership | Distance | State | Rate limit | Affordability | Verdict |
|---|---|---|---|---|---|---|---|---|

Check each argument for:
- **Numbers:** `NaN` (`x ~= x`), `math.huge`, negatives, non-integers where an integer is expected (slot index, count,
  price guess).
- **Strings:** wrong type, empty, very long (cap the length), config ids that don't exist (`Items[id] == nil`).
- **Instances sent by the client:** must be `typeof(x) == "Instance"`, `IsDescendantOf` the right folder, and owned by
  the sender.
- **Tables sent by the client:** never trust nested values, and never use one as a key into player data.
- **Uids:** must exist in the sender's inventory, and not be in `StolenItems`, if the action sells, displays or gives.

Use the existing helpers: `Server/Lib/Validate.luau` and `Server/Lib/RemoteGuard.luau` (rate limits).
`Server/Tests/SecurityCoverageCheck.luau` already exists. Extend it so a new remote with no guard fails the check.

**A2. Admin and DevTools.**
- `AdminService` / `RequestAdminAction`: every action re-checks `Config/Admins` on the server.
- `ServerStorage.DevTools` (a BindableFunction) is unreachable from the client. Confirm that nothing exposes it
  through a remote, and that DevTools commands which change data are Studio-only or admin-gated.

**A3. Money paths.** List every place that adds money, items or XP (`EconomyService.Add`, `InventoryService.Add`,
XP grants). For each, name the trigger, confirm it is server-decided, and check it can't be repeated (double-claim on
daily rewards, playtime rewards, group reward, offline earnings, event rewards, the Tanod reclaim, favors).

**A4. Robux** (read only, report, don't change): `MonetizationService` ProcessReceipt returns `PurchaseGranted` only
after the grant is saved, and a repeated receipt id doesn't grant twice.

**A5. Server load:**
- per-player loops and connections are cleaned up on `PlayerRemoving`
- no `while true` loop without a wait
- no unbounded tables keyed by player that are never cleared (like the `lastPress` fix in FavorService)

---

## 3. Track B: Bug hunt

**B1. Tanod "retrieving doesn't work"** (Ace, 2026-12-11; Task 6). The Studio test could not reproduce it: robbed,
escaped by canal, claimed at the Depot booth for $5, item back. List every case where a player would think it's broken:
- it expired while walking to the Depot (`Robber.RecoverySeconds`)
- a rejoin clears `StolenItems` (memory only)
- a bonk ends the visit
- 2 robbed items: `claim` only takes `list[1]`
- no money for the fee
- the post is `Hidden` with `CanQuery = false`, so check mobile tap (`ClickablePrompt`)
- the message gives no time left

Propose the smallest fixes, for example: show the time left in the notify, and claim all items in one press. Fix after
Ace OKs.

**B2. Player leaves mid-action.** For restoration, cashier, customer purchase, robber visit, favor delivery and jeep
ride: what happens if the player leaves halfway? There must be no error in Output, no lost item, no item stuck in
`InProgress`, and no NPC left waiting forever.

**B3. Two players.** Plot assignment, visiting another shop, a robber at a friend's shop, events with 2 players,
leaderboard titles. Look for code that assumes `Players:GetPlayers()[1]` or a single player.

**B4. Client waits forever.** Find `WaitForChild` calls with no timeout on things that might not exist (streaming is
on). Each one is a possible silent hang.

**B5. Known small ones** from STATUS.md "broken / still to test". Go through the top 10 entries and list what's still
open.

---

## 4. Track C: Jeepney + traffic (code only)

Read `docs/32_Jeepney_NPC_Plan.md` (read only, don't edit it). J1 and J3 are done (yours). Studio phases J2, J4 and J5
are NOT yours.

- **C1, J6 ambient passengers (client only, no remotes):** riders shown sitting in the jeep and townsfolk waiting at the
  stop. Use `NpcKit` and the outfit config the townsfolk already use. Stay within the performance budget in
  `docs/18_Performance_Handoff.md`. Plan first, then wait for Ace's "go".
- **C2, stop announcements:** when the jeep reaches a stop with a `StopName`, the riders get a short Taglish line
  ("Para po! Palengke na!"). Follow `docs/` NPC dialogue style: real Taglish/Gen Z lines, no textbook English. Client
  side, from a Workspace attribute the server already sets, or one new attribute (no new remote).
- **C3, TrafficRules tests:** pure-function checks for the give-way and "player in front" logic, flat and sloped.
- **C4, tricycles:** apply the same height-follow fix as J1 if `TricycleService` still uses a fixed Y (check first).

---

## 5. Track D: GUI consistency + mobile (report, small fixes only)

Sean owns the UI. Don't restyle, and don't touch layouts that work.

- **D1:** text that can be cut off or overflow at a 400 px tall phone (landscape). Compare with `ShopLooksController`'s
  new fixed six-step sizes (28/22/18/16/14/12).
- **D2:** tap targets smaller than 44×44 px on mobile.
- **D3:** windows that can open on top of each other (`OneWindow` should prevent this; find those that skip it).
- **D4:** notifications or toasts covering important buttons (`NotificationDock.YieldTo` is new; list cards that
  should use it).
- **D5:** hard-coded colours or fonts that should come from `Config/UiSkin` / `UiTheme`.

Fix only clear bugs (D1–D3). List D4–D5 for Sean.

---

## 6. Track E: Game logic + economy review (report only)

Compare the code with `docs/01_GameDesign.md` and `docs/02_Economy.md`:
- **E1:** any buy-low / sell-high loop (crate cost vs expected value, Quick Sell vs customers, decor resale).
- **E2:** rarity odds in `Config/Crates` match the doc and add up to 100% (report; Crates needs Ace's OK).
- **E3:** the XP curve and level unlocks: any level with nothing new, or a wall where progress stalls.
- **E4:** offline earnings cap, daily, playtime and group rewards: totals per day vs normal play income.
- **E5:** core-loop friction: steps that feel slow or confusing for a new player (from the code paths, e.g. too many
  clicks between "box arrives" and "item on shelf").

Write a table: finding, numbers, suggested change, risk. Ace decides.

---

## 7. Track F: Tests

Add checks only for pure logic (no Studio objects): Formulas, StolenItems, FavorService `pickHouse` / `seedFor` (if
they can be required without Studio), TrafficRules, Daily and Playtime rules. Follow the pattern in
`Server/Tests/*.luau` (`run()` returns `lines, passed, failed`).

---

## 8. Report format (paste to Ace after each track)

```
Track X: N findings (H high / M medium / L low), K fixed, pushed to claude/project-thread-5w0914
| id | file:line | problem | how a player hits it | severity | status (fixed <sha> / NEEDS ACE / report only) |
How to test in Studio: 1. … 2. … (expected Output line)
NEEDS ACE: …
```

Keep it short. Ace is a beginner: plain words, say where the file is and why.
