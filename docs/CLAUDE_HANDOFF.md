# Dusty Finds — Claude continuation handoff

Prepared: 2026-11-22. User: Dwayne, Dev 2 (Restoration & Items).

This is a continuation checkpoint, not a replacement for CLAUDE.md or permission to broaden the task. Recheck current files and Studio before acting. Do not restart completed work.

## 1. Read first

Read CLAUDE.md fully, docs/STATUS.md, docs/07_Onboarding.md, and the relevant sections of docs/03_Architecture.md and docs/04_Team_Roadmap_MVP.md. For restoration, also read docs/Restoration_Contract.md, docs/Item_Model_Contract_DRAFT.md, current Config.Items and Config.Economy.

Some documents retain historical statements about missing restoration, old map layouts, or proposed remotes. Distinguish implemented code, recorded tests and proposals; do not silently treat a proposal as an implemented interface.

## 2. Project and ownership

Dusty Finds: Restore & Sell is an existing Roblox restoration/shop game built by three beginners. Its loop is obtain a box, discover an item, restore it, then sell or display it. Team Create contains the live world, models and GUI; Git contains source and documentation.

| Person | Responsibility |
| --- | --- |
| Ace, Dev 1 | Systems, data, economy, contracts and integration; makes code commits. Ask before changing his services. |
| Dwayne, Dev 2 | Restoration interactions, local bench view and item models. |
| Sean, Dev 3 | World, customers and GUI. Ace assigned Dwayne the specific Restoration presentation improvement described here. This is not permission to edit all Sean-owned screens. |

The server owns inventory, cash, quality, progression, rewards and saving. Clients handle input, camera, visuals and sounds. Do not fake completion or alter saved state to pass a test.

## 3. Preserve the workspace

Workspace: C:\Users\dwens\dusty-finds

At this handoff inspection:

- Branch: dwayne/restoration; HEAD: 2e540bafa6e412f0efa277e836b76ffa1166cecc.
- Modified tracked files: docs/Item_Model_Briefs.md, docs/STATUS.md and src/Client/Controllers/RestorationUIController.luau.
- Untracked work includes Blender model scripts, environment-redesign/, stage4 evidence, integration backups/review records and root Shared/.
- These changes belong to ongoing work. Do not discard, stage or commit them indiscriminately.
- Retain the existing stash and all backups. Do not apply/drop the stash or use reset, clean or checkout against src/.
- No commit, push, force-push or publish is authorized by this handoff.

Earlier reviews used origin/ace/canal-town at da450d6b047541db376960f2b0faabfe52d1ed4c. That is a historical comparison, not proof of today's remote tip. The local checkout and Studio have differed substantially. Do not pull or sync older source over newer Studio work merely to make hashes match. Inspect first and preserve unrelated edits.

## 4. Studio and the narrow sync authorization

Shared place: Dusty Finds: Restore & Sell, place ID 113871213495650.

Discover the current Studio session ID each time. Historical PlaceVersion metadata has disagreed with team-reported versions; inspect actual source and assets instead of trusting a version number alone. This handoff did not perform a fresh Studio inspection.

Only this single ModuleScript mapping was approved and previously verified:

| Studio instance | Disk file |
| --- | --- |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController | C:\Users\dwens\dusty-finds\src\Client\Controllers\RestorationUIController.luau |

Recorded state: the ModuleScript is SyncedAsRoot; Client and Controllers are NotSynced. Installed source and editor source matched disk after line-ending normalization. Recheck before editing.

Do not reconnect or synchronize the entire Client folder. Other Studio scripts are newer/different and some exist only in Studio. If a sync dialog includes anything beyond the approved ModuleScript, cancel and explain the scope. Edit scripts through disk/sync, not by overwriting Source through MCP.

## 5. Current feature: Restoration GUI

Approved scope:

- src/Client/Controllers/RestorationUIController.luau.
- Existing StarterGui.Restoration controls: Hint, StepChips/ChipTemplate, Progress/Fill, ExitButton, FinishCard and its existing children.
- The relevant docs/STATUS.md entries and small test-evidence records.

Preserve object names, hierarchy, APIs, server-driven progression and current theme. Do not edit HudController, UiTheme, timing/minigame modules, runner, server services or remotes under this presentation scope.

Implemented and recorded:

- Readable numbered current-step chip; compact completed/upcoming chips.
- Full local progress shows “Finishing this step…” while keeping Exit available. This is not server acceptance.
- Minigame hints remain during partial progress; authoritative resync resets hint and progress.
- Finish-card animations are cancelled on repeat/hide; Reduce effects shows the card immediately at full size.
- GUI layout clears the item and tray better. Recorded Exit size: 76 × 46; Done: 150 × 48.
- During Test, status controls move away from the lower timing controls; other interactions restore the authored footer.

