# 18 Performance pass: handoff (copied from Studio, verified 2026-12-06)

Source of truth for the full plan: `ServerStorage.Docs.PerformanceOptimizationProposal` (Studio only).
Golden rule: high-end devices keep 100% quality. Every change is invisible or restores the exact look.

## Done (saved in the place file, NOT in Git)
- Phase 1: 518 -> 121 active lights (hidden Decor_* sets pre-baked, SeasonService still restores them);
  RenderFidelity Automatic on 2,350 MeshParts; 0 unanchored parts; 870 unions CollisionFidelity Box;
  81 transparent parts -> Glass; RevealCutscene audio (11.4 MB) lazy-loaded (call `RevealCutscene.Warm()` when a box opens).
- Phase 2: client scripts survive streaming (wait-connect-watch); StreamingMinRadius 128, PredictiveStreamingMode on,
  plots PersistentPerPlayer (PlotService add/remove); loading step "Warming up the street..." (8 s cap);
  13 stray models in `Workspace._Quarantine` (delete after team sign-off).
- Phase 3.1: 13 controllers lazy-load (Main.local stubs + proximity / EventPhase triggers).
- Phase 3.2 (started): Loading "Unpacking" preloads only the owner's skin templates.

## Fixed during the 2026-12-06 playtest (both were live bugs)
1. `LoadingScreen` had an extra `end` (syntax error): the loading screen never ran. Removed.
2. `Client/Main` lazy trigger `resolve()` iterated a dotted string: the trigger thread died, so proximity
   triggers (Museum, Warehouse, Plots -> SkinModel/StorageShelf...) never fired. Now splits on ".".
Verified: no Output errors, all loading steps run, Museum/SkinModel/StorageShelf lazy-load, 60 fps in Studio.

## Baseline (Studio, desktop, spawn at Plot1; NOT a low-end device)
60 fps, 3,025 MB memory, 106,732 instances, 26,959 primitives. Re-measure on a phone for real numbers.

## WARNING: Studio and Git have drifted
`src/Client/Main.local.luau` and `src/Loading/LoadingScreen.local.luau` on disk are the OLD versions (no lazy-load,
no streaming step). Do not let Script Sync push disk over Studio. Pull the Studio versions to disk before committing.

## Still to do
3.2 finish asset preload, 3.3 animation/audio refs, Phase 4 adaptive GraphicsDirector, 5 rendering polish,
6 validation/telemetry. Test lazy controllers + streaming on touch and with 2 players.

## Update 2026-12-06 (later): Phases 3.2, 3.3 and 4 done
- 3.2 / 3.3 were already finished in Studio by a teammate (see the proposal's Phase 3 log).
- Phase 4: new `src/Client/Controllers/GraphicsController.luau` (also in Studio, registered in Client Main ORDER).
  Tiers Ultra/High/Medium/Low/UltraLow, platform guess + FPS monitor, override via LocalPlayer attribute `DF_GfxTier`
  (Auto or a tier name). Reversible; High = today's look (no light cap, colour grades untouched).
  Verified in Play: High 366 lights/100% particles; Medium 80/60%; Low 41/35%; UltraLow 26/15% no shadows; back to High restores all.
- Deviations: Camera.FarPlaneZ is not script-accessible (skipped); Townsfolk already scale with "Reduce effects"; override is
  session-only (persisting needs a data-template field: Ace to decide); no Settings button yet (Sean).
- NOT done on purpose (changes the look or touches many systems; needs a human): 5.2 materials, 5.3 mesh reuse,
  5.4 distant LODs, 5.5 Value -> Attribute migration, 6.2 real-device beta.
- Test to do by hand: touch device emulator + Start Server with 2 players; confirm tiers via `player:SetAttribute("DF_GfxTier","Low")`.

## Bug sweep 2026-12-06 (after Phases 1-4)
Method: compiled all 292 scripts, ran every server suite + `DevTools testAll` (GREEN, ~1,160 checks), walked all 16 districts/plots in Play capturing warnings and errors (none), grep for rule violations (none).

| # | Bug | Cause | Fix |
|---|---|---|---|
| 1 | Loading screen never ran (syntax error) | extra `end` in the Phase 3.2 skin preload | removed; Studio + disk match |
| 2 | Lazy proximity triggers never fired | `resolve()` iterated a dotted string | split on "." |
| 3 | Warehouse crates + supply counter prompt never loaded | trigger measured from the Warehouse model centre (~520 studs from the counter) | trigger anchored on `SupplyCounter` (Museum on `CollectionPedestal`) |
| 4 | Set-theme preview (Paint Bar) showed only wall/floor | `TryTheme(..., {})` passed no skins | passes one shelf, pedestal and cashier skin of the set |
| 5 | 6 test suites crashed (Daily, GroupReward, Paint, Systems, Customer, Display) | fake DataService lacked `CommitReward`, `AfterRewardCommit`, `CommitThemePurchase`, `CommitItemPayout` | shims added to the fakes (real game code was fine) |
| 6 | SkinCheck stock failed | Secret skins show ~1 per 1,300 restocks; test rolled only 4,000 | rolls 20,000 |
Not bugs: RobberCheck breach lines fail if a real robber breach is running; PlotCheck / DevToolsCheck read script Source (run from the command bar).
Known gaps: Settings button + saving for the quality tier; real-device and touch testing; Phase 5.2-5.5.
