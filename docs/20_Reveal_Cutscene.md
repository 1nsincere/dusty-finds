# 20. Reveal cutscene v2: "The Last Seal"

> Status: **all 4 stages built and tested in Play (2026-12-07)** (Ace + Claude). Code: `src/Client/RevealCutscene.luau`, `src/Client/Controllers/DiscoveryController.luau` (starts it), `src/Server/Services/ShipmentService.luau` (holds the banner), `src/Client/Controllers/FindBeamController.luau` (the beam).
> Replaces the "Appraiser's Verdict" treatment idea (Roblox AI draft): we keep its best parts (the stamp, the Appraiser's
> reactions, the Secret's silence) and drop the long intro and the avatar animations.

## The idea

The player **opens the case themselves**. Each special case has seals, one per tier above Epic. The player **holds** to
break each seal; the glow climbs one tier per seal. They never know which hold is the last: after the real rarity, the next
hold **opens the case** instead of climbing. Short, hands-on, and the server already rolled the item (the holds are only
for show, so nothing can be cheated).

## Stages (one at a time, test each)

1. **Hold to break the seals** (done)
   - First-ever find of an item (the long version): one hold per seal, each a bit longer (0.5 / 0.7 / 0.9 / 1.1 s), then
     one more hold (1.0 s) that opens the case. Letting go drains the ring.
   - Repeats and big hauls (4+ finds): one quick hold (0.35 s) per case, then the short climb plays by itself.
   - Each seal needs its own press (holding through breaks only one).
   - Nobody gets stuck: after 7 s without a press the seal breaks by itself.
   - The prompt is a ring at the bottom: "HOLD" + "hold to break the seal" the first time. Mouse, touch, Space / E,
     gamepad A. Holding shakes the case harder, brightens the glow and pushes the camera in.
   - Skipping moves from "hold anywhere" (that is now the seal input) to a **SKIP button** (bottom right; gamepad B).
2. **The stamp + the Secret false ending** (done)
   - Title card verdicts: Relic "AUTHENTIC.", Mythic "UNPRECEDENTED.", Secret: no stamp, "I have never seen this before."
     typed letter by letter.
   - Secret: after the Mythic seal everything goes quiet and dark (looks finished), 1.5 s of silence, one heartbeat, a red
     crack where there was no seal; one last hold. Full version only on a player's first Secret.
3. **Brag moment** (done)
   - Opening a box: Relic / Mythic / Secret items get no tap show and no card at first (a "saved for last" toast); after
     the rest of the box, ONE cutscene opens them all, then their cards show.
   - The server holds their banner until the finder's cutscene ends (`RequestAnnounceFind(uid)`, docs/03 §6). It goes
     out anyway after 120 s or when the finder leaves. Legendary banners stay instant.
   - Everyone sees a light beam in the rarity colour rising from the finder's shop roof (Relic 8 s, Mythic 10 s,
     Secret 14 s). Test: `FindBeamController.Preview("Secret")`.
4. **The Appraiser** (done)
   - An old appraiser (the Grandpa townsfolk look, 1.3x size) on a tall stool at the right end of the bench, posed from
     code (no animation assets). He leans in more with each seal, slumps at the Secret's false ending, and jerks forward
     at the red crack.
   - Long version only: a ~2 s reaction shot after the title card, over the case towards his face.
     Relic = takes his glasses off. Mythic = jumps up, the stool tips over. Secret = jumps up, stool tips, backs away.
   - Test hook: `DF_RevealPauseAt = "reacted"` freezes on his final pose.

## Keep from v1

First-time full version, ~3 s repeats, Reduce effects (no shake / sway / strobe), low-end devices, the guard that always
gives back the camera / HUD / controls, `/reveal` admin command for testing.
