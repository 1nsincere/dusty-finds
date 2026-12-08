# 25: Pre-publish polish plan (items, shop UI, jeepneys and tricycles, customers)

> Status: **PROPOSAL, nothing here is built.** Written 2026-12-09 (Ace + Claude).

## Order of work

| # | Job | Size | Needs |
|---|---|---|---|
| 1 | Real dirt / rust textures on 34 items | S | OK to batch-edit the place |
| 2 | Customer reactions (section 5) | S | nothing |
| 3 | Shop UI fix (section 3) | M | screenshots of what looks wrong |
| 4 | Special grime for the top rarities | M | new textures |
| 5 | Wheels and drivers | M | new wheel parts |
| 6 | Smoother vehicle motion | M-L | test with 2 players |

Finish 1 to 3 before publishing. 4 to 6 can ship as an update.

## 1. Items still using the placeholder texture

Checked in Studio on 2026-12-09: all 61 items have a model; **34 use `rbxasset://textures/SpawnLocation.png`** instead of real grime.

- Common (2, dirt only): RubberDuck, SpinningTop
- Epic (9): AthenianOwlAmphora, BrassPocketSeismograph, CeladonIncenseCenser, ClockworkNightingale, CrownTopSwaggerCane, LacqueredKotoZither, PlatinumRubberDuck, RoyalHeraldsBugle, ScarabSunDial
- Legendary (5): AntikytheraFragment, CoronationChalice, DiamondNeedleGramophone, GrandfatherOfTime, KintsugiMoonJar
- Relic (5): ArkOfTheStarKeepers, CelestialDragonClepsydra, GrandAutomatonScribe, ImperialFabergeCarriageEgg, SovereignsCrownOrrery
- Mythic (6): CrownOfTheFirstKing, JadeDragonClock, PerpetualChronosphere, PharaohsSingingScarabMask, RestorersMiniatureShop, VaseOfAThousandKoi
- Secret (7): Astrolabe, HourglassOfInfiniteDust, ImperialJadeCicada, LostSignetOfTheUsurper, SunIdol, ToymakersBrassHeart, WhisperingObsidianSkull

Fix: swap in dirt `93083058140379` and rust `115354103542797`. Then check **where** the spots sit: the Last Lantern's were buried
inside the model and blocked by an outer mesh. For every item: spots visible from the restore camera, cursor ray hits each one.

## 2. A different look for Legendary, Relic, Mythic (and Secret)

Assumption: "themes" means how their grime looks and is laid out. Gameplay (steps, times, prices) does not change.

| Rarity | Dirt becomes | Rust becomes | Layout | When cleared |
|---|---|---|---|---|
| Legendary | grey-gold dust film | green verdigris | 4 spots in an arc | warm gold glint |
| Relic | cracked sandy crust | dark tarnish | ring around the middle | teal pulse |
| Mythic | violet-black soot | ember corrosion | spiral toward the centerpiece | colour burst |
| Secret | same as Mythic for now | | | |

- Needs 6 new transparent PNGs (original art, uploaded from `assets/textures`).
- Put texture ids and colours per rarity in `Shared/Config` (not on each model by hand).
- Porcelain, jade and wood should not "rust": use tarnish or grime for those.

## 3. Shop UI

Ace's feedback (2026-12-09):
1. **Vouchers opens the old skins UI.** Cause: `ShopLooksController.openVouchers()` (new screen) calls `SkinShopController.Open("SkinStall", "Voucher")` (old screen).
   Fix: build the voucher picker inside the new screen's style and stop opening the old window from it.
2. **Split into two distinct screens:**
   - **Furniture skins** (pedestal, shelf, cashier): tabs per piece, grid of 3D previews, Buy / Equip.
   - **Shop themes** (whole shop look): large preview cards, "Preview in my shop", Buy / Apply.
   Each gets its own entry point, title and colour. Vouchers appear inside whichever screen the item belongs to.
3. Before building: list every button that opens either old window, so none is left pointing at it.

Proposed rules for one consistent shop window:
- Same shell everywhere (`WindowKit`): title, money, close button in the same places.
- Left: item grid, rarity-coloured borders. Right: preview, price, one big action button.
- States spelled out on the button: Buy, Not enough cash, Locked (Lv X), Owned, Equipped, Closed.
- Phone first: 2 columns, 44 px minimum touch targets, nothing under the top bar.
- Check every tutorial highlight again after any layout change.

## 4. Jeepneys and tricycles

Today: server moves the anchored model with `PivotTo` every frame; wheels are **one part** named `Wheels`; no drivers.

1. **Wheels:** split into separate wheel parts (Blender), then spin them **on each player's device**: angle = distance / radius.
2. **Drivers:** one seated, anchored avatar per vehicle with curated outfits, hands on the wheel or handlebar. No walking AI.
3. **Smoothness:** draw vehicle motion on the client from the shared server clock, ease into and out of stops, round the corners.
   Risk: riders are placed by the server, so test boarding and riding with 2 players.
4. **Extra polish:** slight body lean on turns and bob at idle, brake lights, headlights at night, engine pitch follows speed,
   horn only near people, passengers visible on some trips, destination signboard.
5. **Performance:** no spin or bob beyond about 200 studs; respect Reduced Effects.

## 5. Customer reactions (next after item textures)

Roblox's built-in R15 emotes (wave, point, cheer, laugh) cover most of this if the customer rigs are R15 (check first),
so no custom animation is needed.
- Point at a rare item; cheer when a big sale happens nearby.
- Two customers looking at items side by side trade one line and a reply.
- Limits: one shared moment per shop at a time, about 30 s cooldown per customer.
- Later: crouch / lean poses, queue chatter, carrying the bought item out, new customer types.
- Not recommended: developer patrons paying 5x to 15x (breaks the economy and the money leaderboard).

## Done when
No placeholder textures; shop windows pass a phone check; vehicles have drivers and rolling wheels with 2 players; no new Output errors.
