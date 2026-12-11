# 36: Duet Log (Claude's work for Ace, docs/34 tracks)

One file for every task Claude does from the docs/34 workbook, so Ace can review it all at the end. Each section has the
date, the task, a findings table (docs/34 §8 format), the commit hashes, exact Studio test steps, and the "needs Ace"
questions go in one list at the bottom. Branch: `claude/project-thread-5w0914`. Nothing here was run in Studio (Claude
can't playtest): the Studio session runs the test steps.

Severity: **H** = money, items or saves at risk, or a player is stuck; **M** = a player sees something wrong or confusing;
**L** = small, rare, or tidy-up.

---

## Earlier today (2026-12-11): Tanod reclaim, Track A security, Robux receipts

Already reported in chat; listed here so the whole day is in one place.

| Commit | What |
|---|---|
| 8b51615 | Robber: clearer Tanod reclaim: fee and time left, claim all, says why nothing waits, phone tap (docs/34 B1) |
| c029f69 | Social: no visits to other shops while shops are closed (A1-1) |
| bfe9cfe | Tests: SecurityCoverageCheck covers every remote and checks each handler for a guard (A1-2) |
| cbe665e | Monetization: PurchaseGranted only after the profile save is confirmed (A4-1) |
| 072a31a | Monetization: forget a player's thank-you list when they leave (A5-1) |
| f091eab | Docs: restoration scores from the client recorded as an accepted risk (A1-3, docs/06 D-Sec1) |

Test steps for those are in `docs/STATUS.md` (2026-12-11 entries) and `docs/35_Security_Audit.md`.

---

## 2026-12-11: Track B bug hunt (B2 to B5)

```
Track B: 4 findings (0 H / 1 M / 3 L), 2 fixed, pushed to claude/project-thread-5w0914
```

| id | file:line | problem | how a player hits it | severity | status |
|---|---|---|---|---|---|
| B2-1 | `Server/Services/DoorbellService.luau` sweep (~line 467) | A guest let in through the doorbell stayed "inside" a closed shop after its owner left. The visit only ended on walking 60 studs away, respawning or morning, so they kept the guest collision group in an empty (or newly claimed) shop. | At night, Player 2 rings Player 1's bell, gets let in, and Player 1 leaves the game. Player 2 is still in the empty shop and can walk through its shutter. | M | fixed 3e4cc8c (test 791e0c4) |
| B4-1 | `Server/Services/LayoutService.luau:397` | `workspace:WaitForChild("Plots")` has no timeout. If the place ever has no `Plots` folder, LayoutService waits forever without a warning. | Only if the map is rebuilt without a `Plots` folder (the remap keeps it). | L | report only |
| B5-1 | `docs/STATUS.md` "Known broken" | 4 entries were out of date (expansions not buyable, Dirty items can't be sold twice, resetProfile stale slots duplicate). They read as open bugs. | A teammate reads STATUS and thinks these are still broken. | L | fixed a7b8179 (doc only) |
| B3-1 | `Server/Services/RobberService.luau:826` | Only the shop owner's bonk counts; a friend's bonk does nothing and gets no message. | Two players: a robber at Player 1's shop, Player 2 swings the broom at it. | L | known, Ace said later (Task 6 fix 5/6) |

**What I checked and found fine**
- **B2, leaving mid-action:** restoration (an `InProgress` item can be started again, `RestorationService:143`), cashier
  (`tills` cleared, customers removed on `OnPlayerReleasing`), customer purchase (`CustomerService.RemoveAll` tells the NPC
  side), robber visit (model destroyed, `StolenItems.Clear`; the item never left the saved inventory), favor delivery (the
  favor is saved; the rejoin fix from earlier today keeps it), jeep and tricycle rides (seat frees when the character goes),
  carolers and Don Kritiko (end or move on when the owner leaves). No error path found in code.
- **B3, two players:** no `Players:GetPlayers()[1]` outside tests and DevTools. Plots, visits, events, leaderboard titles
  and the critic all loop over every player. The carolers pick one shop per server on purpose.
- **B4, waits:** every client `WaitForChild` without a timeout is on `ReplicatedStorage` / `PlayerGui` / the client's own
  scripts (these always exist). Waits on Workspace objects (the skin stall) already have timeouts.
- **B5, STATUS top 10:** what is still open there is "not tested yet" work, not bugs: favors with 2 players and a
  delivery to the 📦 house, jeep J1 on a sloped path, remap R1/R2 walk, 2 players and phone, theme passes without icons
  (Gilded, Celestial, Machuca).

**Commits:** 3e4cc8c (B2-1), a7b8179 (B5-1)

**How to test B2-1 in Studio**
1. Test tab → Clients and Servers → Start, **2 players**. Wait for night (shops closed), or set the clock so `ShopOpen` is false.
2. Player 2: Visit window → Doorbell on Player 1's shop. Player 1: press "Let them in". Player 2 walks through the door.
3. Close Player 1's window (Player 1 leaves).
4. Expected within about 1 second: Player 2 is moved to just outside that shop's door and sees "The shop's owner left, so
   you were walked back outside." Server Output: `[DoorbellService] Player2 walked out of PlotN : owner left`.
5. Player 2 can no longer walk through that shutter. No errors in Output.
6. Quick check without 2 players: run `require(game.ServerScriptService.Server.Tests.DoorbellCheck).run()`. Expected:
   `[DoorbellCheck] 4 passed, 0 failed`.

**How to test B5-1:** open `docs/STATUS.md`, "🐞 Known broken": the 4 entries start with "(outdated, checked 2026-12-11 …)".

---

## 2026-12-11: Track F tests for what I fixed

```
Track F: 2 new test groups, pushed to claude/project-thread-5w0914
```

| id | file | what it checks | status |
|---|---|---|---|
| F1 | `Server/Tests/DoorbellCheck.luau` (new, also in DevTools `testAll`) | `DoorbellService.OwnerChanged`: same owner = visit goes on; owner left or another player claimed the plot = walk out; a DevTools test admit into an empty shop isn't ended. Uses a loose Model, never touches Workspace. | added 791e0c4 |
| F2 | `Server/Tests/RobberCheck.luau` | `StolenItems.List`, which the Tanod claim-all walks: expired items left out, soonest-free first, fee and seconds left right, empty for others, empty after `Clear`. | added 791e0c4 |

The A4-1 receipt checks (save not confirmed → NotProcessedYet → retry pays once) were added earlier in
`MonetizationCheck` (cbe665e).

**How to test in Studio**
1. Play (Server). Command bar: `game.ServerStorage.DevTools:Invoke("testAll", game.Players:GetPlayers()[1])`.
2. Expected: `DoorbellCheck: 4 passed, 0 failed`, `RobberCheck: … 0 failed` (5 more passes than before),
   `MonetizationCheck: … 0 failed`.

---

## 2026-12-11: Track D phone GUI check (report only)

No UI was changed (Ace: no UI changes without him; Sean owns the UI). Found by reading the code, not by looking at a
phone, so each line is "check this", not "this is broken". Many windows have a `UIScale`, which can make a button
bigger or smaller on a phone than the pixel size in code.

```
Track D: 5 findings (0 H / 2 M / 3 L), 0 fixed (report only)
```

| id | file:line | problem | how a player hits it | severity | status |
|---|---|---|---|---|---|
| D3-1 | `Client/Controllers/TravelController.luau:127` and `Client/OneWindow.luau:13` | The Travel window isn't in OneWindow's list and doesn't call `CloseOthers`, so it can open on top of the Inventory, Shop and others, and they can't close it. | Open the Inventory, then tap the Travel (map pin) button: both windows show. | M | NEEDS ACE (a 2-line UI fix) |
| D2-1 | many, list below | Buttons smaller than 44×44 px in code (before any `UIScale`). The smallest: Potion Close 26×26 (`PotionController:161`), DevAnnouncement Close 28×28 (`:213`), Notification bell Close 28×28 (`NotificationBellController:146`), EventBanner 32×28 (`:744`), Player list Visit 30×30 (`PlayerListController:168`), Critic 32×32 (`:106`), Favor drop 34×32 and 190×30 (`FavorController:68, 82`), Tutorial Skip 78×22 and List / Next ×30 (`TutorialController:446-457`), Inventory 80×30 (`:262`). Every window CloseButton is 38×38 (Achievements, CollectorsCorner, Daily, GroupReward, Playtime, Titles, Travel). | Tapping a small Close or Skip on a phone misses. | M | NEEDS ACE / Sean |
| D1-1 | `InventoryController.luau:655` (8.5), `ChismisBoardController.luau:202` (7), and `MinTextSize = 7` in Daily, GroupReward, Titles, Playtime, Shop | Text sizes below the six-step set (smallest 12). On a 400 px tall phone they may be hard to read. | Inventory item tags, Chismis board notes, reward cards that shrink long text. | L | report only (Sean) |
| D4-1 | `Client/NotificationDock.luau` (`YieldTo`) | Only `EventBannerController` and `AlertController` use `YieldTo`. Cards that may sit under toasts: the doorbell card (left side), the favor card with its Drop button, the potion card, the critic verdict, the tutorial card. | A toast appears while one of these cards is up and covers its button. | L | report for Sean |
| D5-1 | Client controllers | Hard-coded `Color3.fromRGB` is common (most in DisplayController 42, FlairController 40, MainMenuController 33, SkinShopController 30, CashierController 29). Fonts are mostly from `UiSkin`; a few `Enum.Font` uses remain (CriticController 6, DisplayController 4, InventoryController 4). | No player effect; colours drift between windows. | L | report for Sean |

**How to check in Studio (no fix made, this only confirms the findings)**
1. D3-1: Play, open the Inventory (🎒), then tap the Travel button. If both windows are open at once, the finding holds.
2. D2-1 / D1-1: Test tab → Device Emulator → a small phone (for example iPhone SE) in landscape. Open Potions, the
   notification bell, the Tutorial and the Inventory; try each small Close / Skip with the mouse as a finger. Note any
   button you can't hit first try and any text you can't read.
3. D4-1: with the doorbell or favor card showing, trigger a toast (for example `DevTools:Invoke("notifytest", player)`)
   and see if it covers a button.

---

## NEEDS ACE (questions; nothing here blocks the rest)

1. **D3-1 Travel window:** may I add `"TravelController"` to OneWindow's list and give TravelController an `Open` /
   `Close` that calls `OneWindow.CloseOthers` (like PlaytimeController)? It's a UI change in Sean's area, so I left it.
2. **D2-1 small buttons:** should the Close buttons go to 44×44 everywhere (one size for all windows), or does Sean want
   to check them on a phone first?
3. **A4-1 ProfileStore names:** please search the installed ProfileStore module (ServerScriptService.Packages) for
   `function Profile:Save` and `OnAfterSave`. If either name is different, the receipt confirm warns and works the old way.
4. **B4-1:** do you want `LayoutService` to warn if `Plots` is missing (a 10 s timeout and a `warn`), or leave it?
5. **B3-1:** friends bonking a robber at your shop: still "later"? (Task 6 fixes 5 and 6.)
