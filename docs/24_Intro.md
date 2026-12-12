# 24: New-player intro, "The Last Lantern"

Owner: **Ace builds it** (planned with Claude, 2026-12-08). Camera/UI look: check with Sean. Lantern model: Dwayne or Ace.
Status: **All 8 steps built and played in Studio (2026-12-08).** Data v20 + old-player rule, `LastLantern` (story item: no
tier, `sellable = false`), `RequestIntroBeat`, `IntroService`, `Config/Intro`, `IntroCheck` (16/16). Not tested yet: phone,
2 players, the full Polish minigame by hand (the stand-in model's dull spots). Next: the new tutorial (section 9).
Ace OK'd (2026-12-08): saved `intro` field, the new item, one new remote.
Story item guards: QuickSell and sale shelves refuse it (exhibit is fine); Guess the Price and achievement counts skip it.
Robbers skip it (RobberService). Don Kritiko may score it on a pedestal (harmless); the Collector NPC never touches items.

**Step 2 (2026-12-08): lantern model + restore.** `tools/blender/last_lantern.py` builds `assets/models/LastLantern.glb`
(5,720 triangles: Font, Glass, Flame, Cage, Hood, Bail). Server restore checked in Play (Dirty -> Restored, Collection entry).
Until the model is imported the bench uses the hold-the-button placeholder. **Ace, in Studio (Edit mode):**
1. Home > Import 3D > `assets/models/LastLantern.glb` (a Model "Scene" appears).
2. In `tools/studio/WrapImportedItem.luau` set this CONFIG (don't save the file, just paste it into the Command Bar), press Enter:
   ```lua
   ITEM_ID = "LastLantern", ROTATE_Y_DEGREES = 0, BASE_SIZE = Vector3.new(1.6, 0.12, 1.6), SCALE = 1,
   COLORS = { Font = { "B8893A", 0.2 }, Hood = { "B8893A", 0.2 }, Cage = { "2B2B2E", 0 }, Bail = { "2B2B2E", 0 },
              Glass = { "FFF4D6", 0.3 }, Flame = { "FFB347", 0 } },
   POLISH_PARTS = { "Glass", "Font", "Hood" },
   DIRT_SPOTS = { { -0.22, -0.38 }, { 0.22, -0.38 } },        -- on the glass, between the wires
   RUST_SPOTS = { { -0.40, -0.42 }, { 0, -0.60 }, { 0.40, -0.42 } }, -- on the brass tank
   SOCKETS = {}, DECOYS = false, TEST_POINT = nil,
   ```
3. File > Save. Test: DevTools `giveItem` LastLantern Dirty, restore at your bench: dirt on the glass, rust on the tank.

Until then a **stand-in** made of plain parts sits at `Assets.Items.LastLantern` (attribute `StandIn`, built by
`tools/studio/BuildLanternStandIn.luau`): the restore view needs a real model or it refuses to start. The wrapper above
replaces it automatically. Note: the Polish minigame needs its polish parts at Transparency 0.

**Step 3 (2026-12-08): the playable intro.** Places (built by `tools/studio/BuildIntroSet.luau`, in `workspace.Intro`):
- `PierArrival` (-10, 8, -384) and `LolaSpot` (-10, 8, -366) on the Lagoon pier by the Pantalan jeepney stop. Not at the
  pier's very end: `CanalTownWow.Sea.ViewSeat` (z -389) would seat the player.
- `Plaza.HeartPedestal`, the "Puso ng Bayan", in front of the plaza Christmas tree (-80, 18.45, -18); `Top.LanternSocket`.
- Decision: the restore happens at the player's **own shop workbench** (the real one; the screen fades there), not at the pier.

`IntroController` (client) runs: opening -> pier + Lola (NpcKit, `Config/Intro.Lola`) -> bench (guide trail + big gold
"Restore the lantern" button, real restore) -> plaza (guide + "Place the lantern" button) -> relight -> end lines + season line.
Beats go to `IntroService`. Dark town: `LightingController.SetBlackout(true)` + an `IntroDark` ColorCorrection, client only
(at night only the colour drains, `Intro.DarkAtNightBrightness`, or the screen goes black).
`TutorialController` waits while `intro.done` is false. "Hold to skip intro" (1.5 s) sends beat 0.
**First visit = no title menu (must hold, Ace 2026-12-12):** `MainMenuController` skips the menu while `intro.done` is false;
the menu shows from the next visit. If the save is late it waits for it (up to 20 s, `SAVE_WAIT`) instead of guessing, and if
the save turns out to be a new player while the menu is up, the menu closes and the intro takes over.

**Movie cut rework (2026-12-12, in progress, one scene at a time):** black bars = watching, no bars = playing.
- **Scenes 1-2 done (`IntroCinematic.luau`, 15 s):** night sky looking south (copies of the town's `SkyClouds`, a moon,
  stars), *"Every old thing has a story."* over the sky -> tilt down as the boat rows in below -> camera rides the boat
  and sways with each stroke, *"…the right hands."* -> orbit round the boat to an over-the-shoulder shot of the dark town
  -> rise over the town as its light dies. The islands are in the skybox (can't move), so the swerve uses the camera.
  Camera keys can set `ease = true` (no swing past a key where the look target jumps near <-> far).
- **Scenes 3-11 done (2026-12-12 night, `IntroController`)**: see the table in section 1. Helpers: `bars`, subtitle `say`,
  `lockControls`/`unlockControls` (speed 0 + every PlayerAction sunk at priority 3000), `autoWalk` (Humanoid:MoveTo with a
  deadline), `makeLola`/`lolaTo` (NpcKit body walked along the ground), `holdLantern` (welded to my right hand, glow 0-1),
  `cut`/`follow` (camera), `actionButton(..., holdSeconds)`. Config: `Intro.Walk`, `StallPath`, `StallBench`, `HoldToPlace`,
  `PlazaLanternName`, new lines `Hand`/`DarkWalk`/`Key`. Server: `RestorationService` accepts the `IntroStall` bench only
  for the Last Lantern while the intro runs (25-stud check); `IntroService.Finish` records Collection #001 and removes the
  lantern; no more `KeeperLantern` above the counter. The tutorial is unchanged: it already starts at the shop door.
- A rejoin before the restore starts at the bridge walk (from black); after it, at the pedestal.
Why buttons, not ProximityPrompts: in the shop the bench's own "Restore" prompt (re-enabled every frame by
RestorationController) and the engine's one-prompt-per-key rule hid ours. The button shows within range, E works too.

**Steps 4-7 (2026-12-08), all in `IntroController` unless noted:**
- **Sea opening** (`Intro.Sea`): a client-built boat with a still copy of your avatar glides up the lane south of the pier,
  two camera shots, the town's last glow (above the plaza) flickers out. HUD hidden during shots.
- **Reflection (Wow 1):** after the restore, a round "glass" ViewportFrame with a copy of your avatar's face.
- **Light wave (Wow 2):** `LightingController.Wave(origin, studsPerSecond, hold)` lights every lamp/window/street light in order
  of distance from the pedestal (day or night), a gold shockwave ring, fireworks in Pasko / New Year, then the normal look.
- **Name sign (Wow 3):** your shop sign stays blank (client only) while the town is dark; a light orb flies from the pedestal
  to your shop and the camera watches your name write itself.
- **Hand-off:** Collection #001 card (spinning lantern), beat 5. (Replaced 2026-12-12: no torn page, no `KeeperLantern`
  above the counter; the lantern stays on the plaza pedestal.)
- Shared builder `Shared/LanternProp.luau` (real model or stand-in, lit): on the pedestal and in my hand.
- Carolers (`DoorVisitorService`) skip players still in the intro; events, Don Kritiko and robbers already skip low levels.

**Test:** `game.ServerStorage.DevTools:Invoke("introReset", player, beat)` then stop + Play. `beat` 0 = everything,
1 = from the pier, 2 = from the bridge walk (a dusty lantern is put back in the bag), 3 = from lighting the pedestal
(a restored one), 4 = only the ending. `autoRestore` now closes a leftover session first.

## 1. The story (what the player sees)

One line: the town went dark long ago, a dusty lantern is the only thing left, and you are the one who can fix it.

| # | Beat | Length | Player controls? |
|---|---|---|---|
Movie cut (2026-12-12). Bars = watching (controls locked, lines are subtitles in the bottom bar); no bars = playing.

| # | Scene | Bars? | Player controls? |
|---|---|---|---|
| 1-2 | **Sky + sea** (`IntroCinematic`, 15 s): night sky, *"Every old thing has a story."*, tilt down onto the boat, ride with the strokes, *"…the right hands."*, orbit to the dark town as its last light dies. | yes | Skip only |
| 3 | **The pier.** Wide side shot as I walk up to **Lola Idang**; she waves, I wave back (emote). Shot / reverse shot over her 3 lines. Insert: her hands pass me the rusty lantern (*"Here. Ingatan mo, ha."*), it hangs from my hand as an ember. *"Sa plaza tayo…"* | yes | no |
| 4 | **The dark town.** Side tracking shot up the pier, a cut, then a low shot behind me up the plaza's south bridge, Lola ahead (*"Shh… everyone's hiding."*), to her stall. | yes | no (scripted walk) |
| 5 | **The restore at Lola's stall** (`workspace.Intro.Plaza.LolaStall`, bench name `IntroStall`): real minigames. Every step makes my lantern and the stall's light brighter. | no | yes |
| 6 | **The reflection** (Wow 1): the polished glass shows my face. | yes | no |
| 7 | **Light the town:** *"Ikaw na, anak."* Walk to the Puso ng Bayan, **hold 2 s** to set it in. | no | yes |
| 8-9 | **Light wave** (Wow 2) + the orb to my shop, my name writes itself on the sign (Wow 3). | yes | no |
| 10-11 | **Sunrise at my shop door**, Lola beside me. Insert: she gives me a brass key (*"It's yours now."*). *"Welcome home, Keeper."* + the season line. The camera settles behind me, the bars slide off, Collection #001 card, the tutorial ("open your box at the door") takes over. | yes, then off | handed over |

The lantern then lives on the plaza pedestal for everyone (IntroService puts one lit `PlazaLantern` there; a new player's
client hides it until they set theirs). It is NOT in the inventory: finishing records it as Collection #001 (its stars, or
`SkipStars` on a skip) and removes it from the bag. Old saves: `DataService.migrate` removes it on load once `intro.done`.

