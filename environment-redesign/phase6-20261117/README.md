# Phase 6 assembly checkpoint

Status: PARTIAL ASSEMBLY. The original game is preserved. Waiting for a narrow draft-visibility decision before placing the eight buildings and four finished bridges. Phase 7 has not started.

## Live Studio state
- ServerStorage.CanalTownAssetLibrary.Templates: 22 verified imported assets plus a cloned template of the tested Phase 4 bakery.
- Workspace.CanalTownAssembly: 39 placed models, 142 BaseParts, zero scripts.
- Every assembly part is anchored; CanCollide, CanTouch and CanQuery are false.
- Placed: six garden frames, six labeled carts with separate food payloads, two palms, four planters, jeepney, tricycle, ten short rail sections, two bank risers, museum portico, depot canopy and warehouse trim.
- Existing map/GUI/scripts/functional plots/spawns/prompts remain unchanged.
- Workspace part count at this checkpoint: 3,256. Original pre-redesign count: 3,038; +218 / about 7.2%. Templates in ServerStorage do not count as live world geometry.
- No Phase 6 Play/mobile/multiplayer benchmark performed. Edit rendering and numeric property/fit checks only.

## Placed visual evidence
- food-carts.png
- museum-fit.png
- depot-fit.png
- warehouse-fit.png
- dressing-overview.png
- clock-crown-rejected-fit.png shows the rejected additive fit. The crown was returned to staging after this image; the original tower remains unchanged.

## Pending models
ServerStorage.CanalTownAssetLibrary.PendingAssembly contains:
- WestHomeSouth / WestHomeNorth / EastHomeSouth / EastHomeNorth
- PandesalBakery / SariSariStore / Kainan / Supermart
- WestGardenBridge / EastNeighborhoodBridge / WestArrivalBridge / EastArrivalBridge
- ClockCrown (held for poor visual fit against the protected existing roof)

The home clones use scale 0.998 so their paired balcony/roof envelopes fit the approved 24-stud residential area.
Bridge clones use scale 22/22.28 so their railing endposts fit the approved 22-stud span.
Coordinates and full pivot matrices are in assembly-manifest.json.
The clock crown is not required to keep a recognizable clock landmark: retain the original tower rather than forcing an unsuitable overlay.

## Approval needed
The eight Phase 3 building blocks and four Phase 3 bridge blocks occupy the same approved locations as the finished models. Their draft labels also obscure nearby views.
The user explicitly required existing objects to remain unchanged. Accordingly, no draft transparency or label Enabled value has been changed.
Pending question: may only the temporary Phase 3 building/bridge blocks and draft labels be hidden while remaining in place? Original world objects, GUI, plots, scripts, routes and gameplay anchors remain untouched.
If approved, retain the Phase 3 canals, court and routes, hide only superseded masses/labels with a reversible property snapshot, then place the 12 corresponding staged models. This approval does not authorize clock-roof changes, relocation, deletion or new collision.

## Pipeline issue and recovery
1. Packaged the 22 separate asset roots and 91 material meshes into CanalTownAssetLibrary.glb, preserving the individual source exports.
2. First Studio import succeeded, but validation caught missing source rotations on VendorCart.Rubber, StaticJeepney.Rubber and WarehouseLoadingTrim.Cream. Kept all geometry out of the town.
3. Fixed Blender packaging: update evaluated transforms after linking, then bake transforms into copied mesh data. The corrected CanalTownAssetLibrary_r2.glb independently matches all 22 individual exports using transformed actual vertex bounds, not approximate rotated bounding boxes. Evidence: packed-bounds-verification.json.
4. Studio's uploader rejected the corrected revision with AssetUpload failed / HTTP -1 for the three changed meshes. No corrected-library model was inserted.
5. Restored the original GLB node rotations on the three already imported NEW staging meshes, accounting for the Studio import basis. No new mesh upload or original-game modification was required.
6. All 22 staged models then passed size/count checks. The corrected library is ServerStorage.CanalTownAssetLibrary. Its ImportArchive preserves the empty raw import hierarchy; templates hold the configured meshes.
7. Individual verified source exports remain unchanged. Both package revisions are retained. No repeated upload loop, authentication/config changes or destructive recovery used.

## Sources and records
- package_library.py: corrected package authoring source.
- package_library.r1.py: original packaging source checkpoint.
- verify_packed_bounds.py / packed-bounds-verification.json: precise vertex-bound comparison.
- configure-library.luau: original configuration attempt and material definitions; do not rerun blindly.
- correct-library-rotations.luau: one-time correction and verification record.
- assemble-dressing.luau: one-time authoring source for the visible dressing.
- stage-remaining.luau: one-time pending placement source.
- fit-landmarks.luau: initial four-kit fit trial; the crown was subsequently returned to staging.
- assembly-manifest.json: authoritative current placements, pending models and integrity result.

These .luau files are inert authoring records outside src; no game scripts were inserted. They include duplicate guards and are not runtime systems.

## Integrity result
5,974 original instances across protected content roots, 76,412 selected property comparisons plus parent, attributes and tags: zero detected differences.
The test covers selected readable properties on Workspace, Lighting, StarterGui, StarterPlayer, ReplicatedStorage, ServerScriptService, ServerStorage, MaterialService and SoundService.
CurrentCamera/CoreGui/editor internals are outside that preservation scope. Capture tooling temporarily positions the viewport camera.
This is not proof of full runtime functionality. Test museum/supply prompts, six plots, expansions, customers, restoration and GUI after the visual assembly is complete, then do phone and multiplayer checks.

No original objects were moved/hidden/deleted, no existing files overwritten, no src/config/GUI changes, no dependencies, no commit/push, and no explicit Save/Publish action in Phase 6.
Existing docs/STATUS.md remains untouched under the user's preservation rule; this sidecar records progress.

