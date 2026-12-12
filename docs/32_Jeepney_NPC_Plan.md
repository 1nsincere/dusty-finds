# 32. JEEPNEY + NPC PLAN (README): the Grand Loop, the overpass and a living town

**Status (2026-12-11): plan only, nothing built.** Owner: Dev 1 (Ace) for vehicles, Dev 3 (Sean) for townsfolk/visitors.
Goes with `31_Remap_Master_Plan.md` (map phases R5, R6) and `33_Side_Quests_Plan.md` (far deliveries use the jeep).
Compass: **N = -Z, S = +Z, E = +X, W = -X.**

---

## 1. Goal

The jeepney is the way around town, not a prop on the edge of the map. Two to three jeeps run one big loop past every shop,
stop at 8 named stops, climb the east overpass, and carry ambient passengers. Townsfolk walk the new streets, wait at stops
and sit on the new benches.

**Done when:** from any shop door a player reaches a jeep stop in about 20 s of walking or less, rides the whole loop without
falling out or clipping through anything, sees the stop name on arrival, and 2 players on a server can ride the same jeep.

## 2. What exists today (read from the code, 2026-12-11)

| Piece | File / instance | Facts that matter |
|---|---|---|
| Jeepney driver | `src/Server/Services/JeepneyService.luau` | Server, anchored, moves with `PivotTo` every Heartbeat. Max 14 studs/s, curves 6, accel 6. Keeps a gap of 34 to the jeep ahead. Stops for players in front. "Sakay" prompt seats a player; jumping gets them off on the kerb side. No remotes. |
| **Height** | same file, `place()` | Uses `jeep.y` = the start height of the model. **The jeep never goes up or down.** The overpass needs a code change (J4). |
| Shared rules | `src/Server/Lib/TrafficRules.luau` | Closed loop from parts sorted by **name**. Attribute `StopSeconds` (number) = a stop, `StopName` (string) = its name (already read, not shown anywhere yet). `GiveWay` = give-way line. `heading()` is flat (Y = 0). Player and vehicle checks ignore anything more than 5-8 studs above/below. |
| Path | `Workspace.TownT2.Transit.Waypoints` | 98 parts `JeepPath_001..098`, all along the far north edge (Z -344..-360). One stop: `JeepPath_021`, 8 s. |
| Jeeps | `Workspace.TownT2.Transit.Jeepneys.JeepneyN` | 2 jeeps, PrimaryPart `Root` (Horn sound), `Seats` folder, `BoardingPoint.SakayPrompt`, attribute `Jeepney` = order. |
| Tricycles | `src/Server/Services/TricycleService.luau` + `Transit.TrikeRoutes` | Same TrafficRules; share road near the roundabout. |
| Townsfolk | `src/Client/Controllers/TownsfolkController` + `Shared/Config/Townsfolk.luau` + `Shared/TownGraph` | Client only, decoration. Routes generated 2026-11-24 for street Y 8.5, plaza Y 18, canal walks Y 4. 30 walkers on PC, 8 on phones. |
| Customers | `src/Server/Services/CustomerNpcService.luau` | Walk `StreetEntry -> Approach -> Door` per plot; Pathfinding with costs. |
| Other NPCs | `DoorVisitorService`, `BayanihanService`, `NpcOutfitService`, `Config/Cast` | Carolers, server goal, outfits. Not touched by this plan except where noted. |
| Travel | `Config/Travel` "Jeepney Terminal" (15, 0.75, -334) | The HUD travel spot. Moves only if the terminal moves (J3). |

## 3. The design

