# 22: Theme Interiors (plan, paused 2026-12-08)

Owner: Ace. Status: **Beach House pilot built; the rest paused** while we work on NPC life.

## Decisions
- Beach House is the pilot, then the other **pass** themes; the 9 skin-set themes come after.
- Interiors are **free with the theme** (shown by the owner's wall look).
- Interiors grow with upgrades.

| Area | Shows when | What goes there |
|---|---|---|
| Main shop | Always | Wall trim, wall lamps, runner, corner props |
| Back Room | Owned | Workshop mood: wall piece, crates, ceiling lamps |
| Showroom (upstairs) | Owned | Centrepiece (chandelier), banners, runner |
| Upper Back Room | Owned | Lounge corner |

## Rules for every piece
- Touches a floor, wall or real ceiling. **The stock shop has no ceiling** (double height until the Showroom).
- Never covers shelves, pedestals (they move when rooms are bought), windows or customer paths.
- No collision, few parts and lights (phones).

## Where things are (plot-local, from the Floor centre)
- Ground floor y 0.7; upstairs floor 18.5; walls x ±27; Back Room z 29..60; Back Room ceiling y 17.4.
- Upper Back Room: pedestals at z 32 and z 54 (x -20..12), shelves z 34..46. Free: right side (x 16..26, z 47..60) and the corners.

## How it works
- Art: `Plot<n>.ThemeInterior.Decor_<Season>`, Models with `ShowWithWall = <wall paint>` and, for a room, `NeedsRoom = BackRoom / Showroom / UpperBackRoom`.
- `SeasonService` shows it (same as the shop front).
- Builder to copy: `tools/studio/BuildBeachInterior.luau`. The live Beach art was also hand-moved after the build (wall lanterns: `BuildShopPolish.luau`; hammock, lounge, net valance), so check the script against Studio before re-running it.

## Theme ideas (next ones)
| Theme | Ideas |
|---|---|
| Cozy Cabin (next) | Log beams, antler chandelier, fireplace wall, plaid rug, armchair lounge |
| Spooky Parlor | Candle chandelier, portraits, potion shelf, coffin bookcase |
| Parol Pasko / Noche Buena | Parol lanterns, belen corner, tree in the showroom |
| Retro Arcade | Neon wall signs, arcade cabinets, pixel rug |
| Banig Weave | Woven wall mats, capiz lanterns, bamboo lounge |
| Winter Lodge | Snowflake garlands, fireplace, knit rug |

## Still open
- Beach: Showroom and Upper Back Room not viewed by Claude; Paint Bar TRY preview does not show interiors.
- Nicer default pedestal and shelf models (they move and take skins, so trim can't just be stuck on).
- Test on a phone and with 2 players.