### Immediate next task: narrower landscape review

A review identified possible overlap between Test chips and the HUD XP bar at 640 × 381. That finding was calculated from code and measured HUD bounds, not a recorded rendered failure at that width.

The on-disk DrawStep currently positions Test controls at X scale 0.55, Y scale 0.5 with offsets Hint=-74, Progress=-44, StepChips=-36. This differs from the fixed top-row positions in the saved measurements. A file named before-xp-review.luau also exists. These observations suggest work may already have continued: inspect the current diff and compare against both backups before editing. Do not blindly reapply the earlier fix or assume the current variant passed.

Required next verification:

1. Measure and visually inspect the actual HUD, hint, chips, progress, Exit and timing controls at 640 × 381, 750 × 381 and 1280 × 720.
2. Use the five-step recipe display. Check all relevant rectangle intersections, screen bounds and text fit.
3. Make the smallest responsive presentation-only adjustment if still needed. Keep touch targets, HUD readability and playable bench space.
4. Confirm switching out of Test restores the footer and does not obscure dirt/rust/polish targets or repair-tray pieces.
5. Record exact code revision/hash for measurements and screenshots. Do not let old screenshots imply verification of a newer layout.

This small Restoration-only fix was already authorized. A solution requiring changes to another owner module or a contract requires a concrete proposal first.

## 6. Evidence and limitations

Primary evidence directory:

stage4-evidence-20261119T143146Z/restoration-test-layout/

- measurements.json: isolated client layout/sync measurements for 750 × 381 and 1280 × 720.
- phone.jpg: recorded phone harness capture.
- before.luau: pre-TAP-overlap-fix source.
- before-xp-review.luau: later checkpoint; inspect before deciding which change is pending.

Earlier backups, verified present in a previous session:

C:\Users\dwens\AppData\Local\Temp\DustyFinds-RestorationGUI-ddde46ec\

- before.luau, properties.json and desktop/phone previews.

Recheck availability; temporary files may disappear. Preserve backups, never overwrite them. The evidence directory is untracked. Use repository-relative documentation links and identify the specific JSON/images Ace must commit for links to work on other machines. Do not commit the entire evidence tree or source snapshots blindly.

The recorded harness used real Test controls but sent no server reports and awarded nothing. It verified no TAP overlap at the two recorded sizes, footer restoration and 13 sampled interaction-target centers outside exclusion areas. Center samples do not prove complete touch reachability. Those tests do not establish post-fix normal gameplay.

## 7. Stage 4 remains open

The production restoration path exists: Inventory requests a session; registered interactions report a score/session ID; server-accepted saved stepIndex advances the client; final server state becomes Restored and ItemRestored drives the card. Placeholder fallback still exists and does not count as a real-interaction pass.

Recorded test evidence, not rerun while making this handoff:

- Isolated RestorationCheck: 53/53 in a playerless Studio server with fake players, in-memory fixtures and fake clock. Wipe at 2.9 seconds rejected as tooFast; at 3.0 seconds accepted. This is direct service evidence, not remote-handler testing.
- Earlier logs reportedly contain all four mouse recipe completions and a landscape ToyCar completion. Read the logs before assigning detailed PASS results.
- Normal AlarmClock mouse/touch sessions exercised Scrape, Reassemble and Wind Test, same-UID resume, finish-card stars and saved progress.
- The latest recorded clock, UID 5010d31a-711a-4100-b0a2-de25250e8ff3, finished Restored with 100/100/100, three Mint stars and about $42 value. XP changed 177 → 197. Reduce effects was on for the finish and subsequently restored off.
- Installed UI preserved partial hints, displayed waiting text before saved progression, and supported Exit/Continue. One genuine card dismissal passed.

Still open or blocked:

- Normal gameplay after the latest Test-layout change.
- Genuine same-step rejection/resync UI behaviour.
- Server-confirmed finish with Reduce effects off.
- Repeated finish/dismissal and connection cleanup in normal sessions.
- Touch dragging continuously across GUI boundaries with an active target.
- Any remaining camera, full mouse/touch matrix, multiplayer or physical-device requirements not explicitly evidenced in the logs.

Do not close Stage 4 solely because the GUI looks correct or isolated tests pass.

## 8. Fixture and persistence authorization

Studio uses persistent PlayerData_DEV. A copied place alone is not evidence of isolated data.

Previously authorized: eight non-golden Dirty grants through the existing Studio-only server giveItem command, exactly two each of ToyCar, AlarmClock, Gramophone and TinRobot. Normal restoration rewards/saving and at most one normal shelf placement of a newly restored fixture were authorized.

