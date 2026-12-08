# 22: Theme Interiors (plan, paused 2026-12-08)

Owner: Ace. Status: **Beach House built; all 7 pass themes built by 2026-12-08** (Beach, Cabin, Pasko, Spooky, Arcade, Banig, Winter; most need a look in Play). Skin-set themes next if wanted.
The Upper Back Room is an OPEN roof deck (no ceiling): nothing may hang there; lamps stand on posts.
Parol Pasko: `tools/studio/BuildPaskoInterior.luau`, 94 parts x 2 looks (Pasko cream + Noche green), SEASON only (Dec 1 - Jan 6).

**Front corners (measured 2026-12-08):** near the front the walls step in to x ±22.4 (corner pillars), Shelf1 starts at z -22.4, the
delivery keep-clear starts at x -14. Free box front-left: x -22.2..-14.2, z -26.4..-22.6. Front-right is the counter + queue keep-clear:
nothing goes there. Beach's surfboards and palm were inside the pillars / counter zone: moved 2026-12-08 to x -20.8 / -18.3 and palm (-15.8, -24.4), in Studio and in the builder.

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
| Cozy Cabin (BUILT, tools/studio/BuildCabinInterior.luau, 53 parts: log beams, iron lanterns, plaid rug, firewood + pine; back room antlers, crates, barrels; showroom antler-candle chandelier, plaid banners, rug; upper back room stone fireplace, 2 plaid armchairs, pines) | Log beams, antler chandelier, fireplace wall, plaid rug, armchair lounge |
| Spooky Parlor | BUILT 2026-12-08 (`BuildSpookyInterior.luau`, 86 parts/plot, all year with WallSpooky): bunting, 6 cute portraits at y 11.6..14, 2 candle chandeliers, floating candles + bats, rug, pumpkin + cauldron corner (front-left); back room potion shelves beside the window, coffin bookcase, pumpkins, webs; showroom grand chandelier, banners, rug; upstairs cauldron corner + broom. Not seen yet (viewport stopped drawing): check in Play. |
| Parol Pasko / Noche Buena | Parol lanterns, belen corner, tree in the showroom |
| Retro Arcade | BUILT 2026-12-08 (`BuildArcadeInterior.luau`, 89 parts/plot, all year with WallArcade): neon wall strips, 6 pixel-art signs (own art: heart, star, coin, bolt, smiley), 2 neon ring lamps, pixel rug, 2 arcade cabinets (front-left); back room claw machine (glass shows at 0.6), 2 cabinets, pixel signs beside the window; showroom neon halo with dangling pixel cubes, banners, rug; upstairs TV + beanbags game corner. Not seen yet (viewport): check in Play. |
| Banig Weave | BUILT 2026-12-08 (`BuildBanigInterior.luau`, 62 parts/plot, WallBanig): bamboo rails with capiz strands, 6 woven wall mats, 2 capiz lanterns, banig rug, rolled-mat + jars + plant corner; back room big mats beside the window, baskets, jars; showroom capiz chandelier with bamboo spokes, banners, rug; upstairs bamboo sofa lounge + capiz lamp post. |
| Winter Lodge | BUILT 2026-12-08 (`BuildWinterInterior.luau`, 67 parts/plot, WallWinter): pine garlands with snowflakes, 6 wall snowflakes, 2 iron lanterns, knit rug, snowman + skis + sled corner; back room icicles, big snowflakes beside the window, crates + blankets, pine, snowman; showroom giant snowflake chandelier, banners, rug; upstairs fire pit with log benches, pines, snowman, lantern posts. |

## Still open
- Beach: Showroom and Upper Back Room not viewed by Claude; Paint Bar TRY preview does not show interiors.
- Nicer default pedestal and shelf models (they move and take skins, so trim can't just be stuck on).
- Test on a phone and with 2 players.