### Lola Idang's lines (Taglish, short, kid-readable; see memory "NPC dialogue style")
- Pier: *"Ay, a visitor! Kawawa naman, you came on a dark night."*
- Pier: *"This lantern once lit the whole town. When it broke, everything went dark."*
- Pier: *"Nobody here knows how to fix old things anymore… but you look like you might."*
- Restore start: *"Dahan-dahan lang, ha. Old things are shy."*
- Reflection: *"Sabi ng Lolo ko… the lantern shows the face of its next keeper."*
- Walk: *"Sa plaza! The old stone heart is waiting."*
- End: *"Old things just need new hands. Welcome home, Keeper."* plus the season line (section 2).

## 2. Seasonal (the intro never needs a rebuild)

The pedestal and lamps are permanent. Only the end of the light wave and one Lola line change, read from the active season
(`Config/Seasons`, same "is it active" rule as SeasonService). New file `Shared/Config/Intro.luau` holds this table:

| Season | Wave also lights | Lola's extra line |
|---|---|---|
| Pasko (Dec 1 – Jan 6) | Christmas tree, parols, canal lights, fireworks | *"Just in time for Noche Buena!"* |
| New Year (Dec 30 – Jan 1) | Fireworks over the canal | *"A new year, a new keeper!"* |
| Spooky (if it becomes an October event) | Jack-o'-lanterns, candles | *"Even the ghosts look happy!"* |
| Summer fiesta | Banderitas, string lights, fountain | *"Fiesta na!"* |
| Default | Plaza + canal lamps only | *"The town remembers you now."* |