All eight grants have been used. Latest report says no eligible recorded fixture remains. Verify by UID if needed; do not grant replacements, reset profiles, autoRestore, edit item state or award cash/XP. A new grant requires new explicit user authorization.

For unavailable GUI states, the isolated presentation harness was approved with no server reports, rewards or saved-state changes. Label those results as harness evidence, not full recipes.

## 9. Other project work: preserve, do not expand this task

- Dwayne generated 22 separate Blender item scripts/GLBs and reported importing them. Ace later reported converting them to production Assets.Items models and archiving old greyboxes in ServerStorage.ItemGreyboxArchive. Model colours/materials and real recipe usability need ongoing review. PlushBunny was Needs review for visual quality.
- Numbered loose/socket names (Wheel1/Wheel2, Bell1, Horn1, LeftArm1) have matched functionally in Studio, but conflict with written unsuffixed contract examples. Do not rename or silently amend the contract.
- Environment redesign records exist under environment-redesign/. Phase 6 assembly was reported complete with temporary drafts reversibly hidden. Later environment work is a separate task. Do not move, recolour or alter protected world objects while fixing GUI.
- Preserve Wipe/Polish prototypes, root Shared/, Blender outputs and all unrelated work.

## 10. How to resume

Inspect current Git status, the controller diff, evidence timestamps and the connected Studio source. Summarize what is already finished, then continue the narrow XP-overlap verification/fix without redoing installed features. Reuse the exact approved single-script mapping.

Report what changed, exact tests and observed outcomes, remaining limitations, and relevant STATUS updates. Be concise and explain in beginner-friendly language. Never claim a runtime pass from source review, measurements alone or another developer's report. Do not commit, push or publish.

---

## 11. Original environment redesign master prompt

The following is the user's environment master prompt, retained for reference. Its “FIRST INSTRUCTION” describes the original start of that environment task. It does not restart completed phases, authorize environment changes during the GUI task, or override the later explicit approvals and narrow exceptions recorded above. Resume from the verified current checkpoint and the user's active request. The original broad GUI-preservation rule received a later, specific exception for the approved Restoration GUI work. A reference image is mentioned below but is not embedded in this Markdown; do not assume one was inspected or available.

# DUSTY FINDS — MASTER ENVIRONMENT REDESIGN PROMPT

## ROLE

Act as a senior Roblox environment designer, Blender asset creator, 3D environment artist, and technical level designer.

Your task is to transform the existing Roblox game **Dusty Finds** into a beautiful, polished, immersive Filipino canal town with European-inspired architecture.

You are continuing inside the existing project and Claude CLI session. Use the current repository, tools, project structure, and established workflow. Do not initialize a new project or assume the game is empty.

The goal is a substantial VISUAL ENVIRONMENT REDESIGN, not a game rewrite.

---

## 1. NON-NEGOTIABLE PROJECT SAFETY

The existing game already contains working gameplay systems, scripts, GUI, configurations, assets, and project structure.

**Do not modify existing gameplay functionality.**

Never rewrite, refactor, rename, delete, move, replace, or reorganize existing:

- Scripts, LocalScripts, or ModuleScripts.
- RemoteEvents, RemoteFunctions, or networking.
- Inventory, collectibles, progression, saving, or DataStores.
- NPC logic, tools, prompts, player controls, or spawn systems.
- GUI, interfaces, game settings, or project configuration.
- Existing objects or assets that may be referenced by scripts.

You may inspect existing code in read-only mode to understand dependencies. Inspection does not grant permission to modify it.

Additional rules:

- Preserve the existing GUI exactly.
- Prefer adding new assets over replacing existing ones.
- Keep new environment work in clearly named folders.
- Do not install dependencies or change configurations without permission.
- Do not overwrite original files.
- Back up relevant work before changes.
- Never run destructive Git commands, reset the project, or discard existing changes.
- If a visual change might affect gameplay, stop and ask first.
- If something fails, diagnose and report before attempting risky recovery.

**The existing game must remain functional throughout the entire process.**

---

## 2. CREATIVE DIRECTION

Create a distinctive Filipino canal town with European-inspired architecture.

The town must feel:

- Modern, tropical, colorful, and welcoming.
- Charming, lively, and visually memorable.
- Strongly Filipino in identity and atmosphere.
- Inspired by European canal-town layouts without looking like medieval Europe or a copy of Venice.
- Designed specifically to look excellent inside Roblox.

Filipino culture must be integrated naturally throughout the environment, not added as a few decorative props.

### Filipino elements

