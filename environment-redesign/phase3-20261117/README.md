# Phase 3: visual blockout — 2026-11-17

Approved scope: additive visual blockout only. No existing Roblox object relocation, recoloring, deletion, replacement, or configuration changes.

## Studio result
- Place: Dusty Finds: Restore & Sell, 113871213495650, reported place version 137.
- New root: Workspace.CanalTownRedesign.
- 64 new BaseParts; 125 descendants, plus the root Folder.
- Every new part: Anchored=true; CanCollide=false; CanTouch=false; CanQuery=false.
- No scripts, prompts, remotes, or ScreenGuis added.
- Seven rectangular water segments form the approved side canals and northern connection.
- Four visual bridge masses, four home masses, bakery, sari-sari store, two pending business concept masses, half-court, six route strips, and nearby-only world labels.
- All new parts remain inside the existing town bounds X -210..50 / Z -245..275.
- Baseplate remains 500 x 700; town mat remains 260 x 520.
- The existing six shops and all existing landmarks remain fixed.
- No save/publish action was issued. This work exists in the connected shared Studio place; this is not a saved .rbxl backup.

## One design correction
The Phase 2 half-court envelope overlapped future west-shop expansion space. The NEW court marker was moved to X -172..-144, Z -144..-108. No existing object was moved. P2's annotation is now Barangay Walk; the court sits in the southern neighborhood.

## Evidence
- overview.png: oblique whole-town view.
- top-down.png: overhead view; north (+Z) is toward the RIGHT in this capture.
- integrity-and-manifest.json: paths, positions, sizes, and collision flags for every new part, plus the integrity result.
- backups/script-sources.before.json: pre-change source backup of all 76 readable script containers; not a full place backup.
- build-blockout.luau: inert authoring source OUTSIDE src. Creates only the new folder. It refuses duplicate construction and requires the captured in-memory baseline. It is not a production game script or an automatic replay tool.

## Preservation check
Captured 8193 existing instances before construction. Compared 80969 selected readable properties, parent references, attributes, and tags after construction:
- Existing differences: 0.
- Additions outside the blockout folder: 0.
- Unsafe or out-of-bounds new parts: 0.
- New scripts: 0.

The check excludes CurrentCamera and CoreGui. Capture tooling temporarily positions the edit viewport camera. No gameplay bench cameras were changed. This is a property-level integrity check, not proof of runtime functionality.

## Limitations
- Visual blockout only: massing and spacing, not finished Filipino architecture.
- Bridge decks and route strips have no collision. They are not validated walking surfaces.
- Water is a shallow visual overlay above retained ground and Street; no excavation, swimming, or real canal depth.
- Existing rows of shops, original facades, workbench horizon, lighting, and all GUI remain.
- Business names/brands are not selected; there are no official logos.
- No Blender production, exports, imports, playtests, navigation tests, or device benchmarks were performed.
- Existing documentation was preserved; this sidecar records the phase instead of editing docs/STATUS.md.

## Next approval checkpoint
Review the blockout before Phase 4. Proposed Phase 4 asset: one 24 x 20 stud bakery building with capiz-inspired windows and a simple terracotta roof. Test scale, orientation, pivot, materials, transparency, import behavior, and collision in a safe approved location. No mass production until that test result is approved.

