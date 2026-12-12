# 39. Reveal VFX plan: "Every tier adds one moment"

> Status: **PLAN, waiting for Ace's go** (2026-12-12). Owner: Dev 1 (Ace) with Claude.
> Replaces nothing yet. Builds on `docs/20_Reveal_Cutscene.md` (the vault, "The Last Seal") and the unboxing show.
> Code: `src/Client/UnboxingKit.luau` (Common-Legendary), `src/Client/RevealCutscene.luau` (Relic / Mythic / Secret),
> `src/Client/Controllers/DiscoveryController.luau` (starts both), `src/Client/Controllers/FindBeamController.luau` (beams).

## 0. Goal

Make the moment you find something the best feeling in the game. A Common should be quick and clean, and every rarity
above it should feel bigger than the last. Relic, Mythic and Secret should each have their own look and their own
signature moment, and none of them should feel long.

**One rule:** every tier keeps everything from the tier below and adds **one signature effect**. The light climbs, the
sound grows, and the world reacts more each step.

## 1. Where it is now (examined in Play, 2026-12-12)

| Show | Measured | Rating | Notes |
|---|---|---|---|
| Common-Legendary (`UnboxingKit`, 2D overlay) | ~3.5 s each | 6/10 | A Common gets almost the same rays and flash as a Legendary. The HUD shows through the blur. The 3D crate is small on screen. The name sits on top of the item. |
| Relic (vault) | ~26 s first time (estimated), ~10 s repeat | 6/10 | 9 s before the first hold, then only 2 seals: lots of waiting for a short payoff. **Relic's colour (`FF7A4D`, orange-red) disappears in the orange room.** |
| Mythic (vault) | 42 s first time | 7/10 | Good climb, and the stool tipping over is fun. Too long. The magenta is washed out by the warm grade. The reaction shot comes after the title. |
| Secret (vault) | 38 s first time, ~12 s repeat | 8/10 | The best: the lamp dies, the false ending, the red crack, your name typed out. But the reveal frame is the same warm brown as the others, and the "SECRET" label is tiny and sits on the item. |

Secret first-time timeline (phase hooks):
- stage 6.2 s
- first hold 9.1 s
- false ending 17.1 s
- dark 22.4 s
- glitch 25.1 s
- open 26.0 s
- reveal 29.3 s
- reaction 34.3 s
- end 38.2 s

Shared problems:
- About 9 s pass before the first input (a 6 s camera glide, then ~3 s establishing the room).
- Repeats take ~10-12 s, not the ~3 s that docs/20 says.
- All three vault scenes look alike: the same room, light and reveal camera.
- The jump from Legendary (3.5 s, cartoon 2D) to Relic (26 s+, realistic 3D) is a cliff.

## 2. The VFX toolkit (what we can build in Roblox)

1. **Flipbook particles** (`ParticleEmitter.FlipbookLayout`): sprite sheets rendered in Blender (`dusty-blender` skill)
   for smoke puffs, dust explosions, fire, electric arcs, ink splats and glass shards.
2. **Mesh VFX**: Blender meshes (shockwave rings, swirls, light crowns, rune circles, cracks) with neon or transparent
   textures, scaled and faded by tweens, with scrolling textures.
3. **Beams**: curved lightning that jitters, light shafts (stacked beams with `TextureSpeed`), energy tethers.
4. **Trails**: comet streaks behind a rising item, sparks orbiting it.
5. **Real lights** (Point / Spot / Surface, with shadows): effects that light the walls, flicker, strobe, a lamp dying.
6. **Post-processing**: Bloom, ColorCorrection, DepthOfField, Blur and Atmosphere, set per tier.
7. **Highlight**: a rim outline in the rarity colour, silhouettes.
8. **Camera craft**: noise shake, hit-stop, slow motion (our tweens plus `ParticleEmitter.TimeScale`), FOV punch, dolly
   zoom, whip-pan, focus shifts.
9. **Screen-layer VFX**: moving sheens (`UIGradient` on a `CanvasGroup`), RGB-split glitch, glitch slices, screen
   cracks, ink stamps, radial wipes, type-on text, letterbox.
