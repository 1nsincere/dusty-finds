# 38 Performance polish: handoff (all devices, lowest to highest end)

Written 2026-12-12 by Claude for Ace / Dwayne / Sean. It follows `docs/18_Performance_Handoff.md` and the Studio notes
`ServerStorage.Docs.PerformanceOptimizationProposal` / `PerformanceHandoff`. Studio has a copy of this file:
`ServerStorage.Docs.PerformancePolishHandoff`.

This is **not** a new plan. Phases 1-4 of the proposal are done. This file records what the adaptive system does today,
where it gets things wrong, and how to polish it. Read it before touching `GraphicsController`.

**Golden rule (unchanged):** High and Ultra keep 100% of today's look. Every saving is either invisible or applied per
device by the tier system. Nothing is removed for everyone.

---

## 1. What exists today (verified in code and Studio, place v1378)

**`src/Client/Controllers/GraphicsController.luau`** (336 lines), Phase 4 of the proposal.
- **Tiers:** Ultra / High / Medium / Low / UltraLow.

  | Tier | Lights near camera | Particles | Post fx | Shadows | Clouds | Grass deco |
  |---|---|---|---|---|---|---|
  | Ultra / High | all | 100% | SunRays, DoF, Bloom | on | on | on |
  | Medium | 80 | 60% | Bloom | on | on | on |
  | Low | 40 | 35% | none | on | off | off |
  | UltraLow | 25 | 15%, no beams | none | off | off | off |

- **Start tier:** touch-only devices start at **Low**, everything else at **High**. Auto never climbs above High; Ultra
  is player choice only.
- **FPS monitor:** 8 s windows of *average* FPS, with a 12 s warm-up after `DF_ClientReady`.
  - It steps down below 45 FPS and steps up after 4 windows above 55.
  - There are at least 30 s between steps, and it pauses while the window is unfocused.
- **Override:** the LocalPlayer attribute `DF_GfxTier` (Auto or a tier name). The result goes to `DF_GfxCurrent` and the
  FPS to `DF_GfxFps`. There is no Settings button yet, and the choice is not saved between sessions.
- **Fully reversible:** base values sit in attributes (`DF_GfxBaseRate`, `DF_GfxBaseOn`, `DF_GfxBeamOn`), and colour
  grades are never touched.

**Other systems that already scale per device:**
- VehicleDressController jeep riders: 3/3/2/1/0 per tier. Apes: 1/1/1/0/0.
- Townsfolk follow "Reduce effects" (a separate switch, not the tier).
- Streaming: MinRadius 128, TargetRadius 1024, predictive streaming on, plots PersistentPerPlayer.
- Lazy controllers (13) and lazy cutscene audio.

**Measured so far:**
- Desktop Studio: 60 FPS (High).
- Galaxy A06 in the Device Simulator: Low tier, about 43 FPS on average riding a jeep over R6, worst frame 51 ms.
  That was before the big R6/R8 rebuild.
- The remap added about 1,600 parts (R6 about 620, R8 about 590, R9, plazas, R10, R11). Small decoration parts already
  have CastShadow off and CanTouch off.

---

## 2. Problems found in the current logic (fix these first)

**P1. FPS-capped players get pushed to UltraLow (real bug).**
- Roblox lets players cap their FPS (for example 30), and some phones run at 30 to save battery.
- A stable 30 FPS is below `STEP_DOWN_FPS` = 45, so the game keeps stepping them down every 30 s until UltraLow, even
  though their device could easily run High.
- **Fix:** detect a cap. Over a window, if the average is close to a common cap (30, 40, 48 or 60) and frame times are
  steady (low spread between the median and the 95th-percentile frame), treat that number as the target. Compare
  against 0.75 × cap instead of a fixed 45.

**P2. Averages hide stutters.**
- A device that runs 55 FPS but freezes for 200 ms every few seconds feels bad and never steps down.
- **Fix:** keep per-frame times in a small ring buffer. Step down when the window has more than N frames over 50 ms
  (for example more than 3% of frames). Step up only when both the average and the 1%-low are good.

**P3. The start tier is a coarse guess.**
- Every touch device starts at Low, including fast tablets and new phones, which then need more than 60 s to climb to
  High. Low-end PCs start at High and stutter through their first 20-40 s.