If two match (New Year inside Pasko), the more specific one (shorter date range) wins. Replacing the Christmas tree later = change one row.

## 3. Rules that keep it safe

- **Dark town is client-only.** The new player's client dims Lighting and turns off town lights locally; everyone else on the
  server sees the normal town. Restore everything when the intro ends or is skipped, and on any error (pcall + a "restore" function).
- **Plays once.** Saved flag (section 4). Leaving mid-intro: next join restarts at beat 2 (the pier), not the sea.
- **Old players must NOT get it.** Reconcile gives old saves the default, so in `DataService` on load: if `intro` is new and the
  player already has `tutorial.done` or `stats.restored > 0`, set `intro.done = true` right away.
- **Server owns the rewards.** The lantern restore uses the real restoration flow (server checks each step); the lantern is
  given by the server, once; the client only *asks* "lantern placed" and the server checks distance to the pedestal.
- **Can't get stuck.** A "Skip intro" option in Settings for the 2nd+ beat (hidden button, long-press 2 s) and a 3 min
  safety timeout: if the intro is not finished by then, finish it quietly (give the lantern, light the town, start tutorial).
- **Phone:** every action is a ProximityPrompt or a tap; text sits above the thumb area.
- **Main menu first:** the intro starts after the MainMenu "Play" button, never under it.