10. **World reactions**: the shop's lamps flicker, coins as physics parts, shelves rattle, beams other players can see.
11. **Custom animation** (`rbx-generate-animation` skill): real animations for the Appraiser and the player's cheer.
12. **Sound ladder**: one short melody that gets a fuller arrangement each tier, stingers, music dipping under impacts.

**Limits:**
- No custom shaders, so no true heat-haze or distortion. These are faked with layered sprites and screen effects.
- No selective colour. "Only the item in colour" means draining the whole world with ColorCorrection, then making the
  item neon, outlined and bloomed so it reads as the only colour.
- Unsure, to check before relying on it: availability of `EditableImage` for runtime textures. This plan does not need it.

## 3. Common -> Legendary (the box-opening show, `UnboxingKit`)

| Tier | Effects (keeps the tier above in the table, adds this) | Time |
|---|---|---|
| **Common** | 1 tap. The crate pops, a flipbook dust puff, the item hops out and lands with a soft bounce. Warm white light, **no rays**. | 1.5 s |
| **Uncommon** | + a green sparkle trail on the rise, a small green ring at its feet | 2 s |
| **Rare** | + a blue shockwave ring (mesh), the item spins once, a blue rim outline, a light "ting" | 2.5 s |
| **Epic** | + the HUD hides, a purple grade, purple lightning between the crate's corners (beams), the item floats and turns slowly, FOV punch | 4 s |
| **Legendary** | + **leaves the overlay into 3D:** the real crate on your pallet bursts. A gold light shaft goes up through your roof (others see it, `FindBeamController`), your shop's lamps flicker gold, gold coins bounce on the floor, a slow-motion beat, then a gold "LEGENDARY" stamp. | 6 s first / 3 s repeat |
| **Golden variant** (any tier) | + a gold sheen sweeps across the item and the card, and gold dust falls | +0.5 s |

For all of them:
- The item's name goes **below** the item, never on top of it.
- The HUD is hidden from Epic up.
- The crate fills more of the screen.
- The sound ladder adds one layer per tier.
- No spoilers (kept): the tap light never climbs past gold, and Relic and above are still "saved for last".

## 4. The vault: shared fixes (Relic / Mythic / Secret)

- **Opening in ~3 s instead of 9:**
  - Light bursts from your crate on the pallet, then a whip-pan and a hard cut into the vault on a sound hit.
  - The vault is built while the box's earlier items are opening (`RevealCutscene.Warm` starts the build, not just sounds).
- **The Appraiser reacts before the title**, so the title is the final beat.
- **Repeats ≤ 6 s:** one hold, a 1-second climb, the reveal, done.
- **Each tier has its own colour and mood** instead of the same orange room:
  - **Relic:** a cool, dusty, desaturated grade so its orange-red pops.
  - **Mythic:** magenta storm light.
  - **Secret:** black and white with red only.
- The title label is bigger and sits under the item.

## 5. The three cutscenes

### Relic: "The Memory" (≈16 s first time / 5 s repeat)

1. Cut in: the lamp clicks on and dust motes hang in its light (flipbook). Cool grade.
2. 2 seals. Each crack puffs old dust out of the seam (flipbook), and the Appraiser leans in.
3. **Signature: a memory flash.** As the lid opens, the screen turns into a 1.5 s sepia photograph, a ghostly glimpse of the
   item in its old life, then snaps back to colour.
4. Reveal: the item rises in Relic orange-red, with a bronze rune ring turning under it (mesh) and a soft light shaft (beams).
5. The Appraiser takes off his glasses. Then "AUTHENTIC." lands with an ink-splat flipbook.

### Mythic: "The Storm" (≈22 s / 6 s)

1. Cut in: the room is already wrong. The lamp hums magenta, and lightning flashes in the window.
2. 3 seals. Each one sends magenta lightning between the latches (beams), papers lift off the bench (physics), and the
   case starts to **levitate**.
3. Last hold: the case hangs in the air. Hit-stop: everything freezes for 0.3 s.
4. **Signature:** the lid blows open with a magenta shockwave (mesh) and a crown of light. The item rises inside an orbit of
   rune rings, with slow motion and a dolly zoom.
5. The Appraiser jumps up and the stool tips over. Then "UNPRECEDENTED." **shatters** onto the screen (glass-shard flipbook).