- **Fix:** use more hints for the start tier.
  - Read `UserSettings():GetService("UserGameSettings").SavedQualityLevel`, the player's own Roblox graphics slider:
    levels 1-3 → Low, 4-6 → Medium, 7-10 → High, Automatic → today's guess. Test whether it's readable on every
    platform and wrap it in pcall.
  - Use viewport size: a large touch screen (a tablet) starts at Medium.
  - Remember the last tier that held during the session, so a respawn or rejoin within the session doesn't restart the
    climb.

**P4. Steps are always one tier.**
- At 15 FPS it takes 30 s × 3 to reach UltraLow.
- **Fix:** if the average is below 25 (or below 0.5 × the detected cap), step down 2 tiers at once. Keep step-up at
  one tier.

**P5. Nothing new is tiered.** Today's remap content (string lights, plaza props, house dressing, deck dashes and
stripes) renders the same on UltraLow as on High. See §3.3.

**P6. Not saved, and no button.** The override lasts only for the session.
- Saving it needs a data-template field such as `settings.gfxTier`. **Ask Ace first** (template change).
- The Settings button is Sean's (SettingsController already has 8 switches).

---

## 3. Polish plan (in order, each step testable on its own)

### 3.1 Smarter monitor (fixes P1, P2, P4). Client only, GraphicsController only.
- **Frame-time ring buffer:** the last 480 frames, about 8 s at 60 FPS.
- **Per window:** compute the average FPS, the 1%-low FPS and the percentage of frames over 50 ms.
- **Cap detection:** stable average within ±2 of 30, 40, 48 or 60, and 95th-percentile frame time under 1.25 × the
  median → `cap` = that value. Thresholds become `down = 0.75 × cap` and `up = 0.92 × cap`. 60 Hz devices behave like
  today.
- **Severe drop:** average under 0.5 × cap → two steps down, still respecting `MIN_SECONDS_BETWEEN_STEPS`.
- **Debug attributes:** publish `DF_GfxCap` and `DF_GfxLow1` next to `DF_GfxFps`, for testing.
- **Test:** Device Simulator, plus Roblox's own FPS cap set to 30. Expect the tier to stay where it is.

### 3.2 Better start tier (fixes P3). Client only.
- `guessStartTier()` → the slider level first, then touch + viewport (tablet = Medium, phone = Low), then High.
- Session memory: keep the settled tier in a LocalPlayer attribute.
  - `DF_GfxSettled` is set after 2 minutes without a change.
  - On a respawn, start from it.

### 3.3 Detail tags for decoration (fixes P5). Studio tagging plus a small client hook.
- **Tags** (CollectionService):
  - `DF_GfxFine` → hidden on Low and UltraLow. For string-light bulbs, deck dashes and stripes, kerb strips, potted
    plants of the house dressing, and plaza small props (crates, bikes, mats).
  - `DF_GfxMedium` → hidden only on UltraLow. For plaza benches and carts, pocket-space props, R6/R8 parapet lamps' bulbs
    (the light itself is already capped).
- **Hiding:**
  - Set `LocalTransparencyModifier` = 1 on each part, plus CanCollide off locally only for parts without collision.
  - Do **not** reparent. Reparenting fights streaming and other scripts.
  - Restore the exact values when the tier goes up.
  - Only parts that are anchored, non-colliding decoration get tags.
- **Small-part shadows:** on Medium and below, set `CastShadow = false` locally on tagged parts. Properties changed on the
  client stay local, so High players keep the shadows.
- **Townsfolk:** count = min("Reduce effects" count, a tier count): Ultra/High full, Medium 75%, Low 50%, UltraLow 30%.
  Sean owns the Townsfolk config, so only the controller reads the tier.
- **Budget check:** after tagging, count the tagged parts. The UltraLow saving should be at least 30% of the remap parts.

### 3.4 Memory guard (low-end phones). Client only.
- Every 10 s, read `Stats:GetTotalMemoryUsageMb()`. On touch devices, above a soft limit (start at 1,400 MB and tune
  with real phones), step down one tier and stop auto step-up for 5 minutes.