## 4. Contracts (all three OK'd by Ace 2026-12-08)

| Change | Where | Notes |
|---|---|---|
| Saved field `intro = { done = false, beat = 0, lanternGiven = false }` | `DataService` template, **version 20** | Add to the version comment; Reconcile fills old saves; old-player rule in section 3. Update docs/03 §10. |
| New item `LastLantern` | `Shared/Config/Items.luau` | Special: `sellable = false`, not in any crate pool, collection entry #001, restore steps Wipe → Scrape → Polish. Check DisplayService/CustomerService skip unsellable items. |
| New remote `RequestIntroBeat` (beat: number) | `Shared/Remotes.luau` | Client reports "beat N done"; server accepts only N = saved beat + 1 and checks the real condition (beat 3: lantern restored; beat 4: within ~12 studs of the pedestal). Add to docs/03 §6 and `Tests/SecurityCoverageCheck`. RemoteGuard rate limit. |

## 5. Files

| File | New? | What |
|---|---|---|
| `src/Server/Services/IntroService.luau` | new | Owns `data.intro`, gives the lantern, validates `RequestIntroBeat`, marks done, starts the tutorial. Init/Start; add to `Main.server.luau` after TutorialService. |
| `src/Client/Controllers/IntroController.luau` | new | Camera shots, text, Lola dialogue, darkening/relighting, footprints, light wave, name sign, skip. Only runs if `intro.done == false`. |
| `src/Shared/Config/Intro.luau` | new | Season table, Lola's lines, timings, camera point names. Config is data. |
| `src/Server/Services/DataService.luau` | change | Template + version 20 + old-player rule. |
| `src/Shared/Config/Items.luau` | change | `LastLantern`. |
| `src/Shared/Remotes.luau` | change | `RequestIntroBeat`. |
| `src/Client/Main.local.luau` | change | Start IntroController before TutorialController; TutorialController waits until `intro.done`. |
| `src/Server/Tests/IntroCheck.luau` | new | Beats only advance in order, wrong distance refused, lantern given once, old player skips, add to testAll. |
| Docs | change | docs/03 (data v20, remote), docs/STATUS.md, this file. |

**Studio objects (manual):** `workspace.Intro` folder with: `BoatPath` (parts Cam1..CamN for the sea shots), `Boat` model, `Pier`
spot, `LolaSpot`, `Plaza.HeartPedestal` (+ a `LanternSocket` attachment), `WaveOrder` (lamp groups tagged with
CollectionService tag `IntroLamp` and attribute `WaveIndex` 1..N so the wave lights them in order), season decor tags
`IntroSeason_<Id>`. Lola uses NpcKit like the other townsfolk.

## 6. Build order (each step testable on its own)

1. **Data + item + remote.** Template v20, old-player rule, `LastLantern`, `RequestIntroBeat`, IntroService skeleton. Test: new
   save has `intro.done = false`; your own old save gets `true`.
2. **The lantern restore.** Server gives the lantern at beat 2, the real minigames restore it, beat 3 accepted. Test in Play.
3. **Pier + Lola.** Spawn at the pier, Lola dialogue, darkening (client-only). Test with 2 players: the other one sees light.
4. **Reflection moment.** ViewportFrame with a clone of the player's character in the lantern glass at the end of Polish.
5. **Plaza + light wave + name sign.** Pedestal prompt, beat 4, wave by `WaveIndex`, the player's shop sign writes the name.
6. **The sea opening.** Boat + camera path + skip button.
7. **Season table + hand-off.** `Config/Intro` seasons, Collection #001, lantern above the counter, torn page, tutorial starts.
8. **Polish + tests.** Phone (Device Emulator), 2 players, leave mid-intro and rejoin, timeout, `IntroCheck` green, Output clean.

