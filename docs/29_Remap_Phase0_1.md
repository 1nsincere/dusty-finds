# 29. Remap Phase 0 + 1 report (2026-12-11, read-only)

Nothing in the place or `src/` was changed. Compass: N = -Z, S = +Z, E = +X, W = -X. Sources: `ServerStorage.MapScanReport` (205 buildings), live Studio reads, grep of `src/`.

## Phase 0: what must not break

**Script-side map dependencies (grep of `src/`, 59 files touch the map)**

| Dependency | Where | Rule while remapping |
|---|---|---|
| Jeepney route: `TownT2.Transit.Waypoints` (98 parts, `StopSeconds` attribute), `Jeepneys` | `JeepneyService` | Build a NEW waypoint folder next to it, switch when tested. |
| Trike routes: `TrikeRoutes`, `Tricycles`, `TODA` | `TricycleService`, `TrafficRules` | Pillars/blocks must not sit on them. |
| Townsfolk walk routes (8-stud grid at street level, generated 2026-11-24) | `Config/Townsfolk`, `Tests/TownGraphCheck` | Moving buildings can block a leg. Re-run `TownGraphCheck` after every cleanup. |
| Vendors matched by NAME + `TownPoints` coordinates (Taho, Barbecue, Stall*, SariSari, Panaderia, SulitMart, KainanNiBida, 2 park benches) | `Config/TownPoints`, `CustomerNpcService` | Do not move or rename. Keep Bibingka, PutoTsokolate, Pamasko too. |
| Travel destinations: Plaza (-80,17.6,-22), Warehouse (-65,4,219), Museum (-80,26,90), Jeepney Terminal (15,0.75,-334), Depot (-196,18.8,121) | `Config/Travel` | Don't move these spots, or edit the config in the same step. |
| Zones in the NE corner (X 212..330, Z -399..-284) | `Config/Zones` | Leave that corner alone. |
| `Phase7.DistrictG.GFHouse` | `GFHouseService` | Do not move. |
| `CanalTownWow.BayanPark` (benches, chismis board), `Park.Moat`, `BlenderBuildings.SariSari` | `ParkLifeController`, `ChismisBoardController` | Do not move. |
| `TownT2.StreetLights`, `NightFill` | `DayNight`, `LightingController` | Moving is fine, but keep the names. |
| Plots, storage rooms | `PlotService`, `Tests/PlotCheck` | Untouched. |
| Favor delivery houses (`Config/Favors.Houses`) | `FavorService` | Check each marker still exists after cleanup. |

**Existing regression tests to run after each phase:** `Tests/TownGraphCheck`, `Tests/PlotCheck`.

**Backup:** git is clean (last commit `f3985fe`). Studio side: Ace should do File > Publish to Roblox (or note the Team Create version history) BEFORE Phase 2. I did not publish.

## Phase 1: what the scan says about "plain" and "awkward"

Building counts per 60x60 stud cell (205 buildings; plots, stalls, carts included):

```
 Z\X   -360 -300 -240 -180 -120  -60    0   60  120  180  240  300
 -420     .    2    1    1    .    .    1    2    2    1    .    .
 -360     .    .    .    1    2    1    1    .    2    .    1    .
 -300     .    3    6    2    .    1    2    1    1    1    .    .
 -240     .    3    4    2    1    .    2    1    5    1    .    .
 -180     .    3    2    .    .    1    1    2    1    .    1    .
 -120     4    1    1    .    .    .    .    1    2    .    2    .
  -60     5    2   11    3    3    1    .    1    1    .    2    .
    0     4    3    8    2    1    4    .    .    .    .    .    .
   60     7    1    5    2    2    .    1    2    2    1    2    .
  120     4    .    1    .    1    .    3    .    3    1    2    .
  180     .    2    2    1    .    .    2    2    1    1    1    .
  240     .    2    .    7    1    3    2    3    4    1    2    .
```

Findings:
1. **West is crowded, east and middle are thin.** 24 buildings sit in four cells around X -240..-180, Z -60..120. The whole band X -60..240, Z -120..0 has about 8. This matches "positions feel awkward".
2. **Facing is uneven:** 65 face W, 49 S, 46 N, 39 E. Many buildings face away from the centre, so walking through town you see backs and side walls.
3. **Almost everything is axis-aligned.** Only 10 buildings are rotated off-grid, all of them carts, kiosks and stalls. So the layout feels like a grid with no organic curves. That is probably a big part of "plain".
4. **Only 4 real overlaps** (HouseE twin at X 241, Z 61; Warehouse with SkinStall and ShelfStall at X -50, Z 256). The layout is not messy, it is sparse and repetitive.
5. **Three dead corridors:** Museum to Plot 3 (Z 95..160), Museum to Plot 1 (Z 40..90), Plot 6 to Plot 4 boardwalk (X -240..-140, Z -170..-120). Doc 20 only listed two.
6. **The jeepney line is on the north edge** (Z -344..-360), far from where players are.
7. **Levels:** road/ground in the east is about Y 4, the plaza and vendors are Y 18, SariSari Y 8.7, jeepney terminal Y 0.75. Part of "plain" may be that the town is mostly terraced flat slabs.

## Not done

- Screenshots: the first two `screen_capture` calls came back black (area not streamed in yet); later ones worked. Taken: overview and two street-level plaza views.
- **Plaza measured:** `TownT2.Phase3b.Plaza18.Platform` is about 150 thin slices forming a round drum, top Y 18, centre about (-80, 0), X -153..-7, Z about +-80. Street level beside it is Y 8.5, so the blank sandstone wall is about 9.5 studs tall all the way round (about 470 studs). Do not edit the slices; dress it from outside with new parts.
- Ground height every 40 studs on the east strip, pillar spots, ramp fit: second scan, only when we pick the deck line (Phase 7).
- No layout is drawn yet. That needs Ace's choices (see the questions at the end of the chat reply).
