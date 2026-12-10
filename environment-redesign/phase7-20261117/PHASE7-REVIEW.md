# Phase 7 — polish and testing review

Status: scoped polish completed and available checks recorded. Stopped before Phase 8. Navigation and performance limitations below remain open.

Reviewed PHASE6-REVIEW.md, all 52 visibility-manifest entries, and the Phase 6 neighborhood/business screenshots before changes. Phase 6 buildings, bridges, hidden drafts and staged clock crown are preserved.

## Exact changes

All new objects are under `Workspace.CanalTownAssembly.PolishPhase7`. No existing instance was moved, renamed or deleted; no existing collision flag, GUI, script, Lighting or configuration was changed.

| Change | Actual extent |
| --- | --- |
| Appearance consistency | 127 Color changes on Phase 6 assembly parts: cream masonry/trim, terracotta roofs, wood, foliage, flowers, dark metal and bank risers |
| Canal appearance | Seven Phase 3 ornamental canal surfaces: Color to RGB 44/152/163, Transparency from ~0.08 to 0, Reflectance from 0 to ~0.08; material, size and position unchanged |
| Planting | Four reused BougainvilleaPlanter models, 12 MeshParts total |
| Canal details | Eight small static ripple Parts, 3 × 0.012 × 0.07 studs, half-transparent, no shadows |
| Studio organization | One new folder; no runtime scripts |

Total changes to pre-existing new-environment objects: **148 properties: 134 Color, seven Transparency, seven Reflectance**. No Enum.Material values needed changing: the existing shared materials were already consistent and their enum names were verified in Studio.

Color families applied where the corresponding material groups exist: cream 245/231/207; terracotta 214/132/96; wood 155/113/77; leaves 76/148/93; flowers 222/101/158; dark metal 55/77/76; bank risers 231/218/196. Exact paths and original values are in **polish-before-and-plan.json**, written before mutation. **polish-applied.json** records actual assigned values.

New planter final pivots:

| Path below Workspace.CanalTownAssembly.PolishPhase7 | X | Y | Z |
| --- | ---: | ---: | ---: |
| SupermartWestPlanter | -162 | 1.42 | -78 |
| SupermartEastPlanter | -142 | 1.42 | -78 |
| KainanWestPlanter | -18 | 1.42 | -78 |
| KainanEastPlanter | 2 | 1.42 | -78 |

These flank the decorative businesses and leave their front centers open. Initial placement at y=0.45 was visibly buried in the original Street. A raycast measured its surface at y=1.4; only these four newly created models were raised by 0.97 studs. The before/after pivots are retained in **planter-seating-correction.json**. Earlier planting and completed buildings were not repositioned.

Ripple paths are WestRipple1–4 and EastRipple1–4 below the same folder. West X=-183, east X=21; each side uses Z=-86, -18, 74, 164; Y=1.477. RGB 122/196/192, Transparency 0.5, SmoothPlastic.

Every new part is anchored, non-colliding, non-touchable and non-queryable. The four existing bridges remain **visual assets with no new walking collision**. No bridge traversal is claimed.

Current assembly: 221 BaseParts, 67 Model instances including nested models, zero scripts. Workspace: 3,335 BaseParts, +20 from Phase 6 (about 0.6%). Four planter instances reuse the existing three-mesh template; no new mesh imports, exports, textures, dependencies or asset uploads.

## Before / after evidence

Same requested camera positions and look targets were used. Before images are 767 × 389; final desktop captures are 1407 × 620 after the Studio window/viewport changed during testing. Compare content and placement, not pixels.

| View | Before | Final |
| --- | --- | --- |
| East neighborhood | [Before](before-east.png) | [After](after-east.png) |
| Supermart and canal | [Before](before-supermart.png) | [After](after-supermart.png) |
| Protected shop avenue | [Before](before-shops.png) | [After](after-shops.png) |

Additional views: [Kainan](after-kainan.png), [town overview](after-overview.png), [museum approach](museum-edit-approach.png), [warehouse approach](warehouse-edit-approach.png).

The palette change is restrained. Original tall blank facades, remaining draft annotations and existing landscaping still dominate some views. No attempt was made to conceal them through original-content changes.

## Navigation, interactions and sightlines

Read-only checks used the actual plot Floor transforms, CustomerPath markers, benches, and expansion-template pivots from PlotService. No expansions were bought or cloned into gameplay plots.

