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

## 2026-12-12: Gears (ride passes as Tools, the Payong glide, 10 more gear ideas)

```
Gears: 3 ride gears + the Payong built, 10 more ideas ranked (not built). Branch claude/project-thread-pcquhu
```

Asked for by the user in the dusty-finds chat: turn the Skateboard, Roller Skates and Hoverboard passes into gears with
placeholder models, add a payong that glides like a paraglider off bridges, and rank 10 more gear ideas as free or paid.
This branch already holds `claude/project-thread-5w0914` and `Ace_LatestUpdates` (via main), so Ace can merge it directly.

| id | what | files | notes |
|---|---|---|---|
| G1 | Ride gears: one Tool per owned ride pass, in the hotbar slowest (cheapest) first, given on each spawn and right after buying | `Server/Services/GearService.luau` (new), `Server/Main.server.luau` (+1 line), `Services/MonetizationService.luau` (+`OnPassesChanged`, 11 lines) | No new remote. Equip = `MonetizationService.SetRide` (the pass is checked on the server), put away = step off. RideController still draws the ride, so the "placeholder model" is the board / skates / hoverboard it already draws under the feet. The HUD Ride tile and Q still work; using them while a ride gear is held puts the gear away so the two never disagree. No purchase or receipt code changed. |
| G2 | Payong: held umbrella (5 parts built in code, red with a gold rim), glides when you fall from up high | `Shared/Config/Gears.luau` (new), `GearService.luau`, `Client/Controllers/PayongController.luau` (new), `Client/Main.local.luau` (+1 line) | Opens after 0.2 s of real falling (a jump on flat ground stays normal). Falls at 7 studs/s, glides at 22 (under Sprint's 26, so MovementTelemetry never counts it), steers with WASD / thumbstick, keeps drifting forward with no input. Closes on landing, sitting, swimming, dying or putting it away. Given to **everyone** for now (`giveTo = "Everyone"`, NEEDS ACE 1). **Changed later the same day: a 29 R$ pass, see "Selfie Camera gear + the Payong as a pass".** |
| G3 | Tests + dev commands | `Server/Tests/GearCheck.luau` (new, in DevTools `testAll`), `Services/DevTools.luau` (`rideGears`, `gear`) | GearCheck runs on loose Folders: tool shape, hotbar order, give / take back / duplicates, other tools (the Broom) never touched, Payong parts welded and non-colliding. |
| G4 | Docs | `docs/03_Architecture.md` (GearService, Config/Gears, PayongController), this log, `docs/STATUS.md` | |

Ride prices already step up with what you get, so nothing was changed there: Roller Skates 149 R$ = 35 speed, pink-gold
trail; Skateboard 199 R$ = 38 speed, blue-teal trail, board stance; Hoverboard 299 R$ = 41 speed, violet trail, floats 1.6
studs up (`Config/Monetization`).

**Commits:** beae971 (G1), eb06779 (G2 + rename to one GearService), and the docs commit after it.

**How to test in Studio (rides)**
1. Play. Command bar (Server view): `game.ServerStorage.DevTools:Invoke("rideGears", game.Players:GetPlayers()[1])`.
   Expected return: `ride gears: Roller Skates, Skateboard, Hoverboard`; Output `[GearService] Player1: +3 / -0 gear`.
2. The hotbar shows Roller Skates, Skateboard, Hoverboard (pass icons), then Payong. Press 1: skates on, speed 35, trail.
   Output `[GearService] Player1: rides RollerSkates (gear)`. Press 1 again: back to walking (16).
3. Press 2 while skating: straight onto the skateboard. Press Q: you step off and the board goes back to the hotbar.
4. Hold the hoverboard and take a jeepney seat (Sakay): the ride ends and the gear is put away. Equip it while seated:
   toast "Stand up first, then equip your ride."
5. Reset the character: the gears are back in the hotbar and you are on foot.
6. `DevTools:Invoke("rideGears", player, false)`: the three gears disappear (passes taken back).
7. Device Emulator → a phone: tap a hotbar slot to ride, tap again to stop.
8. Start Server with 2 players: player 2 sees player 1's board and trail. No errors in Output.

**How to test in Studio (Payong)**
1. Play. The Payong is in the hotbar for everyone. Equip it: the umbrella should stand up from the hand with the red dome
   over your head. If it points sideways or down, tell me which way (the grip copies the Robber broom's measured grip).
2. Walk onto a high spot (the Tulay overpass deck, a West Gardens watchtower, a bridge) and jump off. Expected: after a
   moment the fall slows and you glide forward; steer with WASD. Output `[PayongController] open: gliding`, then `closed`
   when you land.
3. Jump on flat ground with it held: a normal jump, no glide. Put it away mid-air: you fall normally.
4. Phone (Device Emulator): equip from the hotbar, jump off, steer with the thumbstick.
5. Tests: `require(game.ServerScriptService.Server.Tests.GearCheck).run()` → `[GearCheck] … passed, 0 failed`
   (also in `DevTools:Invoke("testAll", player)`).

**What could still be wrong:** Claude couldn't play it. Most likely: the payong grip angle (step 1); the glide feeling too
floaty or too fast (tune `Config/Gears` `fallSpeed` / `glideSpeed`); on R6 avatars Roblox might still hold the arm out
for a ride gear (it shouldn't, since the Tool has no Handle).

### 10 more gear ideas (ranked; not built)

From reading the docs and config: the loop is crates → restore → shelves / pedestals → money and level; the town now has
photo spots, decor fishing spots, hills, watchtowers, piers and an overpass; nights bring the robber, Shooting Stars and the
night contest; favors send you across town; "hidden crates and litter around town" is already a planned update (docs/23).
Rule used for the split: anything that hands out random items or helps earn money stays **free** (docs/05 K1/K2: no paid
random, no pay-to-win); paid gears are cosmetic, visible to others, and must clearly be worth it.

**Top pick: the Metal Detector.** It feeds the game's best feeling (discovery: "what did I find?"), sends players across the
new map like docs/33 wants, and turns the already-planned hidden crates into something you play rather than stumble on.

| # | Gear | Free / paid | Its job in the game | Why that category |
|---|---|---|---|---|
| 1 | **Metal Detector** | Free | Beeps faster near buried finds around town; dig up a small find (junk, a Common or Rare item) at a few spots a day. | Gives random items, so it can never be sold. |
| 2 | **Pamingwit (fishing rod)** | Free | Turns the decor fishing spots into play: reel up soggy boxes whose items come Sea-Barnacled (that condition already exists). | Random items again; free. |
| 3 | **Kamera** | Free (paid frame pack later) | Snap a photo at each of the 18 photo spots to fill a "Town Album" page, with a title for finishing it. | Collection, not money. Frames / filters could be a 49 R$ cosmetic add-on. |
| 4 | **Parol lantern** | Free | A glowing parol for night walks; at night, lost litter and Shooting Stars glint inside its light. | Helps finding things, so free. |
| 5 | **Tanod Whistle (pito)** | Free, earned after your first robber shoo | On robber nights, a whistle freezes the robber for 2 s from range so you can catch up and bonk. | Protecting your shop is never sold (docs/14). |
| 6 | **Saranggola (kite)** | Paid, ~99 R$ | Fly a kite from the hills, watchtowers and piers; everyone sees it; several designs. | Worth it: a big, visible show-off item with real fun, earns nothing. |
| 7 | **Gitara / ukulele** | Paid, ~99 R$ | Strum a few songs that nearby players hear; sit-and-play pose on the commons benches. | Worth it: social and visible; pairs with the Music Box pass. |
| 8 | **Torotot + confetti popper** | Paid only inside the Glow Pack (not alone) | Celebrate a friend's rare find with a horn and confetti everyone sees. | Too small to sell alone, so it makes the Glow Pack better value instead. |
| 9 | **Pamunas (feather duster)** | Free, bought with in-game cash | Clears a shop mess in one swipe from a few studs away (the broom takes 3). | Speeds up earning a little, so cash only, never Robux. |
| 10 | **Bayong (woven basket)** | Free | Shows the favor item you're carrying and points to the house; others can see you're on a delivery. | Part of favors; paid basket designs could come later. |
| – | **Payong** (built) | Paid, 29 R$ (user, 2026-12-12; was free) | Glide from high places. | The user chose a cheap pass; it earns nothing, so it stays fair. |
| – | **Selfie Camera** (built) | Paid, 49 R$ (user, 2026-12-12) | Selfie / rear phone view that follows you, Snap with a flash. | Looks only; replaces idea 3 (Kamera) as a paid toy. |

**Dropped: the magnifying glass.** The game already shows rarity when a box opens and stars and condition in the
inventory, and crates are random, so a magnifier would either do nothing new or sell information about random rolls.

---

## 2026-12-12: Selfie Camera gear + the Payong as a pass

```
Gears: Selfie Camera built (49 R$ pass), Payong moved to a 29 R$ pass, both with placeholder pass ids.
Branch claude/project-thread-ckdhx7 (built on top of claude/project-thread-pcquhu, so it fast-forwards it)
```

Asked for by the user in the dusty-finds chat: a camera gear that works like a phone (selfie, or flip to the rear camera)
and follows you live as you move, sold as a cheap pass, and the Payong as a cheap pass too. The user accepted 49 R$ for the
camera and 29 R$ for the Payong ("Build both with those"). This replaces the earlier answer that the Payong stays free.

| id | what | files | notes |
|---|---|---|---|
| C1 | Two gear passes, kind `"Gear"`: `PayongPass` (Payong, 29 R$) and `CameraPass` (Selfie Camera, 49 R$), both `passId = 0` | `Shared/Config/Monetization.luau` | 0 already means "not created yet": the Collector's Corner card says Coming soon, `PromptPass` refuses it before anything else, and the join-time check skips it (`passId > 0`). So a placeholder can't reach Roblox. No purchase or receipt code changed. |
| C2 | Gears given to pass owners: `giveTo = "Pass"` + `pass = "<pass id>"` in Config/Gears; the Payong is no longer for everyone | `Shared/Config/Gears.luau`, `Server/Services/GearService.luau` (`PickWanted`, `GearPassIds`, the phone model) | Buying, DevTools and taking a pass back all end in `PublishCosmetics`, which already refreshes the gear (the `OnPassesChanged` hook). Ownership is the usual `data.entitlements.<passId>`, so **no data template change**. Gear ids (`Payong`, `Camera`) stay different from pass ids, as GearCheck requires. |
| C3 | The Selfie Camera view | `Client/Controllers/PhoneCameraController.luau` (new), `Client/Main.local.luau` (+1 line) | Hold the phone: Selfie = the camera 5.5 studs in front of your face, a little high, looking at you; it follows your head, so walking, jumps and emotes stay in frame. Rear = from where the phone is, looking where you look. Flip (🔄, key V) and Snap (📸, key C) buttons, 64 and 80 px, above the hotbar. Snap = white flash + a white photo frame for about 2 s (the buttons step aside). In selfie, left / right are mirrored so D walks right on screen (user, 2026-12-12; `mirrorSelfie` in Config/Gears; Rear stays normal). Roblox's own camera keeps running underneath (drag to turn the phone around you, shift lock works); the controller puts its place back every frame before the controls read it, so walking never fights the view. A solid wall between you and the phone stops it. No first-person zoom while held (it would fade your avatar out). Normal camera back when you put it away, die, respawn, sit (jeepney, tricycle, bench; the phone view returns when you stand) or a cutscene / the cashier takes the camera. A teleport cuts instead of sweeping across the map. |
| C4 | Face tracking | (nothing to build) | Roblox's optional "animate my avatar with my camera" moves the face by itself. The controller never hides or moves the head, and the selfie frames the face, so it shows when a player has it on. Nothing needs it. |
| C5 | Store, tests, dev commands | `Client/Controllers/CollectorsCornerController.luau` (a `🎒 GEARS` section + the Gear kind's emoji and ribbon word, display only), `Server/Tests/GearCheck.luau`, `Server/Services/DevTools.luau` (`gearPasses`) | GearCheck: the phone Tool (Handle, welded, can't drop), both passes (kind, price 29 / 49, point at their gear, whole-number id), a placeholder id 0 is refused as "comingSoon", who gets which gear (no pass = no Payong now; ride, Payong, Camera order; a DevTools grant), and buying one / losing the other in SyncTools. |
| C6 | Docs | `docs/03_Architecture.md`, `docs/11_Monetization_Plan.md` §4.5, `docs/STATUS.md`, this log | Every place that said the Payong is free now says 29 R$. |

**Commits:** 9c82959 (C1, C2, store section), df4d88e (C3), bc7102f (C5 tests + DevTools), and the docs commit after it.

**The real pass ids (one edit each):** in `src/Shared/Config/Monetization.luau`, search `PLACEHOLDER passId` and replace
`passId = 0` with the Creator Dashboard id on the `PayongPass` line and on the `CameraPass` line. Set the same prices on
the dashboard (29 and 49 R$; Roblox charges the dashboard price). Optional: add both ids' icon images to `PASS_ICONS`.

**How to test in Studio (Selfie Camera)**
1. Play. Command bar (Server view): `game.ServerStorage.DevTools:Invoke("gearPasses", game.Players:GetPlayers()[1])`.
   Expected return: `gears: Payong, Selfie Camera` (either order); Output `[GearService] Player1: +1 / -0 gear` (once per pass).
2. Equip the Selfie Camera from the hotbar. Expected: the view swings in front of you, facing you; a "● SELFIE" pill at
   the top, white corner marks, and Flip / Snap buttons above the hotbar. Output `[PhoneCameraController] phone out`,
   then `view on (Selfie)`. You don't see the phone in your own hand (on purpose); player 2 does (step 10).
3. Walk (W walks toward the camera, which stays ahead of you; D walks to the right of the screen and A to the left), jump, and play an emote (`/e wave` or the emote menu): your
   face and arms stay in frame and the camera follows smoothly. Right-drag with the mouse to swing the phone around you.
4. Press V (or tap Flip): a quick dark blink and "● REAR": the view is now from in front of your face, looking forward;
   drag to look around and up / down. Output `flip: Rear`. Here D walks right and A left, as normal. Press V again for the selfie.
   At the start of Play, Output shows `[PhoneCameraController] selfie controls mirrored`; a warning "can't mirror selfie
   controls" instead means Roblox's player scripts changed, and selfie left / right are not mirrored.
5. Press C (or tap Snap): a white flash, the buttons hide, a white photo frame with "📸 Snap! Keep it with a
   screenshot" (just "📸 Snap!" after the first), gone after about 2 s, then the buttons come back.
6. In selfie, back into a wall (and inside your shop): the camera stops in front of the wall, never behind it.
7. Put the phone away (press its number again): the normal camera is exactly where it was (it doesn't jump to the other
   side of you), and you can zoom into first person again. Output `phone away`.
8. The normal camera comes back cleanly in each of these, while holding the phone: (a) sit on a bench or take a jeepney
   seat: normal camera while seated, phone view again when you stand; (b) reset the character: normal camera, the phone is
   back in the hotbar (not out); (c) Travel menu or 🏠 My Shop: the view cuts to the new place, no long sweep; (d) open your
   till: the cashier camera works; close it and the phone view returns.
9. Device Emulator → a phone (for example iPhone 14) in landscape: equip from the hotbar; Flip and Snap are easy to tap and
   not under the thumbstick or the jump button; a one-finger drag on empty screen swings the phone; the thumbstick walks.
10. Start Server with 2 players: player 2 sees player 1 holding a small dark phone with an orange edge; player 1's camera
    changes nothing for player 2. No errors in Output.
11. Optional, face tracking: in Game Settings → Communication, check that the **Camera** switch is on (it lets players use
    Roblox's face animation in this game; I believe that's where Roblox puts it, please check). On a computer with a webcam
    and an avatar with a moving (dynamic) head, turn on the camera in Roblox's menu: in selfie your avatar's face copies
    yours. With it off, everything above works the same.

**How to test in Studio (Payong as a pass, and the store)**
1. Play with no passes: the Payong is **not** in the hotbar any more.
2. `DevTools:Invoke("gearPasses", player)`: the Payong appears; glide test as in the Gears section above.
3. `DevTools:Invoke("gearPasses", player, false)` while holding one of them: both disappear, even from the hand.
   Output `[GearService] Player1: +0 / -1 gear` (once per pass). (`DevTools:Invoke("gear", player, "Camera")` gives just the phone for
   this session, without the pass.)
4. Collector's Corner → Passes: a "🎒 GEARS" section with Selfie Camera (49 R$) and Payong (29 R$), both Coming soon.
5. `require(game.ServerScriptService.Server.Tests.GearCheck).run()` → `[GearCheck] … passed, 0 failed`; in
   `DevTools:Invoke("testAll", player)` MonetizationCheck still has 0 failed.

**What could still be wrong:** Claude couldn't play it. Most likely: the phone's angle in the hand (`model.grip` in
Config/Gears); the follow feel (`follow`, `selfieDistance`, `selfieHeight` in Config/Gears `camera`); on a small phone
the "● SELFIE" pill might sit under a HUD chip. If the normal camera ever turns by itself while the phone is out, tell me:
that would be the frame-by-frame hand-back to Roblox's camera.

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
6. **ANSWERED 2026-12-12 (user: "yes"): keep it free for everyone. CHANGED later on 2026-12-12 (user: "Build both with those"): the Payong is now a 29 R$ pass (`PayongPass`).** **G2 Payong:** who should get it? It's free for everyone now (`Config/Gears` `giveTo = "Everyone"`). Options: keep it
   free, unlock it at a level, or make it a reward (for example the Bayanihan Drive). Changing it is one config line.
7. **ANSWERED 2026-12-12 (user: "yes"): keep the hook.** **G1 MonetizationService:** I added `OnPassesChanged` (a listener list called at the end of `PublishCosmetics`, 11 lines)
   so a ride gear appears right after a purchase. No purchase, receipt or save code changed. OK to keep?
8. **ANSWERED 2026-12-12 (user: "hide"): done, the tile is hidden (`RideController` `SHOW_HUD_TILE = false`); Q and
   the My Perks ride button still work.** **G1 Ride tile:** keep the HUD Ride tile and Q next to the new gears, or hide the tile now that the hotbar does it?
9. **ANSWERED 2026-12-12 (user: "Leave it for now"): no server speed check; logged as accepted risk D-Sec2 in
   docs/06.** **G1 speed:** ride and payong speed stay client-side, like Sprint (docs/11 §2 exception); the server checks the pass and
   MovementTelemetry watches speeds. Tell me if you want a server speed check for rides.
10. **ANSWERED 2026-12-12 (user: "Mirror it"): done, selfie left / right are mirrored (Rear stays normal).** **Selfie Camera, left / right in selfie:** D walks to your own right, which looks like screen-left (like a normal
    camera, not a phone's mirrored preview). Keep it, or mirror left / right while in selfie?
11. **ANSWERED 2026-12-12 (user: "keep Gears"): kept.** **Collector's Corner GEARS section:** I added a "🎒 GEARS" row and the Gear kind's emoji and ribbon word in Sean's
    window (3 display lines) so the two passes don't land under EXTRAS. OK to keep?
12. **The user makes the icons; `PASS_ICONS` left as is until then.** **Gear pass icons:** the two passes show the 🎒 emoji until icon art is uploaded and added to `PASS_ICONS`.
