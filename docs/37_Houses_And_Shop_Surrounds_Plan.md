# 37: Houses and shop surroundings

> **Progress 2026-12-12 (Claude, Ace said "go with your recommendation"):**
> - **Decisions taken:** the east pads are treated as reserved (nothing solid placed inside `EditZones`); houses get Passes A
>   and B; the 18 Blender houses are kept.
> - **Shop surroundings:**
>   - **Plot 1:** junk-sale court, café corner, south planters, and a fountain garden behind the shop.
>   - **Plot 3:** a pergola café garden south-west of the shop.
>   - **Plot 2:** a food corner and a small garden.
>   - **Plot 4:** a tiangge row.
>   - **Plots 5 and 6:** no free 16×16 space without blocking walker routes or the customer path, so nothing was added.
>   - Everything is in `Remap.R10_ShopSurrounds`.
> - **Pass A:** 13 houses thinned (`RemapArchive.R11_ThinnedHouses`) and turned into pocket spaces (`Remap.R11_PocketSpaces`).
> - **Pass B:** all 80 infill houses tinted per house, and 37 dressed (`Remap.R11_HouseDressing`).
> - **Pass C (new Blender house types):** not started.
> - **Walker routes:** re-checked after all of it. Only routes 7 and 10 at the R8 ramp foot remain (Sean).
>
> The original plan follows.

Owner: Sean (world), with Ace. Written 2026-12-12 by Claude after the R6/R8/R9 remap.
Status: **plan only**. Nothing in this doc is built yet. Decisions needed are marked **DECIDE**.

## 1. What is there now (survey of the place, v1373)

**Houses: about 111**
- 93 "infill" houses built from 6 part templates:
  - `HouseD_Infill` x20, `HouseE_Infill` x23, `HouseA_Infill` x10, `HouseC_Infill` x5, `HouseB_Infill` x1
  - `InfillHouse` x34
  - They are in `TownT2.Phase7.DistrictA..I` (DistrictG has the most: 28).
- 18 textured Blender houses in `CanalTownWow.BlenderHouses` (HouseA-E). These already look good.
- The busiest 110-stud cells:
  - north-west (X -220..-110, Z -30..80): 9 houses
  - south-east of the plaza: 8
  - the west edge: 8 + 7
- Why it looks bland:
  - The same 6 boxes repeat in rows with the same facing, size and roof.
  - Nothing is on or around them: no stuff on balconies, no yards, no street life.
- Already removed today (archived, not deleted): 13 ramp houses (now plazas) and 7 seawall houses.

**Empty space around the shops**
- Each plot is a raised shop (TerraceRaised 4-6) on a big pale paved pad.
- Plot 1: shop floor X 48..104, Z 36..92. Plot 3: shop floor X 59..115, Z 158..214.
- Each plot's `EditZones` run east to X 148 (Plot 1) / 158 (Plot 3). That ~45 x 60 stud pale pad east of the shop is the "very big bland space".
- Everything outside the walls (X 14..137 and Z 6..122 for Plot 1) is plain pavers with nothing on it.

## 2. Houses: what to do with all of them

Three passes, cheapest first. Each pass is useful on its own.