- **All six shops:** sampled 36 route segments, with a conservative 1.5-stud horizontal clearance and vertical envelope around the customer points. No new-environment bounding-box overlaps found.
- **All six doorway sightlines:** Exit-to-Door samples found no added-environment overlap.
- **All six Bench1 areas:** expanded bench envelopes found no added-environment overlap. Operating restoration at a bench was not tested.
- **Ten original street benches:** expanded bounding boxes also found no added-environment overlap. Existing duplicate Bench names are distinguished by world positions in navigation-with-street-benches.json; no bench was renamed or changed.
- **All twelve expansion envelopes:** BackRoom and Showroom transformed using the existing PlotService placement convention; no added-environment bounding-box overlaps found.
- **Museum approach:** conservative new-environment check clear. Desktop movement eventually reached the pedestal area; pressing E opened Collection Book. [Actual desktop result](desktop-museum-open.png).
- **Warehouse approach:** a conservative bounding box flagged WarehouseTrim.Metal along a Z-axis test. The group mesh spans a much larger area than its actual bars. In the phone-emulated client, normal-speed character_navigation reached the west approach, 6.314 studs from the counter, and E opened Supply Board. [Actual result](phone-supply-open.png). No crate was purchased.

These are limited checks of introduced visual geometry, not proof that every original route is unobstructed. Customers and shelf approaches were inspected geometrically; no customer spawned during runtime observation, so live NPC traversal/checkout remains untested.

### Actual movement results, including failures

Desktop used Humanoid:MoveTo, without teleporting or changing movement speed, and recorded final positions/timeouts:
- Reached all six shop doorway targets and avenue return points.
- Museum shortcut at Z=80 stopped at existing `Workspace.Environment.Fillers.ANTIQUES5.Body`.
- Museum shortcut at Z=120 stopped near existing props; an original-only raycast intersects `Workspace.Environment.Props.Planter.ShrubTop`.
- Museum route through avenue junction (-80,193) reached the pedestal approach and opened the book.
- Straight warehouse avenue attempt stopped around (-80,-174.39); an original-only raycast identifies `Workspace.Environment.Landmarks.Depot.Body` ahead. The direct desktop warehouse route/prompt was not verified.

Phone emulator:
- Normal-speed character_navigation reached the warehouse west approach and the prompt opened Supply Board.
- A later route toward (6,4.3,145) returned **Path Blocked**, ending at approximately (-3.36,3.59,-133.69). [Actual failed-route screenshot](phone-route-blocked.png). The exact obstacle was not established; an original-only short northbound raycast there found none. This route remains unresolved.
- Navigation-tool success verifies arrival, not every intermediate step. No manual joystick route sweep or bridge walkability test was performed.

Failures were recorded and no original obstacles, routes or gameplay objects were changed. Full raw paths/results: **test-results.json**, **navigation-before.json**, **navigation-after.json**. The proposed-planter overlap entries in the after file include each new planter's own bounding box; they are not route failures.

## Desktop and landscape-phone checks

Two single-client Studio sessions were run. Both booted with 15/15 services and 18 controllers. Captured logs show no game-script errors or warnings. Phone logs also contain two Assistant tooling notices automatically restoring a temporary Scriptable camera to Custom; these are not game-script errors. Programmatic camera views were used during sampling; later screenshots rely on the actual viewport/character view.

- Desktop initial viewport: 767 × 389; later window viewport: 1407 × 620.
- Device selected from the live simulator list: **iPhone 17 Pro, LandscapeLeft**. Game orientation remains LandscapeSensor.
- Phone runtime reported TouchEnabled=true and viewport 750 × 381. Captured simulator image is scaled to 627 × 288.
- Existing ScreenGuis retain CoreUISafeInsets and IgnoreGuiInset=false.
- [Phone spawn/HUD/touch controls](phone-spawn.png) and [phone Supply Board](phone-supply-open.png) render within the captured screen. The existing free-box label is partly clipped at spawn; GUI was left unchanged.
- HUD left buttons measured ~46.66 pixels square; top-right buttons ~43.07 pixels square in reported client coordinates. This is an emulator measurement, not physical touch-size certification.
- Supply Board opened with keyboard E in the phone emulator and closed using the existing close button. Manual touch joystick behavior, all panels, notch behavior at every scale, and physical phones remain untested.
- Multiplayer was not run: the connected MCP tools expose single-client start/stop, without a multi-client server launcher. No second session/client was fabricated.

No developer commands, data resets, purchases, restores, item grants, upgrades or progression transactions were invoked. Normal game profile loading/saving and passive playtime can still occur during Play; the existing profile remained cash=153, level=1, XP=10 in both boot logs. This is not a full saved-data equality audit.