Use appropriate examples such as:

- Sari-sari stores and Filipino bakeries.
- Taho, halo-halo, fishball, barbecue, banana cue, and turon vendors.
- Malunggay pandesal cart.
- Jeepneys and tricycles as static decorations.
- Capiz-inspired windows and Filipino residential details.
- Bougainvillea, tropical plants, palm trees, and local landscaping.
- Fiesta banners, Filipino signage, basketball court, and neighborhood plaza.
- Familiar Filipino businesses and community spaces.

### European-inspired elements

Use:

- Beautiful canals and waterfront promenades.
- Stone pedestrian bridges.
- Pastel-colored buildings.
- Balconies, arched windows, and decorative railings.
- Terracotta-inspired roofs.
- Courtyards, plazas, and attractive street lamps.
- A recognizable clock tower and architectural landmarks.

Blend both influences into one coherent town.

Avoid medieval castles, excessive old-world decorations, generic European streets, and overly realistic architectural complexity.

---

## 3. MAP REQUIREMENTS

The intended map footprint is approximately **480 × 480 studs**, centered around the existing map.

Use coordinates from approximately -240 to +240 on X and Z only if they match the current project. Inspect the existing map before changing dimensions or layout.

The environment should contain:

- Main entrance and entrance gate.
- Central plaza.
- Clock tower.
- Museum.
- Warehouse.
- Depot or station.
- Six distinct shops.
- Residential buildings.
- Waterfront buildings.
- Parks and courtyards.
- Canal network and pedestrian bridges.
- Filipino businesses and vendor carts.
- Additional landmarks and decorative spaces.

### Shop placement

The six shops must be distributed naturally across different streets, neighborhoods, plazas, and canal areas.

**Never group all six shops together, place them in two rows, or create an obvious shopping district.**

Each shop should have its own visual identity and surroundings.

### Warehouse placement

Keep the warehouse visually separated from the main shopping areas where practical.

Aim for approximately 150–200 studs of separation when the existing layout allows it. Measure actual distances and walking accessibility rather than forcing an arbitrary position.

### General layout

Create an interesting, navigable town with:

- Multiple streets and pathways.
- Logical connections between neighborhoods.
- Attractive canal-side views.
- Varied building heights and silhouettes.
- Good sightlines and recognizable landmarks.
- Enough open space to prevent visual clutter.

Do not compromise existing gameplay routes, spawn locations, or interactions.

---

## 4. SPECIAL BUSINESS CONCEPTS

Create two separate visual concepts for each of these businesses:

**Jollibee**

1. Recognizable brand-inspired concept.
2. Original fictional Filipino fast-food alternative.

**Go Save Supermart**

1. Recognizable brand-inspired concept.
2. Original fictional Filipino supermarket alternative.

Present the concepts for approval before fully producing the selected versions.

Do not use official logos or protected branding unless their use is authorized and appropriate. Fictional alternatives must have original names, logos, and visual identities.

---

## 5. ROBLOX VISUAL QUALITY

The final environment must look like a polished Roblox game, not a photorealistic Unreal Engine render.

Use:

- Stylized low-to-medium-detail geometry.
- Clean silhouettes and readable forms.
- Carefully selected colors and materials.
- Consistent architectural proportions.
- Attractive lighting and shadows.
- Efficient meshes and simple collision.
- Appropriate textures and limited material complexity.

Use materials supported by the actual Roblox project and current tools. Verify material names instead of assuming they exist.

Prioritize mobile and desktop performance.

Avoid excessive polygon counts, unnecessary decorative objects, oversized textures, and duplicated assets.

---

## 6. BLENDER + ROBLOX WORKFLOW

Use the existing Blender and Roblox integration available in this project.

Do not assume a particular sync tool or install additional dependencies without approval.

Use a hybrid workflow:

**Blender**

- Create reusable buildings, architectural details, carts, props, and other suitable assets.
- Keep assets separated into logical models.
- Use consistent scale, pivots, origins, naming, and material conventions.

**Roblox Studio**

- Assemble the environment.
- Build or arrange terrain, roads, sidewalks, canals, water, bridges, and landscaping.
- Import and position Blender assets.
- Apply Roblox materials, lighting, and final environment polish.

Do not combine the entire town into one mesh.

### Mandatory export test

Before producing assets in bulk:

1. Create one representative building in Blender.
2. Export it using the actual available workflow.
3. Import it into a safe test location in Roblox.
4. Check scale, orientation, pivot, materials, textures, transparency, collision, and performance.
5. Compare the result in Roblox Studio and, where possible, the actual Roblox client.

Report any problems and propose solutions.

**Wait for approval before mass-producing assets.**

