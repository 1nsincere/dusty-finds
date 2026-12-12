# 31. REMAP MASTER PLAN (README): "Dusty Finds, the open town"

**Update (2026-12-12, later):**
- **R6 rebuilt big:** crest Y 62 over the canal, Z -158..186. The 13 ramp houses became the themed `Remap.R6_RampPlazas`.
- **Canal:** widened from X 160 to the end (Z -3..32), centred, with tapered corners.
- **R8 Bodega Skyway:** a seawall road over the warehouse.
- **R9 Depot road:** runs down the west edge to the Depot stop, with the U-turn at X -150.
- **Next:** doc 37 (all houses + the pads around the shops), waiting on Ace's decisions. Details in STATUS.

**Status (2026-12-12): R1-R6 built (R5 = Grand Loop option B down Main, R6 = "Tulay Skyway" overpass on Main Z -125..88); R7 only the lighting hook-up, the edge pieces (piers, boats, seawall) came from earlier phases. See docs/STATUS.md.** Owner: Dev 1 (Ace) + Claude. Sean (UI/world) and Dwayne (items) review each phase.
Companion docs: `32_Jeepney_NPC_Plan.md` (vehicles + NPCs), `33_Side_Quests_Plan.md` (favors + decor spots).
Background: `29_Remap_Phase0_1.md` (scan, don't-touch list), `30_Remap_Concept_v2.md` (concept + numbers), `20_Remap_Brainstorm.md`.
Concept renders: `assets/previews/remap_*.png`, rebuilt by `tools/blender/remap_concept.py` (blueprint only, nothing is imported).

Compass everywhere in this plan: **N = -Z, S = +Z, E = +X, W = -X** (Roblox coordinates).

---

## 1. Goal

Every player who steps out of their shop is in a small open world: something to look at, somewhere to climb, something to do
within a short walk, and a landmark that tells them where they are. The core loop stays the same; the town around it changes.

**Done when:** a new player, without the HUD Travel menu, can walk from any of the 6 shops to the plaza, a jeep stop, a vendor
and a photo spot, sees a landmark in every direction, never walks along a blank wall longer than about 30 studs, and the game
still runs at a steady frame rate on a phone (Device Emulator) with 2 players.

## 2. Hard rules (read before every phase)

1. **Never delete.** Removed pieces go to `ServerStorage.RemapArchive_<yyyymmdd>` with their full original path in an attribute `FromPath`.
2. **New things go in one place:** `Workspace.Remap.<Phase>` (e.g. `Workspace.Remap.R1_Terrace`). Undo = move that folder to the archive.
3. **Do not move or rename** (scripts depend on them, full list in doc 29 §Phase 0):
   `Workspace.Plots.*`, storage rooms, `TownT2.Transit.*` (until doc 32 says so), `TownT2.Phase3b.Plaza18.Platform` slices,
   `CanalTownBlockout.CanalsV2.*` (canals, `CurrentZone`, rails, all 8 bridges), vendors named in `Config/TownPoints`
   (plus Bibingka, PutoTsokolate, Pamasko), `Phase7.DistrictG.GFHouse`, `CanalTownWow.BayanPark.*`, `Park.Moat`,
   `BlenderBuildings.SariSari`, Travel spots in `Config/Travel`, the NE zones in `Config/Zones`.
4. **Real materials, no meshes** (Ace, 2026-12-11): new decor is Roblox Parts / WedgeParts / CornerWedges / cylinders with
   `Enum.Material`, plus Terrain for hills. No Blender imports, no MeshParts for the remap. Allowed materials:
   Cobblestone, Brick, Plaster, Sandstone, Limestone, Marble, Slate, Concrete, Pavement, Asphalt, Wood, WoodPlanks,
   ClayRoofTiles, RoofShingles, CeramicTiles, Fabric, Grass, LeafyGrass, Ground, Rock, Sand, Metal, Glass, Neon (lamps only).
   Check each in Studio before mass use; if one looks wrong in Roblox's lighting, swap it, don't texture it.
5. **One phase at a time.** Each phase ends with the test in §6 and a commit by Ace. No phase starts with the last one untested.
6. **MCP edits are listed and approved first** (CLAUDE.md 6.6). Claude builds through `execute_luau` in small chunks
   (under ~300 parts per call, `task.wait()` between chunks), every new part tagged `Remap` (CollectionService) and named.
7. **Part budget:** measure `#workspace:GetDescendants()` and BasePart count before and after each phase; write both in STATUS.
   Target: each phase adds no more than ~1,500 BaseParts net, and cleanup (R3) must remove more than it adds. Anchored,
   `CanCollide` off for pure decor, `CastShadow` off for small decor, `CanQuery`/`CanTouch` off where nothing needs them.
8. **NPC walking:** townsfolk routes (`Config/Townsfolk`, generated 2026-11-24) and `Shared/TownGraph` assume today's street
   level (about Y 8.5) and canal walks (about Y 4). Anything placed on a walked street must leave the route clear (6 studs head
   room, nothing at knee or chest height). Run `Server/Tests/TownGraphCheck` after every phase.

## 3. What exists (measured 2026-12-10/11)

| Thing | Where | Height (Roblox Y) |
|---|---|---|
| Island rim | everywhere outside the town block | 4 (edges 0-1) |
| Town block | about X -250..180, Z -265..265 | 8-10 (street 8.5) |
| Plaza drum | centre (-80, 0), radius about 75-80, slices `Plaza18.Platform` | top 18 |
| Museum | around (-80, 90) | 20-26 |
| West hillside | X -331..-295, Z -60..180 (`CanalTownBlockout.Elevation`) | 16-17 |
| East high ground | X 265..330, Z -140..60 | 17-19 |
| River | E edge (332,16) -> W to X 15 -> N along X~15 to Z -230 -> W along Z ~-150..-230 to (-269,-147); width 12-16 | water ~0, walks ~4 |
| West canal | X -272, Z -342..288; bridges 6/7/8 at Z 100, -39, -204 | |
| Branch / basin | X 254 Z 8..93 / X -28..8 Z -264..-238 | |
| Bridges 1-5 | (38,-20) (20,-59) (16,-171) (-137,-163) (-67,-204) | deck ~8 |
| Plots | 1 (17..145, 33..96) 2 (45..174, -106..-44) 3 (27..156, 155..217) 4 (-217..-155, -309..-180) 5 (-63..-1, -195..-66) 6 (-259..-130, -116..-54) | |

**Main feel problem:** the levels are flat plates with hard walls (rim 4 -> town 8.5 -> plaza 18): you meet a wall everywhere.

## 4. The design (what we are building)

- **Districts:** N fishing village (blue roofs, nets, stilt boardwalk), middle fiesta plaza (warm, banderitas), E city side
  (low-rise, signs, flat roofs, the overpass), W gardens (green, lanterns, terraced hills), S salvage yard (ochre, tarps, crates).
- **Plaza Terrace:** arcade wall all round, 6 grand stairs (angles from the plaza centre, 0 = east, counter-clockwise seen
  from above with N up: 20, 80, 150, 225, 280, 335 deg), 2 gentle ramps (0 and 180 deg), rim planters, cascades on 3 stairs.
- **Pedestrian promenade ring** around the plaza (stone, carts, lamps). No vehicles on it.
- **Avenues** (pedestrian, 11 wide): W to the west gate, E over bridge 1 to the overpass, N to the north pier, S to the museum and warehouse.
- **Plot commons** in front of every shop door: paved square, 2 benches, food cart, favor board, photo spot, one landmark
  (1 giant parol, 2 mural wall, 3 crate tower, 4 mini lighthouse, 5 banyan tree, 6 lantern arch) and a coloured path to the nearest plaza stair.
- **Grand Loop** jeepney road + 8 stops and the **east overpass** (details in doc 32).
- **Elevation pass** (so it never feels flat):
  - soften every level change: terraced steps / ramps / planter terraces where the rim meets the town block (4-5 studs) and at every avenue crossing;
  - **West Gardens hills:** two terraced Terrain hills about (X -215, Z 45) r 30 h +14 and (X -225, Z 118) r 24 h +10, stairs on the plaza side, a small watchtower on each (viewpoints);
  - **Museum plateau:** 3 wide terraces and a broad stair that meets the plaza's south stair (280 deg);
  - **North fishing village:** stepped boardwalk down to stilt piers at about Y 1-2;
  - **Canal quays:** the canal walks already sit about 4.5 below the street (Y ~4); add stairs down at every bridge and seating on the quays;
  - **East rise:** gentle terraces toward the overpass so the deck reads tall.
- **Seawall promenade + 7 piers** so the island edge is a place, not a slab cut.

## 5. Phases

Each phase: Claude posts the exact list of instances it will create/move, Ace says go, Claude builds, both test (§6).

| Phase | What | Folder | Depends on | Risk |
|---|---|---|---|---|
| **R0** Backup | `.rbxl` copy + Publish to Roblox, don't-touch list (doc 29) | none | none | none |
| **R1a** Test stair | 1 grand stair (280 deg, museum side) + 3 arcade bays, screenshot vs render | `Remap.R1_Terrace` | R0 | low |
| **R1b** Terrace | the other 5 stairs, 2 ramps, full arcade, rim planters, cascades | `Remap.R1_Terrace` | R1a approved | low (new parts only) |
| **R2** Elevation | town-edge terraces, museum plateau, 2 Terrain hills + watchtowers, canal quay stairs, north boardwalk, east rise | `Remap.R2_Elevation` | R1 | medium: Terrain + walk routes |
| **R3** Cleanup + districts | thin repeated houses/kiosks into the archive, pocket plazas in cleared spots, re-colour/re-material houses per district (no moving where townsfolk walk) | `Remap.R3_Districts` + archive | R2 | medium: routes, favor houses |
| **R4** Avenues + commons | 4 avenues, 6 plot commons + landmarks + coloured paths | `Remap.R4_Commons` | R3 | low |
| **R5** Grand Loop (ground) | roads, sheds, stop signs (code: doc 32 J1-J3) | `Remap.R5_Loop` | R4 | medium |
| **R6** Overpass | clear the east strip (doc 29 §scan), plain-block deck, phone test, then dress (code: doc 32 J4) | `Remap.R6_Overpass` | R5 | high |
| **R7** Edge + polish | seawall, piers, boats, night lighting pass, performance pass | `Remap.R7_Edge` | R6 | low |

### R1a in detail (the first build)
- Create `Workspace.Remap.R1_Terrace.Stair280` (Model). Base of stair at the plaza edge in direction 280 deg from (-80, 0).
- 10 steps, 17 wide, 2 deep, total rise from street Y 8.5 to plaza top Y 18 (0.95 per step). Material Sandstone / Limestone alternating.
- Two side cheek walls (Plaster, cream), 2 planters at the base (Grass top + bushes from Parts, LeafyGrass).
- Cascade strip down the middle: Glass or SmoothPlastic, light blue, `Transparency` 0.3, CanCollide off.
- 3 arcade bays either side: piers (Plaster), recessed dark arch (Slate), lintel (Limestone), awning (Fabric, tilted), lantern (Neon, small, PointLight range 10).
- Before building: raycast the footprint to confirm nothing is in the way; check it does not cover a townsfolk route corner.
- Test: walk up and down on PC and phone; NPC customers and townsfolk still path; screenshot from (-80, 9, 150)-ish street spot.

### R2 notes
- Terrain hills: `Terrain:FillCylinder` / `FillBall` with Grass, Rock walls; keep them away from canals (no water conflicts),
  away from Plot 6's box and from avenues. Re-check position against the real ground before filling (the concept used Blender coords).
- Every new slope has stairs or a ramp no steeper than about 30 deg so phones can walk it.

- **Built so far (2026-12-11):**
  - Lookout Hill (east, `Remap.R2_East`).
  - West Garden Hill at (-238, 18) (`Remap.R3_Districts`, after archiving 7 DistrictE buildings).
  - The concept's west hill spots were out of date: (-225,118) is the raised Depot terrace (Y 18) and (-215,45) was
    infill houses.
  - Canal quay stairs already existed at all 8 bridges.
  - The north "fishing village" is the lagoon (Z -361..-394) with 3 existing piers: landings, bangkas and fishing spots
    were added (`Remap.R2_North`).

### R3 notes
- Candidates for thinning: repeated HouseA-E clusters in the west (24 buildings in 4 cells around X -240..-180, Z -60..120).
- Before archiving a house, check it is not a `Config/Favors.Houses` delivery address (then move the address with it, doc 33 Q1).

## 6. Test checklist (every phase)

1. Play solo: walk the new area, climb every stair/ramp, check no invisible walls, no falling through.
2. Test tab > Clients and Servers, 2 players: both see the same thing; customers still reach both shops.
3. Device Emulator (a phone): walk the area, check FPS feels the same as before.
4. Output: no new errors or warnings. Run `Tests/TownGraphCheck` and `Tests/PlotCheck`.
5. Part count before/after written in STATUS.
6. Screenshot from the same camera spots as the concept renders and compare.
7. Ace commits (Ace makes the commits; Claude only recommends when).

## 7. Open decisions

- Plaza promenade ring replaces any vehicle use near the plaza: confirm no tricycle route crosses it (`TrikeRoutes`, doc 32 J0).
- Night lighting style for the new lanterns (warm 2700K-ish, how many PointLights are affordable on phones).
- Whether the museum plateau changes the Museum Travel spot (`Config/Travel` Museum at (-80, 26, 90)): if it moves, update the config in the same phase.
