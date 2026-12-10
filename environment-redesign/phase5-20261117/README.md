# Phase 5: reusable environment assets

Status: 22 assets produced and reviewed in Blender, including the two brand-inspired business concepts selected by the user. The asset set is ready for Phase 6 review; assembly has not started.

## What changed
All files are NEW under environment-redesign/phase5-20261117.
- build_batch.py: standalone Blender authoring source for four logical batches.
- assets/<AssetName>/<revision>/: individual editable .blend, GLB, PNG preview and geometry/material report.
- verify_and_manifest.py: independent GLB structure/count verification and manifest/gallery generator.
- asset-manifest.json: selected revisions, hashes, materials, source/export paths, candidate coordinates, reuse plans and pending decisions.
- GALLERY.md / gallery.html: review links and a local image gallery.
No existing file, script, GUI, config, dependency, map dimension or Studio object was edited. No import, save/publish, commit or push was performed in Phase 5.

## Produced batches
Landmarks: MuseumPorticoKit, ClockTowerCrownKit, DepotCanopyKit, WarehouseLoadingTrim.
Neighborhoods: ResidentialHome, SariSariStore, ShopGardenFrame.
Props: VendorCart, TahoPayload, GrillPayload, DessertPayload, BreadTrayPayload, BananaCuePayload, FishballPayload, CanalBridge, CanalEdge, PalmTree, BougainvilleaPlanter, StaticJeepney, StaticTricycle.
Businesses: FastFoodBrandInspired and SupermarketBrandInspired. The former uses red/cream with generic KAINAN lettering; the latter uses green/orange with generic SUPERMART/SULIT lettering. No official brand names, logos or mascots were used.
Reuse the already tested Phase 4 bakery; do not generate a duplicate.
Reuse one house design for four homes, one garden frame across six shop identities, and one cart chassis with separate food payloads.
Reuse the existing entrance, plaza, clock faces, fountain, lamps, park and functional shop buildings.

## Verified evidence
All 22 selected previews were opened and visually inspected.
Each GLB was independently parsed: valid GLB 2 header/file length, expected mesh group names/counts, matching indexed triangle count, triangle-mode primitives, zero image textures, and per-mesh counts below 20,000.
Each editable Blender file and PNG exists; each PNG has a valid signature.
Unique asset totals: 20,836 triangles across 91 material-group meshes. Largest individual asset: MuseumPorticoKit at 2,744 triangles. The 20 previously selected GLB hashes still match the saved pre-business manifest.
These are UNIQUE ASSET totals, not the triangle count or draw cost of the assembled town. Repeating assets multiplies geometry/render work.
No Phase 5 file has been imported or runtime-tested. The Phase 4 bakery test validates the general pipeline, not every new asset.

## Corrections found during review
- Depot arches initially crossed the roof and did not meet the posts. Revised the arch spans and depth, retaining each earlier version; final selection r4.
- Clock-crown trim initially floated and preview framing clipped the model. Added connecting rails and corrected preview fitting; selected r2.
- Residential model needed a recognizable door; added one without changing its footprint; selected r2.
- Sari-sari signage capitalization corrected to TINDAHAN; selected r2.
- Added a climbing vine to the shared garden frame; selected r2.
- Canal-edge bars initially stopped short of the coping/top rail; corrected; selected r2.
- Palm fronds used overlapping reversed faces and triggered an invalid-mesh exporter warning. Replaced them with thin closed geometry; selected r2 exported without that warning.
- Reduced large flower blobs to smaller clustered blossoms; planter selected r2.
- Jeepney route sign intersected its roof; lifted it clear and added a chrome belt; selected r2.
- Food displays are distinct: taho pots, halo-halo cups, barbecue grill, fishball pan, banana-cue skewers, and pandesal/turon tray. Malunggay pandesal can use the bread tray with an original sign.
Blender continued to report the known thumbnail-cache write error and cleanup message. Actual GLBs, .blend files, PNGs and reports were created and verified. No system settings were changed to suppress those messages.

## Important placement limits
The four landmark assets are separate EXTERIOR KITS, not replacements for the protected landmark buildings. Candidate anchors are listed in the manifest; they are not installed or guaranteed to fit.
The museum pedestal and warehouse SupplyCounter remain untouched; keep their approaches and prompt sightlines open.
The clock crown may overlap the existing protected roof/finial. Do not install it without a visual fit check and approved resolution of any conflict.
The depot canopy preserves a wide open central span, but still needs forecourt/access checks.
Houses are decorative closed buildings, not traversable interiors.
The six functional shops stay fixed. Their existing rooflines/architecture are reused; shared garden frames and surrounding buildings support their distinct settings. Literal physical distribution of the functional plots remains unresolved under the no-relocation rule.
Do not add new upper-storey/roof parts that defeat the existing roof-hiding controller.
The bridge is visual geometry only. Walkable deck/ramp collision requires separate approval.
Palm/tree, vehicle, railing and cart candidate placements need exact clearance checks against retained objects and approved route widths.
All future imports must remain anchored, CanCollide=false, CanTouch=false, CanQuery=false unless a later collision change is explicitly approved. Apply materials/colors/alpha from the manifest by imported material-group names.

## Selected business concepts
The user selected brand-inspired alternatives without official logos for both businesses.
- FastFoodBrandInspired r2: 20 x 24 x 12.45 studs, 1,021 triangles, 5 material-group meshes. Generic KAINAN sign; red-and-cream quick-service frontage. Revision 1 is preserved; revision 2 lowers a corner trim piece that initially protruded through the roof.
- SupermarketBrandInspired r1: 16 x 24 x 12.05 studs, 2,188 triangles, 8 material-group meshes. Generic SUPERMART and SULIT signs; green/orange value-store frontage and produce displays. The palette is a creative interpretation, not a verified reproduction of Go Save branding.
Both fit their approved Phase 2 footprints exactly, including roofs. Neither has been imported, assembled, or runtime-tested. Both are decorative: no food purchases, remotes, prompts or new business gameplay.
The pre-business source scripts and manifest were copied to *.before-businesses.* checkpoint files before the new work.

## Next steps / tests
1. Review the complete 22-asset set and the reused Phase 4 bakery.
2. Approve Phase 6 assembly separately. No existing-object relocation or walkable collision is authorized by business selection.
3. In an approved Studio staging location, import one asset at a time using the tested pipeline; compare dimensions, ground pivot, orientation, material group names and transparency.
4. Check proposed placement against every retained object, the plot expansion envelopes, customer routes, museum pedestal and warehouse counter. Do not move/hide/delete protected objects to force a fit.
5. Repeat client rendering checks and test PC/phone performance after actual assembly. No claim that these assets are mobile-tested yet.
Existing docs/STATUS.md was preserved under the user's strict rule; this sidecar and manifest record the new work.