**Pass A: thin (Studio only, about 1 session)**
- Rule: no more than 2 identical templates side by side. In a row of 3+, archive every 3rd house.
- Target: about 20-25 fewer houses (93 → about 70).
- Each gap becomes a **pocket space** with one clear purpose, like the R6 ramp plazas, picked from: basketball half-court, karinderya, tiangge stalls, playground, chapel/grotto, garden plot, parking for trikes, laundry yard, sari-sari corner.
  - Never the same purpose twice in a row.
  - Reuse props already in the map (food carts, market stalls, kids' park, kiosks, palms).
- Archive to `ServerStorage.RemapArchive_*`, as always.

**Pass B: dress (script kit, about 1-2 sessions)**
- A "lived-in" kit applied per house, seeded so it's the same on every client and every visit. Each house gets 3-5 of:
  - awning over the door, flower boxes, potted plants by the step
  - AC unit, rooftop water tank (the blue drum), TV antenna
  - laundry line between windows, bike or motorbike by the door, gate with a mailbox
  - Pasko: parol in a window (hooked to SeasonService)
- A small colour shift per house within the district palette, so rows don't read as copies.
- Parts are anchored, no collision and no shadows (CastShadow off), so this stays cheap on phones. Budget: about 15 small parts per house.

**Pass C: replace the templates (Blender, about 3-4 sessions)**
- New house models through the dusty-blender pipeline, then swap the 6 infill templates for a mix of these:
  1. **Bahay na bato**: stone ground floor, timber upper floor with capiz sliding windows and a wide roof overhang.
  2. **Paupahan** (3-storey apartment): stacked balconies, outside stair, laundry, water tank on the roof.
  3. **Corner sari-sari house**: house with a store window and tin awning at street level.
  4. **Townhouse row**: 3 joined units with different heights, colours and roof lines.
  5. **Bahay kubo / garden house**: for the Gardens district only.
- Each model ships in 2-3 colour sets with 1-2 optional add-ons (balcony, terrace), so a district never repeats.
- **District identity** (one mix per district, so you can tell where you are):
  - Fishing / pier: houses on stilts at the water, nets, boats
  - City / Lungsod: paupahan and townhouse rows
  - Plaza: bahay na bato
  - Gardens: kubo and greenhouses
  - Salvage: corrugated iron, junk-art fences (fits Dusty Finds)

**DECIDE (houses):**
1. Do all three passes, or stop after A + B? (A + B is about 2-3 sessions; C adds 3-4.)
2. Is about 20-25 removed houses OK?
3. Keep the 18 Blender houses as they are? (I'd keep them.)

## 3. Shop surroundings (Plot 1, Plot 3, then the other 4)

Goal: every shop sits in its own small "block" with life around it, without touching the gameplay areas.

**Hard rule:** the pad inside `EditZones` is part of the shop. Layout/Edit mode reads it (`Shared/Layout.luau`), so nothing solid goes inside it until we know what the pad is for.

**DECIDE first:** is the east pad (X 104..148 on Plot 1) reserved for a future shop expansion or outdoor display?
- **If yes:** inside it, flat treatment only. A patterned floor (tile inlay or a painted market grid), low planters along the edge, and string lights overhead. It stays an open "outdoor display yard" ready for expansion.
- **If no:** make it a themed **shop yard**, one per shop:
  - Plot 1: **Bodega yard**. Crates, a pallet stack, a dolly and an old jeep body as a planter. It fits "dusty finds" and shows where shipments arrive.
  - Plot 3: **Café terrace**. Tables with umbrellas, a coffee cart and a chalkboard sign. Customers waiting to enter could stand here later.

**Outside the plot (always safe), for every shop:**
- **Front forecourt:** benches, a bike rack, the shop's chalkboard sign, and two lamp posts matching the shop's set.
- **Side alley** (between shops): a junk pile of restorable-looking objects, a crate tower and a hand cart. It's a natural spot for future "find an item outside" events.
- **Planting strip** along the pad edges so the pavers don't meet the road in a hard line.
- **Pad surface:** break up the single pale colour with a border band and an inlaid pattern in front of each door, like the R6 plazas.

**DECIDE (shops):**
1. The east pad question above.
2. Should each yard follow the shop's chosen skin/theme? That is more work but looks better.

## 4. Suggested order

1. Ace answers the DECIDE items.
2. Shop surroundings for Plot 1 and Plot 3 (the most visible), then the other 4 plots.
3. Houses Pass A (thin + pocket spaces), then Pass B (dress kit).
4. Pass C (Blender houses) if wanted.
5. Re-run the townsfolk route check after each pass. Pocket spaces must not block walker routes; the Townsfolk config is Sean's.
