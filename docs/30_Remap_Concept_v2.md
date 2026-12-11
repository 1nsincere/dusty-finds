# 30. Remap concept v2: "mini open world" (2026-12-11, NOT built, nothing changed in Studio)

Renders: `assets/previews/remap_*.png` (git-ignored). Rebuild with `tools/blender/remap_concept.py` (see its header). Compass: N = -Z.
Source of numbers: Studio scan 2026-12-10/11 (plots, plaza drum, canal centre line, bridges, vendors). Everything else is a proposal.

## 1. Real water network (measured, stays untouched)
- River: east edge (X 332, Z 16) west to X 15, north along X about 15 (Z -14 to -230), then west along Z -230 to -147 until X -269 (about 24 control points).
- West canal: N-S at X -272 (posts X -279..-265, Z -342..288), bridges 6/7/8 at Z 100, -39, -204.
- Branch: N-S at X 254, Z 8..93. Basin: X -28..8, Z -264..-238.
- Bridges 1-5: (38,-20), (20,-59), (16,-171), (-137,-163), (-67,-204). Canal width about 12-16.
- Rule: canals, rails, bridges and `CurrentZone` parts are not moved or deleted. New things go around them.

## 2. Design rules (why it should feel like a small open world)
1. **Hub and loop.** The plaza (raised 9.5) is the hub. A perimeter **Grand Loop** jeepney road (2,146 studs, about 185 s a lap with 8 stops at 14 studs/s) is the second layer. Four pedestrian **avenues** tie them together.
2. **Nobody is far from anything.** Every plot gets a coloured path to the nearest plaza stair and a **commons** (paved square, bench, food cart, favor board, photo spot, one signature landmark).
3. **Always a landmark in sight:** plaza dome, museum dome, overpass viewing deck, lighthouse island, and per-plot landmarks (parol, mural wall, crate tower, mini lighthouse, banyan, lantern arch).
4. **No blank wall longer than about 30 studs** along a public path: arcade, windows, awnings or planters.
5. **Districts you can read from far away:** north fishing village (blue roofs, nets), middle fiesta plaza (warm), east city (low-rise, signs, flat roofs), west gardens (green, lanterns), south salvage yard (ochre, tarps, crates).
6. **Height variety:** street 0, bridges +3, plaza +9.5, overpass +18.
7. **The edge is a place:** seawall walk and 7 piers with boats, so the island is not a slab.
8. **Houses face the nearest canal (within 70 studs) or the plaza**, never a random direction.
9. Respects `docs/23` "Not doing": no ridable boats, no lamp lighting, no countdown timers, no losing items.

## 3. Numbers from the model (estimates: straight line x1.25, 16 studs/s)
| Plot | to plaza | to jeep stop | interaction points within 60 studs |
|---|---|---|---|
| 1 | 7 s | 9 s | 3 |
| 2 | 8 s | 7 s | 3 |
| 3 | 14 s | 2 s | 5 |
| 4 | 12 s | 11 s | 4 |
| 5 | 3 s | 18 s | 9 |
| 6 | 2 s | 9 s | 3 |

82 points total: 25 vendors, 17 photo spots, 13 favor boards, 13 fishing spots, 8 jeep stops, 6 benches. Worst plot-to-plaza walk is 14 s. First version had Plots 1, 2, 6 with only 1 point nearby: fixed by the commons.
Weak spot left: Plot 5 is 18 s from a jeep stop (add a stop on the north avenue, or accept it because the plaza is 3 s away).

## 4. Things that are NEW GAMEPLAY, not just art (need your decision before building)
- **Fishing spots** (13): no system exists. Could just be decor + sit animation for v1.
- **Photo spots** (17): cosmetic only; no system exists.
- **Favor boards** (13): reuse `FavorService`; needs new house/board markers in `Config/Favors`.
- **Jeepney Grand Loop**: new waypoint folder, 8 stops with `StopSeconds`, ramps need `JeepneyService` to follow height.
- **Customers/staff arriving by jeepney**: `CustomerNpcService` change.

## 5. Risks and things to verify with a scan before building
- South leg of the loop needs a road between Plot 3 (ends Z 217) and the Warehouse (starts about Z 225): only about 10 studs. Move the warehouse south a few studs or narrow the road.
- Plot 6's measured box reaches X -259 and the west canal is at X -272, so the west road sits at X -305, past the canal.
- Overpass: 494 `DistrictG` parts and 56 street-light parts are inside the corridor (see doc 29). Needs clearing first.
- Townsfolk and tricycle routes were generated for the old layout: re-run `Tests/TownGraphCheck` after every phase.
- Part count: the concept has about 1,500 objects; the real build must stay under the perf plan limits (`docs/18_Performance_Handoff.md`).

## 6. Build order (unchanged idea, now with the canal rule)
0 backup and don't-touch list (done, doc 29) > 1 plaza Terrace (one staircase first) > 2 cleanup + houses facing canals > 3 Grand Loop + sheds > 4 commons + landmarks + paths > 5 NPC jeepney arrivals > 6 favors/photo/fishing spots > 7 overpass > 8 seawall/piers/polish.
