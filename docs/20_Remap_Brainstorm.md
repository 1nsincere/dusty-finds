# 20. Remap Brainstorm (saved 2026-12-10)

**Status: ideas only.** Nothing has been built or changed in the map. Staff hiring has its own plan in `17_Staff_Plan.md`.
Compass used here: N = -Z, S = +Z, E = +X, W = -X.

## 1. History of the idea

| Idea | Summary | Verdict |
|---|---|---|
| Gilded Delta (full remap) | S-curve river, three districts (Delivery Docks, Craft Canyon, Gilded Lagoon), River Purity meter | 6/10 as written: great theme, little effect on the core loop, a lot of script rewiring |
| Remap around the current map | Docks south, town middle, lagoon north; bring a river past the shops | Fallback option; room for the river not checked |
| Overpass Loop (current favourite) | East overpass, longer jeepney loop with waiting sheds, cleanup | 8/10 on paper with the changes in section 3 |

## 2. Overpass Loop v3 (current plan)

**Overpass (east)**
- Above the existing east road, around X 186-208, running about Z -130 to Z 230.
- Deck about 18 studs up and 18 wide: one jeepney lane plus a walkway with railing. One-way.
- Ramps about 90 studs long. Stairs near Plots 1-3.
- Pillars clear of driving and tricycle lanes. Stalls, benches and lamps underneath.
- One viewing deck midway facing the museum and clock tower, with a photo spot.
- Backup if it doesn't fit: a viewing tower in the northeast, or extend the clock tower plaza.

**West:** no new hill. At most a small watchtower on the existing hillside.

**Jeepney loop and sheds**
- Stops: lagoon pier, plaza/park, museum/clock tower, depot/warehouse, beside Plot 3, overpass deck, boardwalk. 8-9 stops at most.
- Each shed: small roof, bench, stop-name sign, one lamp. Stops last 3-5 seconds.
- Customers (and later staff) arrive by jeepney.
- Reduce waiting with more jeepneys.

**District looks**
- North: fishing village (nets, boats, blue accents)
- Middle: fiesta plaza (banderitas, food carts, warm lights)
- South: salvage and delivery yard (crates, tarps, scrap)
- East: city side (overpass, mural pillars, signs)
- West: gardens and lanterns

**Cleanup**
- Thin out repeated houses and kiosks in crowded clusters.
- Keep the vendor kiosks Bibingka, PutoTsokolate and Pamasko (vendors are matched by name).
- Turn cleared spots into pocket plazas: tree, bench, cart.
- Move removed pieces to storage, never delete.

**Empty areas (reported by the map scan, not re-checked)**
- Museum to Plot 3: shed, 2 food carts, string lights.
- Plot 6 to Plot 4 boardwalk: shed, fishing spot, lanterns.

**Stays untouched:** six plots and storage rooms, museum, named stores, folder and part names that scripts use.

**Build order:** cleanup → flat longer route and sheds → plain-block overpass → phone test → decoration → staff.

## 3. Measured in Studio (2026-12-10, read-only, part bounding boxes)

| Plot | X | Z |
|---|---|---|
| 1 | 17..145 | 33..96 |
| 2 | 45..174 | -106..-44 |
| 3 | 27..156 | 155..217 |
| 4 | -217..-155 | -309..-180 |
| 5 | -63..-1 | -195..-66 |
| 6 | -259..-130 | -116..-54 |

- East is **not empty**: `TownT2.Phase7.DistrictG` (about 1,900 parts, X 166..305), `TownT2.Transit.Roads` (X 186..245), `TrikeRoutes` (X 191..241), street lights (X 188..208, top Y 20), canals.
- West is **not empty**: DistrictH, BlenderHouses, `CanalTownBlockout.Elevation.Hillside`, stairs, boats, palms, street lights between about X -250 and -330.
- Street lights are taller than an 18-stud deck: move them or raise the deck.

## 4. Code notes

- `JeepneyService` keeps each jeepney at its starting height, so ramps need a code change (and tilting on slopes).
- The route comes from `Workspace.TownT2.Transit.Waypoints`; multiple stops are already supported (`StopSeconds`).
- Top speed is 14 studs per second. A map-wide ring is likely about a 3 minute lap (estimate).
- No staff hiring system was found in `src/`.

## 5. Parked idea: river finds (core loop)

Restore → river gets cleaner → better things wash up → restore those. Free bonus finds at each shop's pier; shipments stay the main source. Stages: Murky, Clearing, Clear, Golden. No Robux odds. Needs config, remotes and probably saved data, so plan it first.
Note: terrain water has one colour for the whole map, so per-area water colour needs part or mesh water.

## 6. Open questions

- Does the overpass fit above the east road? (waiting on Roblox AI, section 7)
- What can players do at the viewing deck and sheds?
- Does this fit the MVP scope?

## 7. Prompt for Roblox AI

```text
Please analyze my map in this place. READ ONLY: don't move, delete, create or edit anything.

GOAL
I want to know if an elevated one-lane overpass can be built above the existing east road,
roughly X 186-208, running north-south from about Z -130 to Z 230.
Planned deck: about 18 studs wide and 18 studs up, with ramps about 90 studs long at each end.

EARLIER MEASUREMENTS TO DOUBLE-CHECK
- Plot2 reaches X 174. Plot1 reaches X 145. Plot3 reaches X 156.
- TownT2.Phase7.DistrictG sits around X 166-305.
- TownT2.Transit has Roads and TrikeRoutes around X 186-245.
- Street lights around X 188-208 reach about Y 20.

PLEASE REPORT
1. The road's real left and right edges and ground height, every 40 studs along Z.
2. Every tricycle and jeepney waypoint in that area, with coordinates.
3. Where pillars could stand (every 30-40 studs) without hitting roads' driving lanes,
   routes, canals, bridges, plots or doors.
4. Everything the deck or ramps would collide with, with full path names and bounding boxes.
5. The tallest jeepney's height, to check clearance under the deck.
6. Whether the ramps fit at both ends, with start and end coordinates.
7. A final verdict: fits, fits with changes (list them), or doesn't fit.

RULES
- Use real bounding boxes of parts, not just model pivot positions.
- Say which numbers you measured and which you estimated.
- If you can't check something, say so instead of guessing.
```