**Grand Loop** (concept: about 2,150 studs, about 185 s per lap with 8 stops):
- North leg along Z -345 (today's road, kept), west leg along X -305 (outside the west canal walk), south leg along Z 226,
  east leg along X 197 **on the overpass** between about Z 130 and Z -140.
- Direction: clockwise seen from above (N up). Pick one and never mix; jeeps keep left/right per TrafficRules lanes.
- **8 stops** (attribute `StopSeconds` = 8, `StopName`):

| # | StopName | About where (X, Z) | Serves |
|---|---|---|---|
| 1 | "Terminal" | (15, -345) | today's terminal, north pier |
| 2 | "Palengke" | (-150, -345) | Plot 4, Sulit Mart, Kainan |
| 3 | "Hardin" | (-305, -40) | west gardens, Plot 6, hill |
| 4 | "Kanal" | (-305, 150) | west canal, Depot |
| 5 | "Bodega" | (-60, 226) | Warehouse, Plot 3 west |
| 6 | "Tindahan" | (90, 226) | Plot 3 |
| 7 | "Tulay" (deck) | (197, 60) | overpass viewing deck, Plot 1 |
| 8 | "Lungsod" (deck) | (197, -80) | city side, Plot 2 |

Positions are concept estimates. Every stop is re-measured on the real ground before its waypoint is placed.

**Stop decor** (real materials, no meshes): shed (Wood posts, Metal or ClayRoofTiles roof, Concrete pad), bench, sign board
with the name (SurfaceGui TextLabel, not an image), a timetable board, 1 lamp (Neon + PointLight), a kerb.

**Passengers:** 2-4 ambient riders per jeep (client side, like townsfolk), sitting on free seats, never on all seats
(at least 4 seats stay free for players). At a stop, 0-2 get off and walk a short spur; 0-2 waiting townsfolk get on.

## 4. Phases

Each phase: plan list -> Ace "go" -> build -> test (§6) -> Ace commits. **Do not start the next phase with the last untested.**

### J0: Read-only checks (no changes)
1. Raycast the ground every 20 studs along the planned loop; list obstacles (houses, lamps, canal rails, NightFill, DistrictG).
2. List every TrikeRoute point within 15 studs of the loop (crossings need `GiveWay`).
3. Measure the south gap between Plot 3 (ends Z 217) and the Warehouse (starts about Z 225): the road needs about 12, the gap is about 10. Decide: road at Z 226-238 outside the warehouse line, or squeeze to 10 with no pavement.
4. Measure pillar spots and ground heights under the overpass (X 186-208, Z -140..130).
5. Count the current jeep riders/frame cost in a 2-player test (baseline for J6).
Output: a table in this doc (§7 findings). **Gate:** Ace reads it.

### J1: Code: stop names + height from the path (one file each, no remotes)
- `TrafficRules.sample` already returns a Vector3: check it interpolates Y (it is built from `w.Position`).
- `JeepneyService.place()`: use the sampled Y plus a per-jeep offset (`jeep.yOffset = model Root Y - first waypoint Y` at start)
  instead of the fixed `jeep.y`, and tilt the jeep along the slope: `CFrame.lookAt(p, p + dir3d)` where `dir3d` is the 3D
  direction between the samples at s-LOOK and s+LOOK. Keep a flat fallback if the slope is under 1 deg (no jitter).
- `dropOff()`: use the jeep's current Y, not `jeep.y`.
- `TrafficRules.playerBlocking` / `vehicleBlocking`: keep the Y window, it already ignores the street under the deck.
- On arrival: fire nothing new. Show `StopName` with a BillboardGui on the stop sign (Studio side), not a remote.
- Test with today's flat path: nothing should change (Y offset = 0).

### J2: Build the Grand Loop road + waypoints (Studio, MCP, new folder)
- Build road surfaces (Asphalt, Concrete kerbs) in `Workspace.Remap.R5_Loop.Road`.
- New waypoint folder `Workspace.TownT2.Transit.WaypointsLoop` (parts `LoopPath_001..`, every 8-12 studs on straights,
  every 4 in curves, Transparency 1, CanCollide/CanQuery/CanTouch off). **Do not edit `Waypoints` yet.**
- Add `StopSeconds`/`StopName` on the 8 stop parts, `GiveWay` where TrikeRoutes cross.

### J3: Switch over (one line of config, easy undo)
- `JeepneyService.Start`: read the folder name from an attribute on `Transit` (`JeepPathFolder`, default `"Waypoints"`), so the
  switch and the undo are a Studio attribute change, no code edit. Set it to `WaypointsLoop`.
- Add a 3rd jeep (copy of Jeepney2, attribute `Jeepney` = 3) only if J0's baseline shows room.
- If the terminal moves: update `Config/Travel` "Jeepney Terminal" in the same phase.
- Test: 3 full laps, both jeeps, rider on/off at every stop, 2 players riding together.

### J4: Overpass (needs R6 cleared first)
- Plain block deck first (Concrete), ramps max about 12 deg, side walls 3.5 high (riders can't fall), then dress.
- Deck waypoints at deck height; ramp waypoints every 4 studs so the tilt is smooth.
- Walkways each side of the deck for players; deck stops 7 and 8 with stairs down to the street.
- Phone test: no camera clipping inside the jeep on ramps.

### J5: Stop decor (real materials)
- 8 sheds + signs + benches + lamps in `Remap.R5_Loop.Stops`. Bench seats become townsfolk `Spurs` targets (J6).

### J6: Ambient passengers + waiting townsfolk (client only, no remotes)
- New client controller `JeepRidersController` (Dev 3 owner) or an addition to `TownsfolkController` (prefer adding to it:
  one system, one owner). Reads jeep models from `Transit.Jeepneys`, puts 2-4 R15 looks from `Assets.Townsfolk` on free seats
  **visually only** (welded clones, not seated Humanoids, so they never block `seat.Occupant`).
- Settings "Reduce effects" / phones: 0-1 riders per jeep.
- Townsfolk: add spurs to each stop bench; walkers pause there 3-6 s while a jeep is stopped.
- Config: `Townsfolk.JeepRiders = { PerJeep = {2, 4}, Reduced = 1 }`.

### J7: Townsfolk route re-scan (after R2-R4)
- Re-run the walkability scan (same rules as 2026-11-24) over the new streets, terraces and hills, regenerate `Routes`,
  then `Tests/TownGraphCheck`. Customers: check every plot's `StreetEntry` still sits on open ground.

## 5. Not doing (unless Ace changes it)
- Players driving jeeps, fares, Robux ride passes beyond what exists, jeeps crashing or physics vehicles.
- NPC customers arriving by jeep (nice, but it couples CustomerNpcService to the jeep timer; park it).
- Ridable boats (doc 23 "Not doing").

## 6. Test checklist (every phase)
1. Play: ride a full lap, get on and off at every stop, stand in front of a jeep (it must stop).
2. 2 players: both ride, one gets off, the other stays seated; both see the jeep in the same place.
3. Phone emulator: ride the overpass, no jitter, frame rate the same as before.
4. Output: `[JeepneyService] Start: N jeepneys on a X-stud loop, Y waypoints, 8 stop(s)`, no warnings.
5. Tricycles still loop and give way at crossings.

## 7. Findings (J0 scan written 2026-12-11, see the end of this file)
| Check | Result | Date |
|---|---|---|
| Ground along loop | | |
| TrikeRoute crossings | | |
| South gap Plot 3 / Warehouse | about 10 studs (needs 12) | 2026-12-10 |
| Overpass pillar spots | | |
| Baseline frame cost | | |

### J0 scan, 2026-12-11 (Claude, read-only, Studio Edit mode)
- **Jeepney size: 9.9 wide x 22.9 long x 10.6 high** (bounding box). Lane centres must be 11+ apart (the north road uses 11: Z -343 / -354).
- **West leg X -305:** 14 of 29 samples blocked (houses, Hillside stairs, palms, seats) and the ground jumps 4 to 34 (hills). Not drivable without new causeways.
- **South leg Z 238:** 11 of 26 blocked (InfillHouses, cafe, park, HouseC); ground 4 to 45. Same: needs new causeways.
- **East leg X 197 (Main road):** clear, ground 4.1 the whole way from Z -284 to Z 292. But the road is **16 wide** (X 190-206, sidewalks 4 each side,
  Opening posts at X 188 / 208 and ramp balustrades at X 188 / 208). Two jeepney lanes (22 needed) do not fit; a one-way jeep (one 9.9 body) does.
- Trikes use X 195 southbound / X 201 northbound on Main (P1Bridge X 241 is only 6 wide, so jeeps can never use it).
- Waypoint heights: jeep waypoint Y = ground + 0.8 (north road: ground 0.7, waypoint 1.5); trike waypoint Y = ground.
- **So a real Grand Loop needs the new causeways (west + south) or a one-way design.** Options for Ace: (A) one-way loop down Main and back on new
  causeways; (B) keep the north loop and add a one-way spur down Main with a turning bay at the south end (jeeps never pass each other on Main);
  (C) scale the jeep to 75% (not recommended: headroom was tuned with a tall avatar).

### Built, 2026-12-12 (option B, Ace OK)
- `Transit.WaypointsLoop` (235 `LoopPath_###`, 1899 studs), switched on with the `Transit` attribute `JeepPathFolder = "WaypointsLoop"` (J3). Clear it to go back to `Waypoints`.
- The jeeps leave the north loop at the roundabout, go south on X 193.5, U-turn around the Timog paving (205,136, r 8.5), come back north on X 202.5 and rejoin the north road.
  - The two jeeps do pass each other on Main: lanes are 9 apart and a jeep is 8.93 wide after the 0.9 squeeze.
- Stops: bay, Lungsod, Timog, Tulay (8 s each). Signs are in `Transit.JeepStops`.
- Trikes are unchanged and share Main (they use X 195 / 201). Both run on anchored PivotTo, so an overlap with a trike would only look wrong; nothing would get stuck.
- J4 built 2026-12-12 as a short overpass on Main ("Tulay Skyway", `Remap.R6_Overpass`): ramps Z -125..-89 and 52..88, deck top 11.05.
  The jeeps and the West trikes ride over it. The stops stay on the ground: Tulay is at Z 104.6, the trike "West" stop at Z 106.
- J5 partly built: sheds at Tulay and Timog. Lungsod has a sign only, because its sidewalk is 2 studs wide.
- **Later on 2026-12-12 (Ace's remap asks), this replaces the bullets above about the U-turn, the stops and J4:**
  - **The route now:** bay → Main north over the big R6 skyway (crest Y 62 over the canal, Z -158..186) → the seawall road →
    over the warehouse on the R8 "Bodega Skyway" (crest Y 50) → south down the west edge → east in front of the Depot → round
    the 8-stud turning circle at (-131, 193) → back the same way.
  - The old Timog cross-street U-turn and the Main north-end U-turn are both gone.
  - **Stops:** bay, Lungsod (Z -188), Tulay (Z -203, shed at -197), Timog (north end of Main, Z 246, shed and sign moved),
    and **Depot** (X -172, Z 197.5; shed and sign `Stop_Depot`). The Bodega stop became the Depot stop.
  - **Trikes (West route):** they follow the same seawall / depot loop. Their West stop is at Z -228, and they no longer use
    the east X241 path.
  - **Riders getting off:** `Server/Lib/SafeDrop` puts them on open ground at road level, never inside the Depot terrace or
    off a skyway edge.
  - **Points:** jeeps 440+, trikes 418+, renumbered. Every older set of points is archived in `RemapArchive_20261211`.
- J6 built 2026-12-12 in VehicleDressController (the existing vehicle-visuals owner, not TownsfolkController). Rider counts are constants there, not `Townsfolk.JeepRiders`, because the Townsfolk config is off limits. Riders by tier: jeep 3/3/2/1/0 (Ultra..UltraLow), Ape 1 on the rear bench (0 on Low). They hide while a player sits in their seat. Waiting townsfolk at stops are not built.