## Measured performance

Graphics setting was Automatic; it was not changed. These are post-polish samples from this Studio computer, not a before/after optimization comparison or real-phone benchmark.

| Sample | Window | Frames | Mean frame time | P95 | Scene analysis |
| --- | --- | ---: | ---: | ---: | --- |
| Desktop initial player view | 8.01 s | 120 | 66.67 ms (~15 FPS) | 67.84 ms | 15,602 triangles / 32 draws |
| Desktop requested town camera | 5 s | 75 | 66.67 ms (~15 FPS) | 68.61 ms | 89,150 triangles / 153 draws |
| Phone emulator requested town camera | 5 s | 75 | 66.65 ms (~15 FPS) | 67.74 ms | 463,208 triangles / 565 draws including shadows |

Phone sample excluding the Shadows pass: **131,904 triangles / 191 draws**. Shadows alone were 331,304 triangles / 374 draws. Desktop sample had no Shadows entry. Automatic graphics/view state differs, so those values are not a controlled device comparison.

Initial desktop CPU frame-time P95 was ~6.52 ms while frame intervals were ~66.7 ms. GPU frame time reported zero and is not usable. A frame cap, focus throttling or another Studio condition is possible, but was not diagnosed. **Performance is not signed off** from these results.

Stats total memory: desktop town sample ~1,910.55 MB; phone-emulator sample ~2,003.20 MB. GraphicsMeshParts memory ~11.49 MB and ~7.91 MB respectively. These are engine client/session readings on the host computer and include more than this new environment; they are not the memory requirement of a real iPhone or an isolated asset-cost estimate.

Raw SceneAnalysisService results and timing samples are in **test-results.json**. No GPU/MicroProfiler diagnosis, sustained session, low-end hardware, thermal test, controlled graphics-level test or multiplayer load test was performed.

## Fresh preservation audit

**preservation-audit.json** was generated after both playtests stopped:

- Original baseline: **5,974 instances, 76,412 selected property comparisons**, plus parents, attributes and tags: **zero differences**.
- Phase 7 before checkpoint: **6,673 instances, 86,619 selected property comparisons**, plus parents, attributes and tags: **exactly 148 allowed appearance changes, zero unexpected differences**.
- 25 new instances: one Folder, four Models, twelve MeshParts, eight Parts; exactly the additions listed above.
- All 52 Phase 6 visibility-manifest target values preserved.
- All twelve completed building/bridge paths, pivots and scales preserved.
- Rejected clock crown parent/pivot preserved in staging.
- All 221 assembly parts pass anchoring and collision/touch/query flags; zero assembly scripts.
- Original 500 × 700 map and 260 × 520 town baseline preserved.

Audit scope: selected readable properties plus parents/attributes/tags across Workspace, Lighting, StarterGui, StarterPlayer, ReplicatedStorage, ServerScriptService, ServerStorage, MaterialService and SoundService. CurrentCamera/CoreGui/editor internals excluded. Only whitelisted numeric appearance assignments use a 0.000001 tolerance for engine float storage (~0.08 reflectance). Original values are compared exactly.

Git: no changes to src, CLAUDE.md or docs/STATUS.md. The existing tracked modification to docs/Item_Model_Briefs.md remains unchanged by this work. All Phase 7 files are isolated in environment-redesign/phase7-20261117; prior checkpoints remain intact. Authoring .luau files are inert records outside Script Sync, not inserted game scripts.

## Remaining decisions and files

No changes outside the authorized scope were applied. Further options requiring separate review:
- Remove/hide remaining annotation GUIs to reduce visual clutter.
- Restyle protected tall facades or original landscaping to integrate them with the new neighborhood.
- Change original obstacles or routes after reviewing the recorded navigation failures.
- Adjust original lights, shadows, graphics/configuration or gameplay content only after a controlled performance diagnosis.
- Add walkable bridge collision only with explicit gameplay/route approval.

Files: asset-manifest.json lists every addition and source; polish-before-and-plan.json is the reversible appearance snapshot; polish-applied.json and planter-seating-correction.json record actual edits; preservation-audit.json and test-results.json hold verification. check-navigation.luau and verify-preservation.luau are read-only audit sources. apply-polish.luau and seat-new-planters.luau are one-time authoring records; do not rerun blindly. desktop-console.txt / phone-console.txt and fifteen PNGs hold evidence.

Studio is back in **Edit mode**, device simulation stopped and default viewport restored. No explicit save, publish, commit or push was performed. Awaiting review before Phase 8.