### Secret: "The Silence" (≈28 s / 8 s)

1. It starts like a Mythic. The false ending stays: it seems over.
2. **The world drains to black and white**, and the music cuts to silence. The dust stops mid-air (time freezes).
3. A red crack appears where there was no seal and **spreads across the case like veins**. It's the only colour on screen.
   The keyhole beats like a heart.
4. The long final hold. A screen-edge glitch grows the longer you hold.
5. **Signature:** the lid opens with no sound. A single red light shaft, then the item in deep red with a red outline: the
   only colour in a grey world.
6. One piano note. **Colour floods back outward from the item** (radial wipe), and *"I have never seen this before,
   [name]."* types out.
7. The Appraiser backs away. **Everyone on the server** gets a 1-second red glitch at the screen edge plus the banner, and the
   finder's red beam stays up for 60 s.

## 6. Build stages (one at a time, Ace checks each in Studio)

| # | Stage | Done when |
|---|---|---|
| 1 | **Common-Rare** + shared fixes in `UnboxingKit` (name below the item, bigger crate, quieter Common) | Each tier is visibly bigger than the last; Common ≤ 1.5 s; Reduce effects still calm |
| 2 | **Epic** (HUD hidden, lightning, float) | Epic clearly beats Rare |
| 3 | **Legendary in 3D** at the pallet + gold beam for others | Plays at the real crate; another player sees the beam (2-player test) |
| 4 | **Vault shared fixes**: 3 s opening, vault built early, reaction before the title, repeats ≤ 6 s, per-tier grade | First input ≤ 3.5 s after the start; repeats ≤ 6 s |
| 5 | **Relic "The Memory"** | Memory flash + rune ring + ink stamp; first time ≈ 16 s |
| 6 | **Mythic "The Storm"** | Lightning, levitation, hit-stop, shattering stamp; ≈ 22 s |
| 7 | **Secret "The Silence"** | Drain to black and white, red veins, silent open, colour wipe; server-wide glitch; ≈ 28 s |