## 7. Done when
- A brand-new save sees the whole intro once; rejoining never shows it again; your old save never sees it.
- Leaving mid-way resumes at the pier (before the lantern), the bridge walk (before the restore) or the pedestal.
- The other player on the server never sees a dark town.
- The lantern is #001 in the Collection, is not in the inventory, and burns on the Puso ng Bayan pedestal for everyone.
- The tutorial starts right after, at "Open your free box".
- Works on a phone; no errors in Output; IntroCheck passes.

## 8. Later (not now)
- More torn pages hidden in rare restored items ("secret finds", docs/23 later ideas) continue the Keeper story.
- A replay button in Settings ("Watch the intro again"), cutscene only, no rewards.

## 9. Tutorial 3.0, "Lola shows you the ropes" (BUILT 2026-12-08, Ace said go; Sean to review)

**Built:** `src/Client/GuideKit.luau` (footprints via PathfindingService, outline + arrow, spotlight + hint, Lola's bubble with
her real face), `TutorialController` rewritten on top of it (same saving / reward / replay logic), `Shared/Tutorial.luau`
gets `title`, `lola`, `subSteps` per step (step ids, `IsStepDone`, reward unchanged). Tags: Inventory cards carry `Uid`,
Upgrade cards carry `ReadyToBuy`. Decisions: Lola stays the voice; the checklist folds under the card (☰ button) and opens
by itself for a moment on each tick. Players who saw the intro skip the old welcome card (Lola carries on).
**Bug fixed on the way:** the intro's restored lantern counted as "opened a box" + "restored", so the tutorial skipped to
"put it on a shelf". Story items no longer count as proof (`IntroCheck` has 4 tests for it).
**Layout rules (no collisions):** card at 84 px (under the chips, same line as the intro pill); card + Lola hide while any
window or popup is open (`Window`, `Card`, `EventInfo`, carolers); inside a window the hint bubble sits above/below the
window, never over its buttons; HUD tiles get ring + hand + bubble beside them, no dim; arrows sit above the object's top.
**Test:** `DevTools:Invoke("introDone", p)`, `DevTools:Invoke("tutorialReset", p)` (reward never paid twice). On a rich test
save every step is already done, so you only see the finish: use a fresh test account to walk all 6 steps.

The original plan (kept for reference):

Owner: **Sean** (Tutorial is Dev 3's), built with Claude; Ace OKs the contract change. Starts the moment the intro ends, so
it must feel like the same story: same cream card, same gold trail and gold buttons, Lola still talking.

### 9.1 What is wrong with the tutorial now ("bland")
- One small card with one line per step ("Restore it at your workbench") and one arrow. A step like *restore* is really
  5 actions (walk to the storage room, use the bench, find the item in the Inventory, press Restore, play 2-4 minigames),
  but the player only gets the first hint. Players get lost inside the shop and inside the Inventory window.
- The arrow points in a straight line through walls; nothing shows the actual path.
- UI buttons are not highlighted except the two HUD tiles (the glow). Nothing says *which button inside a window* to press.
- No voice, no feedback between steps (a tick, a sound, a "nice!"), no checklist of what is left.

### 9.2 The new look (one guide kit, reused from the intro)
| Piece | What it does | Where it comes from |
|---|---|---|
| **Guide line** | Glowing gold footprints on the ground along a real walking path (PathfindingService waypoints, refreshed every 1 s), with "12 m" at the end. Goes round walls and up stairs. | new; replaces the straight beam |
| **World highlight** | Gold `Highlight` outline + a bobbing 3D arrow on the exact thing to use (the crate, the bench, the empty shelf slot, the till). | intro `guide` + Roblox Highlight |
| **UI spotlight** | The screen dims except a hole around the ONE button to press (4 dark frames around its AbsolutePosition), a pulsing gold ring and a tapping-hand icon. Works inside windows (Inventory "Restore", Warehouse "Buy", Upgrades "Buy"). | new |
| **Lola card** | The intro's cream dialogue card with a small Lola portrait (ViewportFrame of her NPC) and ONE short Taglish line per sub-step. | intro `say` |
| **Objective pill** | Gold pill at the top: the current sub-step ("Open the Inventory"). | intro `setObjective` |
| **Action button** | Big gold button when standing at the target (phone-friendly; E on PC). | intro `actionButton` |
| **Checklist** | Small folding panel top-left: the 6 steps with ticks, the current one bold, the reward at the bottom ($250 + Yard Sale crate). | new |
| **Step pop** | On each finished sub-step: tick sound + tiny gold burst on the pill; on each finished step: the checklist tick flies in, Lola cheers. | new |

These become one client module, `src/Client/GuideKit.luau` (trail, highlight, spotlight, card, pill, button, checklist, pop).
IntroController later switches to it too (no duplicate code).

### 9.3 The step script (sub-steps are client-only; what COUNTS is still `Tutorial.IsStepDone`, read from saved data)
| Step (saved) | Sub-steps the player sees | Highlight | How the client knows the sub-step is done |
|---|---|---|---|
| 1 `opened` | a) Walk to your delivery spot · b) Open the box | footprints -> crate outline; action button "Open" | a) distance < 10 · b) inventory gets an `Unopened -> Dirty` item |
| 2 `restored` | a) Go to the workbench (storage room) · b) Use the bench · c) Press **Restore** on your find · d) Do each step (Wipe, Scrape...) | footprints -> bench outline; UI spotlight on the item card's Restore button; during minigames the guide hides and only the pill shows "Step 2 of 3" | a) distance · b) Inventory window open on "Needs restoring" · c) a restore session starts · d) item `stepIndex` grows |
| 3 `displayed` | a) Walk to an empty shelf · b) Choose your item · c) Press **Place** | footprints -> slot outline; spotlight on Place | a) distance · b) picker open · c) item state `Displayed` |
| 4 `sold` | a) Wait for a customer (Lola: "Ayan na! A customer!") · b) Go to the till · c) Serve them | footprints -> counter; outline on the waiting customer | a) a customer NPC heads to my plot · b) distance · c) `stats.sold` grows |
| 5 `bought` | a) Tap 📍 **Travel** · b) Choose **Warehouse** · c) Walk to the counter · d) Buy a crate | spotlight on Travel, then on the Warehouse row, then footprints, then spotlight on Buy | window open / teleport done / distance / `stats.cratesBought` grows |
| 6 `upgraded` | a) Tap **Upgrades** · b) Buy the one Lola picks (cheapest you can afford) | spotlight on the HUD tile, then on that upgrade's Buy | window open / any upgrade level > 0 |
| Finish | Reward card (cash + crate), confetti, Lola: "Ayos! You're a real Keeper now." Checklist folds away. | — | server pays once (unchanged) |