---

## 7. EXECUTION PLAN

Work in the following order. Do not skip approval checkpoints.

### PHASE 1 — Inspect

Perform a read-only inspection of the existing project.

Identify:

- Project structure and current state.
- Existing gameplay-critical systems.
- Existing map dimensions and layout.
- Current assets and environment.
- Available Blender and Roblox tools.
- Existing export/import or synchronization workflow.
- Technical limitations and potential risks.

Do not modify anything.

Deliver a concise inspection report and wait for approval.

### PHASE 2 — Design

Create a complete town layout and environment blueprint.

Include:

- Main landmarks.
- Canal routes and bridges.
- Street and neighborhood layout.
- All six shop locations.
- Warehouse location.
- Residential and commercial areas.
- Filipino cultural details.
- Building styles and color palette.

Show how the six shops are distributed and explain the warehouse separation.

Present the layout for approval before building.

### PHASE 3 — Blockout

Create a simple environment blockout using the approved layout.

Focus on proportions, navigation, spacing, landmarks, and overall composition.

Do not spend time on detailed decorations yet.

Present the blockout for approval.

### PHASE 4 — Export test

Build and test one representative Blender asset inside Roblox.

Verify the complete pipeline and report the results.

Wait for approval.

### PHASE 5 — Asset production

Produce buildings and environment assets in organized batches.

Prioritize:

1. Main landmarks.
2. Six shops.
3. Warehouse and depot.
4. Residential and waterfront buildings.
5. Filipino businesses.
6. Vendor carts and street props.
7. Architectural details and decorations.

Create reusable assets and avoid unnecessary variations.

Present special business concepts before fully producing them.

### PHASE 6 — Roblox assembly

Assemble the approved environment using the existing project workflow.

Preserve existing gameplay objects and references.

Add new assets in organized folders. Do not replace existing systems.

### PHASE 7 — Polish and testing

Improve:

- Lighting and atmosphere.
- Material consistency.
- Landscaping.
- Street details.
- Canal presentation.
- Building variation.
- Environmental storytelling.
- Overall visual composition.

Test the environment for performance, navigation, visual quality, and compatibility with existing gameplay.

### PHASE 8 — Final audit

Verify:

- Existing gameplay scripts remain unchanged.
- Existing GUI remains unchanged.
- Existing project configuration remains unchanged.
- No existing gameplay systems were broken.
- New assets are organized.
- No unnecessary duplicates were created.
- The environment performs appropriately.

Provide a final change report.

---

## 8. EFFICIENCY AND CHANGE CONTROL

Work efficiently. Avoid unnecessary analysis, repeated planning, excessive asset variations, and needless token usage.

Before creating anything:

- Check whether an appropriate asset already exists.
- Reuse existing resources when safe.
- Prefer modular, reusable designs.
- Use shared materials and a consistent asset naming convention.
- Work in small, logical batches.
- Save progress at meaningful checkpoints.

Maintain an asset manifest containing new assets, source files, exports, and their intended locations.

After each phase, report:

- What was completed.
- Files created or modified.
- Roblox objects added, moved, replaced, or deleted.
- Any issues or limitations.
- What requires approval next.

Review Git status and changes regularly.

Do not commit, push, reset, or discard changes without explicit permission.

If you encounter uncertainty, missing tools, failed exports, or potentially destructive operations, stop and explain the issue instead of guessing.

---

## 9. COMMUNICATION RULES

Be practical, concise, and technically accurate.

Do not overwhelm the user with unnecessary explanations.

Do not ask for approval for every tiny decorative decision. Use good professional judgment within the approved design.

However, always request approval before:

- Changing existing gameplay-related objects.
- Changing map dimensions.
- Mass-producing assets after the export test.
- Moving forward past the specified approval checkpoints.
- Performing potentially destructive operations.

Do not claim something works until it has actually been tested.

---

# FIRST INSTRUCTION

Begin with **PHASE 1 ONLY**.

Inspect the existing Dusty Finds project in read-only mode.

Do not create, edit, move, rename, delete, overwrite, import, export, or configure anything.

Return a concise but complete inspection report covering the project structure, existing map, gameplay-critical dependencies, available Blender/Roblox workflow, and technical limitations.

Then STOP and wait for my approval.

**Remember: Preserve the existing game. Redesign its world. Do not rewrite the game.**
I'm also providing a reference image for the Dusty Finds environment. Use it to understand the intended visual direction, town atmosphere, and general layout. Treat it as inspiration, not an exact blueprint. The master prompt and the actual existing Roblox project take priority. Adapt the design to the real map dimensions and preserve all existing gameplay systems and objects.