- Streaming radius is a server property and can't change per client. If phones still run out of memory, test
  `StreamingTargetRadius` 768 → 512 on a test place (the proposal already deferred this).

### 3.5 Settings button + saving (P6). Needs Ace (template) and Sean (UI).
- A Settings row "Graphics: Auto / Ultra / High / Medium / Low / Very low" that writes `DF_GfxTier`.
- Optional saving through a new data field. Ask before changing the template.

### 3.6 Telemetry (proposal Phase 6). Use the rbx-instrument-analytics skill.
- Every 2 minutes, log a custom event: tier, average FPS, 1%-low, cap, platform (touch/keyboard/gamepad) and memory
  bucket.
- After a week, set thresholds and the start tiers from real data instead of guesses.

---

## 4. Test matrix (Definition of Done for every step above)

| Device (Device Simulator or real) | Expect |
|---|---|
| Galaxy A06 (low phone), FPS cap 60 | Settles on Low or Medium at 40+ FPS on average; no stutter step-up loops |
| Same phone, Roblox FPS cap 30 | Stays put (cap detected); never falls to UltraLow for being at 30 |
| iPad / large tablet | Starts at Medium, climbs to High if it can |
| Low PC (Studio graphics level 1-3) | Starts at Low or Medium from the slider; no 30 s stutter at join |
| Mid/high PC | High from the start; Ultra only by choice; looks identical to today |
| Console (gamepad, 10-foot) | High; the tier never drops while the window is unfocused |

Ride a jeep over the R6 skyway and the R8 skyway, stand in the Plot 1 forecourt (string lights), and open the reveal
cutscene. Check Output for `[GraphicsController]` lines and the `DF_GfxFps` / `DF_GfxCap` attributes.

## Progress log
- **2026-12-12, Claude (place v1380): §3.1, §3.2, §3.3 (tags plus client hook) and §3.4 are done** in
  `GraphicsController.luau`.
  - **Monitor:** frame-time windows, cap detection, stutter counting and the 2-step severe drop.
  - **Start tier:** reads the player's Roblox graphics slider, then tablet / phone, then session memory (`DF_GfxSettled`).
  - **Memory guard:** touch devices only, not in Studio.
  - **Tags:** `DF_GfxFine` (937 parts: skyway stripes and dashes, kerbs, string-light bulbs and wires, vines, bikes and
    crates, all house dressing) and `DF_GfxMedium` (1,443 small plaza / pocket / forecourt props). Floors, courts, the
    fountain and the pergola frames stay untagged, so the spaces never look empty.
  - **Tested in Play:** Low hides all fine parts; UltraLow also hides the medium ones; going back to High restores every
    CanCollide / CastShadow value exactly; 0 errors. Studio's own graphics slider at level 3 made the game start at Low,
    then step up at 123 fps, as designed.
  - **Not tested yet:** a real 30 fps cap (Studio can't cap frames) and a real phone's memory. Both need a device.
  - **Known trade-off:** a weak device that runs a perfectly steady 30 fps looks the same as one capped at 30, so it won't
    step down on its own. Real slow devices are rarely that steady, and the player can pick Low in Settings. If telemetry
    (§3.6) shows many players stuck at 30, add a "probe one tier down for 60 s" check.
  - **Studio:** the Roblox graphics slider is ignored there (it's the editor's own setting), so team tests start at High as
    before.
- **§3.5 half done (v1384+):** SettingsController has a "GRAPHICS" section with Auto / High / Medium / Low / Lowest chips. They
  set `DF_GfxTier` for this visit only, and a live "now: <tier>" line shows the current tier. Tested in Play: the chosen chip
  lights up and the tier switches, 0 errors. Saving the choice still needs Ace's OK for a data field.
- **Still open:** saving the graphics choice and §3.6 (telemetry). Townsfolk count by
  tier (§3.3, last bullet) isn't done because it's Sean's controller and config.

## 5. How to resume
1. Read this file, then the GraphicsController header.
2. Do 3.1, then 3.2, then 3.3. Each is one commit with its own test.
3. Ask Ace before 3.5 (data template).
4. Update the progress log here and in `ServerStorage.Docs.PerformanceOptimizationProposal`, and save the place with a
   note.