**Progress**
- **Stage 4 done 2026-12-12** (`RevealCutscene.luau`). Measured in Play, holds auto-held:
  - first input at ~3 s (was 9 s)
  - first-ever: Relic 16.0 s, Mythic 16.9 s, Secret 27.0 s (were ~26 / 42 / 38)
  - repeats: Relic 6.3 s, Mythic 6.0 s, Secret 8.0 s (the Secret's dark beat stays on purpose)
  - also: the Appraiser reacts before the title, the camera frames the item above the title, the rarity label is
    bigger, and each tier has its own grade (`GRADES`)
  - found and fixed: a 2 s freeze at the start of every cutscene (waiting for a `PlayerModule` this game doesn't have);
    movement keys are now sunk instead
  - new Studio-only test hook: the player attribute `DF_RevealAutoHold = true` holds every seal by itself
- **Stages 1-3 done 2026-12-12** (`UnboxingKit.luau`, `FindBeamController.luau`). Measured with 0.35 s auto-taps:
  - Common 1.4 s, Uncommon 2.4 s, Rare 3.0 s, Epic 3.6 s, Legendary 4.6 s; Reduce effects ~0.9 s for any tier
  - **Common:** 1 tap, no rays, no ring, a hop with a bounce
  - **Uncommon:** + a sparkle trail and a ring at its feet
  - **Rare:** + a floor shockwave, one fast spin, a rim outline (a flat copy of the model behind it), a "ting"
  - **Epic:** + the HUD hidden, the overlay in its colour, lightning, a zoom punch, a slow float
  - **Legendary:** + a longer hit-stop, slow motion, bouncing coins, a LEGENDARY stamp, the shop's lamps flicker gold,
    and a 6 s gold beam over the shop (the finder's own waits 3 s)
  - **Golden:** + a gold sheen band and gold dust, +0.5 s
  - For every tier, the crate is bigger (0.62 → 0.7) and the find sits higher and bigger, with its name below it.
  - **Changed from the plan:** the Legendary does **not** leave the overlay for the real pallet. The overlay already shows
    the real crate model, and the world reacts behind it (lamps, beam). A true 3D pallet burst would mean a second
    unboxing system, so it is parked.
  - No Blender art was needed: the existing sprites and the flat-model rim cover it.
  - Not yet tested: 2 players (another player seeing the beam), a phone, and the golden sheen by eye (`UIGradient` on a
    `ViewportFrame`).
  - Studio-only test hook: the player attribute `DF_UnboxHold = <seconds>` holds the find longer, for screenshots.
- **Stages 5-7 done 2026-12-12** (`RevealCutscene.luau`, `FindBeamController.luau`, `Config/Sounds.luau` `CUTSCENE.note`).
  First-ever runs (seals auto-held): Relic ≈ 17.5 s, Mythic ≈ 17 s, Secret ≈ 28.5 s.
  - **Relic "The Memory":** every crack puffs extra old dust; as the lid opens, a 1.3 s sepia photograph (grade + cream
    photo border + flash); a bronze rune ring turns under the find; AUTHENTIC lands with an ink splat.
  - **Mythic "The Storm":** a magenta lamp and window lightning from the first seal; magenta lightning between the latches
    on every crack; the case levitates higher with each seal, then freezes 0.3 s and slams down as it blows open; two
    tilted rune rings orbit the find under a crown of light; UNPRECEDENTED shatters into glass shards.
  - **Secret "The Silence":** it starts like a Mythic (storm, levitation), and the false ending kills the storm. Then:
    - the world drains to near-grey and the dust freezes mid-air
    - red veins spread from the keyhole while it beats like a heart
    - the last hold is 0.6 s longer, with a red edge glitch that grows as you hold
    - the lid opens in total silence; the find has a deep red outline in a grey room
    - one low note, then the colour floods back out of the find, and the typed line follows
    - **everyone on the server** gets a 1 s red edge glitch, and the finder's beam stays up 60 s
  - **Not built (left out on purpose):**
    - the ghost glimpse of the item's old life inside the sepia flash
    - papers lifting off the bench
    - a dolly zoom
    - the Appraiser's stool tipping over / taking off his glasses (would need new animations)
  - **Changed from the plan:**
    - The Secret drains to −0.85 saturation, not −1. Roblox has no selective colour, so full grey would turn the red
      veins and outline grey too.
    - The server-wide glitch rides the existing `Announcement` (no new remote).

Art for stages 1-3 (Blender, `tools/blender/`): flipbooks for dust, smoke, lightning, ink splat and glass shards; meshes
for rings, crowns and rune circles. Upload them to `assets/textures` (approved upload folder). A stage only starts once
its art exists.

**Each stage is tested in Play:**
- `/reveal`, `/reveal Relic`, `/reveal Mythic`, `/reveal Secret`, `old` (repeats)
- the Unboxing preview
- Reduce effects on and off
- the phone emulator
- no errors in Output
- frame rate holds (`rbx-perf-profiling` if it drops)

## 7. Rules that stay

- Client only, except for the Secret's server-wide glitch. The server already rolled the item; nothing here can change
  a result.
- Skip always works. The guard always gives back the camera, HUD, controls, music and lighting.
- **Reduce effects:** no shake, sway, strobe or glitch, softer flashes, shorter holds.
- **Low-end devices:** fewer particles, no shadows or depth of field.
- No spoilers: Relic and above are saved for last, and there are no fake-outs in the climb.

## 8. Needs Ace's OK before that stage

- **Stage 7:** one new remote (server -> all clients: "a Secret was found", for the 1-second glitch). It goes in
  `Shared/Remotes.luau` and docs/03 §6. Or it could reuse the existing banner event, if that reaches every client.
- New uploaded assets (flipbooks and meshes): each upload gets listed in `docs/STATUS.md`.
- Sean: the Legendary gold beam and the HUD hiding touch what players see on the HUD; let him know.

## 9. Risks

- **Performance:** many flipbooks and lights at once on phones. Mitigation: particle budgets per tier, low-end cuts, and
  a profile after each stage.
- **Time:** stages 5-7 are the biggest. If one runs long, ship the shared fixes (stage 4) first; they help every tier.
- **Screenshots:** in this Studio layout the capture tool stopped matching the game camera, so each stage needs Ace's
  eyes in Studio too.
