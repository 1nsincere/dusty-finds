# Phase 4: one-building pipeline test

Status: Blender export and Studio edit/client checks completed. Waiting for user review; NO bulk asset production authorized.

## Artifacts
- pandesal_bakery.py: new standalone Blender authoring source, outside src.
- r2/PandesalBakery_Pilot.blend: editable Blender scene.
- r2/PandesalBakery_Pilot.glb: tested export, 112,876 bytes.
- r2/blender-preview.png: inspected Blender preview.
- r2/blender-report.json: source mesh counts, bounds, material colors and alpha.
- configure-import.luau: inert authoring record of changes to the newly imported pilot only.
- studio-front.png / studio-close.png: edit-mode rendered evidence.
- studio-client.png: running Studio CLIENT rendered evidence.
- phase4-report.json: imported mesh IDs and properties, raw import observations, short client sample and classified integrity check.

## Studio location
Workspace.CanalTownPipelineTest.PandesalBakery_Phase4Pilot
Ground-centred pivot: (80, 0.05, 122).
This is on the existing workbench, outside the town mat, away from functional plots and the Phase 3 bakery blockout. No existing model was replaced. Existing map dimensions and town footprint remain unchanged.

## Results
- Source: 24 x 20 footprint, 13 high; 12 material groups, 1,900 triangles.
- Imported: X 24.000002, Y 13.000001, Z 19.996088 studs. About 0.004 stud depth difference.
- Ground pivot retained: lower bound Y approximately 0.05 after placement.
- Blender +Y front became Studio +Z, confirmed by the sign and door positions and rendered front view.
- Raw import: gray Plastic, opaque, default collision enabled. Blender diffuse colors and alpha were not carried into usable Roblox part properties.
- Applied colors/materials/transparency by the imported material-group parent names, only on the NEW pilot.
- Capiz: SmoothPlastic, transparency 0.28. Door glass: Glass, transparency 0.65.
- 12 meshes anchored, CanCollide=false, CanTouch=false, CanQuery=false; zero scripts.
- No image textures or SurfaceAppearances. Roof uses Roblox ClayRoofTiles.
- Preview/render comparison: footprint and silhouette retained; Studio materials add stronger roof/wall texture. Doors and capiz are visibly translucent. Side/back walls remain simple pilot geometry.
- Sign letters contribute 1,112 of the 1,900 triangles; simplify or use suitable in-world signage during later approved production.
- Studio Play: pilot replicated as 12 meshes with expected material, alpha and safety flags; model visibly rendered in client capture.
- Boot Output: 15/15 server services and 18 client controllers. No boot errors appeared in the inspected log.
- Three-second sample at normal spawn: 181 frames / 3.0057 seconds = 60.22 FPS; min/max frame time 8.42 / 24.02 ms. This is NOT an isolated asset cost test, a phone benchmark or a published-server test.
- Edit fetch registry: 12/12 Success. Client registry said None even while the model visibly rendered; that value is not used as proof of failure or remote persistence.

## Failures and diagnosis
1. First Blender run exported a GLB but failed during preview setup because the empty scene had no World. Fixed World creation and preserved the first GLB; rebuilt under r2.
2. Blender emitted a thumbnail-cache write error and an Unable to delete file message. The actual .blend, GLB, preview and JSON report were created; the GLB was independently parsed and its 1,900 triangle count verified.
3. First Studio import with Upload to Roblox enabled failed: AssetUpload failed / HTTP status -1. Studio Output also contained ConnectFail errors. No model was inserted by that attempt.
4. Reconfigured the same single import with Upload to Roblox disabled; it succeeded. This skips saving the reusable model to Toolbox/Asset Manager. It does not imply the underlying meshes have no Roblox asset IDs. The pilot contains 12 rbxassetid MeshIds.

Importer settings used: Import Only as a Model ON; Upload to Roblox OFF for the successful attempt; Import as Package OFF; Add to Workspace ON; Set Pivot to Scene Origin ON; Anchored ON. No import preset was saved and no project/security configuration was changed.
Official setting reference: https://create.roblox.com/docs/studio/importer

## Preservation and limitations
- 8,193 baseline instances; 80,969 selected property comparisons, plus parent/attribute/tag checks.
- Zero detected changes to protected game content, scripts, GUI, lighting or configuration.
- 17 parent-reference differences under Stats, ScriptEditorService and MemStorageService after importer/Play lifecycle are explicitly recorded as Studio-internal references. These were not repaired or modified.
- CurrentCamera and CoreGui excluded from the baseline audit; capture temporarily positions the viewport camera.
- No full gameplay loop, multiplayer, phone performance or published-client checks were performed. This test does not prove the whole game is bug-free.
- No gameplay remotes or test commands were fired; normal game startup did load and save the existing DEV profile.
- No existing local files or Studio art were overwritten. New source/report files in this phase directory were revised while authoring.
- No save/publish, commit, push, new dependency, mass production or existing-object cleanup was performed.
- The full game backup is not a .rbxl file: existing objects were preserved in place, with the Phase 3 source backup and integrity baseline retained.

## Next approval
Review the bakery appearance and the tested pipeline before Phase 5. If approved, produce the first manageable landmark batch. Keep mass production stopped until that approval arrives. Published/mobile performance and any walkable collision remain separate validation requirements.

