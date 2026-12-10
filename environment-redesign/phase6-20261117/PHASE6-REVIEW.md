# Phase 6 approved assembly — review checkpoint

Status: approved placement completed; stopped before Phase 7. This report supersedes the partial state described in README.md without overwriting that earlier checkpoint.

## Hidden drafts (preserved in place)

The pre-change snapshot was written to draft-visibility.before.json before any Studio mutation. It records all 52 exact instance paths, original/target visibility, parent paths, part transforms/sizes, and the twelve staged placements. approved-assembly-changes.json records the 40 actual visibility changes and twelve reparentings.

Building draft prefix: `Workspace.CanalTownRedesign.Neighborhoods.`
For each of the eight rows below, only `.BuildingMass.Transparency` and `.RoofMass.Transparency` changed from 0 to 1, and `.Label_Anchor.BlockoutLabel.Enabled` changed from true to false. The transparent label anchors remained at Transparency 1.

| Draft model suffix | Placed building | Pivot X, Y, Z |
| --- | --- | --- |
| WestHomes_South | WestHomeSouth | -152, 0.45, 88 |
| WestHomes_North | WestHomeNorth | -152, 0.45, 100 |
| EastHomes_South | EastHomeSouth | -8, 0.45, 88 |
| EastHomes_North | EastHomeNorth | -8, 0.45, 100 |
| PandesalBakery | PandesalBakery | -160, 0.45, 122 |
| SariSariStore | SariSariStore | -2, 0.45, 122 |
| FastFoodConcept | Kainan | -8, 0.45, -94 |
| SupermarketConcept | Supermart | -152, 0.45, -94 |

Bridge draft prefix: `Workspace.CanalTownRedesign.Bridges.`
For each of the four rows below, only `.Deck_VisualOnly.Transparency`, `.RailNorth.Transparency` and `.RailSouth.Transparency` changed from 0 to 1, and `.BridgeLabel_Anchor.BlockoutLabel.Enabled` changed from true to false. The transparent label anchors remained at Transparency 1.

| Draft/model suffix | Pivot X, Y, Z |
| --- | --- |
| WestGardenBridge | -183, 1.47, 118 |
| EastNeighborhoodBridge | 21, 1.47, 118 |
| WestArrivalBridge | -183, 1.47, -122 |
| EastArrivalBridge | 21, 1.47, -122 |

Total: 28 temporary parts hidden, 12 draft labels disabled, 12 already-transparent anchors unchanged. No draft was moved, renamed or deleted. Other draft canals, routes, half-court and annotation labels remain unchanged.

Reversal: restore only the 40 changed properties to their `before` values from draft-visibility.before.json. To reverse placement, reparent the same twelve models to their recorded original parent; transforms and scales have not changed. Do not blindly rerun the authoring scripts.

## Placed objects

The eight building models now reside under `Workspace.CanalTownAssembly.Buildings`; the four bridge models reside under `Workspace.CanalTownAssembly.Bridges`. These are the same staged instances, reparented without changing their pivots or scales. Only those two destination folders were created in Studio.

The twelve models contain 59 BaseParts. All are anchored with CanCollide, CanTouch and CanQuery false. This is visual geometry: the bridges provide no new walking collision or gameplay crossing. Existing walking routes remain unchanged.

The four homes retain scale 0.998; bridges retain scale 22/22.28. All twelve bounding boxes fit the approved footprints (0.02-stud numeric tolerance). Full pivots, dimensions and test results are in final-integrity-check.json.

`ServerStorage.CanalTownAssetLibrary.PendingAssembly.ClockCrown` remains staged with unchanged parent and pivot. No tower or original roof was changed.

Current assembly totals: 201 BaseParts, 63 Model instances including nested models, zero scripts. Workspace has 3,315 BaseParts, up 59 from the previous checkpoint. This is an object count, not a performance benchmark.

## Preservation and placement verification

- Original baseline: 5,974 instances across protected roots; 76,412 selected property comparisons plus parent, attributes and tags; zero differences.
- Immediate pre-change checkpoint: 6,671 instances; 86,615 selected property comparisons plus parent, attributes and tags. Exactly 40 allowed visibility changes and 12 allowed model reparentings; zero unexpected differences.
- Only two new Studio instances: Buildings and Bridges folders.
- All 52 recorded visibility values match the intended final state; recorded draft transforms and sizes unchanged.
- All twelve paths, pivots, scales and footprint checks pass.
- All 201 assembly BaseParts pass the four requested safety flags.
- Original content, six functional shop plots, gameplay anchors, routes, scripts, GUI, lighting and selected configuration properties remain unchanged. The original 500 × 700 map and 260 × 520 town baseline remain unchanged.
- Child-instance reference paths were normalized across the authorized model reparentings during comparison; this avoids treating a child named Text as a changed Text property.
- Git check: no src changes. The pre-existing tracked change to docs/Item_Model_Briefs.md remains; this task did not edit it. Other existing untracked work remains untouched.

Scope: selected readable properties across Workspace, Lighting, StarterGui, StarterPlayer, ReplicatedStorage, ServerScriptService, ServerStorage, MaterialService and SoundService. CurrentCamera/CoreGui/editor internals are excluded; screenshots temporarily position the viewport camera. This is not an exhaustive runtime proof.

## Visual evidence and limitations

Captured and inspected Studio Edit-mode views:
- assembly-overview.png and assembly-top-down.png
- west-neighborhood.png and east-neighborhood.png
- supermart-placed.png and kainan-placed.png
- bridge-placed.png (foreground tree partly obscures this close view; the east-neighborhood image shows an unobstructed bridge)

Visual checks confirm the new buildings/bridges render at their recorded sites without the superseded draft masses or their own labels. Generic KAINAN and SUPERMART/SULIT signage uses no official logos. Protected original large buildings and remaining draft annotations are still visible; the town has not received Phase 7 polish.

Not performed in this checkpoint: Play/client gameplay tests, museum/supply interactions, shop progression, restoration, multiplayer, mobile-device checks, frame-time or memory benchmarks, or live-client bridge/navigation testing. Visual inspection and property checks do not establish those results.

## Files and next checkpoint

Created in this continuation:
- draft-visibility.before.json — reversible pre-mutation manifest
- finish-approved-assembly.luau — one-time authoring record outside src
- approved-assembly-changes.json — actual mutation log
- verify-final-assembly.luau — read-only audit source
- final-integrity-check.json — audit output
- assembly-final-manifest.json — current state supplement to the earlier assembly-manifest.json
- this report and seven screenshots listed above

Earlier files and the previous checkpoint remain intact. No commit, push, publish, dependencies, configuration change or explicit Save action was performed. Review this Phase 6 result before authorizing Phase 7.