Rules: every sub-step can be skipped by just doing the next thing (detection always re-checks from the top, like now);
a returning player resumes at the first unfinished step; a "?" on the pill replays the current hint; Settings keeps
"Replay tutorial". Lines follow the NPC dialogue style (short Taglish, kid-readable).

### 9.4 Contract and files
- **Contract change (needs Sean's + Ace's OK):** `Shared/Tutorial.luau` steps get a `subSteps` list:
  `{ id, hint, lola, target, ui? }` where `target` is a world target (`DeliveryPoint`, `Bench`, `EmptyShelf`, `Counter`,
  `WarehouseCounter`) and `ui` is a UI-contract path (e.g. `Inventory.Window.List.<item>.Restore`, `HUD.Travel`). Step ids,
  `IsStepDone`, `CurrentStep`, the reward and `TutorialService` stay the same. **No data template change, no new remote.**
- New `src/Client/GuideKit.luau`. `TutorialController` keeps its logic (refresh, replay, reward) and swaps its card/arrow
  for GuideKit. The UI paths must match Sean's UI contract (check each one in Studio before writing it down).
- Not touched: TutorialService, DataService, Remotes, the intro.

### 9.5 Build order (each testable alone)
1. GuideKit trail + world highlight (test: DevTools-free, call it on the bench from the Command Bar).
2. UI spotlight + Lola card + pill + checklist (test on the HUD Upgrades tile).
3. `subSteps` in `Shared/Tutorial.luau` + detection for steps 1-2. Play a fresh save (`resetProfile` on a test account).
4. Steps 3-6 sub-steps. 5. Pops, sounds, finish card. 6. Phone (Device Emulator), 2 players, rejoin mid-step, Output clean.

### 9.6 Done when
- A brand-new player goes intro -> tutorial without ever wondering what to press: every action has a highlight.
- The footprints never go through a wall; the spotlight always sits on the right button on PC and phone.
- Rejoining mid-tutorial resumes at the right sub-step; the reward is paid once; old players never see it.

Open questions for Sean: keep Lola as the tutorial voice (recommended) or a new character? Checklist always visible or only
on the "?" tap?
