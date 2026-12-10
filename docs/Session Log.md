# Session Log

## 2026-11-22 16:28 +08:00 — Restoration right-side dock

The dock edit was already complete in `src/Client/Controllers/RestorationUIController.luau`. Git status, diff and SHA-256 checks isolated the dock change against `before-active-dock.luau`, which matched the recorded pre-dock hash. The older `before-xp-review.luau` backup was preserved. In Studio place 113871213495650, the installed and editor sources matched disk after line-ending normalization. Only the controller was mapped. Its SHA-256 was `4C7BC11ACE8100384E7222CB48BD9938DD20841DB5E539909EB26B22C4746529`.

Updated [[STATUS]] and `stage4-evidence-20261119T143146Z/restoration-test-layout/measurements.json`. The JSON records each measured pair and the paths to 48 new JPEGs in the adjacent `active-dock/` folder.

**Harness evidence.** The isolated Studio client ran 16 model/step cases at each of 640×381, 750×381 and 1280×720. AlarmClock ran Scrape, Reassemble and Test. ToyCar ran Wipe, Reassemble and Polish. TinRobot ran Wipe, Scrape, Reassemble, Polish and Test. Gramophone ran Wipe, Scrape, Replace, Polish and Test. The harness used local callbacks and disconnected input. It sent no restoration reports and made no grants or saved-state changes.

| Minimum clearance for the six AlarmClock and ToyCar cases | 640×381 | 750×381 | 1280×720 |
|---|---:|---:|---:|
| Restoration controls to active targets | 20.624 px | 61.511 px | 115.763 px |
| Restoration controls to visible HUD, XP and timing UI | 15.290 px | 15.290 px | 8.000 px |
| Exit to any measured model region | 118.287 px | 173.287 px | 337.110 px |

- AlarmClock, ToyCar and TinRobot cleared all active targets. At all sizes the five docked chips used 192 px, text fit, and switching to a non-docked step restored the authored footer positions. Exit measured 76×46 in all 48 captures.
- The installed pointer filter reads live AbsolutePosition and AbsoluteSize on each check. Center probes were blocked at the relocated Hint, Progress and StepChips. Straight segments from Wheel1 and Wheel2 tray centers to their matching socket centers crossed none of those rectangles or Exit at any size.
- Gramophone Replace had six active intersections at each size. Hint and Progress each crossed DecoyA and DecoyB. StepChips crossed DecoyA and Horn1. Exit also intersected the combined model bounding rectangle during Gramophone Wipe, Scrape and Replace. That envelope includes empty space.

**Normal gameplay and Stage 4.** No normal gameplay test ran this session. Stage 4 remains open. An eligible gameplay fixture is still needed to verify the installed dock during play, same-step rejection and resync, a finish with Reduce effects off, repeated finish and dismissal cleanup, and a real touch drag across a control with an active target. Earlier gameplay observations are in [[STATUS]].

**Ace’s decision.** Gramophone Replace uses the authored footer. Decide whether to authorize a Gramophone-specific controller layout trial or ask the model owner to revise the tray placement. Related project scope is in [[04_Team_Roadmap_MVP]].


## 2026-11-22 16:47 +08:00 — Tray dock and Gramophone geometry replay

Verified the starting controller SHA-256 matched the requested 4C7BC11A…46529 before editing. In `src/Client/Controllers/RestorationUIController.luau`, Reassemble and Replace now select the dock by step type. Replace raises Hint, Progress and StepChips by 30 px and Exit by 42 px relative to the existing dock. Test keeps its dock. The remaining step types use the authored footer. Updated [[STATUS]] and `stage4-evidence-20261119T143146Z/restoration-test-layout/measurements.json`. The new controller disk SHA-256 is `E353A7D07143941B7BEAD3B9586DCCD4E5A180A63E3A70D1846A995866CD1DB9`.

**Harness evidence only — offline replay.** Rechecked the previous client harness rectangles at 640×381, 750×381 and 1280×720 for Gramophone Wipe, Scrape and Replace, ToyCar Reassemble, and AlarmClock Reassemble and Test (18 cases). Each had zero positive-area intersections with active targets, measured HUD/XP, and timing UI where present. Gramophone Replace cleared DecoyA, DecoyB, loose Horn1 and its socket by at least 2.498, 2.498 and 37.642 px respectively across the three sizes. Its straight Horn1 center-to-socket segment cleared all four control rectangles at each size. Exit intersected the combined Gramophone envelope during Wipe, Scrape and Replace at each size. The replay used the earlier screen projections and the revised control offsets. No touch drag was performed.

**Blocked live checks.** Studio Play timed out. After reopening, the connector reported no open place. The final revision still needs installed-source verification, fresh client measurements and representative screenshots. ToyCar has no configured Test step or recorded Test baseline, so its synthetic Test regression remains pending. TinRobot was not remeasured. No normal gameplay, reports, grants or saved-state changes in this session.

**Stage 4 remains open.** An eligible gameplay fixture is still needed for same-step rejection/resync, effects-off finish, repeat finish/dismissal cleanup and a real touch drag across a control. No model-owner decision is required by the replay results. Live confirmation is pending.

**Ace’s reduced commit list after verification:** the controller, `docs/STATUS.md`, `restoration-test-layout/measurements.json` under the evidence directory above, and four planned screenshots under its `tray-dock/` folder: `640x381-Gramophone-Replace.jpg`, `750x381-Gramophone-Replace.jpg`, `1280x720-Gramophone-Replace.jpg` and `640x381-AlarmClock-Test.jpg`. Those four screenshots were not captured this session. The session log is outside the commit list.


## 2026-11-22 16:50 +08:00 — Live dock verification blocked at Studio connection

Verified the disk SHA-256 of `src/Client/Controllers/RestorationUIController.luau` as `E353A7D07143941B7BEAD3B9586DCCD4E5A180A63E3A70D1846A995866CD1DB9`. Repeated connector checks returned four Studio sessions, all reporting “Place is not open.” No session ID could be associated with place 113871213495650. The installed/editor comparison, single-script mapping check and fresh client run remain pending. No sync action, gameplay, reports, grants or saved-state changes occurred.

**Offline harness evidence only.** The existing Gramophone Replace replay gives a 2.498 px active-part gap at 640×381. A trial calculation moving Hint, Progress, StepChips and Exit up another 1, 2, 5 and 6 px respectively predicted an 8.498 px active-part gap, 2.667 px minimum HUD clearance and a clear straight Horn1 path. The candidate was not applied or verified live. No new screenshots were captured or inspected. ToyCar has no configured Test step.

**Stage 4 remains open.** Next live checks are Gramophone Wipe/Scrape/Replace, ToyCar and AlarmClock Reassemble, AlarmClock Test and TinRobot at all three viewports, including HUD/XP/timing clearance, text fit, chip and Exit dimensions, footer restoration and screenshot inspection. Normal gameplay still needs an eligible fixture for rejection/resync, effects-off finish, repeat finish/dismissal and actual touch dragging. See [[STATUS]].

**Ace’s commit list after live verification** is the controller, `docs/STATUS.md`, and `measurements.json` under `stage4-evidence-20261119T143146Z/restoration-test-layout/`, plus four planned files in its `tray-dock/` folder: `640x381-Gramophone-Replace.jpg`, `750x381-Gramophone-Replace.jpg`, `1280x720-Gramophone-Replace.jpg` and `640x381-AlarmClock-Test.jpg`. Only this log entry was written during this attempt.


## 2026-11-22 16:55 +08:00 — Live restoration dock verification

**Harness evidence only.** Studio Edit session `f4d02ffb-503e-48d8-a742-57cf133cd211` opened place 113871213495650. The exact disk path mapped to StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController as its own root. Client and Controllers were unsynced. Installed and editor text matched disk after line-ending normalization, and the runtime client copy matched the installed source. Controller SHA-256 was `E353A7D07143941B7BEAD3B9586DCCD4E5A180A63E3A70D1846A995866CD1DB9` before and after the run.

Ran the isolated client presentation harness at 640×381, 750×381 and 1280×720. Each viewport covered Gramophone Wipe, Scrape and Replace, ToyCar Reassemble, AlarmClock Reassemble and Test, and TinRobot Wipe, Scrape, Reassemble, Polish and Test. ToyCar has no configured Test step. All 33 cases cleared active targets and the measured HUD, XP bar and timing UI. Exit measured 76×46, five docked chips measured 192 px, and text fit. All nine explicit transitions from Replace, Reassemble or Test to Polish restored the authored footer positions and anchors.

Gramophone Replace cleared the two decoys, loose Horn1 and its socket by at least 2.498 px on both short screens and 37.642 px on desktop. Its minimum HUD gaps were 3.667 px and 143 px respectively. The straight Horn1-to-socket path cleared all exclusions at every size. Exit intersected the combined Gramophone envelope on Wipe, Scrape and Replace at all three sizes. All 33 captures were visually inspected. Four representatives were retained. The spacing candidate remains offline and unapplied. The live run supersedes the previous replay in measurements.json.

**Stage 4 remains open.** Normal gameplay was not exercised. An eligible fixture is still needed for same-step rejection/resync, effects-off finish, repeated finish/dismissal cleanup and a physical touch drag across a control. The harness sent no restoration reports and made no grants or saved-state edits. No layout decision is pending.

**Ace’s commit list:** `src/Client/Controllers/RestorationUIController.luau`, `docs/STATUS.md`, and under `stage4-evidence-20261119T143146Z/restoration-test-layout/`: `measurements.json`, `tray-dock/640x381-Gramophone-Replace.jpg`, `tray-dock/750x381-Gramophone-Replace.jpg`, `tray-dock/1280x720-Gramophone-Replace.jpg` and `tray-dock/640x381-AlarmClock-Test.jpg`. See [[STATUS]]. Nothing was staged, committed, pushed or published.


## 2026-11-24 13:15 +08:00 — Restoration GUI live source recheck

Studio session `3d8891b0-1e4d-4145-991a-7d4b850c868c` opened place 113871213495650 in Play. Returned it to Edit and confirmed the place ID and mode. The exact controller disk path resolved to StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController as SyncedAsRoot. Client and Controllers were NotSynced. Installed and editor source both matched disk after CRLF normalization. Controller disk SHA-256 was `E353A7D07143941B7BEAD3B9586DCCD4E5A180A63E3A70D1846A995866CD1DB9`. No sync operation was needed. Git reported dwayne/restoration 23 commits ahead of its tracked branch, with HEAD 2e540ba and existing modified and untracked files.

**Fresh harness pending.** Studio Output from the pre-existing Play session reported that Roblox API services were available and profile data would be saved. The installed DataService does not use the ProfileStore mock. No new Play session was started, and no harness restoration reports, grants or saved-state edits were made. The prior 33-case results and four screenshots remain harness evidence only. No fresh captures or measurements were produced. The spacing candidate remains unapplied. ToyCar has no configured Test step.

**Stage 4 remains open.** Fresh verification still needs an isolated Studio client with persistent profile writes disabled, all requested cases at 640×381, 750×381 and 1280×720, and visual review of every new capture. Normal gameplay still needs an eligible fixture for same-step rejection/resync, a finish with Reduce effects off, repeated finish/dismissal cleanup, and a physical touch drag across a control with an active target.

**Ace’s commit list after fresh verification:** `src/Client/Controllers/RestorationUIController.luau`, `docs/STATUS.md`, and under `stage4-evidence-20261119T143146Z/restoration-test-layout/`: `measurements.json`, `tray-dock/640x381-Gramophone-Replace.jpg`, `tray-dock/750x381-Gramophone-Replace.jpg`, `tray-dock/1280x720-Gramophone-Replace.jpg` and `tray-dock/640x381-AlarmClock-Test.jpg`. Only this entry was appended. Nothing was staged, committed, pushed or published.


## 2026-11-24 — Restoration GUI live harness

**Harness evidence only.** Studio session `3d8891b0-1e4d-4145-991a-7d4b850c868c`, place 113871213495650. Only StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController was SyncedAsRoot. Client and Controllers were NotSynced. Installed and editor text matched disk after CRLF normalization. The disk SHA-256 before and after Play was `E353A7D07143941B7BEAD3B9586DCCD4E5A180A63E3A70D1846A995866CD1DB9`. No sync or code change was needed.

Measured and visually reviewed 33 live cases at 640×381, 750×381 and 1280×720. Each size covered Gramophone Wipe, Scrape and Replace, ToyCar Reassemble, AlarmClock Reassemble and Test, and TinRobot Wipe, Scrape, Reassemble, Polish and Test. ToyCar has no configured Test step. The controls cleared active parts and sockets, HUD, XP and timing UI. Exit measured 76×46, text fit, and the five docked chips measured 192 px. The authored five-chip footer measured 232 px and returned to its authored positions and anchors in all 18 transitions. Gramophone Replace cleared active targets by 2.497 px and HUD by 3.667 px on the short viewports, and by 37.641 px and 143 px on desktop. Exit intersected the combined Gramophone envelope in seven cases. No active-target collision required applying the spacing candidate. The second short Play run recaptured AlarmClock Reassemble after preloading the model so the loose bell and socket rendered.

Both Play runs stopped after capture and returned to Edit. Output reported normal PlayerData_DEV load and session end, with cash 136 and level 4 on both loads. No Output suggested a profile mutation. The harness had disconnected pointer input and local callbacks. It started no server restoration session, sent no server reports, and performed no grants, awards, saved item placements or profile edits.

**Stage 4 remains open.** Eligible-fixture gameplay, same-step rejection/resync, finish with Reduce effects off, repeated finish and dismissal cleanup, and a physical touch drag across a control remain pending.

**Ace’s commit list:** `src/Client/Controllers/RestorationUIController.luau`, `docs/STATUS.md`, and under `stage4-evidence-20261119T143146Z/restoration-test-layout/`: `measurements.json`, `tray-dock/640x381-Gramophone-Replace.jpg`, `tray-dock/750x381-Gramophone-Replace.jpg`, `tray-dock/1280x720-Gramophone-Replace.jpg` and `tray-dock/640x381-AlarmClock-Test.jpg`. The session log is outside this list. Nothing was staged, committed, pushed or published.


## 2026-11-24 — Read-only main review

Fetched and independently confirmed origin/main at `9629b6e`, 29 commits after the shared base and local HEAD `2e540ba`. Read CLAUDE, AGENTS, STATUS, Onboarding, the Restoration sections of Architecture and Roadmap, both Restoration and Item Model contracts, and the commit history. Ace integrated bench, item and town systems, and Sean recorded the Studio snapshot and shipped cashier, storage, gallery and town updates. Shop Edit Mode and the proposed RestoreResult remote remain proposals. The implemented server uses session IDs and Notify plus RestoreSession for resync.

Main and local RestorationUIController have the same LF-normalized SHA-256 `49513DB45E197169E151EFF3A6F448610C81AE9C03EEED7E079B19EE61BE17F8`. STATUS needs reconciliation between upstream team updates and the local Stage 4 gameplay and harness records. Main has no changes to Item_Model_Briefs.md since the base and no tracked path collisions with untracked evidence or this log. Stage 4 remains open in local evidence. Only this log entry was appended in the working tree.


## 2026-11-24 — Restoration ticket feasibility (read-only)

Reviewed both finish states and gameplay in https://www.figma.com/design/rqqSVspVMUa8HN86z8drHi/Untitled?node-id=18-2, plus installed Studio Edit instances, the controller, runner and ItemRestored payload. The existing card supports the paper body, stamp, item name, combined stars and grade, one value line and Done. The separate rule, top stripe and independent value columns have no corresponding instances. The event supplies UID, stars and value. ClientState and Items supply the name. Studio TextService measured Oswald and Titillium Web Bold, which the HUD already uses. Gotham SSm Bold is the explicit fallback. Reduce Effects skips the existing pop.

The runner disposes the bench clone and restores the camera when ItemRestored fires. A retained real object needs runner/view work. Read-only projection of finished part bounds across six Bench1 positions found proposed overlaps for 24/26 models at 640×381, 17/26 at 750×381 and 0/26 at 1280×720. CrystalMusicBox, JadeDragonClock, SunIdol and Astrolabe were configured but absent from Studio Assets.Items. Names for all 30 were measured. The GUI uses CoreUISafeInsets. Physical phone cutouts still need checking. Exit is 76×46 and identifiable by its position, shape and label, but shares coral with the current chip and is 2 px below the chip row in the short dock.

Within scope, restyle the existing controls, keep stars and grade together, combine value copy, adapt long names, and preserve Reduce Effects. A retained preview needs coordination with Sean and the runner/view owner. Ace is needed for changes to server data, actions or shared contracts. No Figma or Roblox edits and no Play. Nothing staged, committed, pushed or published.


## 2026-11-24 — Approved Restoration gameplay and repair ticket

Figma: https://www.figma.com/design/rqqSVspVMUa8HN86z8drHi/Untitled?node-id=18-2. Implemented the approved Option A gameplay styling and the centered warm-paper finish ticket. Short hints, coral current chip, teal checks, numbered upcoming chips and a dark Exit use the existing controls. The ticket uses RESTORED!, Oswald Bold and Titillium Web Bold, brass RichText stars and grade, a combined value line, and the existing Done action. Long names use the wrapped name label with a 16 px minimum. The centered 320×230 card crossed the phone HUD, so the approved centered layout uses a 300×174 card on short screens. The normal 0.92-to-1, 0.18 s pop and Reduce Effects behavior passed. The controller SHA-256 is `5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC`. Backup: `before-repair-ticket-20261124T140716376.luau` in the evidence directory, SHA-256 `E353A7D07143941B7BEAD3B9586DCCD4E5A180A63E3A70D1846A995866CD1DB9`.

**Harness evidence only.** Approved single-script mapping and installed/editor match verified. At 640×381, 750×381 and 1280×720, all 267 gameplay cases and 18 long-name/effects cases passed the measured exclusion checks. Minimum active/HUD-or-timing gaps were 2.498/3.667 px on the two short screens and 37.642/8 px on desktop. Seven combined-envelope intersections were recorded separately. Exit held 76×46, five docked chips held 192 px, all 102 footer transitions restored authored geometry, and all text fit. Reviewed all 285 cases, with 32 short-screen captures retaken after meshes loaded. CrystalMusicBox, JadeDragonClock, SunIdol and Astrolabe had no Studio models. CrystalMusicBox was exercised as finish text. ToyCar has no Test. Studio returned to Edit after Play. No production restoration session, reports, grants, awards or saved-state edits.

**Stage 4 remains open.** Sean: review ticket and Exit in the live skin, physical-device safe areas and touch. Ace and Dwayne: eligible-fixture normal play, same-step rejection/resync, effects-off finish, repeated finish/dismissal cleanup and a real touch drag. No server or contract changes were needed. No staging, commit, push or publishing.


## 2026-11-24 — Hardcoded NPC dialogue proposal (read-only)

Read connected Studio Edit place 113871213495650 and the existing origin/main ref 9629b6e. Reviewed TownsfolkController, both NPC configs, the existing townsfolk assets, customer/cashier services and mood-bubble controller, client load order, ProximityPrompts, CLAUDE, STATUS, Onboarding and team ownership. Walkers are local shared-clock models in Workspace.Townsfolk. The existing customer bubble reads CustomerType, Mood and CashierPaid from the replicated customer model. Inspected the existing Directory sign and platform for a Vendor spot.

Proposed one standalone src/Client/TownTalk.local.luau, under StarterPlayer.StarterPlayerScripts.Client.TownTalk, with its own separately approved single-script sync root. Keep Client and Controllers unsynced. The script would own a fixed dialogue/rules table, one nearby local Talk prompt and one reusable static bubble. Do not pause or repath walkers. Repurpose only settled customer reaction text, using existing replicated attributes read-only and preserving the cash, wish and item messages. Sean should approve the local bubble integration or a small hook if needed. No customer server, payment or cashier changes. Reuse the Vendor locally beside Directory.Board, with ground near (-64.5, 8.5, -119) checked in Edit. Validate the spot and route clearance in Play after approval. A persistent anchor would require Sean's World approval.

Open checks after approval: two-client deterministic walkers and local-only triggers, phone and Reduce Effects costs, culling/streaming and respawn cleanup, prompt arbitration at benches/counters, Restoration/HUD/cashier visibility, and unchanged customer/cashier test outcomes. No implementation, sync or Git changes. Proposal only.

Clarification: CustomerNpcService already publishes CustomerType. CustomerUIController currently reads Mood and CashierPaid for reactions, and does not yet use CustomerType to select the line.


## 2026-11-24 — TownTalk Phase 1 implementation and isolated checks

Added only src/Client/TownTalk.local.luau. SHA-256: 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A. It uses one prompt on a local invisible anchor and one static reusable bubble. Ambient lines are keyed to the stable walker index, and the local Vendor clone cycles three guide lines. The guide uses Directory.Board and ground raycasting. Moved the proposed board-relative offset to (7, 0, -3) for a clearer camera approach at (-78.5, 8.55, -119) ground level. No customer dialogue, remotes, server data, source backups or edits to existing scripts, assets or persistent world geometry.

**Play harness only.** The new script was evaluated in Studio client test commands, without writing Studio script Source. Verified native F at 640×381 on the final Guide, text fit, static display, clear HUD/XP in that capture, and zero Guide parts with collision, touch or query enabled or with anchoring off. Earlier isolated probes verified stable walker greetings, movement and intact model children, Guide line sequence and timeout, range cleanup, suppression during bench proximity and Restoration/Cashier visibility, and no Guide or prompt on the server. A locally constructed enabled checkout fixture verified both prompt and bubble were hidden. Physical touch, a true two-client check, full walker population/route parity, respawn/stream-out and live Restoration regression remain pending. Reduce Effects uses the same static rendering without reading or writing settings.

**Existing tests before TownTalk harness:** CashierCheck 16 passed, 0 failed. CustomerCheck 50 passed, 1 failed. The Collector tip test expected a tip on the 12% roll and got 0. No customer code changes to address it.

**Sync pending.** Studio place 113871213495650 returned to Edit. Client and Controllers are NotSynced and the Restoration controller is still SyncedAsRoot. Windows computer-use failed after retry and reset with a missing native pipe, so the exact new sync root was not created and no sync dialog was accepted. Install only StarterPlayer.StarterPlayerScripts.Client.TownTalk from src/Client/TownTalk.local.luau and rerun installed Play checks. Nothing staged, committed, pushed or published.


## 2026-11-24 — TownTalk installed verification and customer regressions

Studio place 113871213495650, session 7a0b98cc-ee12-4272-9ff7-c7db58664211, showed no StarterPlayer.StarterPlayerScripts.Client.TownTalk instance and no mapping for the exact TownTalk.local.luau disk path before or after Play. In the Play client, TownTalk, LocalCanalGuide and TownTalkAnchor were all absent. Client and Controllers stayed NotSynced, the Restoration controller stayed SyncedAsRoot, and Play returned to Edit. Both raw and LF-normalized TownTalk disk SHA-256: 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A. Installed/editor comparison and the installed viewport, prompt, Guide, respawn, streaming, Reduce Effects, walker parity and clearance tests remain blocked. Earlier isolated harness results remain harness evidence only. Physical touch and two-client behavior were not tested.

Independent Studio Play server checks: CustomerCheck ran twice, each 50 passed and 1 failed. Both repeated the Collector tip failure: expected a tip at the same 12% roll, observed 0. CashierCheck passed 16/16. No customer, cashier, economy or other source edits, no sync changes, and nothing staged, committed, pushed or published.


## 2026-11-24 19:32 +08:00 — TownTalk sync recheck

Rediscovered Studio Edit session 7a0b98cc-ee12-4272-9ff7-c7db58664211 for place 113871213495650. Two Edit observations found no TownTalk instance under StarterPlayerScripts and no mapping for the exact TownTalk.local.luau path. The only reported sync root was RestorationUIController; Client and Controllers stayed NotSynced. Disk SHA-256 remains 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A. The installed and editor source comparison is blocked on the missing instance.

No Play run started because the installed script could not be verified. All requested installed viewport, prompt, Guide, respawn/streaming, Reduce Effects, walker parity and clearance checks remain pending. Earlier TownTalk observations remain isolated harness evidence. No code, Studio, sync or Git changes; only this log entry was appended.


## 2026-11-24 19:38 +08:00 — Studio Client hierarchy inspection

Connector saw exactly one session: 7a0b98cc-ee12-4272-9ff7-c7db58664211, Dusty Finds: Restore & Sell, place 113871213495650, Edit. The Edit DataModel had a NetworkClient with ClientReplicator, consistent with an active Team Create connection. The connector does not expose a direct Team Create flag or the exact Windows title-bar text. The visible place label was Dusty Finds: Restore & Sell (placeId: 113871213495650).

StarterPlayer.StarterPlayerScripts contained only AdminFly and ChristmasTreeLights, both LocalScripts without descendants. The whole Edit DataModel search for Client, Controllers, TownTalk, RestorationUIController, Main and TownsfolkController found only ServerScriptService.Server.Main (Script). No alternate hierarchy or client-root initializer was found in the inspected source. Runtime creation remains unverified because no Play was started. This snapshot differs from earlier observations that showed a Client folder.

StarterPlayer and StarterPlayer.StarterPlayerScripts were NotSynced. Client, Controllers and RestorationUIController were absent, so they had no instance sync state. The exact src/Client/TownTalk.local.luau mapping lookup returned nil. Explorer comparison path: StarterPlayer > StarterPlayerScripts, then check if Client is actually beneath it. No Studio, source, sync or Git changes. Only this log entry was appended.


## 2026-11-24 19:45 +08:00 — Read-only verification of recovered Studio Client folder

Studio Edit session 7a0b98cc-ee12-4272-9ff7-c7db58664211, place 113871213495650. StarterPlayerScripts.Client is present again alongside AdminFly and ChristmasTreeLights. All 39 origin/main 9629b6e client scripts and modules exist at the expected names and classes and none are empty. Main is a LocalScript, all 31 controller entries in its installed ORDER resolve, and all nine Minigames modules are present. Studio has four additional controller modules: AdminPanelController, EditModeController, SkinModelController and SkinShopController. Client.LocalScript contains only print("Hello world!"), and TownTalk is absent. No renamed or missing origin/main client modules found.

RestorationUIController installed source and editor text match disk byte for byte after CRLF-to-LF normalization. Raw disk SHA-256: 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC, unchanged. The former exact single-script mapping is absent. StarterPlayer, StarterPlayerScripts, Client, Controllers and RestorationUIController all report NotSynced. No mapping was recreated.

StarterGui.Restoration contains the expected controls and existing children. Checked authored positions and sizes, including 76×46 Exit, 320×230 FinishCard and 150×48 Done, against earlier observations. ReplicatedStorage contains Shared and Assets, all eight townsfolk looks and the same 26 item models. CrystalMusicBox, JadeDragonClock, SunIdol and Astrolabe model entries remain absent as previously recorded. All origin/main Shared and Server Luau instances in the inspected folders are present and nonempty. Studio-only additions relative to origin/main include Shared.Layout, Shared.Stock, Config.Skins, Config.Stock, SkinService, LeaderboardService and SkinCheck. No missing known GUI, shared or server dependency found. No complete earlier DataModel snapshot was available for a whole-place identity comparison. No Play, Studio, sync or Git changes. Only this log entry was appended.


## 2026-11-24 19:48 +08:00 — TownTalk rename and Restoration sync recheck

Connector exposed one Edit session, 7a0b98cc-ee12-4272-9ff7-c7db58664211, for place 113871213495650. The exact paths for TownTalk.local.luau and RestorationUIController.luau both returned no mapping, and the sync root list was empty. StarterPlayer, StarterPlayerScripts, Client, Controllers, Minigames and RestorationUIController were NotSynced. TownTalk was absent and Client.LocalScript still contained print("Hello world!"). All 39 expected client scripts from the recovery check and the same four Studio-only controllers were present.

RestorationUIController installed and editor sources both matched disk after CRLF normalization. Disk SHA-256: 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC. TownTalk disk SHA-256: 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A. No TownTalk instance was available for source comparison.

Stopped at the sync gate. Installed Play, physical touch and two-client checks remain pending. Earlier TownTalk findings are harness evidence only. No new regression run in this attempt. The previous independent Studio Play checks were CustomerCheck 50/51 twice with the same Collector tip assertion, and CashierCheck 16/16. Studio stayed in Edit, no computer control or sync changes were used, and only this log entry was appended. Nothing staged, committed, pushed or published.


## 2026-11-24 19:53 +08:00 — TownTalk installation stopped at Step 1

Studio session 7a0b98cc-ee12-4272-9ff7-c7db58664211, place 113871213495650, Edit. The Step 1 precondition failed: Client.LocalScript was absent and Client.TownTalk already existed as a LocalScript. The connector showed that both its installed and editor source consisted of print("Hello world!") plus one trailing LF. Neither matched the LF-normalized TownTalk disk file, raw SHA-256 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A.

TownTalk, RestorationUIController, Client, Controllers, Minigames, StarterPlayerScripts and StarterPlayer all reported NotSynced. Both exact disk mapping lookups returned nil. The RestorationUIController installed and editor sources matched disk after line-ending normalization, raw SHA-256 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC. All 39 expected client paths from the recovery check were still present. No rename or Source write was made. Steps 2 and 3 were not attempted, no Windows computer control was used, and Studio stayed in Edit. Only this log entry was appended. Nothing staged, committed, pushed or published.


## 2026-11-24 19:55 +08:00 — Single-attempt TownTalk Script Sync

Studio connector confirmed Edit mode in place 113871213495650, session 7a0b98cc-ee12-4272-9ff7-c7db58664211. Skipped rename and attempted Windows computer control once to locate Studio. It failed before the window list or any dialog appeared: Computer Use native pipe is unavailable: failed to connect native pipe: The system cannot find the file specified. (os error 2). Stopped with no retry or alternate install. Neither the TownTalk sync action nor the Restoration mapping action was reached.

Read-only connector verification afterward: TownTalk is a NotSynced LocalScript. Its installed and editor source still contain Hello world and neither matches disk after LF normalization. TownTalk disk SHA-256: 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A. RestorationUIController is a NotSynced ModuleScript. Installed and editor source both match disk after LF normalization. Restoration disk SHA-256: 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC.

Both exact mappings returned nil. StarterPlayer, StarterPlayerScripts, Client, Controllers and Minigames report NotSynced. No sync roots appeared. All 39 expected Client script names and classes were present. Studio stayed in Edit. No Source, Studio or Git changes, no Play, and nothing staged, committed, pushed or published. Only this entry was appended.


## 2026-11-24 20:00 +08:00 — Verified TownTalk and Restoration single-script sync roots

Read-only Studio Edit check for place 113871213495650, session 7a0b98cc-ee12-4272-9ff7-c7db58664211. The exact TownTalk.local.luau disk path resolved to StarterPlayer.StarterPlayerScripts.Client.TownTalk (LocalScript), and the exact RestorationUIController.luau disk path resolved to StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController (ModuleScript). Both were SyncedAsRoot and were the only active mappings. StarterPlayer, StarterPlayerScripts, Client, Controllers, Minigames and every other inspected script were NotSynced.

Both installed and editor sources matched disk byte for byte after CRLF-to-LF normalization. TownTalk had no Hello world line in either source. Raw disk SHA-256 values: TownTalk 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A and RestorationUIController 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC. All 39 expected client paths and classes matched the recovery inventory. Recorded source byte lengths also matched, though no full prior source snapshot was available to compare every file byte for byte. The four Studio-only controllers remained present and the separate placeholder was gone.

No computer control, Play, Studio changes or Git actions. Only this log entry was appended.


## 2026-11-24 20:02 +08:00 — Installed TownTalk Play verification stopped at Guide prompt

Edit preflight confirmed both exact roots were SyncedAsRoot in place 113871213495650, Studio session 7a0b98cc-ee12-4272-9ff7-c7db58664211. TownTalk was enabled and installed source contained Kumusta! without the old Magandang hapon! text. Source hash from the preceding verification: 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A.

**Installed Play evidence.** TownTalk ran from PlayerScripts and created its anchor and bubble. The Directory Guide was at (-78.5, 11.7424, -119) pivot and every inspected BasePart was anchored with collision, touch and query disabled. The server had no Guide, prompt anchor or Townsfolk folder. Townsfolk startup reported 36 walkers, 34 routes, eight looks and shared clock. The client had 24 walker models parented at the first snapshot, consistent with culling; route, pause and animation parity were not exercised. CashierCheck passed 16/16.

**Stop condition.** In a controlled 640×381 viewport with the Play test avatar and camera positioned near the Guide, the installed prompt reported ObjectText Canal Guide but Enabled=false. No activation, line sequence or timeout was verified on this run. Cause was not isolated. Stopped without code or sync changes. Walker prompts and UI clearance at all three sizes, actual bench/checkout and Restoration/cashier suppression, respawn and stream-out cleanup, Reduce Effects, physical touch and two-client checks remain pending. Prior instrumented results remain isolated harness evidence only.

CustomerCheck was not reached after the stop condition; its last two independent runs each passed 50/51 with the same Collector tip assertion failing. Output showed normal DEV profile load and session end. No restoration reports, grants, awards or deliberate saved-state edits. Stopped Play and verified Edit mode. No computer control, staging, commits, push or publish. Only this log entry was appended.


## 2026-11-24 20:08 +08:00 — TownTalk Guide prompt diagnosis and installed retest

Reproduced the Guide rejection with the installed script and a free-running Fixed test camera at 640×381. Avatar-to-Guide-head distance 3.39 studs, avatar and test-eye LOS rays clear, no Restoration or Cashier GUI flags. Prompt properties: Enabled=false, MaxActivationDistance=6, RequiresLineOfSight=true, ActionText=Talk, KeyboardKeyCode=F. Disabled anchor retained its last position (-81.1626, 13.3668, -120.6070), 2.24 studs from the avatar. The actual guide head projected off-screen (about X=-1003) with the camera in that run. TownTalk lines 294–296 reject off-screen projections, 334 rejects the candidate, 389 passes nil to setTarget, and 107 disables the prompt. This reproduces the failure mechanism, although the exact historical camera transform was unavailable.

Checked 12 bench and Checkout prompts across six plots. No overlap with the suppression radius of 13.2 studs. Directory board nearest Checkout 25.88 studs and bench 32.75 studs horizontally. Guide ground location nearest Checkout 32.53 studs and bench 39.87 studs. No map or gameplay-prompt clash found.

**Installed Play with controlled camera:** Holding the test camera on the Guide made both projections visible at 640×381 and enabled the prompt 3.39 studs away at anchor (-78.5, 13.4168, -119). Native F showed all three lines in order with text fit. Bubble and adornee cleared after approximately 3.00, 2.99 and 2.99 seconds. No source defect demonstrated for the Guide, so no patch. TownTalk disk SHA-256 remained 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A.

**Installed retest stopped on a separate failure.** At 640×381 a Townsperson prompt was enabled 2.38 studs from the test avatar (nearest walker Townsperson11 at 2.18 studs), but native F did not show a bubble. Cause unverified. CashierCheck passed 16/16. Guide and prompt anchor were absent on the server. CustomerCheck was not reached, with previous independent results 50/51 twice (Collector tip assertion). Remaining checks: other walker sizes, clearance, guards, respawn/stream-out, Reduce Effects, walker parity, physical touch and two clients. Prior instrumented results remain harness evidence only. Studio returned to Edit. No source, sync, Git or computer-control changes. Only this log entry was appended.


## 2026-11-24 20:11 +08:00 — TownTalk walker F-input diagnosis

Observed the installed script at 640×381 in Studio Play with temporary read-only prompt, input and bubble listeners and a held test camera. In the same session the first Canal Guide F press fired Triggered for the local player and enabled its 188×48 bubble. The greeting fit and the HUD exclusion check was clear.

Townsperson9 was inferred from the prompt anchor (0-stud head gap at PromptShown) and remained parented to Townsfolk through the failed press. It was walking, with WalkAnim weight 1 and sampled head speed about 4.5 studs/s around the prompt. It was 2.07 studs away at PromptShown, 1.13 at PromptHidden and 1.06 at F. LOS remained clear. No nearby bench or checkout or active Restoration, timing, finish or Cashier flags. No observed target swap or stream-out.

The walker moved across the held camera frame into the Menu button exclusion. At PromptHidden the projected bubble center was (230.98, 162.39) in viewport coordinates, or (230.98, 104.39) in the 640×323 core-safe area. TownTalk lines 310–319 reject the combined prompt/bubble HUD footprint, line 334 excludes the candidate, line 389 refreshes the target and line 107 disables the prompt. PromptHidden occurred roughly 33 ms before F InputBegan. Native F arrived but Triggered did not fire, so the handler at 351–370 was never entered. The reusable BillboardGui already existed, Enabled=false, with its TextLabel Visible=true and no current walker adornee. Its configured 188×48 bubble did not render for the walker.

The failure was the test framing meeting the intended HUD guard. No code was changed and the full retest was stopped. TownTalk disk SHA-256 remains 52037086BDCA561A3F22509B1C05BE5DB00D2DCD1AAAF432237E9B09F7FBA56A. This was installed Play with controlled camera, not the prior instrumented source harness. Physical touch, two clients and the remaining regression matrix stay open. No new CashierCheck or CustomerCheck run. Studio returned to Edit. Nothing staged, committed, pushed or published. Only this log entry was appended.

## 2026-11-24 20:16 +08:00 — TownTalk walker HUD clearance and prompt grace

Disk-only change to src/Client/TownTalk.local.luau. The reusable bubble finds the nearest HUD-clear point in the core-safe rectangle. The current target gets a 0.3 s grace period when no position is available, and a queued line stays hidden until its footprint is clear. Existing range, suppression, fixed copy and local-only behavior were retained. SHA-256 BC03D6E6339B5309EE3697B01441E575042F15FC4ACEA3BCCD9CEF2CA4FA93F3. Studio installed and editor source matched disk after line-ending normalization before Play.

Installed Play evidence, place 113871213495650, with a controlled test avatar and camera. At 640 × 381, Townsperson9's unshifted bubble footprint crossed the Menu button. Talk was enabled on 32 of 34 sampled overlap frames before the first readback, but native F produced zero Triggered events and zero visible bubble frames. The anchor was 4.09 studs from the tracked walker at readback, so these samples do not establish continuous selection of Townsperson9 or isolate why F failed. No bubble text-fit or clearance pass was claimed. The local Guide and Talk anchor existed on the client and were absent on the server.

Stopped on the failed activation. No follow-up code edits. The other two viewports, Guide dialogue and timeout, suppression, respawn, stream-out, Reduce Effects, walker route and count parity, CashierCheck and CustomerCheck remain pending. No separate source harness was run. Physical touch and two-client behavior remain unverified. Simulation was cleared and Studio was confirmed in Edit mode. No staging, commits, push or publish.

## 2026-11-24 20:19 +08:00 — TownTalk prompt input diagnosis

Installed Play at 640 × 381 in place 113871213495650, with a controlled avatar and camera and read-only connector listeners. TownTalk disk SHA-256 BC03D6E6339B5309EE3697B01441E575042F15FC4ACEA3BCCD9CEF2CA4FA93F3.

Townsperson33 stopped during a scheduled pause (idle Animation1 at weight 1, zero pivot speed). Two paused F inputs fired Triggered, with the anchor 0.000–0.001 studs from its head and 2.20–2.22 studs from the avatar root. Townsperson8 walked at about 5.22 studs/s. F fired Triggered with the anchor 0.62 studs from its head, 3.08 from the avatar root and the head itself 2.58 from the root. Townsperson33 also kept firing after it resumed walking (example: 0.17 head-to-anchor and 2.26 anchor-to-root). Guide F fired Triggered at 0.00 head-to-anchor and 2.94 anchor-to-root. PromptButtonHoldBegan was not observed, including in the working Guide control.

In all measured presses the prompt was Enabled and reported shown, MaxActivationDistance=6, RequiresLineOfSight=true and OnePerButton. The Workspace anchor already had CanCollide=false and CanQuery=false. No other enabled F prompt in range and none shown by ProximityPromptService. Each sampled walker had zero parts with CanQuery=true and two with CanCollide=true. The simulated root-to-anchor ray hit Townsperson8's UpperTorso despite that property combination. Camera-to-anchor rays were clear, and the native F press still worked. The guide had zero queryable or collidable parts.

TownTalk lines 102, 449 and 454 update the anchor at approximately 0.15-second intervals instead of every frame. The historical failure was not reproduced with a confirmed target. Its 4.09-stud anchor-to-walker gap suggests the tested walker and the prompt target diverged, or the last anchor position was stale before input. That is the leading explanation, not proof. Smallest proposed change is to keep the selected head's anchor current on a frame callback while the prompt is enabled, with target selection and suppression on their existing cadence. No LOS bypass proposed from the current evidence.

Stopped Play, cleared device simulation and confirmed Edit mode. No code, models, mappings or Git changes. Only this log entry was appended.

## 2026-11-24 20:23 +08:00 — TownTalk installed Play verification stopped at checkout harness

Disk TownTalk SHA-256 BC03D6E6339B5309EE3697B01441E575042F15FC4ACEA3BCCD9CEF2CA4FA93F3. Studio place 113871213495650.

Installed Play with a controlled avatar/camera. The moving Townsperson2 bubble was enabled, 188 × 48, and text fit (144 × 26 bounds) at 640 × 381, 750 × 381 and 1280 × 720. Projected HUD and XP gaps were 4.0, 21.3 and 151.1 px respectively, with no sampled intersections. At 640 × 381 the unshifted Menu crossing shifted the bubble down about 51 px, leaving 3.0 px to the nearest HUD control and 56.8 px to XP. The Guide displayed Directory, Warehouse and Museum lines in order at all three sizes. All nine lines fit, and displayed for 2.987–3.008 seconds. The Guide and Talk anchor were present on the client and absent on the server.

Client-only harness with installed script and an already-visible Guide bubble. Restoration Hint, FinishCard, timing screen, cashier GUI and temporary bench fixture each suppressed Talk and cleared the bubble and adornee. Talk returned when the guard was removed. The temporary checkout fixture failed the combined prompt-disabled, bubble-disabled and adornee-cleared assertion at the 0.25 s sample. The check did not record which component failed. This does not establish a live checkout defect. Removed the fixture and stopped. Timing, Restoration targets and finish card clearance was not measured as simultaneous geometry. Respawn, stream-out, Reduce Effects, full route/count/pause/animation parity and CashierCheck/CustomerCheck were not reached. Physical touch and two-client behavior remain unverified.

Stopped Play and confirmed Edit mode. No code or gameplay changes, restoration reports, grants, awards or explicit saved-state changes. No computer control or Git actions. Only this log entry was appended.

## 2026-11-24 20:25 +08:00 — TownTalk checkout suppression diagnosis

Installed Play with a client-only checkout fixture at 640 × 381. TownTalk SHA-256 BC03D6E6339B5309EE3697B01441E575042F15FC4ACEA3BCCD9CEF2CA4FA93F3. A Guide bubble was already visible. At insertion the correctly named fixture was enabled at 0 studs, with an 11.2-stud activation distance and 13.2-stud suppression radius. It never became shown. At 0.165, 0.264, 0.415, 0.664 and 1.015 s it was disabled despite distance remaining at or below 0.074 studs. Talk and its bubble stayed enabled with Guide Head as adornee. ProximityPromptService stayed enabled, camera was Custom, no bench guard was active, Cashier, RestorationTest and RestorationWork were inactive, and Restoration was enabled with no watched control visible.

The synthetic plot lacked OwnerUserId. CustomerUIController lines 172–185 and 208–209 hide checkout prompts on new plots for visitors, so the fixture was disabled before TownTalk could use it. TownTalk lines 176–190 intentionally require an enabled prompt within range. Lines 285–288 and 443–445 consume that guard. Smallest proposed test-only correction is to set the synthetic plot OwnerUserId to LocalPlayer.UserId before parenting, retaining the same observations. No fix applied.

Real Plot1 Counter.CheckoutPrompt exists with an 11.2-stud activation distance, disabled and with no waiting customer at inspection. CustomerNpcService lines 266–273 can auto-complete real checkout after the configured 8 seconds, even without input. No real customer was started and the live radius/walk-away check was not run. Stopped at the failed fixture. Respawn, stream-out, Reduce Effects, walker parity, CashierCheck and CustomerCheck were not reached. Physical touch and two-client behavior remain unverified. Removed fixture, cleared simulation and confirmed Edit mode. No code, gameplay, saved-state or Git changes. Only this log entry was appended.

## 2026-11-24 20:29 +08:00 — TownTalk checkout fixture and remaining Play checks

Place 113871213495650. TownTalk disk SHA-256 BC03D6E6339B5309EE3697B01441E575042F15FC4ACEA3BCCD9CEF2CA4FA93F3.

Client-only harness at 640 × 381 using installed TownTalk. Set the synthetic plot OwnerUserId before parenting. The enabled fixture started at zero studs with 11.2-stud activation and 13.2-stud suppression. Talk and the visible Guide bubble were on before insertion. By 0.166 s, and at 0.264, 0.612 and 1.013 s, checkout was enabled and shown, Talk and bubble were off and the adornee cleared. ProximityPromptService enabled, camera Custom, zero active bench guards, Cashier/RestorationWork/RestorationTest off, Restoration GUI on with all watched controls hidden. After shifting the synthetic counter for a boundary crossing, checkout remained enabled but not shown at 12.00 studs and Talk stayed off. Moving the avatar to 13.80 studs restored Talk. Removed the fixture and confirmed it was absent. No use of real Plot1 or live customer workflow.

Installed Play: an active Guide bubble, adornee and Talk prompt cleared during CharacterRemoving and remained clear after CharacterAdded. For natural local walker culling, a held distant camera removed Townsperson2 and dropped the locally parented count from 36 to zero. Prompt, bubble and adornee cleared while culled. The walker and count of 36 returned on camera recovery. This exercised the local cull path; native streaming of the Guide board was not verified. Separate short samples kept the walker count stable through speech (35 in the first sample, 34 in the second) with WalkAnim continuing. A velocity outlier occurred in the first sample, and no complete before/after route or pause parity was measured. Earlier installed Play observed a scheduled pause and resumption.

Client-only Reduce Effects harness temporarily supplied off/on through the local settings getter and restored the original getter after each run. The installed bubble rendered and fit in both modes, with the same 188 × 48 static layout. No settings remote or save.

Regression harnesses: CashierCheck 16/16. CustomerCheck 50/51, reproducing the known Collector tip failure (12% roll supposed to pay 20% of price, actual zero). Stopped on that failure without code changes. Real-counter checkout suppression, physical touch and two-client behavior remain unverified. Cleared device simulation, stopped Play and confirmed Edit mode. No real sales, payments, tips, cash/XP awards, deliberate saved-state changes or Git actions. Only this log entry was appended.

## 2026-11-24 20:35 +08:00 — Read-only TownTalk vendors and street buyers proposal

Surveyed the already-running Dusty Finds Studio session (place 113871213495650) through read-only Client and Server queries. Six signed models under Workspace.CanalTownAssembly.FoodCarts: Fishball, Pandesal (shared malunggay pandesal/turon sign), Taho, HaloHalo, BananaCue, and Barbecue (Ihaw-Ihaw). No dedicated NPC or prompt found. The MarketStalls landmark is unlabelled dressing; the SkinStall has a separate existing gameplay prompt. Sulit and Kainan are visible mesh-built models under Workspace.CanalTownWow.BlenderBuildings, at (-116, 0.70, -310) and (-45, 0.77, -309). Their lettering is in mesh groups; no separate counter, door, staff NPC or prompt found. Phase 5–7 redesign records document historical hidden FastFoodConcept/SupermarketConcept drafts, generic signage and protected baseline content. Current business positions differ from those archived placements. Proposed local cosmetic Vendor/Shopper interactions and an optional single server buyer on a side apron, with Sean to sign off on route and door clearance.

Read TownTalk, project architecture/remotes and ownership docs, InventoryService, EconomyService, DataService, CustomerService, CustomerNpcService, Studio CashierService, Formulas, Config.Economy, and Config.Items. Proposed a shared local Talk prompt/bubble for Phase 3 with fixed copy and optional static snack cues. Proposed server-only buyer validation for owned, unslotted, unreserved, non-golden Restored items, a configured capped price based on existing Formulas, cash-only with no progression by default, and a single profile commit for UID consumption, cash and quota. Documented cap/cooldown choices, purchase race and save tests, ownership, and a one-buyer pilot. No game, Studio, source or Git changes; only this record was appended. Awaiting approval.

## 2026-11-24 20:39 +08:00 — Fishball TownTalk Phase 3 pilot

Changed only src/Client/TownTalk.local.luau on disk and used the existing sync mapping. Installed and editor source matched disk after newline normalization. SHA-256 3C6ADC27B0A765441527F6BE66C7B616BA747276BD76612B6C16950B5138AF7C. Pilot adds a grounded local Vendor clone within 45 studs of the live Fishball cart, three fixed lines, a static skewer, and uses the shared Talk prompt and bubble. No gameplay or other cart/world edits.

Installed Play at 640 × 381 observed LocalFishballVendor at (-99.47, 21.34, -59.33) and the shared prompt targeting Fishball Vendor. Vendor and Talk anchor absent on the server. Stopped at a failed collision check: UpperTorso and LowerTorso were anchored, nonqueryable and nontouchable, but CanCollide was true. Shared clone helper sets collision false before parenting (lines 247–258); Fishball parents at line 375 and lacks the existing Guide post-parent collision pass (line 317). No follow-up patch applied. No bubble, layout, Reduce Effects, lifecycle, competition or existing walker/Guide regression checks reached. CashierCheck and CustomerCheck were not run, known Collector failure remains open. No separate harness evidence. Physical touch and two-client behavior unverified.

Stopped Play and confirmed Edit mode. No staging, commit, push or publish.

## 2026-11-24 20:45 +08:00 — Shared post-parent collision reset and Fishball retest

TownTalk disk-only change reused a shared post-parent reset for Guide and Fishball (immediate and 0.1 s later). Studio installed and editor source matched disk after newline/trailing whitespace normalization. SHA-256 7C276994A140D63B86C0719FA6A19F75A9152A9F4A7C17088891F0E2461EFB46.

Installed Play, controlled avatar and camera. All 17 parts in each clone were anchored, noncollidable and nonqueryable at first observation and again after 5.25 s. Fishball first check was a deferred ChildAdded sample; Guide was already present by the first connector read. Vendor and Talk anchor absent server-side. Native F displayed the three Fishball lines in sequence, with 188 × 48 bubble, text fit and static 14 × 32 skewer at 640 × 381, 750 × 381 and 1280 × 720. Sampled HUD and XP gaps respectively 4.0, 20.8 and 153.5 px, with zero sampled intersections. Range exit removed vendor and cleared Talk and bubble; returning recreated it. Respawn cleared vendor, prompt and bubble. The reusable client anchor persisted by design. A moving walker at each resolution had text fit and no skewer; the 640 Menu-crossing sample cleared the HUD by 3.4 px. Guide returned all three lines at each resolution with text fit, no skewer and timeouts of 2.98–3.04 s.

Client-only harness evidence: one enabled Talk prompt while synthetic walker and Fishball vendor were both within range; selection followed nearest on both sides. Reduce Effects off/on both showed the static skewer and text fit. Restoration Hint, FinishCard, timing screen, cashier GUI, bench and owned checkout fixtures cleared active vendor Talk and bubble; Talk returned when removed. This establishes suppression and not simultaneous live geometry for timing or Restoration targets. All temporary fixtures removed. Full walker route/pause parity and native Guide board streaming not exercised on this pass. Physical touch and two-client behavior remain unverified.

Regression harnesses: CashierCheck 16/16. CustomerCheck 50/51 (known Collector 12% test roll, expected tip 20% of price, got 0). Stopped Play and confirmed Edit. No gameplay sales, grants, reports, awards or deliberate saved-state changes, and no staging, commit, push or publish.

## 2026-11-24 20:52 +08:00 — TownTalk Phase 3 six-cart rollout

Changed TownTalk.local.luau only on disk. Existing Studio mapping installed the same source as disk (line-ending normalization). SHA-256 0C0E90A73A6CB9F80516C0797EC7011FF2E9A6FE6F1C7D9285B33F7138C68260. One cart table tracks six vendors, fixed dialogue and matching icons, including one alternating Pandesal/Turon vendor. Shared Talk, collision reset, placement and suppression preserved. No game-world or commerce edits.

Installed Play with controlled camera/avatar in place 113871213495650. For Fishball, Pandesal/Turon, Taho, Halo-Halo, Banana Cue and Ihaw-Ihaw, grounding gap was under 0.001 studs and all 17 parts per clone were anchored, noncollidable and nonqueryable at first sample and again past five seconds. All 18 cart/viewport samples showed one expected icon, text fit and no measured HUD/XP intersections. HUD/XP clearance about 4.0 px at 640 × 381, 20.8 px at 750 × 381 and 153.5 px at 1280 × 720. Fishball range exit cleared interaction and removed clone, return recreated it, respawn cleaned up. Walker and Guide activated with text fit and no food icon at 640 × 381. Server had zero vendor clones and no Talk anchor while cart verification ran.

Harness evidence: one enabled shared Talk while Pandesal and a synthetic walker were both within 6 studs, nearest selected at both positions. Reduce Effects off/on showed static icons and fitted dialogue. Bench, owned checkout, Restoration Hint, timing, FinishCard and Cashier fixtures cleared active Talk and bubble and allowed Talk to return afterward. Simultaneous live timing and Restoration target geometry was not measured. Real cart visits showed one or two live clones. A 1-stud grid survey at avatar height found a peak of two, confirmed in Play. All six real carts cannot be in the same 45-stud radius. Fixed-camera rendering harness at 1280 × 720 with zero/six/zero cart rigs measured 15.01/14.81/14.53 FPS over two seconds each. This measures rendering with six temporary clones on this Studio host, not phone hardware or production six-vendor execution. All fixtures were removed and absence verified.

CashierCheck 16/16. CustomerCheck 50/51, expected existing Collector tip failure (12% test roll returned zero). Physical touch, two clients and full repeat of walker route/pause parity and Guide dialogue matrix remain unverified on this revision. Stopped Play and confirmed Edit mode. No gameplay changes, actual sales, reports, grants, awards, deliberate saved-state changes, staging, commits, push or publish.

## 2026-11-24 20:58 +08:00 — TownTalk tree-facing rear vendor preflight

ChristmasTreeLights resolves Workspace.CanalTownWow.ChristmasTree, pivot (-78.4813, 61.5739, 0.2572). At 640 × 381 used a temporary client-only Vendor preview on rear pavement at each cart, yaw only toward the tree. Customer-eye screenshots showed mostly hidden rigs: Fishball face/shoulders above tray, Pandesal back of head/shoulders above bread, Taho partial head and a narrow torso gap between pots, Halo-Halo side of head/upper torso, Banana Cue back/shoulder, Ihaw-Ihaw back of head and shoulder slivers over the grill. Vendor 5.85 studs high, countertop about 3.51 above ground, leaving about 2.34 studs or 40 percent of standing height above countertop before payload and viewing-angle occlusion.

Angles from customer-facing +Z, with avatar root to vendor head and proposed front marker distance in studs: Fishball 21.9°, 8.44/2.28; Pandesal 155.3°, 8.48/2.28; Taho 107.7°, 8.97/2.28; Halo-Halo 64.9°, 8.98/2.28; Banana Cue 108.6°, 8.98/2.28; Ihaw-Ihaw 157.9°, 8.42/2.28. Pandesal, Taho, Banana Cue and Ihaw-Ihaw face away from customers. Front marker is geometric only; no installed prompt or LOS activation test on this stopped preflight.

Stopped at the visibility gate before edits or enabling any vendor. Removed preview, cleared simulation, stopped Play and verified Edit mode. TownTalk disk SHA-256 remains E82B54F294D063B95C376F3F7628F05A3F997814CB0F48085327EEAAE8675E42. Full installed regression checks, physical touch, phone performance and two clients remain unverified. No authored Studio, Git or gameplay changes. Only this entry appended. Awaiting direction.

## 2026-11-24 21:02 +08:00 — TownTalk customer-facing rear placement

Changed only TownTalk.local.luau on disk, using existing sync. Installed and editor source matched disk after normalization. SHA-256 BF1EF9626853AB5313818964CD1873874F0D2295F5ED7438B2D7043264848205. All six routes use a grounded rear position and sign-derived customer-facing yaw; shared local prompt anchor moves to the front while the bubble follows the head.

Installed Play with controlled avatar/camera. Fishball, Pandesal/Turon and Taho spawned facing the customer side, all 17 parts anchored, noncollidable and nonqueryable at the first observation. At 2.5 studs in front of the counter, anchor distances were 2.18, 2.21 and 2.24 studs respectively. Avatar and camera rays were clear and native F activated the correct vendor for each. Fishball and Pandesal passed text fit and projected HUD/XP clearance at all three viewports (4.0, 40.4 and 177.0 px) and retained safe part flags past five seconds. Taho passed those checks at 640 × 381 and 750 × 381 (4.0 and 40.4 px) before stop. Captured 640 × 381 customer-side screenshots for those three. Fishball and Pandesal show face and shoulders; the Taho pots obscure the vendor's shoulders and part of the face in the centered service view. Stopped at that visual failure without further changes. Deployment is not fully verified. No temporary test rigs or harness. Other cart screenshots and matrix, server absence, respawn/range cleanup, competition, Reduce Effects, walker/Guide regression and CashierCheck/CustomerCheck pending. Physical touch, phone performance and two-client behavior unverified.

Stopped Play and confirmed Edit mode. No physical world edits, commerce, reports, awards, deliberate saved-state changes, staging, commits, push or publish.

## 2026-11-24 21:10 +08:00 — Taho rear sightline and six-cart retest

Read the checkpoint first. TownTalk is untracked in Git, so HEAD diff shows no tracked patch for it. The disk SHA-256 matched the recorded BF1EF9626853AB5313818964CD1873874F0D2295F5ED7438B2D7043264848205, and installed/editor sources matched disk after line-ending and trailing-newline normalization. No newer source was found. Inspected live Taho display: pot body/lids span 2.65–2.77 studs. Applied a 2.25-stud shift along cart-pivot right for Taho only, keeping rear depth, grounding, yaw and front Talk anchor. No authored geometry, camera, other vendor placements or dialogue edits. Synced/editor source verified after patch. New SHA-256 1B358C0E41431663A266087532F938D06EFEDB8EBB17648F981C577AC5A996FF.

Installed Play with controlled customer-side observation at 2.5 studs out. PASS native F, clear avatar and camera rays and TextFits for all six at 640 × 381, 750 × 381 and 1280 × 720. Anchor distances: Taho 2.26, Halo-Halo 2.25, Banana Cue 2.25, Ihaw-Ihaw 2.26, Fishball 2.25 and Pandesal/Turon 2.26 studs. Minimum HUD and XP gaps across all vendors 4.0/40.4/177.0 px by size. Taho separately HUD 13.7/68.7/179.1, XP 74.0/129.0/344.8 px. All 17 clone parts passed anchored, noncollidable and nonqueryable at first sample and after five seconds. Six 640 × 381 screenshots captured and reviewed. Fishball, Pandesal/Turon and Banana Cue show face and shoulders. Taho face and one full shoulder are exposed; a pot still covers part of the other shoulder, so full shoulder visibility remains FAIL. At Halo-Halo and Ihaw-Ihaw, food partially obscures shoulders, and some static icons visually touch or overlap the first glyph despite TextFits (notably Taho and Halo-Halo). No unrelated UI or placement adjustment was made. Server-side sampled vendor and anchor absent.

Installed Play PASS Taho range exit, respawn cleanup and recreation on return; moving walker and Guide speech with no food icon at 640 × 381, and Guide sequence all three lines in order with 3.00–3.06 s duration. Client harness PASS timing and Restoration FinishCard suppression and return, and static Taho bubble/cup in both Reduce Effects settings using a restored local getter. Live simultaneous timing/Restoration geometry BLOCKED by suppression and no real gameplay started. Broader route/pause parity, physical touch, phone device performance and two-client tests remain unverified. After reading scopes ran only pure CashierCheck (PASS 16/16) and isolated fake-data CustomerCheck (FAIL 50/51, existing Collector tip returned zero). No sales, grants, awards, server reports or deliberate profile changes. Cleared test camera binding and simulator, stopped Play and confirmed Edit. No staging, commit, push or publish.

## 2026-11-25 00:21 +08:00 — Fishball purchase pilot checkpoint audit

Read-only audit of Studio session 751452a5-0b1a-400b-b1ce-f7b226052dd5, place 113871213495650, in Edit mode. Paused at Dwayne's explicit approval gate. No new Studio changes, sync or Play in this audit.

Prior pilot disk edits: src/Client/Main.local.luau (2 additions), src/Server/Main.server.luau (1), src/Shared/Remotes.luau (4), and existing untracked src/Client/TownTalk.local.luau (Buy prompt hookup; SHA-256 0B3B91BCAA723DCA2040DD717B2E0936F2F7A7E4D2EAE0DE6520F2D34FCFC5DE). New untracked files: src/Client/Controllers/FoodVendorController.luau, src/Client/Controllers/FoodPresentationController.luau, src/Server/Services/FoodVendorService.luau, src/Server/Tests/FoodVendorCheck.luau, src/Shared/Config/FoodVendors.luau. Architecture and economy docs not edited yet. Overall tracked diff 6 files, 185 insertions and 67 deletions inclusive of pre-existing Item_Model_Briefs, STATUS and RestorationUIController edits. Index empty.

Only tracked Script Sync instances are TownTalk and RestorationUIController, both SyncedAsRoot and both exact paths resolve. Client, Controllers, Minigames and the three registration scripts are NotSynced. TownTalk installed/editor source matches disk after newline normalization and contains the Buy prompt. Studio Main server retains StorageShelfService, CashierService and TricycleService. Main client retains SoundController, TownsfolkController and SkinShopController. Remotes retains RequestGiveChange, RequestBuySkin and CashierUpdate. The Studio registration scripts were not edited by this pilot; pilot service/controller registrations and four remote declarations are disk-only and no new pilot ModuleScript, asset folder, StarterGui or runtime remote exists in Edit.

Prior execute_luau authored only the persistent ServerStorage.FoodTools folder, disabled/non-droppable FishballSkewer Tool, Handle, Fishball1–3 parts and one WeldConstraint on each ball. No Studio source writes. Prior temporary Play harness mounted Players.LocalPlayer.PlayerGui.FoodVendor (Frame, Title, Price, Policy, Status, Confirm and Cancel), with a fake response BindableEvent, controlled test avatar and Fixed camera, and 640 × 381 simulation. Native E opened the fake quote, displaying $2 and expiry policy. This was client harness evidence, not a live purchase. Both Talk and Buy were enabled in range in that harness. Those temporary objects and camera changes did not persist in the current Edit DataModel. Prior 24 fake-data server checks passed at their checkpoint before the later receipt-cache and use-ID edits, which were not rerun. R15 observed on the test avatar; grip, use and animated eating unverified. No real debit, grant, reset, commit, push, or publish. No authorized bite clip found in the inspected place. Installed purchase, touch, and two-player tests remain blocked pending approval and safe integration.

## 2026-11-25 17:36 +08:00 — Fishball Buy readiness and isolated regression rerun

Before patch, installed Play Fishball vendor spawned and Talk enabled. Buy was disabled with FoodVendor GUI and RequestFoodQuote absent. E produced no purchase UI. TownTalk had no remote wait or invocation, but could expose Buy based on a mounted GUI alone (as demonstrated in the prior harness). Changed only src/Client/TownTalk.local.luau through the existing exact sync root. Its nonblocking readiness check requires FoodVendorController ModuleScript, all three request RemoteEvents and the FoodVendorResult response RemoteEvent as well as the original GUI and target checks. Studio installed/editor sources contained the guard and matched one another. Disk SHA-256 1D627185D304F0C7C2A606A3C3BA0477195FBAE5B7E7D6A0EE46180E994AA177.

Installed Play at 640 × 381 with controlled avatar/camera: Fishball spawned, only Talk enabled and native F showed fitted Fishball dialogue. Native F showed fitted Townsperson1 dialogue and the Guide's Directory, Warehouse and Museum lines in order. No Buy UI. Stopped all Play runs and verified Edit mode.

Isolated fake-data harness from current disk sources, no installed modules or remotes: checked-in FoodVendorCheck 24 passed, 0 failed after receipt-cache and use-ID edits. Seven additional in-memory assertions passed (disconnect cleanup, rejoin capacity, stale timer isolation and use-ID echo among them), combined 31 passed, 0 failed. Duplicate confirmation and failed grant with one refund passed. Reset/disconnect tests invoke the shared Clear handler with fake players; no installed purchase or profile mutation exercised.

Read current Studio insertion anchors after EconomyService in Main.server, HudController in Main.local, RequestBuyCrate and BoxOpened in Remotes. Prepared handoff for Ace and Sean, with no new installations, registrations, mappings, purchases, real cash spend, staging, commit, push or publish. Existing disabled non-droppable ServerStorage.FoodTools.FishballSkewer retained.

## 2026-11-25 17:45 +08:00 — Backup branch and read-only Ace comparison

Created local branch dwayne/backup-before-sync-20261125 at 2e540ba without switching the main folder. No staging or commit. Waiting for explicit OK on exactly 12 paths: docs/Item_Model_Briefs.md, docs/STATUS.md, src/Client/Controllers/RestorationUIController.luau, src/Client/Main.local.luau, src/Server/Main.server.luau, src/Shared/Remotes.luau, src/Client/TownTalk.local.luau, src/Client/Controllers/FoodVendorController.luau, src/Client/Controllers/FoodPresentationController.luau, src/Server/Services/FoodVendorService.luau, src/Server/Tests/FoodVendorCheck.luau, src/Shared/Config/FoodVendors.luau. Checkpoint commit would use an isolated Git index or separate checkpoint worktree. Existing stash, main branch and excluded files untouched apart from this log append.

Created detached read-only comparison worktree C:\Users\dwens\dusty-finds-ace-canal-town-b11dec2 at b11dec2. RestorationUIController is byte-identical, SHA-256 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC. TownTalk differs only by the local readiness helper at 231–242 and its condition at 745, which must survive reconciliation. Only collision among 446 non-ignored untracked files is src/Client/TownTalk.local.luau. Compared Main server/client, Remotes and STATUS line-by-line and prepared review plan: use Ace registrations as the base, reapply Fishball entries surgically after Ace/Sean approval, retain both sets of STATUS evidence. Earlier Studio snapshot found LoadingScreen, RestorationUIController, server Main and Remotes differ from the branch; client Main matched. Resolve the Errored Restoration root and preserve disk files before addressing parent mappings. No Studio tools called or mappings changed in this task. No pull, merge, rebase, reset, clean, checkout of the main folder, push or publish.

## 2026-11-25 17:49 +08:00 — Local checkpoint and Restoration editor comparison

Approved 12-path checkpoint committed as bbeb743e54826fc94f82bfde9a9f7cbebf45d259 on dwayne/backup-before-sync-20261125 with an isolated index. Verified the commit paths exactly, and verified dwayne/restoration at 2e540ba, HEAD branch, original index bytes, stash list, status and 452 watched file hashes unchanged by the commit, including the Session Log before this authorized append. No push.

Read-only Studio in Edit, place 113871213495650. RestorationUIController installed and editor source matched each other, with 564 non-trailing lines versus 330 on disk (disk SHA-256 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC). Finish-ticket block identical in both. Disk retains Option A short hints, coral current chip, teal checkmarks, compact docked/normal layout and server-state resync. Studio has the newer Nov 25 left tracker, longer guide text, numbered equal-width chips, gold progress, and provisional Begin/AdvanceTo behavior with forward-only progress reconciliation. Studio line 203 credits Ace for the left-column layout; no author history was verified for the other changes.

Exact controller status Errored, Client and Controllers NotSynced, exact disk path did not resolve to an instance. Script Sync GetTooltip refused read access with missing RobloxScript capability. No underlying error message appeared in available Studio Output. No Studio edits, mapping operations, pull, merge, rebase, reset, clean, checkout or publish.

## 2026-11-25 17:52 +08:00 — Studio Restoration controller export and progression review

Read-only Studio Edit export of StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController editor source. Created a new UTF-8 byte-exact file using create-new semantics at C:\Users\dwens\dusty-finds-backups\RestorationUIController.studio-20261125.luau (21,789 bytes, SHA-256 4F12998A3D6A0B283C1CB89B708BD3716FF95252257536248F6A3204EB3D6324). Disk controller hash remains 5D1E067EB3A5634207910D998CE502DD33EC982E2A88AD0E80503BD371CE9DBC.

Reviewed Restoration_Contract.md, disk controller/runner, and installed editor UI/runner, server and pointer view. Studio runner opens provisional local play on Restore, preserves matching start confirmation (UID/index), and advances nonfinal steps after 0.45 s even before the delayed report or saved acknowledgement. Both inventory listeners move forward only, but RestoreSession resync can rebuild and reset an earlier or same step to zero. A matching provisional confirmation is the no-reset exception. Without a delivered resync, an older saved index alone cannot roll either Studio listener back. Confirmed-session Notify alone does not reset the runner. Server still validates and owns saved progress, ItemRestored and rewards. UI can look ahead and temporarily desync; it cannot confer completion. Exit retains existing local cleanup and remote path, with visual relocation and unsent delayed report cancellation. Finish ticket code remains shared, but layout clearance needs HUD v2 verification. Installed pointer filter covers buttons and named old blockers, not new TrackerCard, StepLabel or StepName by name. New bounds, overlap and active target pass-through unverified.

Disk 33-case harness, 285-case matrix, short-phone clearance, old footer/docked and 192 px chip evidence do not establish Studio redesign behavior. Proposed rerun at 640 × 381, 750 × 381 and 1280 × 720 with HUD v2, including every gameplay/finish footprint, mouse and touch pointer entry/crossing, same-step and backward resync, pending Exit and late save handling. No Play, Studio or mapping changes, Git integration, push or publish. Only this repo log was appended.

## 2026-11-25 17:57 +08:00 — Restoration source inventory and backup audit

Read-only Studio Edit comparison against local disk and detached Ace b11dec2, normalizing CRLF to LF for comparison only. Audited 23 direct Restoration scripts and integration call sites. Five match both: RestorationMinigamesController, PointerInput, Reassemble, Replace and RestorationCheck. Exported 18 differing or disk-absent editor sources byte-for-byte into C:\Users\dwens\dusty-finds-backups using create-new mode. Existing backups untouched. New filenames, byte lengths, SHA-256:

Test.studio-audit-20261125.luau|3089|09872BE4F4A675CBAFD093DA04B4DB1CB86CA32065BC1BCA62457E40D0D5B7D1
Scrape.studio-audit-20261125.luau|3844|13ABF2F35169C09001B104A3CBC5765CA509D4580E3FC23266C516A4395C187B
Socket.studio-audit-20261125.luau|5498|7157513726DAB46D16465485FDAE45379A90BCA9C9D8C6D0AE2F5FAF94AA5632
Rub.studio-audit-20261125.luau|10992|4708769F4568336C79A4FB729C619B8003D50CDAA6272E1BBD37D4D43830F4B1
WorkHints.studio-audit-20261125.luau|2949|F834E6EA55510FF15ED1F16E0B041C6095E78267714C3F226EF7DFA6C1BF1FDB
RestorationView.studio-audit-20261125.luau|25557|3A2880E25EF4FD67214DB861E6757AECA62FA3BC1AB1C398E6B5DF8E146A4156
SpotClear.studio-audit-20261125.luau|3465|647CC6D7DAD4DBB1F72C5AFEEC8545C58FF07630C8ECED7043417F427F007965
RestorationController.studio-audit-20261125.luau|18624|55BC2A603F43062CFC2AABBFBCFADA13BF9658DEEB299DBF1ACCA3A98887E9A1
ToolRig.studio-audit-20261125.luau|14584|0D8089F2CEDE7FB9577F7775BAD0D4924562D15EED30534D3E13153FE97309AC
RestorationMoreMinigamesController.studio-audit-20261125.luau|27772|50C079B35601C3A28BDBCD14BA599F96C00079713B9BC00BC35DA2E2C321A95A
RestorationUIController.studio-audit-20261125.luau|21789|4F12998A3D6A0B283C1CB89B708BD3716FF95252257536248F6A3204EB3D6324
RestorationSweep.studio-audit-20261125.luau|21799|61AFE8981595E725AB6CA25F0B631FFEBA3A10598316F98FA85D0D314962EB4C
RestorationService.studio-audit-20261125.luau|13241|95BCB73F670ACDEDAA348019535F184200A70F6587DFFF00CBCFF38F8F83CD12
InventoryController.studio-audit-20261125.luau|43855|DA68B1624A1886B17B33D63C326154BE636330E3249661725260FE69D05A097C
Client.Main.studio-audit-20261125.luau|4811|D4B6E7A1BE5F03B9C098D704719CD1A755AEF0295364973EC13E98E3CED42B3B
Server.Main.studio-audit-20261125.luau|3598|738D04D721C435140D023412B0B8599DB4A0578A66DEA3FD372D12892950D958
DevTools.studio-audit-20261125.luau|14807|7DB0461A69AA640DA72812BC64DD7E1412C2AC5B61EA8C13A8EDA88C82549F42
Remotes.studio-audit-20261125.luau|3660|D7BF58D5E823FF814D08753CEB88781E9D89B570F4884362A2ABC8C72AA4A2E0

Only RestorationController and RestorationUIController implement optimistic Begin/AdvanceTo. ProfileStore AdvanceToNextPageAsync is unrelated. Merge review: retain Studio HUD visuals, remove provisional and timer-based advancement from the runner and tracker, report one pending step with current session ID after minimum timing, advance on saved index and permit backward corrections, always rebuild same-step or backward RestoreSession, preserve ItemRestored authority, add TrackerCard/StepLabel/StepName to pointer blockers. Bench lock is a session-lifecycle change in Studio/Ace, separate from authoritative step protocol. No Studio writes, Play, mapping or Git integration. Only this repo log appended.

## 2026-11-25 18:03 +08:00 — Server-driven Restoration merge staged for review

Verified original Studio export SHA-256 values before staging. Created six new files under C:\Users\dwens\dusty-finds-backups\merge-staging: RestorationController.luau, RestorationUIController.luau, RestorationView.luau and the corresponding three unified .diff files. No existing files overwritten. Staged source SHA-256: runner 26951709A257EBCDA09DA2EB48D2210CE496A7FA6BF17FF18781154CC87CC1FC; HUD B343EA23527F8665F4A42CEA63FB3D2C1AD075E1E79612A03A202FA7D370BD3E; view 67E5ED937E50C13B4601EB8B02D3E225A1C28AFD1F1EB4F3234C7E0B47DA3E0B.

Removed provisional start and 0.45 s optimistic advance, kept the 0.45 s report timing margin, and scoped one pending report to the confirmed session and step attempt. Follow saved indices in either direction and rebuild on every valid RestoreSession, including same-index; backward inventory correction also discards the prior local view. Pending HUD text distinguishes step save from final completion. ItemRestored, visuals, object names, Reduce Effects and other minigames preserved. Pointer filter adds TrackerCard, StepLabel and StepName. Reviewed unified diffs only. Installed Play and rejection/missing-resync test matrix at 640 × 381, 750 × 381 and 1280 × 720 with HUD v2 remains proposed. No Studio, mapping, Git, install, Play, push or publish actions. Only this repo log appended.

## 2026-11-25 18:07 +08:00 — Staged Restoration diff read-through

Read the three staged unified diffs, staged sources, and related Ace b11dec2 sources without changing staging, Git, mappings or Studio. Report is gated by per-attempt reported flag, same session/index/generation, and Economy.MinStepSeconds[type] plus 0.45 s client margin. Ace b11dec2 used +0.25 s and no retransmit or missing-resync recovery beyond changed saved state, a delivered RestoreSession, or Exit. Staged changes preserve that recovery and invalidate prior delayed reports. HUD owns pending copy and both HUD and runner listen separately to RestoreSession. Reviewed normal cleanup and found existing deferred focus-hide race and uncancelled delayed snap audio, so repeated rebuilds are not proven leak-free. Normal server final success sends ItemRestored only; rejection can send RestoreSession only. A stale RestoreSession delivered after ItemRestored could hide the ticket and re-open a step, and duplicate ItemRestored delivery has no client dedupe. Full diffs and line-referenced analysis delivered in reply. Only this repo log appended.

## 2026-11-25 18:14 +08:00 — Restoration merge staging v2

Created new RestorationController.v2.luau, RestorationUIController.v2.luau, RestorationView.v2.luau and three matching unified diffs in C:\Users\dwens\dusty-finds-backups\merge-staging. Verified v1 hashes before reading and did not overwrite any file. v2 runner SHA-256 77EB061895E6D725FBB040D15303979A88598B5ACA59A6269E8EF5EDC923B2E8; HUD 78ED042FDA96E74A5F9E6231C37489424A8556108A904ABAC76CC919F8F7D797; view 51AAD41FF67DE710C8DE848D20678E0630B5550225B03F50A1E29CB42FB062BE.

Reporting margin is +0.25 s as in Ace b11dec2. Runner and HUD share an internal UID guard via the existing controller registry, with independent cleanup and ticket flags so handler order does not affect dedupe. Same-UID RestoreSession is ignored after completion until an explicit RequestStartRestore reaches the send path. Same UID reused by server without a local request would be blocked; once reopened, late events for old and new finishes cannot be reliably distinguished because ItemRestored has no session ID. Added focus hide early return after cleanup. Polish timing, duplicate finish, late resync and same-UID Exit/Continue added to proposed three-size checks. Static diff review only. No Studio, Git, mappings, v1, exports or other changes. Only this repo log appended.

## 2026-11-25 18:15 +08:00 — Restoration v2 UID guard read-through

Read the three v2 unified diffs and traced staged runner/HUD/view against the inventory and Main exports and Ace b11dec2 server code. The shared per-client UID table lives on the existing controller registry and adds no instance, module, mapping, connection or task. A valid ItemRestored callback can set its runnerHandled or ticketShown bit independently. Only a same-UID RequestStartRestore that finds a bench clears the record before sending. Opening inventory from the bench, Exit, Done and delivered RestoreSession do not clear it. A failed final save sends no ItemRestored for the failed attempt, so failure and its resync do not set the guard. Late completion events are uncorrelated beyond UID, and a duplicate after an explicit clear can recreate the record. Entries persist across teardown for dedupe and can accumulate until client lifetime ends. Full diffs and line references supplied in reply. No Studio, staging, mapping or Git edits. Only this log appended.

## 2026-11-25 18:26 +08:00 — Origin refresh

Ran git fetch origin. Both origin/main and origin/ace/canal-town remain at b11dec27f2663117e7c420186ef12b166ec8a904 (docs: STATUS resume list; remove the stale loading-screen backup (src/Loading now has the real file on main)). No commits or diff since b11dec2. dwayne/restoration remains at 2e540bafa6e412f0efa277e836b76ffa1166cecc. No new worktree. No working source, stash, backup branch, existing worktree, Studio or sync mapping changes. Only this log entry was appended.

## 2026-11-25 18:58 +08:00 — Four Mythic and Secret item model plans

Read origin/main b11dec2 item config, contract draft, briefs, Blender pipeline, common.py and kettle_hq.py. Inspected Studio in Edit: all four production models were absent. Installed ToyCar has Wheel1/Wheel2 pairs, AlarmClock has Bell1, and Gramophone has Horn1 plus LooseParts.DecoyA and DecoyB. The installed Socket module matches recipe prefixes and requires exact socket/loose partner names, so the proposals use Crystal1, Hand1, Gem1 and Ring1. Existing Dirt decal 93083058140379 and Rust decal 115354103542797 are planned for reuse. Bench1 marker offsets checked on six plots; Bench2 checked in archived templates only. Proposed Base-centered footprints, static material groups, per-item upload approvals and installed Play coverage. No model, upload, Studio, config, sync or Git changes. Waiting for approval.

## 2026-11-25 19:06 +08:00 — Crystal Music Box Blender pilot

Verified Blender CLI 5.3.0 and bundled Python 3.13.13. Created tools/blender/crystal_music_box.py and exported the final GLB and inspected 640x381 assembled and 750x381 empty-seat previews in dusty-finds-backups/model-pilot/final. Earlier preview iterations preserved. Seven meshes, 2624 triangles, 1.900 x 1.185 x 1.935 studs (width x height x depth), GLB SHA-256 3BD3C43297B1A14AECA8795265B92340FC62678312F53B4971423C3AF711D2A4. Planned Studio wrap: 12 BaseParts with Base, three Dirt carriers reusing decal 93083058140379, Crystal1 socket and loose mesh pair, Case/OpenLid/BrassTrim polish surfaces, no TestPoint. Studio wrapping and runtime tests pending; no upload, import, Studio, Git, sync or profile changes.

## 2026-11-25 19:07 +08:00 — Crystal Music Box test-place import blocked

User approved upload of the final CrystalMusicBox GLB only for the separate WipePrototype.rbxl place. Verified the GLB SHA-256 3BD3C43297B1A14AECA8795265B92340FC62678312F53B4971423C3AF711D2A4. Studio connector listed only shared place 113871213495650 in Edit mode. Could not locate the prototype file via the workspace, backup folder, or user-folder search. No upload, insertion, Studio edit, Git or profile change. Mesh IDs, moderation, wrapping, contract rays and screenshots remain pending until the local prototype is open and connected.

## 2026-11-25 19:11 +08:00 — Crystal Music Box local test place verified

Studio connector confirmed CrystalMusicBoxTest.rbxl (Place2, Edit, local, PlaceId 0, GameId 0; session 19a831dc-949f-46ed-9199-dcc916d55bd3). Planned upload owner is the Dusty Finds group 165295576. The local session denied the asset:read permission probe. No upload, Studio edit, Git, sync or profile change. Import, mesh IDs, wrapping, raycasts and screenshots remain pending.

## 2026-11-25 19:14 +08:00 — Crystal Music Box pilot target mismatch

Studio connector listed only cloud-backed Untitled Experience in Edit mode, PlaceId 107889945195177, GameId 10778984248, session 517fd0e3-9c02-4990-a26f-fef56313b96d. It did not identify the authorized local CrystalMusicBoxTest.rbxl. Stopped at target verification before upload, import, or any Studio edit. Only this log was appended.

## 2026-11-25 19:18 +08:00 — Crystal Music Box XML test place creation stopped

The requested CrystalMusicBoxTest.rbxlx shares its base name with existing CrystalMusicBoxTest.rbxl (89,032 bytes) in the model-pilot backup folder. Stopped before writing or verifying XML as requested. No Studio or connector use. Only this log was appended.

## 2026-11-25 19:20 +08:00 — Crystal Music Box local XML test place created

After approval to proceed with the same base name, created model-pilot/CrystalMusicBoxTest.rbxlx alongside the existing binary place. XML parser verified Roblox version 4, anchored grey SmoothPlastic Baseplate (512 x 20 x 512 at 0, -10, 0), anchored SpawnLocation sitting on top, and ServerStorage.TestPlaceMarker = CrystalMusicBoxTestPlace. File is 1,573 bytes. SHA-256 25D13C630C64EE7E44A0F61EB1A352B0C1CB8EF347F5689E89E50740BCB821B7. No Studio or connector use, so loading and runtime IDs were not tested. Only this log was appended in the repo.

## 2026-11-25 19:21 +08:00 — Crystal Music Box XML pilot preflight blocked

Studio connector listed one unavailable session (d1221974-1823-4fb6-b79d-3f96d82f2df9) reporting Place is not open. Could not verify CrystalMusicBoxTest.rbxlx, Edit mode, runtime IDs, marker or Workspace contents. Stopped before upload or Studio edits. Proposed asset owner remains Dusty Finds group 165295576, pending user confirmation before upload. Only this log was appended.

## 2026-11-25 19:24 +08:00 — Crystal Music Box XML pilot Workspace check

Connector verified one local CrystalMusicBoxTest.rbxlx session (cff81d4b-6393-4933-998c-f0e30d1ab74d), Edit mode, PlaceId 0, GameId 0, and ServerStorage.TestPlaceMarker = CrystalMusicBoxTestPlace. Workspace had Baseplate and SpawnLocation plus Studio default Terrain and Camera. Stopped on the literal Workspace mismatch. No upload or Studio edits. Dusty Finds group 165295576 remains the proposed upload owner, pending confirmation.

## 2026-11-25 19:26 +08:00 — Crystal Music Box group upload blocked

Reverified the only Studio session as local CrystalMusicBoxTest.rbxlx in Edit (PlaceId 0, GameId 0), marker CrystalMusicBoxTestPlace, Workspace Baseplate/SpawnLocation/Terrain/Camera. User confirmed Dusty Finds group 165295576 as sole upload creator. Read-only Open Cloud permission probe returned asset:read not granted in this session. Stopped as requested before upload or Studio edits. Asset IDs, moderation, contract wrap, raycasts and screenshots pending. Only this log was appended.

## 2026-11-25 19:29 +08:00 — Crystal Music Box shared-place pilot upload blocked

User authorized direct installation of the CrystalMusicBox pilot into the shared game. Verified Studio Edit place 113871213495650, group owner 165295576, and no existing CrystalMusicBox model in Assets.Items. asset:read and asset:write probe passed. The upload of the approved GLB was rejected because model-pilot/final is not an approved upload directory. No asset was created and no Studio edits or publishing occurred. Only this log was appended.

## 2026-11-25 19:32 +08:00 — Crystal Music Box shared-place pilot installed

Uploaded the approved CrystalMusicBox GLB under Dusty Finds group 165295576 and installed only ReplicatedStorage.Assets.Items.CrystalMusicBox in Edit mode (place 113871213495650). Model 77807036218305 and all seven mesh assets approved: Case 77697326259264, OpenLid 74705272226813, CapizFan 128313093094031, BrassTrim 112870065268457, Mechanism 96639996202637, WindKey 93678363839917, Crystal1 104686756286731. Verified 12 parts, Base lowest and PrimaryPart, negative-Z front, anchored/noncollidable, no TestPoint. Assembled 1.900 x 1.285 x 1.936; tray 1.900 x 1.102 x 2.603 studs. Bench-eye rays first-hit all three Dirt carriers and Crystal1 socket. Captured assembled and empty views at native Studio 1732x800 only. Temporary staging removed. No Play, profile changes, script edits, Git changes or place publish. Phone screenshots and installed gameplay checks pending.

## 2026-11-26 18:11 +08:00 — NPC life WP1 staged for Sean and Ace

Fetched origin only. origin/main is 8d2d5bc3c41f7afc849d30b11b8ff68eb27c9a7e. Created dwayne/npc-wp1 in C:\Users\dwens\dusty-finds-wp1. Changes stay in that worktree: CustomerNpcService retries pathfinding once, uses Leave(pathBlocked) and a 0.6 s fade on blocked visits instead of a waypoint teleport, and records queue arrival. CustomerQueueCheck uses scripted outcomes and in-memory records. Separate unapplied DevTools registration diff and fixture/config notes are in wp1-review. Git patch checks passed; baseline and Studio tests are pending. No Studio or sync changes, no profile access, no Git staging, commit or push. Main checkout branch, backup ref, stash and prior worktree retained. Only this log appended in the working checkout.

## 2026-11-26 18:17 +08:00 — WP1 review handoff corrected

Updated only the separate worktree wp1-review/NOTES.md and this log. Corrected the baseline to Play with a real joined Player and live EndToEnd off. Documented separate PlotCheck and DevToolsCheck commands, the fake-data CustomerQueueCheck command, and cleanup risks. Both review diff hashes unchanged. No Studio, sync, source or Git changes.

## 2026-11-26 18:25 +08:00 — WP1 manual installation preflight

Read-only Studio Edit check confirmed Dusty Finds: Restore & Sell, place 113871213495650. CustomerNpcService saved as a new .studio-wp1-preinstall-20261126.luau backup. Studio Source and editor text matched; LF-normalized Studio and 8d2d5bc base SHA-256 EA04CAB417F474FC1F1EF750C928A48D19E93BD45100AFD66500FC8A2DDD9D84. Patched hash 142AEF0D52B32A9F5EE3ACAEFCA56BC28583E24452BE669E94389798E418CAFB. No existing Studio CustomerQueueCheck. WP1 worktree content exactly matched WP1.diff and git diff --check passed. Manual steps supplied; no installation, tests, Studio writes, sync, Git or profile changes. DevTools registration remains unapplied.

## 2026-11-26 18:36 +08:00 — WP1 shared-place baseline before installation

Verified Dusty Finds: Restore & Sell 113871213495650 in Edit. One authorized Play session. Server testAll without live E2E returned PlaceVersion 0, 1098 passed, 2 failed (ConfigCheck 392/1 with first failure omitted by summary and earlier output truncated; SystemsCheck 149/1, Flea Market expected average ~241 vs 256.025835). CustomerCheck 51/0, CashierCheck 16/0, PersonalityCheck 16/0. Separate server DevToolsCheck 26/1, giveBox gives 3 Unopened items in one box (fake-data assertion). PlotCheck not rerun. Server LogService confirmed both result markers and no MessageError entries; client log history also contained no MessageError entries. Stopped and confirmed Edit. No installation or manual gameplay/profile actions.

## 2026-11-26 18:48 +08:00 — WP1 read-only installation verification

Dusty Finds: Restore & Sell 113871213495650 in Edit. Exactly one CustomerNpcService ModuleScript under Server.Services; Source and editor match, 28,430 LF UTF-8 bytes, SHA-256 142AEF0D52B32A9F5EE3ACAEFCA56BC28583E24452BE669E94389798E418CAFB, equal to patched worktree. Contains pathBlocked and QUEUE_GAP. Exactly one CustomerQueueCheck ModuleScript under Server.Tests; Source and editor match worktree, 4,591 bytes, SHA-256 07D133C2DC3F10B2A30C42EC448918E63CA3FD62B4F375493A7C29DBFCEE8776. No other direct CustomerNpc or CustomerQueue prefix matches. Preinstall backup exists and matches base EA04CAB417F474FC1F1EF750C928A48D19E93BD45100AFD66500FC8A2DDD9D84. No Studio, sync or Git changes or tests. Only this log appended.

## 2026-11-26 18:51 +08:00 — WP1 status documented in review worktree

Added one WP1 entry to C:\Users\dwens\dusty-finds-wp1\docs\STATUS.md on dwayne/npc-wp1, recording Studio-only installation, source hashes, Dwayne's 11/0 playerless CustomerQueueCheck, preinstall baseline, pending live checks and the open Ace and Sean review questions. git diff --check passed for STATUS.md. Only that STATUS file and this log changed. No Studio, sync or Git index changes.

## 2026-11-26 19:00 +08:00 — Townsfolk water route audit

Read-only Studio Edit audit in Dusty Finds: Restore & Sell 113871213495650. Verified the 34 installed routes match origin/main 8d2d5bc3c41f7afc849d30b11b8ff68eb27c9a7e and checked controller forward and return offset behavior. Scanned 430 directed legs / 27,222 points, spaced 2 studs plus endpoints and at lateral offsets -1.2, 0, +1.2. Terrain liquid occupancy, water-inclusive rays and named or Water-material geometry identified no water-contact sample or 3-stud radial margin probe hit. Park.Pond is a glass cylinder centered (-205, 9.2, 251), radius 13, nearest lane at route 10 leg 12 around (-205, 8.5, 225.2), 12.8 studs from water edge horizontally. Separate short solid-ground probes missed on legs 4/4, 5/16, 7/10, 9/14, 18/2, 27/8, 29/2, 30/1 and 31/2. No confirmed water-offending legs to edit, so no Stage 2 candidate or diff created. No Studio, route, Git, sync or NPC changes. Only this log appended.

## 2026-11-26 19:07 +08:00 — Townsperson12 reported-location follow-up

Read-only Studio Edit in Dusty Finds: Restore & Sell 113871213495650. Surveyed around (0, 8.5, 84): 350 instances, 3,136 empty Terrain cells, 54 street-height cobblestone candidates and 562 route/bounds comparisons. The three reported coordinates raycast to collidable tan CorePlatform_Fill.Platform parts at y 8.5, with no water hit. Townsperson sightings align with route 12 legs 12 and 14. Top-down view and full inventory supplied. No Studio, route, sync or Git changes. Only this log appended in the repo.

## 2026-11-26 19:23 +08:00 — Upper-plaza moat route fix staged

Verified Dusty Finds: Restore & Sell 113871213495650 in Edit and live Townsfolk route strings equal origin/main 8d2d5bc. The cyan SmoothPlastic, non-queryable Park.Moat cylinder is centered at (-80,17.475,0), radius 48, top Y 18.2. Confirmed footprint crossings on 15/1, 15/2, 16/1, 16/2, 17/1, and 18/1. Staged full Townsfolk.luau and unified diff in dusty-finds-backups/townsfolk-water-fix, with only those four route strings changed. Candidate checked read-only in Edit over 1,284 upper-route samples including all three lanes and both directions; zero within 3 studs, closest continuous lane 3.052 studs. New corners have ground and six-stud collidable headroom and no sampled visible noncollidable knee/chest/shoulder obstruction. No Play verification, installation, Studio edits, Git or sync changes. Only this log appended in the repo.

## 2026-11-26 19:32 +08:00 — Townsfolk route install rolled back

Confirmed shared place 113871213495650 in Edit. New backup C:\Users\dwens\dusty-finds-backups\Townsfolk.studio-preinstall-20261126.luau. Preflight Studio/base LF SHA-256 5E393565744CFD789BAB328662E90271858AE6D8592F7C897F627766488054CD; staged D4CB1D0B66D9D5EB7959CB45F6D485C01A9AEA72FED0F99A06088006C3B99A10; verified exact diff and route indices 15–18 only. Updated only the Config ModuleScript via ScriptEditorService. Editor text and installed source matched the staged file, but direct require in Edit returned the original route table, consistent with a cached module. As requested, immediately restored the backup and verified Source/editor equal base again. No new red messages observed before rollback. No Play, script sync, Git or publish changes. Walking unverified.


## 2026-11-26 — Townsfolk moat route fix reinstalled

Reinstalled only ReplicatedStorage.Shared.Config.Townsfolk in Dusty Finds: Restore & Sell (113871213495650), in Edit mode, using ScriptEditorService.UpdateSourceAsync. LF-normalized SHA-256 before: 5E393565744CFD789BAB328662E90271858AE6D8592F7C897F627766488054CD (base 8d2d5bc). Staged and installed: D4CB1D0B66D9D5EB7959CB45F6D485C01A9AEA72FED0F99A06088006C3B99A10. Editor text and Source agreed.
A fresh unparented ModuleScript clone evaluated successfully and returned 34 routes, Count 36 and CountReduced 10. Only routes 15–18 changed, all four matched the staged routes, and every other route and setting matched the backup. Temporary verification clones were destroyed, the DataModel descendant count matched, and Output recorded no new errors. No rollback was needed.
Kept C:\Users\dwens\dusty-finds-backups\Townsfolk.studio-preinstall-20261126.luau and created C:\Users\dwens\dusty-finds-backups\Townsfolk.studio-preinstall-20261126-1.luau. Studio remained in Edit mode. Walker behavior remains unverified in Play.



## 2026-11-26 - WP2 preflight

Checked dwayne/npc-wp1 at 8d2d5bc3c41f7afc849d30b11b8ff68eb27c9a7e and Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Live CustomerNpcService matched the installed WP1 worktree base (LF SHA-256 142AEF0D52B32A9F5EE3ACAEFCA56BC28583E24452BE669E94389798E418CAFB). Live CustomerUIController matched the 8d2d5bc base (LF SHA-256 E981D5BADFAD3A035EA52149F820E62F4548DD49CA52B6B6FD7FBBD518135BD6). Existing worktree git diff --check was clean.

Stopped before WP2 edits or installation. Both existing modules use script.Parent.Parent for dependencies and cannot load as individually unparented clones. A detached folder hierarchy with dependency copies would preserve relative paths while keeping verification out of the DataModel. CollectionBookService computes rating from upgrades and exhibits; RefreshRating only republishes the result. There is no current complaint or fast-service tip hook. The existing cashier-open wait pause is available without a payout change.



## 2026-11-26 - WP2 customer patience installed for logic review

Built in C:\Users\dwens\dusty-finds-wp1 on dwayne/npc-wp1 at 8d2d5bc. Review diffs in wp2-review are against installed WP1 for CustomerNpcService and against 8d2d5bc for CustomerUIController. git diff --check and reverse patch checks passed. Added CustomerPatience and PatienceCheck. Only queue/till waiting spends the cumulative visit budget. Walking, browsing and serving pause it. The bubble changes border and uses Filipino complaint text; expiry requests one impatient Leave through existing cleanup. Cashier and rating rules are unchanged.

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Rechecked and backed up both live base sources to C:\Users\dwens\dusty-finds-backups\{CustomerNpcService,CustomerUIController}.studio-wp2-preinstall-20261126.luau. LF SHA-256 before: CustomerNpcService 142AEF0D52B32A9F5EE3ACAEFCA56BC28583E24452BE669E94389798E418CAFB; CustomerUIController E981D5BADFAD3A035EA52149F820E62F4548DD49CA52B6B6FD7FBBD518135BD6. After: CustomerNpcService D7774B1DD79988AC2F624F8ED09B8C552B2C9368C80D440ABB459A02E2519434; CustomerUIController 042671296F52C3AD6A0EF888B568F25C464ECD7601ECD0DA612700E357ECD0D5; CustomerPatience CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C; PatienceCheck B1CCF2ED092164952876C8094238716567E5704662BC289BD3A6337E190A8FF8. Editor and Source matched the staged files.

Detached fake-data checks passed 11/11 before installation and 11/11 using installed sources. UI loaded in a detached fixture with stubbed ClientState to avoid production remote initialization. Temporary hierarchies destroyed. No Play, real checkout, sale or profile operation ran. DevTools registration is a review-only diff for Ace. Installed sale call sites require Checkout or the cashier change flow; timer comments are stale. Live pacing, walk-out, FIFO and prompt cleanup, phone readability, actual client startup and two-player checks remain pending.



## 2026-11-26 - WP2 corrections installed for second logic review

Confirmed the three findings against the code. Corrected missing waiting rigs through one rigMissing Leave with reservation/queue cleanup and prompt refresh; reused existing CashierService.SetCashierState calls to settle exact intervals, with an expiry check before opening; made the client wait for Shared/Config/CustomerPatience. The existing WP1 impatient walk-out, budgets, thresholds, complaints and payout/rating behavior were preserved. No Ace-owned file changed.

Studio 113871213495650 stayed in Edit mode. All four installed WP2 source/editor texts matched their recorded bases immediately before installation. Created four backups under C:\Users\dwens\dusty-finds-backups with suffix .studio-wp2-fixes-preinstall-20261126.luau. Updated only CustomerNpcService, CustomerUIController and PatienceCheck through UpdateSourceAsync. Their installed/editor texts matched the worktree and no rollback was needed. Final LF SHA-256:
src/Server/Services/CustomerNpcService.luau
4B5F498015A50F2EB7FE2451DAC682B45FC5D20B98DAFD4326E2236EF0CD5FE7
src/Client/Controllers/CustomerUIController.luau
1E42100D640C972CD03449F058BAC6E0C6395F9C5C7176358230F8C646E2219D
src/Shared/Config/CustomerPatience.luau
CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C
src/Server/Tests/PatienceCheck.luau
22EC497674A16EB96DACD2CABFEB3677A66532ECD5DB58947A846D94321AD869

Detached PatienceCheck passed 23/23 before and after installation. This included destroyed/reparented waiting rigs, successor index advancement, cashier open/close between polls and deadline boundaries. Delayed Config fixture showed the UI remained pending until CustomerPatience arrived. Fake records, fixture UI dependencies and detached trees were used; no Play, sales, grants or profile operations ran. Review diffs and NOTES updated in wp2-review; git diff --check and reverse patch checks passed. Actual client startup, timing, walking, UI and two-player checks remain pending second logic review.


## 2026-11-29 - Detached WP2 cashier regression and WP3 plan

Dusty Finds: Restore & Sell (113871213495650), Edit. Applied both proposals only to fresh detached clones of current Studio services. Relocated the final NPC export hunk by its unchanged anchor to preserve newer exports. Studio has no PatienceCheck; used worktree tests. Versioned fixtures supply InventoryService.SalePrice and CustomerService.PatienceMult. Original failures: Folder.Server.Tests.Integration:118: Folder.Server.Services.CashierService:126: attempt to call a nil value; [PatienceCheck] CRASHED Folder.Server.Services.CustomerNpcService:776: attempt to call a nil value. Initial loader returned Requested module experienced an error while loading due to its detached Remotes bridge path. No proposed production patch changed.

Final run: integration 41 assertions; CashierCheck 16/16; CustomerQueueCheck 11/11; PatienceCheck 23/23. No failures. Detached root destroyed; count 50232 before and after the final run. Unchanged LF SHA-256: CashierService FD6CA964379F8F93F295288819765873C655640FB2345CA1F9F7A5881E8EE48E; CustomerNpcService 5FE0F35443D17B47E5BE281422E6355A829F869BF5A4467D5018778BF86B22E9; CustomerUIController 1E42100D640C972CD03449F058BAC6E0C6395F9C5C7176358230F8C646E2219D. No Play, sales or profiles.

PASS [fixture line 66] both initial tills open independently
PASS [fixture line 16] Leave sees one live fake reservation
PASS [fixture line 68] destroyed rig stops its waiting tick
PASS [fixture line 69] destroyed rig releases once with rigMissing
PASS [fixture line 56] deferred cleanup is queued
PASS [fixture line 71] only the destroyed rig’s till closes
PASS [fixture line 72] successor reaches index 1 and other till stays open
PASS [fixture line 76] repeated cleanup preserves successor till
PASS [fixture line 77] stale tick does not release again
PASS [fixture line 16] Leave sees one live fake reservation
PASS [fixture line 80] reparented rig stops its waiting tick
PASS [fixture line 56] deferred cleanup is queued
PASS [fixture line 84] delayed cleanup preserves successor and other shop
PASS [fixture line 85] no extra close and one release for reparenting
PASS [fixture line 101] production opening reached inventory validation
PASS [fixture line 102] till state matches admission decision
PASS [fixture line 103] open event only on admission
PASS [fixture line 104] no close event on rejection
PASS [fixture line 107] admitted service pauses past former deadline
PASS [fixture line 114] other shop’s till survives
PASS [fixture line 16] Leave sees one live fake reservation
PASS [fixture line 101] production opening reached inventory validation
PASS [fixture line 102] till state matches admission decision
PASS [fixture line 103] open event only on admission
PASS [fixture line 104] no close event on rejection
PASS [fixture line 110] expired admission leaves as impatient
PASS [fixture line 111] expired customer never enters service or advances on stale tick
PASS [fixture line 112] expired admission releases once
PASS [fixture line 114] other shop’s till survives
PASS [fixture line 16] Leave sees one live fake reservation
PASS [fixture line 101] production opening reached inventory validation
PASS [fixture line 102] till state matches admission decision
PASS [fixture line 103] open event only on admission
PASS [fixture line 104] no close event on rejection
PASS [fixture line 110] expired admission leaves as impatient
PASS [fixture line 111] expired customer never enters service or advances on stale tick
PASS [fixture line 112] expired admission releases once
PASS [fixture line 114] other shop’s till survives
PASS [fixture line 121] legacy Close(player) clears till and bubble and sends closed
PASS [fixture line 124] legacy Close(player, false) clears till and bubble without notification
PASS [fixture line 125] zero checkout, debit or payout spy calls

CashierCheck
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)

CustomerQueueCheck
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS missing till marker has no queue point

PatienceCheck
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

WP3 plan only. Verified remote main at 8d2d5bc3c41f7afc849d30b11b8ff68eb27c9a7e. Reuse existing personality rolls, prompts, haggling and cashier. Missing pieces are dollar quotes, a decline warning, per-type decline risk and an optional bounded counter pending Ace approval. No production installation performed.



## 2026-11-29 - Cashier pair preflight passed; Studio install rolled back

Confirmed Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio sources matched the approved LF SHA-256: CashierService FD6CA964379F8F93F295288819765873C655640FB2345CA1F9F7A5881E8EE48E; CustomerNpcService 5FE0F35443D17B47E5BE281422E6355A829F869BF5A4467D5018778BF86B22E9. Preserved exports in dusty-finds-backups with suffix .studio-cashier-preinstall-20261129.luau. Patched finals saved in wp2-review with suffix .studio-cashier-final-20261129.luau. Final hashes: CashierService 728BB20BDCAB6172CF61181D2361F61F0FF8911024A4BB012BA9D7F3CF9335CB; CustomerNpcService 5AB10CEB2FEA0E8480F4679271246F6EE88575ECC2ECABBA5A1DC2D2933013C6.

Detached preflight passed cashier integration 41 assertions, CashierCheck 16/16, CustomerQueueCheck 11/11 and PatienceCheck 23/23. Both legacy close signatures passed. Attempted the pair with ScriptEditorService.UpdateSourceAsync. Immediate post-write verification returned AssistantCommand:3230: integration failed. Rolled back the pair. Immediate NPC rollback assertion returned AssistantCommand:3255: rollback mismatch; a separate subsequent read confirmed both editor texts and both Source properties exactly match their approved base exports after LF normalization. The post-write wrapper did not retain the individual failing assertion, so the cause is unconfirmed. No WP3 edits or installation occurred because Part A did not pass installed verification. No Play, sales, grants, profiles, sync mapping changes, commit, push or publish.



## 2026-11-29 — Cashier integration retry — verified in Edit mode

Dusty Finds: Restore & Sell (113871213495650). Intact preinstall backups and saved final files verified. CashierService LF SHA-256 before FD6CA964379F8F93F295288819765873C655640FB2345CA1F9F7A5881E8EE48E and after 728BB20BDCAB6172CF61181D2361F61F0FF8911024A4BB012BA9D7F3CF9335CB. CustomerNpcService LF SHA-256 before 5FE0F35443D17B47E5BE281422E6355A829F869BF5A4467D5018778BF86B22E9 and after 5AB10CEB2FEA0E8480F4679271246F6EE88575ECC2ECABBA5A1DC2D2933013C6.

Both scripts installed as the approved pair via ScriptEditorService.UpdateSourceAsync; no rollback. The follow-up read confirmed editor text and installed Source both equal the saved finals after LF normalization. The existing detached verification, augmented with assertion names and stack capture, returned identical named output before installation from disk and afterward from the installed Source. Fresh ModuleScript identities and dependencies were used per suite, and the detached root was destroyed. Place descendant count was 50229 before and after. The previous failure did not retain the failing assertion, so its cause remains unconfirmed. No WP3, Play or real profile operations. Native prompt and gameplay behavior remain unverified.

### Integration fixture v2

1. PASS both initial tills open independently (fixture line 66)
2. PASS Leave sees one live fake reservation (fixture line 16)
3. PASS destroyed rig stops its waiting tick (fixture line 68)
4. PASS destroyed rig releases once with rigMissing (fixture line 69)
5. PASS deferred cleanup is queued (fixture line 56)
6. PASS only the destroyed rig’s till closes (fixture line 71)
7. PASS successor reaches index 1 and other till stays open (fixture line 72)
8. PASS repeated cleanup preserves successor till (fixture line 76)
9. PASS stale tick does not release again (fixture line 77)
10. PASS Leave sees one live fake reservation (fixture line 16)
11. PASS reparented rig stops its waiting tick (fixture line 80)
12. PASS deferred cleanup is queued (fixture line 56)
13. PASS delayed cleanup preserves successor and other shop (fixture line 84)
14. PASS no extra close and one release for reparenting (fixture line 85)
15. PASS production opening reached inventory validation (fixture line 101)
16. PASS till state matches admission decision (fixture line 102)
17. PASS open event only on admission (fixture line 103)
18. PASS no close event on rejection (fixture line 104)
19. PASS admitted service pauses past former deadline (fixture line 107)
20. PASS other shop’s till survives (fixture line 114)
21. PASS Leave sees one live fake reservation (fixture line 16)
22. PASS production opening reached inventory validation (fixture line 101)
23. PASS till state matches admission decision (fixture line 102)
24. PASS open event only on admission (fixture line 103)
25. PASS no close event on rejection (fixture line 104)
26. PASS expired admission leaves as impatient (fixture line 110)
27. PASS expired customer never enters service or advances on stale tick (fixture line 111)
28. PASS expired admission releases once (fixture line 112)
29. PASS other shop’s till survives (fixture line 114)
30. PASS Leave sees one live fake reservation (fixture line 16)
31. PASS production opening reached inventory validation (fixture line 101)
32. PASS till state matches admission decision (fixture line 102)
33. PASS open event only on admission (fixture line 103)
34. PASS no close event on rejection (fixture line 104)
35. PASS expired admission leaves as impatient (fixture line 110)
36. PASS expired customer never enters service or advances on stale tick (fixture line 111)
37. PASS expired admission releases once (fixture line 112)
38. PASS other shop’s till survives (fixture line 114)
39. PASS legacy Close(player) clears till and bubble and sends closed (fixture line 121)
40. PASS legacy Close(player, false) clears till and bubble without notification (fixture line 124)
41. PASS zero checkout, debit or payout spy calls (fixture line 125)

### CashierCheck

PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)

### CustomerQueueCheck

PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS missing till marker has no queue point

### PatienceCheck

[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed



## 2026-11-29 - Narrow WP3 haggle quote installed in Studio Edit

Confirmed Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports matched all three approved base hashes. Backups for CustomerNpcService, CustomerUIController and CashierService were created under C:\Users\dwens\dusty-finds-backups with the .studio-wp3-preinstall-20261129.luau suffix. Sources and unified diffs are in C:\Users\dwens\dusty-finds-wp1\wp3-review.

Installed four approved modules with ScriptEditorService.UpdateSourceAsync. Separate read confirmed editor text and Source match disk after LF normalization. LF SHA-256:
- CustomerNpcService: 5AB10CEB2FEA0E8480F4679271246F6EE88575ECC2ECABBA5A1DC2D2933013C6 -> EA8FE5C252ED14D2979CC2740EA92A7EA3453A899D190B1CA8340B4C80D64895
- CustomerUIController: 1E42100D640C972CD03449F058BAC6E0C6395F9C5C7176358230F8C646E2219D -> BAF57BBF41C5174CC80BE1744CFF1F00D1EC1FAC2AF1FDDD8F3976F492AB8AD6
- CustomerHaggling: new 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A
- HaggleCheck: new 63BB2A6DAA50AD309EEB4883E761D716E592C8698C26871942C80196754DC637
- CashierService unchanged: 728BB20BDCAB6172CF61181D2361F61F0FF8911024A4BB012BA9D7F3CF9335CB

The owner bubble uses the server quote and plain walk-away warning. Existing Accept/Decline prompts bind to the specific offer. The server rejects expired, stale, out-of-order or repriced offers. Every type defaults to discount times 0.8, and a customer who stays at full price still does not tip. The quote and till share the price helper and rounding. Later pricing input changes after acceptance can still affect the independently computed till. No counteroffer, new remotes, shared payout changes or Ace-owned changes were installed.

Fresh detached instances were used for each suite both before install from disk and after install from installed Source. The named results below were identical in both runs. Post-install fixture count was 50233 before and after. HaggleCheck 13/13, cashier integration 41/41, CashierCheck 16/16, CustomerQueueCheck 11/11, PatienceCheck 23/23, and UI detached load passed. Fake records, pricing, clocks and remotes provided fixture evidence; no Play, sale, cash, profile access or gameplay verification ran. Native prompts, live pacing, phone and two-player behavior remain pending.

### HaggleCheck

PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

### Integration

1. PASS both initial tills open independently
2. PASS Leave sees one live fake reservation
3. PASS destroyed rig stops its waiting tick
4. PASS destroyed rig releases once with rigMissing
5. PASS deferred cleanup is queued
6. PASS only the destroyed rig’s till closes
7. PASS successor reaches index 1 and other till stays open
8. PASS repeated cleanup preserves successor till
9. PASS stale tick does not release again
10. PASS Leave sees one live fake reservation
11. PASS reparented rig stops its waiting tick
12. PASS deferred cleanup is queued
13. PASS delayed cleanup preserves successor and other shop
14. PASS no extra close and one release for reparenting
15. PASS production opening reached inventory validation
16. PASS till state matches admission decision
17. PASS open event only on admission
18. PASS no close event on rejection
19. PASS admitted service pauses past former deadline
20. PASS other shop’s till survives
21. PASS Leave sees one live fake reservation
22. PASS production opening reached inventory validation
23. PASS till state matches admission decision
24. PASS open event only on admission
25. PASS no close event on rejection
26. PASS expired admission leaves as impatient
27. PASS expired customer never enters service or advances on stale tick
28. PASS expired admission releases once
29. PASS other shop’s till survives
30. PASS Leave sees one live fake reservation
31. PASS production opening reached inventory validation
32. PASS till state matches admission decision
33. PASS open event only on admission
34. PASS no close event on rejection
35. PASS expired admission leaves as impatient
36. PASS expired customer never enters service or advances on stale tick
37. PASS expired admission releases once
38. PASS other shop’s till survives
39. PASS legacy Close(player) clears till and bubble and sends closed
40. PASS legacy Close(player, false) clears till and bubble without notification
41. PASS zero checkout, debit or payout spy calls

### PatienceCheck

[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

### CustomerUIController

PASS owner quote controller module loaded with detached dependencies

### CashierCheck

PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)

### CustomerQueueCheck

PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS missing till marker has no queue point



## 2026-11-29 - WP3 haggle quote investigation stopped at mode preflight

Studio reported Dusty Finds: Restore & Sell (113871213495650) in Play mode, with Client and Server DataModels available. Stopped at the requested Edit-mode gate. No source export, Studio or profile action, reproduction, or fix was performed. The report described Teen C5 (Toys, PlushBunny) at queue position 1 with the quote and warning missing. It did not say whether Accept, Decline or an asking line appeared. The supplied CustomerHaggling digest differs from the previously recorded installed hash; it was not rechecked in this turn.



## 2026-11-29 - WP3 haggle quote source preflight

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Source and editor text for CustomerNpcService, CustomerUIController, CustomerHaggling and HaggleCheck all matched the saved WP3 finals after LF normalization. CustomerHaggling matched 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A, which differs from the supplied expected digest. There was no source diff against the saved final. Stopped at the requested hash gate before Play, diagnosis or source changes.



## 2026-11-29 - WP3 missing quote investigation and observation

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Fresh connector exports matched all four approved saved finals after LF normalization: CustomerNpcService EA8FE5C252ED14D2979CC2740EA92A7EA3453A899D190B1CA8340B4C80D64895; CustomerUIController BAF57BBF41C5174CC80BE1744CFF1F00D1EC1FAC2AF1FDDD8F3976F492AB8AD6; CustomerHaggling 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A; HaggleCheck 63BB2A6DAA50AD309EEB4883E761D716E592C8698C26871942C80196754DC637.

Reported incident was Teen C5, wants Toys, selected PlushBunny, queue index 1 with missing regular/offer quote and warning. Accept, Decline and asking-line visibility were unspecified. The one observation-only Play session found zero sellable items in Plot1 DisplaySlots and the Gramophone on Exhibit1. Zero customers and no WishBubble. Server and Client were both readable; no red messages were present at inspection. ProfileStore reported normal saves enabled. No gameplay actions, item moves or profile edits. Stopped and confirmed Edit mode.

Detached fixture exercised the real quote builder and publisher and the actual client addBubble/refresh code, using fake owner ID, item price and settings. Quote published before and after bubble creation produced Regular $45 · Offer $41 followed by They may walk away if you decline for the owner. A visitor and the before-publication path showed only the asking line. The failing live path was not reproduced. The Teen offer roll is 50 percent and reaching the counter does not prove haggleOpen. Other possibilities include missing quote prerequisites, owner mismatch, or a world-space visibility issue. Root cause remains unconfirmed. No production edits, no fix backups or review sources, and no post-fix Play session.



## 2026-11-29 - Live haggle capture stopped at inventory check

Confirmed Dusty Finds: Restore & Sell (113871213495650), Edit mode, and all four WP3 sources matched the approved LF hashes. Started one fresh Play session. PlayerData_DEV loaded normally. Plot1 had six enabled empty display slots. The normal read-only GetInitialState snapshot showed one inventory item, a three-star Gramophone in Exhibited state, and no eligible restored non-exhibit item. No item was placed or removed, no haggle customer was captured, and no sale, grant, cash action or script edit occurred. No server red Output at inspection. Stopped Play and confirmed Edit mode. The quote remains unclassified because there was no eligible stock or observed offer.



## 2026-11-29 - Live haggle quote works for Grandpa C1

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode and all four installed WP3 source hashes matched the approved finals. Started fresh Play. RubberDuck, three stars, already Displayed on Plot1 slot 3, so nothing was placed. The first eligible customer captured was Grandpa C1 at queue position 1, wants Toys, item RubberDuck. No no-roll case was observed. Server and client owner IDs both matched Plot1 (3782711171).

Classification: works. Server HaggleQuote and client quote were Regular $20 · Offer $18. Owner's enabled WishBubble TextLabel displayed the exact warning They may walk away if you decline. Accept $18 and Decline enabled on the client; Checkout disabled and no Give Change control found. The live service's private NPC state was unavailable through the connector require, so haggleOpen is inferred from the quote and native prompt state. The 10 percent discount comes from the server asking line. The $20 SalePrice and rounded $18 offer are the server-published quote outputs; the price helper was not re-run against live private state. Item and stars were independently verified from the shelf.

Server capture JSON:
{"prompts":{"HaggleYes":{"enabled":true,"action":"Accept $18"},"QuickSellPrompt":{"enabled":true,"action":"Quick Sell"},"HaggleNo":{"enabled":true,"action":"Decline"},"CheckoutPrompt":{"enabled":false,"action":"Checkout"},"LikePrompt":{"enabled":true,"action":"Like Shop"}},"log":{"1":"[CustomerNpcService] C1 reached queue position 1 "},"errors":{"1":"DataStoreService: InternalServerError: An internal server error occurred. API: GetAsync, Data Store: LeaderboardRecords_DEV","3":"DataStoreService: InternalServerError: An internal server error occurred. API: UpdateAsync, Data Store: PlayerData_DEV","2":"DataStoreService: InternalServerError: An internal server error occurred. API: SetAsync, Data Store: ____PS"},"owner":3782711171,"customers":{"1":{"attrs":{"PatienceStage":"Calm","CustomerType":"Grandpa","AtCounter":true,"CustomerId":"C1","Wish":"Toys","Style":"Classic Roblox R15 + catalog clothing (Sean, 2026-11-24)","Say":"10% off and it's a deal?","OwnerUserId":3782711171,"HaggleQuote":"Regular $20 · Offer $18","Outfit":"Shirt 17639442375, Pants 5280612505, Hair 15975873435, Hat 12691845302, Face , Back ","ItemId":"RubberDuck"},"npcAvailable":false,"model":"Customer_C1"}},"plotOwner":3782711171}

Client capture JSON:
{"prompts":{"HaggleYes":{"enabled":true,"action":"Accept $18"},"QuickSellPrompt":{"enabled":false,"action":"Quick Sell"},"HaggleNo":{"enabled":true,"action":"Decline"},"CheckoutPrompt":{"enabled":false,"action":"Checkout"},"LikePrompt":{"enabled":false,"action":"Like Shop"}},"change":[],"errors":[],"owner":3782711171,"customers":{"1":{"attrs":{"PatienceStage":"Calm","CustomerType":"Grandpa","AtCounter":true,"CustomerId":"C1","Wish":"Toys","Style":"Classic Roblox R15 + catalog clothing (Sean, 2026-11-24)","Say":"","OwnerUserId":3782711171,"HaggleQuote":"Regular $20 · Offer $18","Outfit":"Shirt 17639442375, Pants 5280612505, Hair 15975873435, Hat 12691845302, Face , Back ","ItemId":"RubberDuck"},"model":"Customer_C1","labels":{"1":{"visible":true,"text":"Regular $20 · Offer $18\nThey may walk away if you decline","enabled":true,"path":"Players.dwayne_xbvuvu.PlayerGui.WishBubble.Bubble.Text"}}}}}

RubberDuck still occupied slot 3 immediately before Stop. Studio returned to Edit mode. The server logged InternalServerError for LeaderboardRecords_DEV GetAsync, ____PS SetAsync and PlayerData_DEV UpdateAsync during Play. No client errors at capture. Persistence after Stop was not independently reloaded. No gameplay input, scripts, real sales, grants, placement, cash actions or profile edits occurred.



## 2026-11-29 - WP4 Critiques plan and source baseline

Confirmed Dusty Finds: Restore & Sell (113871213495650), Edit mode. Re-read NPC Life Brief sections 0 and WP4. Saved plan and seven normalized source exports under C:\Users\dwens\dusty-finds-wp1\wp4-review. Proposed one terminal review, owner-rendered bubble below open quote, last 10 in session memory, and a trusted DevTools reader. Final cashier mood currently arrives after Checkout schedules removal; proposed an Ace-reviewed optional terminal snapshot and final-mood handoff. A received review can continue locally after rig destruction; an already absent rig can produce server history only. Rating, shop-window UI, saved history and remotes are outside the narrow version. Planning only. No Play, gameplay, install, or production script edits.

CustomerNpcService EA8FE5C252ED14D2979CC2740EA92A7EA3453A899D190B1CA8340B4C80D64895
CustomerService 45FA3492D65DBA778E3E37D8CBB9BA1A17A704608C2B2445747E6739E63CF7DE
CashierService 728BB20BDCAB6172CF61181D2361F61F0FF8911024A4BB012BA9D7F3CF9335CB
CustomerHaggling 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A
CustomerUIController BAF57BBF41C5174CC80BE1744CFF1F00D1EC1FAC2AF1FDDD8F3976F492AB8AD6
CustomerPatience CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C
Customers 72FB3A3925A724C29C1A5BB8F83D7A2388BAF286FFF00347B21F568189B7EA22



## 2026-11-29 - WP4 v1 reviews installed and observed

Installed only CustomerNpcService, CustomerUIController, CustomerReviews, and ReviewCheck in Dusty Finds: Restore & Sell (113871213495650). Source and editor text matched the final files after LF normalization. Both existing modules were backed up with the requested suffix. No rollback. The Ace-side terminal customer type and final cashier mood handoff and the trusted DevTools command remain review-only. Paid reviews fail closed until that handoff exists. No remotes, ratings, profile fields, or payout changes.

The review appears for the owner while the customer rig exists, for up to 2.5 seconds. Records are server memory only and the getter returns copies. The review path is exercised by fake data for reflection of sale moods, cap, eviction, separate shops and removal filtering. A destroyed rig produces history only when its type is available through the live NPC record or future terminal context.

## Before and after LF SHA-256

- CustomerNpcService EA8FE5C252ED14D2979CC2740EA92A7EA3453A899D190B1CA8340B4C80D64895 → 4B5063D194F19FA79086DB1CD2809DF89E2252F5AFD53D96E096B14F35CE9F2E
- CustomerService 45FA3492D65DBA778E3E37D8CBB9BA1A17A704608C2B2445747E6739E63CF7DE → 45FA3492D65DBA778E3E37D8CBB9BA1A17A704608C2B2445747E6739E63CF7DE
- CashierService 728BB20BDCAB6172CF61181D2361F61F0FF8911024A4BB012BA9D7F3CF9335CB → 728BB20BDCAB6172CF61181D2361F61F0FF8911024A4BB012BA9D7F3CF9335CB
- CustomerHaggling 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A → 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A
- CustomerUIController BAF57BBF41C5174CC80BE1744CFF1F00D1EC1FAC2AF1FDDD8F3976F492AB8AD6 → 2F149EF8C823DDEA2E30DA3F84E3395A6BED77A22431542B649AFAAD8C780530
- CustomerPatience CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C → CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C
- Customers 72FB3A3925A724C29C1A5BB8F83D7A2388BAF286FFF00347B21F568189B7EA22 → 72FB3A3925A724C29C1A5BB8F83D7A2388BAF286FFF00347B21F568189B7EA22
- CustomerReviews new → 4B8ECFAE50934B6B78E1F5E4DB24832458DF9523FD4B3FAC50C5647B36B1309E
- ReviewCheck new → 54B5330A2EA9B97BD6AE0BCE404FB2FF2FED4DF1267150F86E57CB535C0E3FD9

## Detached runs

Each run loaded fresh unparented module instances and fake dependencies. No production Init/Start, live Remote calls, sales or profiles were used in these tests. Same counts before install from exact disk bytes and afterward from installed Source. The detached instancing count remained 50,239 in the place. Mood iteration order may differ.

### HaggleCheck

PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

### Integration

1. PASS both initial tills open independently
2. PASS Leave sees one live fake reservation
3. PASS destroyed rig stops its waiting tick
4. PASS destroyed rig releases once with rigMissing
5. PASS deferred cleanup is queued
6. PASS only the destroyed rig’s till closes
7. PASS successor reaches index 1 and other till stays open
8. PASS repeated cleanup preserves successor till
9. PASS stale tick does not release again
10. PASS Leave sees one live fake reservation
11. PASS reparented rig stops its waiting tick
12. PASS deferred cleanup is queued
13. PASS delayed cleanup preserves successor and other shop
14. PASS no extra close and one release for reparenting
15. PASS production opening reached inventory validation
16. PASS till state matches admission decision
17. PASS open event only on admission
18. PASS no close event on rejection
19. PASS admitted service pauses past former deadline
20. PASS other shop’s till survives
21. PASS Leave sees one live fake reservation
22. PASS production opening reached inventory validation
23. PASS till state matches admission decision
24. PASS open event only on admission
25. PASS no close event on rejection
26. PASS expired admission leaves as impatient
27. PASS expired customer never enters service or advances on stale tick
28. PASS expired admission releases once
29. PASS other shop’s till survives
30. PASS Leave sees one live fake reservation
31. PASS production opening reached inventory validation
32. PASS till state matches admission decision
33. PASS open event only on admission
34. PASS no close event on rejection
35. PASS expired admission leaves as impatient
36. PASS expired customer never enters service or advances on stale tick
37. PASS expired admission releases once
38. PASS other shop’s till survives
39. PASS legacy Close(player) clears till and bubble and sends closed
40. PASS legacy Close(player, false) clears till and bubble without notification
41. PASS zero checkout, debit or payout spy calls

### PatienceCheck

[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

### ReviewCheck

PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only

### CashierCheck

PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)

### CustomerQueueCheck

PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS missing till marker has no queue point

## Observation-only Play

Teen C1 and Grandpa C2 left impatiently. The server exposed C1's ReviewText: Medyo mahaba ang wait. Balik ako! The owner client read C2's ReviewText attribute, saw an enabled visible label with Balik na lang ako mamaya., and observed it clear. The doorway/shelf was left alone. The trusted getter returned an empty list through the Studio connector during and after the observation. This does not prove live history, and the reason for the empty result is unconfirmed. The detached getter checks passed. No checked live client red errors. Server reported a sound load ConnectFail and a PlayerData_DEV UpdateAsync InternalServerError. Stopped and confirmed Edit mode. Paid reviews, live history retrieval, phone readability and two players remain unverified.

Client C2 capture JSON:
{"events":{"Customer_C2":{"attrs":{"ReviewExpiresAt":1795921565.128582,"ReviewText":"Balik na lang ako mamaya.","OwnerUserId":3782711171,"CustomerType":"Grandpa","Wish":"Toys","Style":"Classic Roblox R15 + catalog clothing (Sean, 2026-11-24)","Say":"","ItemId":"RubberDuck","Outfit":"Shirt 17639442375, Pants 5280612505, Hair 15975873435, Hat 12691845302, Face , Back ","CustomerId":"C2"},"cleared":true,"labels":{"1":{"visible":true,"text":"Balik na lang ako mamaya.","enabled":true}}}},"errors":[]}

Final server capture JSON:
{"logs":{"1":"[CustomerNpcService] C1 gave up waiting for service","2":"[CustomerNpcService] C1 removed: impatient","3":"[CustomerNpcService] C2 gave up waiting for service","4":"[CustomerNpcService] C2 removed: impatient"},"history":[],"errors":{"DataStoreService: InternalServerError: An internal server error occurred. API: UpdateAsync, Data Store: PlayerData_DEV":true,"Failed to load sound rbxassetid://127513531122725: HttpError: ConnectFail":true}}



## 2026-11-29 - WP4 review history getter diagnosis

Confirmed Dusty Finds: Restore & Sell (113871213495650), Edit mode. All four WP4 installed Source/editor strings matched their approved final hashes. No production or review files changed. The server writes under numeric player.UserId, appends history before publishing ReviewText, and returns cloned rows from the module-local table. The detached terminal-removal probe returned one row on the same module identity and an empty array on a separately required fresh module with the same source and owner ID. Mutating the returned row left the stored entry unchanged.

Observation-only Play reproduced the connector symptom. Owner ID matched 3782711171 and Teen C1 reached the till, but the connector-required module showed an empty _npcs registry even before the customer left. On impatient removal the live service published ReviewText and the connector getter still returned []. This is evidence the connector require is reading separate module state. The raw local reviewHistory was not accessible through the available debug API, and the native Windows Server Command Bar probe was blocked by the unavailable Computer Use native pipe (os error 2). Native Command Bar and a production-context DevTools reader remain unverified. No code fix applied. Play stopped and Edit mode confirmed. No red server Output was observed during the capture.

Detached probe: {"ok":true,"result":{"separateModule":true,"line":"Medyo mahaba ang wait. Balik ako!","privateHistoryIntrospection":"nil","key":3782711171,"sameModule":true,"freshCount":0,"sameCount":1,"returnedCopy":true}}

Live JSON: {"departures":{"[CustomerNpcService] C1 removed: impatient":true},"after":[],"snapshots":{"C1:counter":{"attrs":{"PatienceStage":"Irritated","CustomerType":"Teen","AtCounter":true,"Wish":"Toys","Style":"Classic Roblox R15 + catalog clothing (Sean, 2026-11-24)","Say":"","CustomerId":"C1","OwnerUserId":3782711171,"Outfit":"Shirt 4728514366, Pants 122205461150104, Hair 109067476433117, Hat , Face , Back ","ItemId":"RubberDuck"},"history":[],"rawHistoryApi":"nil","modelOwner":3782711171,"owner":3782711171,"moduleNpcKeys":[],"hasNpc":false},"C1:review":{"attrs":{"ReviewExpiresAt":1795921862.584475,"ReviewText":"Medyo mahaba ang wait. Balik ako!","OwnerUserId":3782711171,"CustomerType":"Teen","Wish":"Toys","Style":"Classic Roblox R15 + catalog clothing (Sean, 2026-11-24)","Say":"","ItemId":"RubberDuck","Outfit":"Shirt 4728514366, Pants 122205461150104, Hair 109067476433117, Hat , Face , Back ","CustomerId":"C1"},"history":[],"rawHistoryApi":"nil","modelOwner":3782711171,"owner":3782711171,"moduleNpcKeys":[],"hasNpc":false}},"stock":{"Slot3":"RubberDuck"},"errors":[]}



## 2026-12-05 - Security review Phase 0 blocked at Studio preflight

The Studio connector listed zero sessions. Could not confirm Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Stopped at the requested gate. No Studio sources or hashes captured, no audit findings or batches produced, and no tests run. No Studio, sync mapping or Git changes.



## 2026-12-05 - Security review Phase 0 complete

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Archived 104 Studio sources in the separate worktree security-review/source-baseline. SHA256.csv records LF-normalized before and after SHA-256 for each script; all matched. Mapped 44 inbound events, 13 outbound events and one RemoteFunction from runtime declarations, with 43 inbound registrations including the function. No Play, tests or edits to Studio.

## 2026-12-05 - Security review Phase 1 static findings

Saved nine ranked findings to security-review/FINDINGS.md. Priorities include developer-product receipt durability, restoration report integrity, transactional loss on failed writes, and doorbell expiry. Findings are based on source; no working exploits, failure injection, actual transactions or profile operations were run. Runtime security and deployment behavior remain unverified.

## 2026-12-05 - Security review Phase 2 proposed batches

Saved security-review/PLAN.md with seven single-system batches, fake-data invariant tests and observation-only verification. No patch staged or installed. Ace-owned work remains review-only and Phase 3 awaits a named batch.



## 2026-12-05 - Security Batch 5 stopped at ownership preflight

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Live DoorbellService LF SHA-256 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B matched security-review/SHA256.csv. The Studio source header identifies Dev 1 (Ace) as owner. Stopped under the explicit ownership gate before writing a test, making a backup or patch, staging, installing or starting Play. No Studio, mapping or Git changes.



## 2026-12-05 - Security Batch 5 staged for Ace review

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit. DoorbellService and Lib.Validate matched the security snapshot. Detached fixture first reported 7 passes and 4 expected expiry failures; fresh patched fixture then passed 11/11. The candidate checks os.clock at or past expiresAt before admission and reuses the sweep cancellation/no-answer copy without modifying the sweep, remote contract or data. Review files are in security-review/ace-staging/batch-5. Studio source stayed at 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B; candidate LF SHA-256 093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B. Live suites whose sources were outside the manifest were not loaded. No live edits, Studio backups, Play, sync or Git actions.



## 2026-12-05 15:05 +08:00 — Fetch-only comparison of both worktrees

Ran git fetch origin only. Both linked worktrees share the main .git directory and remote refs. No pull or working tree integration. Previous FETCH_HEAD write time 2026-11-26 18:06:34 SGT; new write time 2026-12-05 15:04:35 SGT.
origin/main b516f69dac199b7c49110b63220e9b516636e908 (2026-12-05 02:39:34 SGT, Merge pull request #4 from 1nsincere/Ace_LatestUpdates).
dusty-finds dwayne/restoration HEAD 2e540bafa6e412f0efa277e836b76ffa1166cecc, 119 behind / 0 ahead.
dusty-finds-wp1 dwayne/npc-wp1 HEAD 8d2d5bc3c41f7afc849d30b11b8ff68eb27c9a7e, 39 behind / 0 ahead.

### dusty-finds working tree status

```text
 M docs/01_GameDesign.md
 M docs/Item_Model_Briefs.md
 M docs/STATUS.md
 M src/Client/Controllers/RestorationUIController.luau
 M src/Client/Main.local.luau
 M src/Server/Main.server.luau
 M src/Shared/Remotes.luau
 M tools/blender/__pycache__/common.cpython-313.pyc
?? .codex/
?? Shared/
?? crystal-music-box-craft-review/
?? crystal-music-box-static-review/
?? docs/.obsidian/
?? docs/CLAUDE_HANDOFF.md
?? "docs/Session Log.md"
?? dusty-finds-map.png
?? environment-redesign/
?? integration-backup-20261116-113113/
?? integration-review-20261116.txt
?? mythic-secret-static-review/
?? src/Client/Controllers/FoodPresentationController.luau
?? src/Client/Controllers/FoodVendorController.luau
?? src/Client/TownTalk.local.luau
?? src/Server/Services/FoodVendorService.luau
?? src/Server/Tests/FoodVendorCheck.luau
?? src/Shared/Config/FoodVendors.luau
?? stage4-evidence-20261119T143146Z/
?? tools/blender/__pycache__/crystal_music_box.cpython-313.pyc
?? tools/blender/__pycache__/crystal_music_box_redesign.cpython-313.pyc
?? tools/blender/alarmclock.py
?? tools/blender/boombox.py
?? tools/blender/crystal_music_box.py
?? tools/blender/crystal_music_box_craft.py
?? tools/blender/crystal_music_box_redesign.py
?? tools/blender/enamelmug.py
?? tools/blender/goldencartridge.py
?? tools/blender/gramophone.py
?? tools/blender/instantcamera.py
?? tools/blender/jukebox.py
?? tools/blender/lavalamp.py
?? tools/blender/lunchbox.py
?? tools/blender/musicbox.py
?? tools/blender/mythic_secret_pilots.py
?? tools/blender/pixelbrick.py
?? tools/blender/plushbunny.py
?? tools/blender/pocketcompass.py
?? tools/blender/pocketwatch.py
?? tools/blender/rotaryphone.py
?? tools/blender/slimejar.py
?? tools/blender/snowglobe.py
?? tools/blender/spinningtop.py
?? tools/blender/starlightorrery.py
?? tools/blender/stickeralbum.py
?? tools/blender/tinrobot.py
?? tools/blender/toycar.py
?? tools/blender/vinylrecord.py
```

### dusty-finds-wp1 working tree status

```text
 M docs/STATUS.md
 M src/Client/Controllers/CustomerUIController.luau
 M src/Server/Services/CustomerNpcService.luau
?? security-review/
?? src/Server/Tests/CustomerQueueCheck.luau
?? src/Server/Tests/PatienceCheck.luau
?? src/Shared/Config/CustomerPatience.luau
?? wp1-review/
?? wp2-review/
?? wp3-review/
?? wp4-review/
```

### dusty-finds committed HEAD to origin/main

```text
M	.gitignore
A	.stylua.toml
A	.vscode/settings.json
A	assets/crate-designs/Crate Designs.jfif
A	assets/crate-designs/Npc Event.png
A	assets/crate-designs/crate models.png
A	assets/item-icons.zip
A	assets/item-icons/alarm-clock.png
A	assets/item-icons/aurora-crystal-music-box.png
A	assets/item-icons/boombox.png
A	assets/item-icons/brass-baron-kettle.png
A	assets/item-icons/celetial-astrolabe.png
A	assets/item-icons/enamel-cup-mug.png
A	assets/item-icons/floral-teacup.png
A	assets/item-icons/golden-cartridge.png
A	assets/item-icons/instant-camera.png
A	assets/item-icons/jade-dragon-clock.png
A	assets/item-icons/lava-lamp.png
A	assets/item-icons/lunch-box.png
A	assets/item-icons/midnight-neon-jukebox.png
A	assets/item-icons/music-box.png
A	assets/item-icons/mystery-item.png
A	assets/item-icons/pixel-brick.png
A	assets/item-icons/plush-bunny.png
A	assets/item-icons/pocket-compass.png
A	assets/item-icons/pocket-watch.png
A	assets/item-icons/rotary-phone.png
A	assets/item-icons/rubber-duck.png
A	assets/item-icons/silver-tongue-gramaphone.png
A	assets/item-icons/slime-jar.png
A	assets/item-icons/snow-globe.png
A	assets/item-icons/spinning-top.png
A	assets/item-icons/starlight-orrery.png
A	assets/item-icons/sticker-album.png
A	assets/item-icons/sunken-sun-idol.png
A	assets/item-icons/tin-robot.png
A	assets/item-icons/toy-race-car.png
A	assets/item-icons/vinyls-record.png
A	assets/items/Astrolabe.fbx
A	assets/items/CrystalMusicBox.fbx
A	assets/items/JadeDragonClock.fbx
A	assets/items/SunIdol.fbx
A	assets/items/previews/Astrolabe_front34.png
A	assets/items/previews/CrystalMusicBox_front34.png
A	assets/items/previews/JadeDragonClock_front34.png
A	assets/items/previews/SunIdol_front34.png
A	assets/loading/Cleaning Rag.jfif
A	assets/loading/Dust Puff.jfif
A	assets/loading/Log in Menu.jfif
A	assets/loading/Restored.jfif
A	assets/loading/Sparkle.jfif
A	assets/loading/Stylized Cardboard Box Lid with Tape.png
A	assets/loading/Worn Mystery Crate Game Icon.png
A	assets/loading/game/BearClean.png
A	assets/loading/game/BearDusty.png
A	assets/loading/game/BoxBody.png
A	assets/loading/game/BoxClosed.png
A	assets/loading/game/Lid.png
A	assets/loading/game/NewsIcon.png
A	assets/loading/game/Rag.png
A	assets/loading/game/Sparkle.png
A	assets/loading/game/Stamp.png
A	assets/loading/teddy bear clean.jfif
A	assets/loading/teddy bear dusty.jfif
A	assets/proposals/ShinShinMansion_corner.png
A	assets/proposals/ShinShinMansion_front.png
A	assets/proposals/ShinShinMansion_garden.png
A	assets/skin-designs/Cashier skins (1).jfif
A	assets/skin-designs/Cashier skins (2).jfif
A	assets/skin-designs/Cashier skins (3).jfif
A	assets/skin-designs/Cashier-kitsuneskin.png
A	assets/skin-designs/Kitsune-cashier-skin.png
A	assets/skin-designs/Kitsune-pedestal-skin.png
A	assets/skin-designs/Kitsune-shelfskin.png
A	assets/skin-designs/Pedestal Designs (1).jfif
A	assets/skin-designs/Pedestal Designs (2).jfif
A	assets/skin-designs/Pedestal Designs (3).jfif
A	assets/skin-designs/Pedestal-kitsuneskin.png
A	assets/skin-designs/Sakura Starlight (1).jfif
A	assets/skin-designs/Sakura Starlight (2).jfif
A	assets/skin-designs/Sakura Starlight (3).jfif
A	assets/skin-designs/ShelfKitsune_3D_Meshy_AI_2026-11-25_dbb055.glb
A	assets/skin-designs/Shelves Designs (1).jfif
A	assets/skin-designs/Shelves Designs (2).jfif
A	assets/skin-designs/Shelves Designs (3).jfif
A	assets/skin-designs/shelf-kitsuneskins.png
A	assets/textures/dirt_spot.png
A	assets/textures/finishes/arcadegrid_color.png
A	assets/textures/finishes/arcadegrid_normal.png
A	assets/textures/finishes/banig_color.png
A	assets/textures/finishes/banig_normal.png
A	assets/textures/finishes/brass_color.png
A	assets/textures/finishes/brass_normal.png
A	assets/textures/finishes/capiz_color.png
A	assets/textures/finishes/capiz_normal.png
A	assets/textures/finishes/celestialstar_color.png
A	assets/textures/finishes/celestialstar_normal.png
A	assets/textures/finishes/dragonscale_color.png
A	assets/textures/finishes/dragonscale_normal.png
A	assets/textures/finishes/gildedpanel_color.png
A	assets/textures/finishes/gildedpanel_normal.png
A	assets/textures/finishes/goldleaf_color.png
A	assets/textures/finishes/goldleaf_normal.png
A	assets/textures/finishes/hullplanks_color.png
A	assets/textures/finishes/hullplanks_normal.png
A	assets/textures/finishes/logwall_color.png
A	assets/textures/finishes/logwall_normal.png
A	assets/textures/finishes/machucatile_color.png
A	assets/textures/finishes/machucatile_normal.png
A	assets/textures/finishes/marblewall_color.png
A	assets/textures/finishes/marblewall_normal.png
A	assets/textures/finishes/nebula_color.png
A	assets/textures/finishes/nebula_normal.png
A	assets/textures/finishes/pearl_color.png
A	assets/textures/finishes/pearl_normal.png
A	assets/textures/finishes/runestone_color.png
A	assets/textures/finishes/runestone_normal.png
A	assets/textures/finishes/sakura_color.png
A	assets/textures/finishes/sakura_normal.png
A	assets/textures/finishes/velvet_color.png
A	assets/textures/finishes/velvet_normal.png
A	assets/textures/finishes/whitewash_color.png
A	assets/textures/finishes/whitewash_normal.png
A	assets/textures/rust_spot.png
A	assets/ui/icons/bag.png
A	assets/ui/icons/bell.png
A	assets/ui/icons/coin.png
A	assets/ui/icons/collection.png
A	assets/ui/icons/depot.png
A	assets/ui/icons/myshop.png
A	assets/ui/icons/settings.png
A	assets/ui/icons/sprint.png
A	assets/ui/icons/star.png
A	assets/ui/icons/supply.png
A	assets/ui/icons/travel.png
A	assets/ui/icons/upgrades.png
A	assets/ui/icons/visit.png
A	assets/vfx/aura/dust_puff.png
A	assets/vfx/aura/glint.png
A	assets/vfx/aura/ink_brush.png
A	assets/vfx/aura/ink_wisp.png
A	assets/vfx/aura/slate.png
A	assets/vfx/bokeh.png
A	assets/vfx/crate_closed_0.png
A	assets/vfx/crate_closed_1.png
A	assets/vfx/crate_closed_2.png
A	assets/vfx/crate_closed_3.png
A	assets/vfx/crate_lid.png
A	assets/vfx/crate_open.png
A	assets/vfx/ember.png
A	assets/vfx/flare.png
A	assets/vfx/glow.png
A	assets/vfx/puff.png
A	assets/vfx/rays.png
A	assets/vfx/ring.png
A	assets/vfx/secret/bubble.png
A	assets/vfx/secret/capiz.png
A	assets/vfx/secret/caustics.png
A	assets/vfx/secret/corona.png
A	assets/vfx/secret/ember.png
A	assets/vfx/secret/glint.png
A	assets/vfx/secret/ray.png
A	assets/vfx/secret/scale_ribbon.png
A	assets/vfx/secret/smoke.png
A	assets/vfx/secret/sunburst.png
A	assets/vfx/shard.png
A	assets/vfx/star.png
A	assets/vfx/vignette.png
A	df_export.txt
A	df_export_summary.md
M	docs/01_GameDesign.md
M	docs/02_Economy.md
M	docs/03_Architecture.md
M	docs/04_Team_Roadmap_MVP.md
M	docs/07_Onboarding.md
M	docs/08_Core_Loop_And_Testing.md
A	docs/09_Edit_Mode_Plan.md
A	docs/10_Stock_Shop_And_Skins.md
A	docs/11_Mini_Events_Plan.md
A	docs/11_Monetization_Plan.md
A	docs/12_Solo_Roadmap.md
A	docs/13_NPC_Life_Brief.md
A	docs/14_Robber_Design.md
A	docs/15_Tutorial_Workflow.md
A	docs/16_Gemini_Brainstorm_Brief.md
M	docs/Environment_Art.md
M	docs/STATUS.md
A	docs/T2_Build_Log.md
M	docs/WHILE_AWAY.md
A	docs/item-specs.md
A	docs/screens/T2_after_districts_angle.png
A	docs/screens/T2_after_districts_top.png
A	selene.toml
A	src/Client/ArchitectEmblem.luau
M	src/Client/ClientState.luau
M	src/Client/Controllers/AdminController.luau
A	src/Client/Controllers/AdminPanelController.luau
A	src/Client/Controllers/ArchitectArrivalController.luau
A	src/Client/Controllers/AuraController.luau
A	src/Client/Controllers/AutoRunController.luau
A	src/Client/Controllers/CameraWallController.luau
A	src/Client/Controllers/CashierController.luau
A	src/Client/Controllers/ChristmasController.luau
M	src/Client/Controllers/CollectionController.luau
A	src/Client/Controllers/CollectorsCornerController.luau
A	src/Client/Controllers/CriticController.luau
M	src/Client/Controllers/CustomerUIController.luau  [Studio-work overlap]
A	src/Client/Controllers/DailyRewardController.luau
A	src/Client/Controllers/DecorStallController.luau
M	src/Client/Controllers/DiscoveryController.luau
M	src/Client/Controllers/DisplayController.luau
A	src/Client/Controllers/DoorbellController.luau
A	src/Client/Controllers/EditModeController.luau
A	src/Client/Controllers/EventBannerController.luau
A	src/Client/Controllers/FlairController.luau
A	src/Client/Controllers/FounderArrivalController.luau
A	src/Client/Controllers/GroupRewardController.luau
M	src/Client/Controllers/HudController.luau
A	src/Client/Controllers/HudLayoutController.luau
A	src/Client/Controllers/HudSkinController.luau
M	src/Client/Controllers/InventoryController.luau
A	src/Client/Controllers/LayoutSlotsController.luau
A	src/Client/Controllers/LightingController.luau
A	src/Client/Controllers/MainMenuController.luau
M	src/Client/Controllers/MuseumController.luau
A	src/Client/Controllers/MyShopController.luau
A	src/Client/Controllers/PaintShopController.luau
A	src/Client/Controllers/PlayerListController.luau
A	src/Client/Controllers/PreviewController.luau
M	src/Client/Controllers/RestorationController.luau
M	src/Client/Controllers/RestorationMinigamesController.luau
M	src/Client/Controllers/RestorationMoreMinigamesController.luau
M	src/Client/Controllers/RestorationUIController.luau
M	src/Client/Controllers/RoofController.luau
A	src/Client/Controllers/SecretRevealController.luau
M	src/Client/Controllers/SettingsController.luau
M	src/Client/Controllers/ShopController.luau
A	src/Client/Controllers/SkinModelController.luau
A	src/Client/Controllers/SkinShopController.luau
A	src/Client/Controllers/SoundController.luau
A	src/Client/Controllers/SprintController.luau
A	src/Client/Controllers/StorageShelfController.luau
A	src/Client/Controllers/TitlesController.luau
A	src/Client/Controllers/TownsfolkController.luau  [Studio-work overlap]
A	src/Client/Controllers/TravelController.luau
M	src/Client/Controllers/TutorialController.luau
M	src/Client/Controllers/VisitController.luau
M	src/Client/Controllers/WarehouseController.luau
A	src/Client/HudKit.luau
A	src/Client/ItemVfx.luau
M	src/Client/Main.local.luau
M	src/Client/Minigames/PointerInput.luau
A	src/Client/Minigames/RestorationFx.luau
M	src/Client/Minigames/RestorationView.luau
M	src/Client/Minigames/Rub.luau
M	src/Client/Minigames/Scrape.luau
M	src/Client/Minigames/Socket.luau
M	src/Client/Minigames/SpotClear.luau
M	src/Client/Minigames/Test.luau
A	src/Client/Minigames/ToolRig.luau
A	src/Client/Minigames/WorkHints.luau
A	src/Client/NotificationDock.luau
A	src/Client/OneWindow.luau
A	src/Client/RevealCutscene.luau
A	src/Client/SecretFx.luau
A	src/Client/Tests/RestorationSweep.luau
A	src/Client/TownTalk.local.luau  [Studio-work overlap]
M	src/Client/UiTheme.luau
A	src/Client/UnboxingKit.luau
A	src/Client/WindowKit.luau
A	src/Loading/LoadingScreen.local.luau
A	src/Server/Events/LostBoxes.luau
A	src/Server/Events/ShootingStars.luau
A	src/Server/Lib/AccessGroups.luau
A	src/Server/Lib/Analytics.luau
A	src/Server/Lib/StolenItems.luau
A	src/Server/Lib/TrafficRules.luau
M	src/Server/Main.server.luau
A	src/Server/Services/AdminService.luau
A	src/Server/Services/CashierService.luau  [Studio-work overlap]
M	src/Server/Services/CollectionBookService.luau
A	src/Server/Services/CollectorService.luau
A	src/Server/Services/CriticService.luau
M	src/Server/Services/CustomerNpcService.luau  [Studio-work overlap]
M	src/Server/Services/CustomerService.luau  [Studio-work overlap]
A	src/Server/Services/DailyRewardService.luau
M	src/Server/Services/DataService.luau
M	src/Server/Services/DevTools.luau
M	src/Server/Services/DisplayService.luau
A	src/Server/Services/DoorbellService.luau  [Studio-work overlap]
M	src/Server/Services/EconomyService.luau
A	src/Server/Services/EventService.luau
A	src/Server/Services/FriendBoostService.luau
A	src/Server/Services/GFHouseService.luau
A	src/Server/Services/GroupRewardService.luau
A	src/Server/Services/HoursService.luau
M	src/Server/Services/InventoryService.luau
A	src/Server/Services/JeepneyService.luau
A	src/Server/Services/LayoutService.luau
A	src/Server/Services/LeaderboardService.luau
A	src/Server/Services/MonetizationService.luau
A	src/Server/Services/PaintService.luau
M	src/Server/Services/PlotService.luau
A	src/Server/Services/ProgressionService.luau
M	src/Server/Services/RestorationService.luau
A	src/Server/Services/RobberService.luau
A	src/Server/Services/SeasonService.luau
M	src/Server/Services/SettingsService.luau
M	src/Server/Services/ShipmentService.luau
M	src/Server/Services/ShopSocialService.luau
A	src/Server/Services/SkinService.luau
A	src/Server/Services/StorageShelfService.luau
A	src/Server/Services/TravelService.luau
A	src/Server/Services/TricycleService.luau
M	src/Server/Services/TutorialService.luau
M	src/Server/Services/UpgradeService.luau
A	src/Server/Services/VipLoungeService.luau
A	src/Server/Tests/CashierCheck.luau  [Studio-work overlap]
A	src/Server/Tests/CollectorCheck.luau
A	src/Server/Tests/CriticCheck.luau
M	src/Server/Tests/CustomerCheck.luau
A	src/Server/Tests/CustomerQueueCheck.luau  [Studio-work overlap]
A	src/Server/Tests/DailyCheck.luau
M	src/Server/Tests/EndToEndCheck.luau
A	src/Server/Tests/EventCheck.luau
A	src/Server/Tests/GroupRewardCheck.luau
A	src/Server/Tests/HaggleCheck.luau  [Studio-work overlap]
A	src/Server/Tests/HoursCheck.luau
A	src/Server/Tests/LayoutCheck.luau
A	src/Server/Tests/MonetizationCheck.luau
A	src/Server/Tests/PaintCheck.luau
A	src/Server/Tests/PersonalityCheck.luau
M	src/Server/Tests/PlotCheck.luau
A	src/Server/Tests/ProgressionCheck.luau
M	src/Server/Tests/RestorationCheck.luau
A	src/Server/Tests/ReviewCheck.luau  [Studio-work overlap]
A	src/Server/Tests/RobberCheck.luau
A	src/Server/Tests/SeasonCheck.luau
M	src/Server/Tests/SettingsCheck.luau
A	src/Server/Tests/SkinCheck.luau
A	src/Server/Tests/StorageShelfCheck.luau
M	src/Server/Tests/SystemsCheck.luau
A	src/Server/Tests/TownGraphCheck.luau
M	src/Server/Tests/TutorialCheck.luau
A	src/Server/Tests/VipLoungeCheck.luau
A	src/Shared/ChristmasUi.luau
A	src/Shared/Collector.luau
A	src/Shared/Config/Admins.luau
A	src/Shared/Config/CashierStyles.luau
A	src/Shared/Config/Collector.luau
A	src/Shared/Config/Conditions.luau
M	src/Shared/Config/Crates.luau
A	src/Shared/Config/Critic.luau
A	src/Shared/Config/CustomerHaggling.luau  [Studio-work overlap]
A	src/Shared/Config/CustomerLines.luau
A	src/Shared/Config/CustomerPatience.luau  [Studio-work overlap]
A	src/Shared/Config/CustomerReviews.luau  [Studio-work overlap]
M	src/Shared/Config/Customers.luau
A	src/Shared/Config/DailyRewards.luau
A	src/Shared/Config/DayNight.luau
A	src/Shared/Config/DecorRooms.luau
M	src/Shared/Config/Economy.luau
A	src/Shared/Config/Events.luau
A	src/Shared/Config/Finishes.luau
A	src/Shared/Config/GroupReward.luau
A	src/Shared/Config/ItemIcons.luau
A	src/Shared/Config/ItemVfx.luau
M	src/Shared/Config/Items.luau
A	src/Shared/Config/MainMenu.luau
A	src/Shared/Config/Monetization.luau
A	src/Shared/Config/Mutations.luau
A	src/Shared/Config/Paints.luau
A	src/Shared/Config/Palettes.luau
M	src/Shared/Config/Rarities.luau
A	src/Shared/Config/Robber.luau
A	src/Shared/Config/Seasons.luau
A	src/Shared/Config/Skins.luau
A	src/Shared/Config/Sounds.luau
A	src/Shared/Config/Stock.luau
A	src/Shared/Config/Themes.luau
A	src/Shared/Config/Titles.luau
A	src/Shared/Config/TownPoints.luau
A	src/Shared/Config/Townsfolk.luau  [Studio-work overlap]
A	src/Shared/Config/Travel.luau
A	src/Shared/Config/UiSkin.luau
M	src/Shared/Config/Upgrades.luau
A	src/Shared/Config/Zones.luau
A	src/Shared/Contrast.luau
A	src/Shared/Daily.luau
A	src/Shared/DecorStock.luau
M	src/Shared/Formulas.luau
A	src/Shared/Hours.luau
A	src/Shared/Layout.luau
A	src/Shared/PlotTargets.luau
M	src/Shared/Remotes.luau
A	src/Shared/Stock.luau
M	src/Shared/Tests/ConfigCheck.luau
M	src/Shared/Tests/FormulasCheck.luau
A	src/Shared/Titles.luau
A	src/Shared/TownGraph.luau
M	src/Shared/Tutorial.luau
M	src/Shared/Types.luau
D	tools/blender/__pycache__/common.cpython-313.pyc
A	tools/blender/alarm_clock.py
A	tools/blender/bridge.py
A	tools/blender/clean_icons.py
A	tools/blender/clockwork_crate.py
M	tools/blender/common.py
A	tools/blender/crates.py
A	tools/blender/decor_cozy.py
A	tools/blender/decor_cozy_v2.py
A	tools/blender/decor_kit.py
A	tools/blender/decor_kitchen.py
A	tools/blender/depot.py
A	tools/blender/depot_icon.py
A	tools/blender/find_zfight.py
A	tools/blender/finishes.py
A	tools/blender/gramophone_diamond.py
A	tools/blender/houses.py
A	tools/blender/ink_aura_vfx.py
A	tools/blender/items_fix.py
A	tools/blender/items_mythic.py
A	tools/blender/jeepney.py
A	tools/blender/kitsune_meshy.py
A	tools/blender/landmarks.py
A	tools/blender/make_stains.py
A	tools/blender/museum.py
A	tools/blender/museum_crate.py
A	tools/blender/orrery_crown.py
A	tools/blender/porcelain_vault.py
A	tools/blender/reveal_set.py
A	tools/blender/royal_auction.py
A	tools/blender/shinshin_mansion_kit.py
A	tools/blender/shinshin_mansion_proposal.py
A	tools/blender/shop.py
A	tools/blender/shop_pasko.py
A	tools/blender/shop_props.py
A	tools/blender/shop_universal.py
A	tools/blender/shop_universal_v1_barn.py
A	tools/blender/skin_templates.py
A	tools/blender/skins.py
A	tools/blender/stores.py
A	tools/blender/textures.py
A	tools/blender/town_kit.py
A	tools/blender/tricycle.py
A	tools/blender/ui_icons.py
A	tools/blender/unbox_crate.py
A	tools/blender/unbox_vfx.py
A	tools/blender/vehicle_common.py
A	tools/blender/warehouse.py
A	tools/blender/warehouse_market.py
A	tools/blender/warehouse_market_v1.py
A	tools/make_map_canvas.py
A	tools/studio/BuildShinShinMansion_Phase1.luau
A	tools/studio/PlaceMuseum.luau
A	tools/studio/WrapImportedCrates.luau
A	tools/studio/WrapItemFixes.luau
A	tools/studio/WrapItemFixes.template.luau
A	tools/template/make_map_template.ps1
A	tools/vfx/secret_vfx.py
```

### dusty-finds-wp1 committed HEAD to origin/main

```text
A	assets/crate-designs/Crate Designs.jfif
A	assets/crate-designs/Npc Event.png
A	assets/crate-designs/crate models.png
A	assets/item-icons.zip
A	assets/item-icons/alarm-clock.png
A	assets/item-icons/aurora-crystal-music-box.png
A	assets/item-icons/boombox.png
A	assets/item-icons/brass-baron-kettle.png
A	assets/item-icons/celetial-astrolabe.png
A	assets/item-icons/enamel-cup-mug.png
A	assets/item-icons/floral-teacup.png
A	assets/item-icons/golden-cartridge.png
A	assets/item-icons/instant-camera.png
A	assets/item-icons/jade-dragon-clock.png
A	assets/item-icons/lava-lamp.png
A	assets/item-icons/lunch-box.png
A	assets/item-icons/midnight-neon-jukebox.png
A	assets/item-icons/music-box.png
A	assets/item-icons/mystery-item.png
A	assets/item-icons/pixel-brick.png
A	assets/item-icons/plush-bunny.png
A	assets/item-icons/pocket-compass.png
A	assets/item-icons/pocket-watch.png
A	assets/item-icons/rotary-phone.png
A	assets/item-icons/rubber-duck.png
A	assets/item-icons/silver-tongue-gramaphone.png
A	assets/item-icons/slime-jar.png
A	assets/item-icons/snow-globe.png
A	assets/item-icons/spinning-top.png
A	assets/item-icons/starlight-orrery.png
A	assets/item-icons/sticker-album.png
A	assets/item-icons/sunken-sun-idol.png
A	assets/item-icons/tin-robot.png
A	assets/item-icons/toy-race-car.png
A	assets/item-icons/vinyls-record.png
A	assets/loading/Cleaning Rag.jfif
A	assets/loading/Dust Puff.jfif
A	assets/loading/Log in Menu.jfif
A	assets/loading/Restored.jfif
A	assets/loading/Sparkle.jfif
A	assets/loading/Stylized Cardboard Box Lid with Tape.png
A	assets/loading/Worn Mystery Crate Game Icon.png
A	assets/loading/game/BearClean.png
A	assets/loading/game/BearDusty.png
A	assets/loading/game/BoxBody.png
A	assets/loading/game/BoxClosed.png
A	assets/loading/game/Lid.png
A	assets/loading/game/NewsIcon.png
A	assets/loading/game/Rag.png
A	assets/loading/game/Sparkle.png
A	assets/loading/game/Stamp.png
A	assets/loading/teddy bear clean.jfif
A	assets/loading/teddy bear dusty.jfif
A	assets/proposals/ShinShinMansion_corner.png
A	assets/proposals/ShinShinMansion_front.png
A	assets/proposals/ShinShinMansion_garden.png
A	assets/skin-designs/Cashier skins (1).jfif
A	assets/skin-designs/Cashier skins (2).jfif
A	assets/skin-designs/Cashier skins (3).jfif
A	assets/skin-designs/Cashier-kitsuneskin.png
A	assets/skin-designs/Kitsune-cashier-skin.png
A	assets/skin-designs/Kitsune-pedestal-skin.png
A	assets/skin-designs/Kitsune-shelfskin.png
A	assets/skin-designs/Pedestal Designs (1).jfif
A	assets/skin-designs/Pedestal Designs (2).jfif
A	assets/skin-designs/Pedestal Designs (3).jfif
A	assets/skin-designs/Pedestal-kitsuneskin.png
A	assets/skin-designs/Sakura Starlight (1).jfif
A	assets/skin-designs/Sakura Starlight (2).jfif
A	assets/skin-designs/Sakura Starlight (3).jfif
A	assets/skin-designs/ShelfKitsune_3D_Meshy_AI_2026-11-25_dbb055.glb
A	assets/skin-designs/Shelves Designs (1).jfif
A	assets/skin-designs/Shelves Designs (2).jfif
A	assets/skin-designs/Shelves Designs (3).jfif
A	assets/skin-designs/shelf-kitsuneskins.png
A	assets/textures/finishes/arcadegrid_color.png
A	assets/textures/finishes/arcadegrid_normal.png
A	assets/textures/finishes/banig_color.png
A	assets/textures/finishes/banig_normal.png
A	assets/textures/finishes/capiz_color.png
A	assets/textures/finishes/capiz_normal.png
A	assets/textures/finishes/celestialstar_color.png
A	assets/textures/finishes/celestialstar_normal.png
A	assets/textures/finishes/dragonscale_color.png
A	assets/textures/finishes/dragonscale_normal.png
A	assets/textures/finishes/gildedpanel_color.png
A	assets/textures/finishes/gildedpanel_normal.png
A	assets/textures/finishes/hullplanks_color.png
A	assets/textures/finishes/hullplanks_normal.png
A	assets/textures/finishes/logwall_color.png
A	assets/textures/finishes/logwall_normal.png
A	assets/textures/finishes/machucatile_color.png
A	assets/textures/finishes/machucatile_normal.png
A	assets/textures/finishes/nebula_color.png
A	assets/textures/finishes/nebula_normal.png
A	assets/textures/finishes/runestone_color.png
A	assets/textures/finishes/runestone_normal.png
A	assets/textures/finishes/sakura_color.png
A	assets/textures/finishes/sakura_normal.png
A	assets/textures/finishes/whitewash_color.png
A	assets/textures/finishes/whitewash_normal.png
A	assets/ui/icons/depot.png
A	assets/vfx/aura/dust_puff.png
A	assets/vfx/aura/glint.png
A	assets/vfx/aura/ink_brush.png
A	assets/vfx/aura/ink_wisp.png
A	assets/vfx/aura/slate.png
A	assets/vfx/secret/bubble.png
A	assets/vfx/secret/capiz.png
A	assets/vfx/secret/caustics.png
A	assets/vfx/secret/corona.png
A	assets/vfx/secret/ember.png
A	assets/vfx/secret/glint.png
A	assets/vfx/secret/ray.png
A	assets/vfx/secret/scale_ribbon.png
A	assets/vfx/secret/smoke.png
A	assets/vfx/secret/sunburst.png
M	docs/01_GameDesign.md
M	docs/02_Economy.md
M	docs/03_Architecture.md
M	docs/04_Team_Roadmap_MVP.md
A	docs/11_Mini_Events_Plan.md
M	docs/12_Solo_Roadmap.md
M	docs/13_NPC_Life_Brief.md
A	docs/14_Robber_Design.md
A	docs/15_Tutorial_Workflow.md
A	docs/16_Gemini_Brainstorm_Brief.md
M	docs/STATUS.md
A	docs/item-specs.md
A	src/Client/ArchitectEmblem.luau
M	src/Client/ClientState.luau
M	src/Client/Controllers/AdminController.luau
M	src/Client/Controllers/AdminPanelController.luau
A	src/Client/Controllers/ArchitectArrivalController.luau
M	src/Client/Controllers/AutoRunController.luau
M	src/Client/Controllers/CameraWallController.luau
M	src/Client/Controllers/CashierController.luau
A	src/Client/Controllers/ChristmasController.luau
M	src/Client/Controllers/CollectionController.luau
M	src/Client/Controllers/CollectorsCornerController.luau
A	src/Client/Controllers/CriticController.luau
M	src/Client/Controllers/CustomerUIController.luau  [Studio-work overlap]
A	src/Client/Controllers/DailyRewardController.luau
A	src/Client/Controllers/DecorStallController.luau
M	src/Client/Controllers/DiscoveryController.luau
M	src/Client/Controllers/DisplayController.luau
A	src/Client/Controllers/DoorbellController.luau
M	src/Client/Controllers/EditModeController.luau
A	src/Client/Controllers/EventBannerController.luau
M	src/Client/Controllers/FlairController.luau
A	src/Client/Controllers/FounderArrivalController.luau
A	src/Client/Controllers/GroupRewardController.luau
M	src/Client/Controllers/HudController.luau
M	src/Client/Controllers/HudLayoutController.luau
M	src/Client/Controllers/HudSkinController.luau
M	src/Client/Controllers/InventoryController.luau
M	src/Client/Controllers/LayoutSlotsController.luau
M	src/Client/Controllers/LightingController.luau
M	src/Client/Controllers/MainMenuController.luau
M	src/Client/Controllers/MuseumController.luau
M	src/Client/Controllers/MyShopController.luau
M	src/Client/Controllers/PaintShopController.luau
M	src/Client/Controllers/PlayerListController.luau
M	src/Client/Controllers/PreviewController.luau
M	src/Client/Controllers/RestorationController.luau
M	src/Client/Controllers/RestorationMinigamesController.luau
M	src/Client/Controllers/RestorationMoreMinigamesController.luau
M	src/Client/Controllers/RestorationUIController.luau
M	src/Client/Controllers/RoofController.luau
A	src/Client/Controllers/SecretRevealController.luau
M	src/Client/Controllers/SettingsController.luau
M	src/Client/Controllers/ShopController.luau
M	src/Client/Controllers/SkinModelController.luau
M	src/Client/Controllers/SkinShopController.luau
M	src/Client/Controllers/SoundController.luau
M	src/Client/Controllers/SprintController.luau
M	src/Client/Controllers/StorageShelfController.luau
A	src/Client/Controllers/TitlesController.luau
M	src/Client/Controllers/TownsfolkController.luau  [Studio-work overlap]
M	src/Client/Controllers/TravelController.luau
M	src/Client/Controllers/TutorialController.luau
M	src/Client/Controllers/VisitController.luau
M	src/Client/Controllers/WarehouseController.luau
M	src/Client/HudKit.luau
A	src/Client/ItemVfx.luau
M	src/Client/Main.local.luau
M	src/Client/Minigames/PointerInput.luau
A	src/Client/Minigames/RestorationFx.luau
M	src/Client/Minigames/RestorationView.luau
M	src/Client/Minigames/Rub.luau
M	src/Client/Minigames/Scrape.luau
M	src/Client/Minigames/Socket.luau
M	src/Client/Minigames/SpotClear.luau
M	src/Client/Minigames/Test.luau
M	src/Client/Minigames/ToolRig.luau
A	src/Client/OneWindow.luau
A	src/Client/RevealCutscene.luau
A	src/Client/SecretFx.luau
M	src/Client/UnboxingKit.luau
M	src/Client/WindowKit.luau
M	src/Loading/LoadingScreen.local.luau
A	src/Server/Events/LostBoxes.luau
A	src/Server/Events/ShootingStars.luau
M	src/Server/Lib/AccessGroups.luau
A	src/Server/Lib/StolenItems.luau
M	src/Server/Main.server.luau
M	src/Server/Services/AdminService.luau
M	src/Server/Services/CashierService.luau  [Studio-work overlap]
M	src/Server/Services/CollectionBookService.luau
M	src/Server/Services/CollectorService.luau
A	src/Server/Services/CriticService.luau
M	src/Server/Services/CustomerNpcService.luau  [Studio-work overlap]
M	src/Server/Services/CustomerService.luau  [Studio-work overlap]
A	src/Server/Services/DailyRewardService.luau
M	src/Server/Services/DataService.luau
M	src/Server/Services/DevTools.luau
M	src/Server/Services/DisplayService.luau
A	src/Server/Services/DoorbellService.luau  [Studio-work overlap]
M	src/Server/Services/EconomyService.luau
A	src/Server/Services/EventService.luau
A	src/Server/Services/FriendBoostService.luau
A	src/Server/Services/GFHouseService.luau
A	src/Server/Services/GroupRewardService.luau
M	src/Server/Services/HoursService.luau
M	src/Server/Services/InventoryService.luau
M	src/Server/Services/JeepneyService.luau
M	src/Server/Services/LayoutService.luau
M	src/Server/Services/LeaderboardService.luau
M	src/Server/Services/MonetizationService.luau
M	src/Server/Services/PaintService.luau
M	src/Server/Services/PlotService.luau
A	src/Server/Services/ProgressionService.luau
M	src/Server/Services/RestorationService.luau
A	src/Server/Services/RobberService.luau
M	src/Server/Services/SeasonService.luau
M	src/Server/Services/SettingsService.luau
M	src/Server/Services/ShipmentService.luau
M	src/Server/Services/ShopSocialService.luau
M	src/Server/Services/SkinService.luau
M	src/Server/Services/StorageShelfService.luau
M	src/Server/Services/TravelService.luau
M	src/Server/Services/TricycleService.luau
M	src/Server/Services/TutorialService.luau
M	src/Server/Services/UpgradeService.luau
M	src/Server/Services/VipLoungeService.luau
M	src/Server/Tests/CashierCheck.luau  [Studio-work overlap]
A	src/Server/Tests/CriticCheck.luau
M	src/Server/Tests/CustomerCheck.luau
A	src/Server/Tests/CustomerQueueCheck.luau  [Studio-work overlap]
A	src/Server/Tests/DailyCheck.luau
M	src/Server/Tests/EndToEndCheck.luau
A	src/Server/Tests/EventCheck.luau
A	src/Server/Tests/GroupRewardCheck.luau
A	src/Server/Tests/HaggleCheck.luau  [Studio-work overlap]
M	src/Server/Tests/HoursCheck.luau
M	src/Server/Tests/MonetizationCheck.luau
M	src/Server/Tests/PaintCheck.luau
M	src/Server/Tests/PlotCheck.luau
A	src/Server/Tests/ProgressionCheck.luau
M	src/Server/Tests/RestorationCheck.luau
A	src/Server/Tests/ReviewCheck.luau  [Studio-work overlap]
A	src/Server/Tests/RobberCheck.luau
M	src/Server/Tests/SeasonCheck.luau
M	src/Server/Tests/SkinCheck.luau
M	src/Server/Tests/SystemsCheck.luau
A	src/Server/Tests/TownGraphCheck.luau
M	src/Server/Tests/TutorialCheck.luau
M	src/Server/Tests/VipLoungeCheck.luau
A	src/Shared/ChristmasUi.luau
A	src/Shared/Config/CashierStyles.luau
A	src/Shared/Config/Conditions.luau
M	src/Shared/Config/Crates.luau
A	src/Shared/Config/Critic.luau
A	src/Shared/Config/CustomerHaggling.luau  [Studio-work overlap]
M	src/Shared/Config/CustomerLines.luau
A	src/Shared/Config/CustomerPatience.luau  [Studio-work overlap]
A	src/Shared/Config/CustomerReviews.luau  [Studio-work overlap]
A	src/Shared/Config/DailyRewards.luau
M	src/Shared/Config/DayNight.luau
A	src/Shared/Config/DecorRooms.luau
M	src/Shared/Config/Economy.luau
A	src/Shared/Config/Events.luau
M	src/Shared/Config/Finishes.luau
A	src/Shared/Config/GroupReward.luau
A	src/Shared/Config/ItemVfx.luau
M	src/Shared/Config/Items.luau
M	src/Shared/Config/MainMenu.luau
M	src/Shared/Config/Monetization.luau
A	src/Shared/Config/Mutations.luau
M	src/Shared/Config/Paints.luau
A	src/Shared/Config/Palettes.luau
M	src/Shared/Config/Rarities.luau
A	src/Shared/Config/Robber.luau
M	src/Shared/Config/Seasons.luau
M	src/Shared/Config/Skins.luau
M	src/Shared/Config/Sounds.luau
M	src/Shared/Config/Stock.luau
M	src/Shared/Config/Themes.luau
A	src/Shared/Config/Titles.luau
A	src/Shared/Config/TownPoints.luau
M	src/Shared/Config/Townsfolk.luau  [Studio-work overlap]
M	src/Shared/Config/Travel.luau
M	src/Shared/Config/UiSkin.luau
M	src/Shared/Config/Upgrades.luau
A	src/Shared/Config/Zones.luau
A	src/Shared/Daily.luau
A	src/Shared/DecorStock.luau
M	src/Shared/Formulas.luau
M	src/Shared/Hours.luau
M	src/Shared/PlotTargets.luau
M	src/Shared/Remotes.luau
M	src/Shared/Stock.luau
M	src/Shared/Tests/ConfigCheck.luau
M	src/Shared/Tests/FormulasCheck.luau
A	src/Shared/Titles.luau
A	src/Shared/TownGraph.luau
M	src/Shared/Tutorial.luau
M	src/Shared/Types.luau
A	tools/blender/alarm_clock.py
A	tools/blender/clockwork_crate.py
M	tools/blender/crates.py
A	tools/blender/decor_cozy_v2.py
A	tools/blender/decor_kit.py
A	tools/blender/decor_kitchen.py
A	tools/blender/depot_icon.py
A	tools/blender/find_zfight.py
M	tools/blender/finishes.py
A	tools/blender/gramophone_diamond.py
A	tools/blender/ink_aura_vfx.py
A	tools/blender/items_fix.py
A	tools/blender/kitsune_meshy.py
A	tools/blender/museum_crate.py
A	tools/blender/orrery_crown.py
A	tools/blender/porcelain_vault.py
A	tools/blender/reveal_set.py
A	tools/blender/royal_auction.py
A	tools/blender/shinshin_mansion_kit.py
A	tools/blender/shinshin_mansion_proposal.py
A	tools/blender/skin_templates.py
M	tools/blender/skins.py
M	tools/blender/textures.py
A	tools/studio/BuildShinShinMansion_Phase1.luau
A	tools/studio/WrapImportedCrates.luau
A	tools/studio/WrapItemFixes.luau
A	tools/studio/WrapItemFixes.template.luau
A	tools/vfx/secret_vfx.py
```



## 2026-12-05 - Ace latest isolated security review

Ran fetch only, selected origin/Ace_LatestUpdates 314edae3aa666e256e6da669df9b8bebc8d1cee5 (2026-12-05 09:44:57 SGT), and created C:\Users\dwens\dusty-finds-ace-latest on security/ace-latest-20261205 with no upstream. Clean tracked baseline; only untracked review artifacts were added there. No changes to the existing worktree branches, stash, .obsidian, or Studio.

Re-audited nine findings and recorded LF SHA-256 comparisons against main and the saved Studio snapshots. Flagged a v13/v14 shop-sound integration mismatch. Review candidates in batches 3, 4, 5, 6, 8 and 9 failed their Python source assertions on the respective baselines and passed on candidates; combined git apply --check passed. Batches 1, 2, 7 and 10 require team decisions. Restoration score authority and client state projection remain open. No Luau or Roblox runtime suites were run, no patches were applied, and no commit, push, publish, profile or gameplay operation occurred. See security-review/ACE-LATEST-REPORT.md in the new worktree.



## 2026-12-05 - Ace-latest security candidates checked in detached Studio modules

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. RestorationService, InventoryService, DoorbellService and Lib.Validate matched the expected baselines. Each run used freshly allocated detached ModuleScripts and fake dependencies. Test adapters shadowed game and service imports, captured native handler connections and replaced persistence and admission effects with spies. No execution of live service starts, sales, real remotes, Play or profiles. All temporary instances were destroyed. The place descendant count was 62429 before and 62429 after.

DataService initial-state and both redaction assertions were blocked by the instructed preflight: checkout v13 baseline 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678 versus installed v14 6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC. Initial-state candidate E784BEED9C40A8C1F25C9357BE41F7C9D82D62CFCE47984961CE519E7E313F25 and redaction candidate 26F09483706544FAC760C0A54766280063BC926521B8676CD014CC29ACD91C59 remain offline source-checked only. Studio Shared.Remotes is 8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715 and contains RequestSetShopSound. No DataService clone was run. Documentation batch remains offline only and is not a runtime candidate.

### Doorbell expiry

Baseline LF SHA-256: 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B
Candidate LF SHA-256: 093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B

Baseline:
FAIL expired answer before the sweep grants no access
FAIL expired answer clears pending and sends the existing cancel and no-answer message
FAIL repeated expired answer cannot admit
FAIL answer exactly at deadline grants no access
PASS before deadline accepts once even with a repeat
PASS wrong owner, stale visitor and malformed reply leave pending untouched
PASS timely decline keeps the existing refusal behavior
PASS visitor who disconnected cannot be admitted
PASS owner whose plot changed cannot admit
PASS test did not run sweep
PASS shared Validate rejects NaN, infinity, fractions and wrong types

Candidate:
PASS expired answer before the sweep grants no access
PASS expired answer clears pending and sends the existing cancel and no-answer message
PASS repeated expired answer cannot admit
PASS answer exactly at deadline grants no access
PASS before deadline accepts once even with a repeat
PASS wrong owner, stale visitor and malformed reply leave pending untouched
PASS timely decline keeps the existing refusal behavior
PASS visitor who disconnected cannot be admitted
PASS owner whose plot changed cannot admit
PASS test did not run sweep
PASS shared Validate rejects NaN, infinity, fractions and wrong types

### Disposal input

Baseline LF SHA-256: BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A
Candidate LF SHA-256: BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E

Baseline:
PASS dense list preserves order | calls=1
PASS duplicates retain existing handler order | calls=1
FAIL mixed keys rejected | calls=1
FAIL hole rejected | calls=1
FAIL bad UID rejects entire list | calls=1
PASS oversized list rejected | calls=0
PASS wrong input type refused | calls=0

Candidate:
PASS dense list preserves order | calls=1
PASS duplicates retain existing handler order | calls=1
PASS mixed keys rejected | calls=0
PASS hole rejected | calls=0
PASS bad UID rejects entire list | calls=0
PASS oversized list rejected | calls=0
PASS wrong input type refused | calls=0

### Restoration timing

Baseline LF SHA-256: DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6
Candidate LF SHA-256: 90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA

Baseline:
FAIL missing timing is refused | accepted=true reason=nil writes=2
FAIL zero timing is refused | accepted=true reason=nil writes=2
FAIL negative timing is refused | accepted=true reason=nil writes=2
FAIL nonfinite timing is refused | accepted=true reason=nil writes=2
PASS before configured minimum is refused | accepted=false reason=tooFast writes=0
PASS exact configured minimum is accepted | accepted=true reason=nil writes=2

Candidate:
PASS missing timing is refused | accepted=false reason=tooFast writes=0
PASS zero timing is refused | accepted=false reason=tooFast writes=0
PASS negative timing is refused | accepted=false reason=tooFast writes=0
PASS nonfinite timing is refused | accepted=false reason=tooFast writes=0
PASS before configured minimum is refused | accepted=false reason=tooFast writes=0
PASS exact configured minimum is accepted | accepted=true reason=nil writes=2



## 2026-12-05 | Security candidates rebased onto installed DataService v14

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. DataService v14 contains shopSounds and Shared.Remotes declares RequestSetShopSound. The review-only rebase applied the existing request-limit and two ProfileStore redaction hunks cleanly in either order with identical output. Data template and remote declarations were preserved.

- Installed DataService LF SHA-256: 6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC
- Installed Shared.Remotes LF SHA-256 (read-only dependency check): 8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715
- Request-limit-only LF SHA-256: B55C83F124695C24B7644508BFFE43085F20108CBB10D0D05E35306544A5BA73
- Redactions-only LF SHA-256: 9C75E52E4FF5F8F1E55A1990E15A4EA2123F6DA23DBCDED0938868E27D7D5146
- Combined candidate LF SHA-256: 9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67

Ran detached fakes in Studio Edit mode with a fresh unparented hierarchy and fresh ModuleScripts for each run. The baseline passed 5/10, and the combined candidate passed 10/10. The place descendant count was 62,427 before and afterward. Review-only artifacts and full assertion output are in the ace-latest worktree under security-review/ace-latest-v14. No installation, Play, live profiles or Git changes. Real ProfileStore behavior and native client retry behavior remain unverified.

## 2026-12-05 | Security installation authorization and preflight

Dwayne authorized the security changes and reported Ace's approval for all security work. The connector confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Its Edit DataModel reported PlaceVersion 955, while the authorization refers to saved v986. The four Part A Source and editor hashes matched their recorded baselines on this initial read. The installed CashierService and CustomerNpcService differed from the previously verified cashier pair, and Server.Tests.PatienceCheck was absent. No installation or Play was performed during this preflight.\n

## 2026-12-05 | Security batch preinstall — Doorbell expiry

Studio and editor baseline LF SHA-256 `97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B`. Candidate `093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B`. Fresh detached tests 7/11 baseline, 11/11 candidate. Review-only. Shared-place installation and Play were held because automatic checkout and join-time upgrade refunds can affect the development profile. No production source changed.

## 2026-12-05 | Security batch preinstall — Disposal list validation

Studio and editor baseline LF SHA-256 `BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A`. Candidate `BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E`. Fresh detached tests 4/7 baseline, 7/7 candidate. Review-only. Shared-place installation and Play were held because automatic checkout and join-time upgrade refunds can affect the development profile. No production source changed.

## 2026-12-05 | Security batch preinstall — Restoration step timing

Studio and editor baseline LF SHA-256 `DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6`. Candidate `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`. Fresh detached tests 2/6 baseline, 6/6 candidate. Review-only. Shared-place installation and Play were held because automatic checkout and join-time upgrade refunds can affect the development profile. No production source changed.

## 2026-12-05 | Security batch preinstall — DataService v14 request limit and ProfileStore redactions

Studio and editor baseline LF SHA-256 `6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC`. Candidate `9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67`. Fresh detached tests 5/10 baseline, 10/10 candidate. Review-only. Shared-place installation and Play were held because automatic checkout and join-time upgrade refunds can affect the development profile. No production source changed.

## 2026-12-05 | Security batch candidate — Atomic sale and disposal payout

Payout candidate passed 7/7 detached assertions versus 3/7 baseline. Candidate mutates inventory, balance and sale counters together before outward notifications. Review sources, exact hashes and diff are saved in security-review/20261205-install-review in the separate Ace worktree. No installation.

## 2026-12-05 | Security batch candidate — Restoration score ceiling

Candidate passed 7/7 detached assertions versus 5/7 baseline. The server uses the measured step duration and recipe length to cap the claim, with replay guards checked against the existing session token. The cap can affect fast legitimate clears. No installation.

## 2026-12-05 | Security batch candidate — Receipt durability

Candidate passed 8/8 detached assertions versus 2/8 baseline. Reuses vouchers.seen for both paid grant types, with the existing cap of 20 and no template change. The complete receipt diff is saved for review. The cumulative DataService also passed the 10/10 detached request-limit and redaction assertions. Native retry delivery, receipt replay after eviction, real storage and cross-server recovery were not tested. No installation.

All six existing detached suites passed from fresh clones: Cashier 25/25, Haggle 13/13, Patience 23/23 (saved fixture), CustomerQueue 22/22, Review 16/16 and cashier integration 41/41. Full outputs and per-file hashes are in security-review/20261205-install-review/TEST-RESULTS.md. The connected place remained in Edit mode. No profile access, Play, source writes, sync changes or Git operations that alter repository state.


## 2026-12-05 | Security install — Doorbell expiry

Installed and verified. Dusty Finds: Restore & Sell (113871213495650), Edit mode. No Play or profiles.

- DoorbellService LF SHA-256 `97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B` → `093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B` · Backup `C:\Users\dwens\dusty-finds-backups\DoorbellService.studio-sec-preinstall-20261205.luau`

Batch fixture 11/11. HaggleCheck 13/13 PASS, CashierCheck 25/25 PASS, PatienceCheck 23/23 PASS, CashierIntegration 41/41 PASS, ReviewCheck 16/16 PASS, CustomerQueueCheck 22/22 PASS

### Detached fixtures

```text
[Doorbell expiry]
PASS expired answer before the sweep grants no access
PASS expired answer clears pending and sends the existing cancel and no-answer message
PASS repeated expired answer cannot admit
PASS answer exactly at deadline grants no access
PASS before deadline accepts once even with a repeat
PASS wrong owner, stale visitor and malformed reply leave pending untouched
PASS timely decline keeps the existing refusal behavior
PASS visitor who disconnected cannot be admitted
PASS owner whose plot changed cannot admit
PASS test did not run sweep
PASS shared Validate rejects NaN, infinity, fractions and wrong types

[HaggleCheck]
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

[CashierCheck]
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain

[PatienceCheck]
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

[CashierIntegration]
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141

[ReviewCheck]
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only

[CustomerQueueCheck]
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```


## 2026-12-05 | Security install — Disposal list validation

Installed and verified. Dusty Finds: Restore & Sell (113871213495650), Edit mode. No Play or profiles.

- InventoryService LF SHA-256 `BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A` → `BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E` · Backup `C:\Users\dwens\dusty-finds-backups\InventoryService.studio-sec-preinstall-20261205.luau`

Batch fixture 7/7. HaggleCheck 13/13 PASS, CashierCheck 25/25 PASS, PatienceCheck 23/23 PASS, CashierIntegration 41/41 PASS, ReviewCheck 16/16 PASS, CustomerQueueCheck 22/22 PASS

### Detached fixtures

```text
[Disposal list validation]
PASS dense list preserves order | calls=1
PASS duplicates retain existing handler order | calls=1
PASS mixed keys rejected | calls=0
PASS hole rejected | calls=0
PASS invalid UID rejects entire list | calls=0
PASS oversized list rejected | calls=0
PASS wrong input type refused | calls=0

[HaggleCheck]
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

[CashierCheck]
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain

[PatienceCheck]
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

[CashierIntegration]
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141

[ReviewCheck]
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only

[CustomerQueueCheck]
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```


## 2026-12-05 | Security install — Restoration step timing

Installed and verified. Dusty Finds: Restore & Sell (113871213495650), Edit mode. No Play or profiles.

- RestorationService LF SHA-256 `DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6` → `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA` · Backup `C:\Users\dwens\dusty-finds-backups\RestorationService.studio-sec-preinstall-20261205.luau`

Batch fixture 6/6. HaggleCheck 13/13 PASS, CashierCheck 25/25 PASS, PatienceCheck 23/23 PASS, CashierIntegration 41/41 PASS, ReviewCheck 16/16 PASS, CustomerQueueCheck 22/22 PASS

### Detached fixtures

```text
[Restoration step timing]
PASS missing minimum | accepted=false reason=tooFast writes=0
PASS zero minimum | accepted=false reason=tooFast writes=0
PASS negative minimum | accepted=false reason=tooFast writes=0
PASS nonfinite minimum | accepted=false reason=tooFast writes=0
PASS before the minimum | accepted=false reason=tooFast writes=0
PASS at the minimum | accepted=true reason=nil writes=2

[HaggleCheck]
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

[CashierCheck]
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain

[PatienceCheck]
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

[CashierIntegration]
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141

[ReviewCheck]
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only

[CustomerQueueCheck]
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```


## 2026-12-05 | Security install — DataService v14 request limit and redactions

Installed and verified. Dusty Finds: Restore & Sell (113871213495650), Edit mode. No Play or profiles.

- DataService LF SHA-256 `6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC` → `9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67` · Backup `C:\Users\dwens\dusty-finds-backups\DataService.studio-sec-preinstall-20261205.luau`

Batch fixture 10/10. HaggleCheck 13/13 PASS, CashierCheck 25/25 PASS, PatienceCheck 23/23 PASS, CashierIntegration 41/41 PASS, ReviewCheck 16/16 PASS, CustomerQueueCheck 22/22 PASS

### Detached fixtures

```text
[DataService v14 request limit and redactions]
PASS first loading request waits
PASS same-player duplicate returns without queuing | second=nil, state=dead
PASS second player waits independently
PASS original request returns one snapshot | snapshot reads=1
PASS disconnect cancels a waiting request
PASS request after disconnect cancellation can return
PASS snapshot exception returns nil without escaping | protected=true
PASS request slot is usable after snapshot exception
PASS ProfileStore error emits only the generic diagnostic | synthetic fields leaked=false
PASS ProfileStore overwrite emits only the generic diagnostic | synthetic fields leaked=false

[HaggleCheck]
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

[CashierCheck]
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain

[PatienceCheck]
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

[CashierIntegration]
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141

[ReviewCheck]
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only

[CustomerQueueCheck]
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```


## 2026-12-05 | Security install — Atomic sale and disposal payout

Installed and verified. Dusty Finds: Restore & Sell (113871213495650), Edit mode. No Play or profiles.

- EconomyService LF SHA-256 `BBE19B59A49FEEE69C680F001AC4DC4A19B064D85224629D4DF1179947FD9C32` → `42FBD2779D2D1CA4FAA622E6C205BF3D17B0118FF26AC206B092F9D76389EDF5` · Backup `C:\Users\dwens\dusty-finds-backups\EconomyService.studio-sec-preinstall-20261205.luau`
- DataService LF SHA-256 `9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67` → `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53` · Backup `C:\Users\dwens\dusty-finds-backups\DataService.2.studio-sec-preinstall-20261205.luau`
- InventoryService LF SHA-256 `BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E` → `17F68C0EE1D8832F949BB66A03C1129C4086E28BF9E9B6D54C61E327708C3503` · Backup `C:\Users\dwens\dusty-finds-backups\InventoryService.2.studio-sec-preinstall-20261205.luau`

Batch fixture 7/7. HaggleCheck 13/13 PASS, CashierCheck 25/25 PASS, PatienceCheck 23/23 PASS, CashierIntegration 41/41 PASS, ReviewCheck 16/16 PASS, CustomerQueueCheck 22/22 PASS

### Detached fixtures

```text
[Atomic sale and disposal payout]
PASS unavailable cash rejects quick sell and preserves the item
PASS failed disposal payout preserves the item
PASS failed customer sale preserves the shelf item
PASS nonfinite price leaves inventory and cash unchanged
PASS negative price leaves inventory and cash unchanged
PASS duplicate disposal pays once per UID
PASS two overlapping sale requests have exactly one successful payout

[HaggleCheck]
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions

[CashierCheck]
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain

[PatienceCheck]
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed

[CashierIntegration]
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141

[ReviewCheck]
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only

[CustomerQueueCheck]
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```


## 2026-12-05 | Staged follow-up — Restoration score ceiling

Kept the score ceiling out of Studio. Installed timing-only hash `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`, previous staged score hash `F454C6342E5A1D9613D2423026ED48B04BF00D1A03AB9B2C32A104995AC5486D`, revised staged score hash `AFD7FA7744C4959882257893DBC38F736813886C10E4693F0D8F309B4D467916`. A 25% relative tolerance lifts the two-step fixture's 3.00-second ceiling from 66 to 83, preserving its 82-point clear. Effective full-credit threshold moves from 4.50 to 3.60 seconds. This clear was simulated at the configured minimum. The revised detached fixture passed 8/8. Candidate, diff and exact before-and-after assertions are in security-review/20261205-install-review/score-tolerance-25.

## 2026-12-05 | Staged follow-up — Receipt durability

Kept both receipt scripts staged and the cap at 20 because the live MonetizationCheck asserts that bound at line 307. Vouchers and paid paints would share a PurchaseId FIFO after installation and could evict one another's oldest markers. ProductId is used only to select the configured product. The staged detached fixture passed 8/8, including a synthetic crash before a save. Installed DataService and MonetizationService hashes were `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53` and `1F368BB759121FB5185B2B786B38A7B2DF29FD3AAA30661EFC83FE2AD4937580`. Staged hashes are `00D48B7F2266419C88AFFE402F55845A490F53CBF7956EA1C4901ECB524D4D22` and `1CFF9476FBAA7E4CC4EB5C232D39BDA460941EFED62548435276388EE49FCFA9`. Reader and writer inventory and full assertions are in the follow-up review.

Final read-only verification found editor and Source hashes equal on all five installed services. Shared.Remotes LF SHA-256 `8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715`; shopSounds and RequestSetShopSound remain present. No Play, real sales, grants, purchases, profile access, mapping changes, commit, push or publish. Cross-server recovery, native retries and gameplay concurrency remain unverified.


## 2026-12-05 | Staged security follow-up 2 — Per-step score and receipt retention

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Preserved installed RestorationService LF SHA-256 `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`, DataService `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53`, MonetizationService `1F368BB759121FB5185B2B786B38A7B2DF29FD3AAA30661EFC83FE2AD4937580`, and MonetizationCheck `D5828DD2E6078CC4E4D82187A6495754B6009A6CB82D56109341E7AD4E814522`. No Studio edits, backups, installation, Play, live profiles, funds or purchases, sync mapping changes, Git commit, push or publish.

The per-step score candidate `A1BE9759CFC5E786E5E28640C3C5704A9170FD672FAA92A40E1DA718ACC7B9BB` uses server-measured time above that step's minimum and a fixed five-point allowance. At the exact minimum its ceiling is 83 for all configured recipe lengths (2, 3, 4 and 5). New fake-time suite passed 14/14, including an 82-point synthetic Wipe at 3.00 seconds, four minimum-time steps, overscore and replay. Existing RestorationCheck passed 53/53 installed and 45/53 on the candidate, with eight old score/star/value expectations failing. No human timings were measured and no original RestorationCheck assertions changed.

The existing vouchers.seen option raises the limit to 100 and changes only that bound in MonetizationCheck. The dedicated alternative stages DataService v15, legacy-marker migration and private snapshot handling. Shared `C5EEC55873F561DCDA910B68B63260CCC696C31995B9880CC13E9C04F17854B7` passed 10/10; dedicated `C9C3F414868E385AEB99BA87FC14A52B793D3C373DECE6295EC85B3253F81F19` passed 14/14. Both use MonetizationService `1CFF9476FBAA7E4CC4EB5C232D39BDA460941EFED62548435276388EE49FCFA9`. Modified MonetizationCheck `9F052F458FD16B4331771ABCC2583F36F3DD116A5AFB0085D0EDE648015943FF` passed 89/89 in its detached fake-profile adapter on the shared candidate. The six existing detached suites passed again (Cashier 25, Haggle 13, Patience 23, CustomerQueue 22, Review 16, cashier integration 41). All suites used new unparented ModuleScripts. Full diffs, assertions, source hashes and README are in the Ace worktree under security-review/20261205-install-review/followup-2. Real yields, real transactions, cross-server recovery, and human timing remain unverified.


## 2026-12-05 | Studio-only restoration step measurements

Dwayne authorized the Studio-only instrumentation with Ace's security-work approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Installed only ServerScriptService.Server.Services.RestorationService with ScriptEditorService:UpdateSourceAsync. LF-normalized SHA-256 before `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`. After `EFEAFA86B64B72302D587B7308FAE8BDB061AB78C4932F1B0313F40128D92AB3`; editor and Source matched. New verified backup `C:\Users\dwens\dusty-finds-backups\RestorationService.studio-steplog-preinstall-20261205.luau`. No rollback.

Each accepted step prints one [STEPLOG] line in Studio with its item Config ID as the recipe ID, step name and index, server elapsed time, configured minimum, raw client score, and simulated ceiling from the staged design. The ceiling is diagnostic only. Failed saves, rejected reports and replayed reports do not log. Detached testing verified no output when IsStudio is false, and the accepted score remains unchanged. No profile was opened by the tests and no Play, grants, real cash, sales, sync mapping changes or Git writes occurred.

The measurements fixture passed 8/8, RestorationCheck passed 53/53, and all six existing suites passed. Every run allocated fresh detached ModuleScripts and fake state, so prior require caches could not supply the installed module. PatienceCheck used the saved fixture. Cashier integration below includes its wrapper-completion assertion. The logged sample times are synthetic.

### Step measurements

```text
PASS too-fast step emits no measurement
PASS failed index write emits no measurement
PASS accepted nonfinal step emits one exact measurement with the raw client score
PASS staged diagnostic ceiling does not cap the actual score
PASS failed final state write emits no additional measurement
PASS accepted final step emits one exact measurement with the final index
PASS post-finish replay emits no extra measurement
[STEPLOG] recipeId=FixtureBox step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=105 stagedCeiling=83
[STEPLOG] recipeId=FixtureBox step=Test stepIndex=2 elapsedSeconds=1.250000 minimumSeconds=1.000000 clientScore=79 stagedCeiling=100
PASS non-Studio context accepts both steps and emits no measurement
```

### RestorationCheck

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```



## 2026-12-05 | Remote-validation follow-up 3 — halted at source preflight

Dwayne authorized staging with Ace's approval for security work. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. The 47 checked server and remote source hashes matched their latest recorded values. The hash-verified static audit in the Ace worktree under security-review/20261205-install-review/followup-3 lists all 46 declared inbound requests and 44 identified handler registrations. RequestCheckout and RequestLikeShop are inactive compatibility declarations in the checked source.

Stopped when the required ReviewCheck dependency CustomerUIController did not match the last recorded Studio source. Recorded LF SHA-256 `2F149EF8C823DDEA2E30DA3F84E3395A6BED77A22431542B649AFAAD8C780530`; current editor and Source `F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D`. The current digest equals the separate Ace checkout file. The unified diff verified against both hashes shows only the change from DEBUG = true to RunService:IsStudio(). Saved the design, preflight handoff and diff. No production patches or detached tests ran after this gate. No Studio source edits, backups, installs, Play, profile or transaction activity, sync or Git changes.


## 2026-12-05 | Remote guards — approved CustomerUIController baseline

Dwayne approved the current CustomerUIController LF-normalized SHA-256 `F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D` as the recorded Studio baseline for ReviewCheck and future preflights. The one-line DEBUG change uses RunService:IsStudio() and matches Ace's checkout. Confirmed that hash in Edit mode in Dusty Finds: Restore & Sell (113871213495650). Rechecked the 47 recorded server and remote sources. This approval does not authorize a Studio edit or installation.


## 2026-12-05 | Remote guards — staged and detached-tested

Continued on the newly approved CustomerUIController baseline `F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D`. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode and rechecked the 47 recorded server and remote sources. Shared Lib.RemoteGuard and four per-system patches are staged only in security-review/20261205-install-review/followup-3 in the separate Ace worktree. Targets are RequestQuickSell 3/s, RequestGiveChange 4/s, RequestOpenBox 3/s, RequestBuyCrate 3/s and RequestTravel 2/s; all use existing action budgets. RequestCheckout remains an inactive declaration. Valid payloads reach the existing service paths. Malformed arguments are refused before consuming the action limit. Studio-only refusal diagnostics contain static metadata and have a five-second global interval.

Each fixture was run against the baseline before the patch was written. Fresh detached ModuleScripts bypassed require caching. Exact baseline-to-candidate pass counts: Inventory 4/12 to 13/13, Cashier 15/17 to 18/18, Shipment 15/25 to 26/26, Travel 8/12 to 13/13. Existing detached suites passed: Cashier 25/25, Haggle 13/13, Patience 23/23, CustomerQueue 22/22, Review 16/16, cashier integration 41/41, RestorationCheck 53/53 and MonetizationCheck 89/89. Patience used the saved fixture. Live gameplay, native remotes and real player cadence remain unverified.

Final read-only hashes confirmed all four installed service sources, Lib.Validate and CustomerUIController still match preflight. Lib.RemoteGuard is absent from Studio. Saved full hashes, before/after assertions, audit and the remaining-priority list and diffs in the Ace worktree. No Play, Studio edits or backups, installed modules, profiles, real transactions, sync mapping changes, commit, push or publish.


## 2026-12-05 | Followup-3 remote guards — installation held at preflight

Dwayne authorized installation with Ace's security-work approval and prohibited Play. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Checked 54 recorded Studio sources. The four patch targets and the approved CustomerUIController baseline matched, and there was no existing RemoteGuard script or Lib.RemoteGuard instance. Three recorded sources had drifted. The required customer regressions depend on CustomerNpcService, whose update includes shelf filtering and stair pathing behavior, so no helper or patch was installed against the unapproved regression baseline.

- ServerScriptService.Server.Services.CustomerNpcService LF SHA-256 `A9E6E14A5DB2286EA319300BE237FC856C0A334D2140858200DD20E7AF45E9F2` → `187C2BF2EEB312D1B801C099474CBF9D5ECB9B474CD14AAE3EBD7CD60D703292`. Editor and Source agreed. Unified diff `C:\Users\dwens\dusty-finds-ace-latest\security-review\20261205-install-review\followup-3\CustomerNpcService.install-preflight.diff`.
- ServerScriptService.Server.Services.DevTools LF SHA-256 `7D358C6A9348DD16988913AC997D2AF276D58CDB84CABF73128E9A2A64E378A5` → `D4AF575298FF22D1E0DCF455C98F86CD6B4F1A53C0418A217325CA50CE70CBC3`. Editor and Source agreed. Unified diff `C:\Users\dwens\dusty-finds-ace-latest\security-review\20261205-install-review\followup-3\DevTools.install-preflight.diff`.
- ServerScriptService.Server.Services.ProgressionService LF SHA-256 `B9EE9D59FAE28AA2D2F44329138D3F1969D5E9D1238522A9F9586F0A84F11472` → `0E64C8364AD8A81FB4026F5FEA4150B893B649C9F7C4A3F3AAF70E658F4EDFD4`. Editor and Source agreed. Unified diff `C:\Users\dwens\dusty-finds-ace-latest\security-review\20261205-install-review\followup-3\ProgressionService.install-preflight.diff`.

Inventory, Cashier, Shipment and Travel remain staged. No Studio script or instance edits, backups, detached test runs, rollback, Play, profile access, transactions, sync mapping changes, commit, push or publish occurred. The earlier staging results remain fixture evidence for their recorded sources.


## 2026-12-05 | Followup-3 — approved teammate source baselines

Dwayne approved the current LF-normalized hashes, verified against Studio Source and editor in Dusty Finds: Restore & Sell (113871213495650), Edit mode.

- CustomerNpcService `187C2BF2EEB312D1B801C099474CBF9D5ECB9B474CD14AAE3EBD7CD60D703292`
- DevTools `D4AF575298FF22D1E0DCF455C98F86CD6B4F1A53C0418A217325CA50CE70CBC3`
- ProgressionService `0E64C8364AD8A81FB4026F5FEA4150B893B649C9F7C4A3F3AAF70E658F4EDFD4`
- CustomerUIController remains `F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D`.

CustomerNpcService changed shelf visibility filtering, route diagnostics and a stair-landing movement step. No existing queue operation, WP2 patience or till admission, WP3 quote/answer processing, WP4 review hook, or exact-customer till cleanup was changed. DevTools only registered AchievementCheck in its existing server-only test list. The Studio gate and ServerStorage BindableFunction are unchanged, with no client remote bridge or added permission path. AdminService still uses its separate Admins checks. ProgressionService computes achievement title unlocks on the server. The five target remote arguments and the shared declaration source are unchanged.


## 2026-12-05 | Followup-3 — detached baseline regression run

Fresh unparented modules were required for every suite, which bypasses cached Roblox requires. Fake dependencies were used. PatienceCheck used its saved fixture. No Play or profiles. CashierCheck 25/25 PASS, HaggleCheck 13/13 PASS, PatienceCheck 23/23 PASS, CustomerQueueCheck 22/22 PASS, ReviewCheck 16/16 PASS, CashierIntegration 41/41 PASS, RestorationCheck 53/53 PASS, MonetizationCheck 89/89 PASS.

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### RestorationCheck

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### MonetizationCheck

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```


## 2026-12-05 | Followup-3 — RemoteGuard created

Confirmed no existing script with that name and no occupied target path. Prepared the source on a new unparented ModuleScript, then inserted it as ServerScriptService.Server.Lib.RemoteGuard. Before absent. Source and editor LF-normalized SHA-256 `F71ACD3B607B2936D447944D363F012C0068496F6DD7A87F0F1A560CCE97E312`. Confirmed name, class and parent. Verified the exact helper source with the first candidate's 13/13 detached assertions. No Play.

```text
PASS RequestQuickSell forwards a valid envelope once
PASS RequestQuickSell refuses a surplus argument
PASS RequestQuickSell refuses a missing argument
PASS RequestQuickSell refuses a table argument
PASS RequestQuickSell refuses an Instance argument
PASS RequestQuickSell refuses an oversized string
PASS RequestQuickSell refuses an empty string
PASS RequestQuickSell refuses an invalid identifier
PASS RequestQuickSell invalid calls leave room for a valid action
PASS RequestQuickSell preserves the rate and isolates two players
PASS RequestQuickSell next window reopens the budget
PASS RequestQuickSell player-removal cleanup clears the rate window
PASS diagnostics omit payload and player data and are globally throttled
```


## 2026-12-05 | Followup-3 — InventoryService

installed and verified. Source and editor LF SHA-256 `17F68C0EE1D8832F949BB66A03C1129C4086E28BF9E9B6D54C61E327708C3503` → `EE4EFA1832A9D67DD1315C8485C7BCFF2A2C7240A3105716259855B9F6C6C27A`. Backup `C:\Users\dwens\dusty-finds-backups\InventoryService.3.studio-sec-preinstall-20261205.luau`. Patch fixture 13/13. Each fixture used freshly created detached ModuleScript instances. No Play.

```text
PASS RequestQuickSell forwards a valid envelope once
PASS RequestQuickSell refuses a surplus argument
PASS RequestQuickSell refuses a missing argument
PASS RequestQuickSell refuses a table argument
PASS RequestQuickSell refuses an Instance argument
PASS RequestQuickSell refuses an oversized string
PASS RequestQuickSell refuses an empty string
PASS RequestQuickSell refuses an invalid identifier
PASS RequestQuickSell invalid calls leave room for a valid action
PASS RequestQuickSell preserves the rate and isolates two players
PASS RequestQuickSell next window reopens the budget
PASS RequestQuickSell player-removal cleanup clears the rate window
PASS diagnostics omit payload and player data and are globally throttled
```

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### RestorationCheck

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### MonetizationCheck

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```


## 2026-12-05 | Followup-3 — CashierService

installed and verified. Source and editor LF SHA-256 `14FFC7A1E39B381572C4B411582F224F10B3640C6FCFE3CC05B962860122020C` → `BBB8080B80D13FE4A37A426FA3DCEEE73B70A8E872A2C0440A3D290D1A6FB2D7`. Backup `C:\Users\dwens\dusty-finds-backups\CashierService.studio-sec-preinstall-20261205.luau`. Patch fixture 18/18. Each fixture used freshly created detached ModuleScript instances. No Play.

```text
PASS RequestGiveChange forwards a valid envelope once
PASS RequestGiveChange refuses a surplus argument
PASS RequestGiveChange refuses a missing argument
PASS RequestGiveChange refuses a table argument
PASS RequestGiveChange refuses an Instance argument
PASS RequestGiveChange refuses NaN
PASS RequestGiveChange refuses infinity
PASS RequestGiveChange refuses negative
PASS RequestGiveChange refuses fraction
PASS RequestGiveChange refuses above maximum
PASS RequestGiveChange refuses huge
PASS RequestGiveChange refuses numeric string
PASS RequestGiveChange invalid calls leave room for a valid action
PASS RequestGiveChange preserves the rate and isolates two players
PASS RequestGiveChange next window reopens the budget
PASS RequestGiveChange player-removal cleanup clears the rate window
PASS RequestGiveChange retains the existing distance check
PASS diagnostics omit payload and player data and are globally throttled
```

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### RestorationCheck

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### MonetizationCheck

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```


## 2026-12-05 | Followup-3 — ShipmentService

installed and verified. Source and editor LF SHA-256 `7B08EF4E0AF1A47D6B37D8EE6C22EC6B536DBAE3F117B9F5AD77A56469C8ECCA` → `1ED8A14C8607FFC5F7300AEDA47F9A6EF5DE59356C746C7ACCFA70E7F4721073`. Backup `C:\Users\dwens\dusty-finds-backups\ShipmentService.studio-sec-preinstall-20261205.luau`. Patch fixture 26/26. Each fixture used freshly created detached ModuleScript instances. No Play.

```text
PASS RequestOpenBox forwards a valid envelope once
PASS RequestOpenBox refuses a surplus argument
PASS RequestOpenBox refuses a missing argument
PASS RequestOpenBox refuses a table argument
PASS RequestOpenBox refuses an Instance argument
PASS RequestOpenBox refuses an oversized string
PASS RequestOpenBox refuses an empty string
PASS RequestOpenBox refuses an invalid identifier
PASS RequestOpenBox invalid calls leave room for a valid action
PASS RequestOpenBox preserves the rate and isolates two players
PASS RequestOpenBox next window reopens the budget
PASS RequestOpenBox player-removal cleanup clears the rate window
PASS RequestOpenBox retains the existing distance check
PASS RequestBuyCrate forwards a valid envelope once
PASS RequestBuyCrate refuses a surplus argument
PASS RequestBuyCrate refuses a missing argument
PASS RequestBuyCrate refuses a table argument
PASS RequestBuyCrate refuses an Instance argument
PASS RequestBuyCrate refuses an oversized string
PASS RequestBuyCrate refuses an empty string
PASS RequestBuyCrate refuses an invalid identifier
PASS RequestBuyCrate invalid calls leave room for a valid action
PASS RequestBuyCrate preserves the rate and isolates two players
PASS RequestBuyCrate next window reopens the budget
PASS RequestBuyCrate player-removal cleanup clears the rate window
PASS diagnostics omit payload and player data and are globally throttled
```

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### RestorationCheck

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### MonetizationCheck

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```


## 2026-12-05 | Followup-3 — TravelService

installed and verified. Source and editor LF SHA-256 `9E30B18A3B6E64C4A7F8EF04A97BEDB7387569DCEF6B66192B59BCC8B98EC43B` → `A6E165485ECBEFEFBB0AA4635E39389C64BB22A04C0B31D2813FA779CF86EE0F`. Backup `C:\Users\dwens\dusty-finds-backups\TravelService.studio-sec-preinstall-20261205.luau`. Patch fixture 13/13. Each fixture used freshly created detached ModuleScript instances. No Play.

```text
PASS RequestTravel forwards a valid envelope once
PASS RequestTravel refuses a surplus argument
PASS RequestTravel refuses a missing argument
PASS RequestTravel refuses a table argument
PASS RequestTravel refuses an Instance argument
PASS RequestTravel refuses an oversized string
PASS RequestTravel refuses an empty string
PASS RequestTravel refuses an invalid identifier
PASS RequestTravel invalid calls leave room for a valid action
PASS RequestTravel preserves the rate and isolates two players
PASS RequestTravel next window reopens the budget
PASS RequestTravel player-removal cleanup clears the rate window
PASS diagnostics omit payload and player data and are globally throttled
```

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### RestorationCheck

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### MonetizationCheck

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```


## 2026-12-05 | Followup-3 — final installed state

Installed Lib.RemoteGuard and the four target patches. Final pass checked 55 Source and editor hashes with 0 differences from the approved postinstall set. Shared.Remotes LF SHA-256 `8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715`; DataService `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53`. The player data template, shopSounds and RequestSetShopSound were preserved. RequestCheckout stays inactive. No rollback, Play, real transaction, cash or grants, profile access, sync mapping change, commit, push or publish. This is detached fixture evidence; native remote delivery, real-player input cadence, gameplay and concurrent live clients remain unverified.


## 2026-12-05 | Code exposure and secret leakage audit

Dwayne authorized a read-only audit with Ace's approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Scanned 289 Studio source containers, 365 StringValues and 15,259 attributes; read 1,990 local worktree files and searched 253 locally reachable Git commits for credential patterns. No credential-shaped match was found within the scanned scope. Masked identifier locations and confidence limits are in the report. No fetch, Play, Studio edits, backups, profile access, transactions, sync mapping changes, commit, push or publish.

Recorded high issues in full-profile client projection and replicated NPC transaction/review fields. Also recorded shared admin IDs, private economy internals and test code visibility, ProfileStore upstream logging and receipt acknowledgement, local Git ignore gaps, and authoring metadata. Creator/GitHub permissions, hosted settings, published-state parity, live replication and opaque or unreachable history remain unverified.

Report: `C:\Users\dwens\dusty-finds-wp1\security-review\CODE-EXPOSURE-AUDIT.md`. SHA-256 `1FFEA7ED4C260ED125CC9B5F5BCC19CD90B29F2115DB511A03AAD9E2EA24009F`. No fix was staged or applied.


## 2026-12-05 | Exposure follow-up 4 — halted at client-source preflight

Dwayne authorized review-only staging of the client snapshot/delta projection, recipient-only NPC quote/review data, and ProfileStore log redaction. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. All 55 recorded Studio Source and editor hashes matched, including DataService, CustomerNpcService, CustomerUIController and the installed remote guards.

ClientState matched the pinned Ace checkout 314edae3aa666e256e6da669df9b8bebc8d1cee5 at LF SHA-256 `C4F04DFA20564165006B24B61F9EB69AF5B00315D5023DC622AC9AFDBEF28C46`. Of 46 potential snapshot/delta consumers selected from that checkout, 15 differed from its recorded Git contents and lacked a later recorded Studio baseline. Preserved the 15 hash-verified unified diffs, exact comparison hashes and README at `C:\Users\dwens\dusty-finds-wp1\security-review\followup-4`. Those are preflight comparisons, not proposed fixes.

Current ProfileStore Source and editor LF SHA-256 `AD43737203688B8E88CAB34EBE8C483000C157E53BFB41E35F1B49EE89D0C95F` match one another; no previous baseline for the Studio package was found. Stopped before a complete live consumer/field inventory, code patches, or detached tests. No Studio edits, backups, installations, Play, profile access, real transactions, sync changes, branch or stash changes, commit, push or publish.


## 2026-12-05 | Exposure follow-up 4 — approved baselines and expanded consumer gate

Dwayne approved the 15 current Studio client baselines and the observed ProfileStore source. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. All previously recorded paths and the newly approved sources matched the editor and Source hashes.

- StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController `88E48EB1E95D5DCA8D726FEF96187A0D2B14E13E0B4DDE05B30913644BFC16EE`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.AuraController `84D0378F48C636BF113DBE06FDBB8A732C861EE0A314AFA0D839594050C5C9D5`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.ChristmasController `865092C163BBB4EF9A14A1BF7F54B4A7D70E9E75B1514C7EEACB19861486711C`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.CollectorsCornerController `FB15D22552D1D430FF383FAD11612A44344D5B827337B03C4C8C250F0B2D0583`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.FlairController `BC912DE362308FC5674A797851E8EC1EF7C6069161D5CDB87658D9FD05E28FA1`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.HudLayoutController `9C8D6F5238C42072D9BCE225963473538F82258CA435A6667806B881BEDBDD27`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController `3FB9286C7A0DD77540F3945EB9DB78E0F69C0EF87E74B417D044F246B76C085D`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintShopController `BF4DF32205EC36F3200C7BA7FFCED00012096173EBD27AEB5C4D5B71DB3AD77E`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.PreviewController `066C900857A4874934A227A677CA6324F8F10E79CEED6BFDAFCEC27644F0F2BC`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController `090D100396E753DA93D21445914A7034DA0D423958D5EFFB209A761EF4C83F66`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.SkinModelController `3F55DAB605CEF29D8D65751A5E96588B14F4AE9468589226667D7C571BABF122`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.SkinShopController `FB8386F921CC41A74D49CD4CD2AA638F6F2B4486A60C33B7D78D833DB0E86D1F`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.SoundController `4D6E3CD32BC545DE387C26C42F9BE8B06762329DCE887BF97154BC68380A5031`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.TitlesController `FF1CF44AB9C47431CD7327187BCF12BBFC2B2F4AFD043431B628039C867EF6E7`
- StarterPlayer.StarterPlayerScripts.Client.Main `3C65A38E8CF199F2448D26895CC36D3A976AA398C4458688C6DC4142F6925489`
- ServerScriptService.Packages.ProfileStore `AD43737203688B8E88CAB34EBE8C483000C157E53BFB41E35F1B49EE89D0C95F`.

The expanded 156-source client-visible discovery found six additional direct consumers and one shared dependency with ClientState references. UiTheme now reads entitlements at line 48 and was absent from the initial checkout reader list. Its only pinned comparison hash `C7DC1BF7DE974A04E3BEAADE8DC34805F270F0691F2C0CEC9361F67F546306BC` differs from Studio Source/editor `BB7A3072D4E78CC376E0333CF6106CE4B28706BE80812C239F98A21C8CE77CE8`. Paused under the requested mismatch gate before drafting or testing patches. Saved the verified diff, approved registry, and the other discovered hashes and source references under `C:\Users\dwens\dusty-finds-wp1\security-review\followup-4`. No Studio edits, backups, install, Play, profiles, real transactions, sync changes, Git state changes, commit, push or publish.


## 2026-12-05 | Exposure follow-up 4 — UiTheme approval and consumer side-effect gate

Dwayne approved UiTheme LF-normalized SHA-256 `BB7A3072D4E78CC376E0333CF6106CE4B28706BE80812C239F98A21C8CE77CE8`. Confirmed in Dusty Finds: Restore & Sell (113871213495650), Edit mode. UiTheme reads entitlements at line 48 for displayed prices. The 102 recorded hashes matched Source and editor, including all patch targets, previously approved consumers and ProfileStore. No target drift.

Stopped under the standing consumer-activity rule after finding Studio-only RideController:787 sending RequestSetRide, AchievementsController:176 sending RequestSetTitle, PerksPanel:149/212/222 sending RequestSetVip and RequestSetShopSound, and SupplyShowroomController:245 moving a showroom model using PivotTo. These were identified by static read only. Saved six hash-verified unified source diffs and current input hashes in `C:\Users\dwens\dusty-finds-wp1\security-review\followup-4\CONSUMER-PREFLIGHT.md`. All three fixes, the complete field inventory and test runs remain pending. No Studio changes, backup, install, Play, profile access, transactions, sync changes, commit, push or publish.


## 2026-12-05 | Followup-4 audit inputs approved

Dwayne approved the following current Studio sources as audit inputs only, preserving their existing remote and showroom behavior. The place remained in Edit mode and the recorded hashes matched.

- StarterPlayer.StarterPlayerScripts.Client.Controllers.SupplyShowroomController `2E7315C5B5AB01B2636A73DBED8F860DCDC58D8BCE837A1947043B5B64345674`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.RideController `65715951353975200606C402E22DF303DAE00895C4402CE16D8975F39CFC3226`
- StarterPlayer.StarterPlayerScripts.Client.Controllers.AchievementsController `EED61A0760E266F03EBC6133FB083458C76A230B5FB1408A4293206BFCC773FA`
- StarterPlayer.StarterPlayerScripts.Client.PerksPanel `316B56C1D9D6DFCFDBFBAF3B088D67DDC4A391CCF0C2BFF13D153C10314C1C10`


## 2026-12-05 — Security follow-up 4 staged review

Finished in Dusty Finds: Restore & Sell (113871213495650), Edit mode. Audited 156 client-visible source containers; 54 matched state references. Approved current sources were used as audit inputs only. Recorded exact state reads, consumer hashes and the inbound remote audit addendum. RequestSetRide is the one new inbound declaration; RequestSetShopSound was already indexed and was rechecked. Both validate the sender's entitlement and have a 3/s limit; both have low-priority explicit length and arity gaps.

Staged DataService snapshot/delta projection, paired CustomerNpcService and CustomerUIController recipient-only NPC details, and two ProfileStore warning redactions in dusty-finds-wp1/security-review/followup-4. Before/after hashes, sources, diffs and tests are in FOLLOWUP-4-SHA256.txt and the review artifacts. Focused detached fixtures: projection 3/8 -> 8/8; NPC 4/6 -> 6/6; redaction 1/2 -> 2/2. CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, Cashier integration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89. Existing ReviewCheck 14/16 on candidate versus 16/16 on baseline; the two failures assert public review text and public expiry attributes. Hold NPC install pending an updated fixture and actual owner/visitor replication verification. RemoteGuard: Inventory 13/13, Cashier 18/18, Shipment 26/26, Travel 13/13. Fresh detached module instances, fake dependencies, no Play, persistent Studio changes, sync, transactions, Git staging or publication. Native client rendering and owner/visitor replication remain unverified.



## 2026-12-05 — Follow-up 4 installation stopped at consumer preflight

Dwayne authorized installation of ProfileStore redaction followed by DataService projection with Ace's approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit. Re-hashed installed and editor source for all 54 recorded client scripts before ProfileStore. Of those, 53 matched. SkinModelController changed from `3F55DAB605CEF29D8D65751A5E96588B14F4AE9468589226667D7C571BABF122` to `8D4A8D884B7C534E0C64ED703961C29BF5DBCC94DE520D365C58D0301596AFE5`. A unified diff against the digest-verified baseline shows a PremiumFx import and call plus FitHeight sizing. No snapshot selector or delta subscription changed in that diff. ProfileStore editor and Source matched the recorded baseline `AD43737203688B8E88CAB34EBE8C483000C157E53BFB41E35F1B49EE89D0C95F`. Stopped before backup or edit under the requested mismatch rule. DataService installation preflight and detached reruns did not start. Both patches and the NPC pair remain staged. No Play, live profile operations, Script Sync or Git changes.


## 2026-12-05 — Approved follow-up 4 consumer baseline

Dwayne approved Studio SkinModelController LF SHA-256 `8D4A8D884B7C534E0C64ED703961C29BF5DBCC94DE520D365C58D0301596AFE5` as the new baseline. Verified visual diff adds PremiumFx and FitHeight, with no snapshot or delta reads changed. For this installation Dwayne authorized continuing past other consumer drift only after a unified diff confirms no state read changed and no WP1–WP4 work was removed. Patch-target hash mismatches still stop installation.


## 2026-12-05 — ProfileStore follow-up 4 installed and verified

Dusty Finds: Restore & Sell (113871213495650), Edit mode. All 54 client consumer hashes passed immediately before update. ProfileStore installed and editor LF SHA-256 `AD43737203688B8E88CAB34EBE8C483000C157E53BFB41E35F1B49EE89D0C95F` → `DAABC74014F702F46A00BF2C4C2E12A8FFEA332C6A98A4D321FB843249424599`. Verified fresh Studio export against exclusive backup `C:\Users\dwens\dusty-finds-backups\ProfileStore.studio-sec-preinstall-20261205.luau`. Updated through ScriptEditorService:UpdateSourceAsync. Detached warning-body fixture 2/2; Cashier 25/25, Haggle 13/13, Patience 23/23, CustomerQueue 22/22, Review 16/16, cashier integration 41/41, Restoration 53/53, Monetization 89/89; RemoteGuard Inventory 13/13, Cashier 18/18, Shipment 26/26, Travel 13/13. The fixture invocation needed a syntax and dependency wiring correction before the successful rerun; no production rollback. Fresh unparented module instances and fakes, no Play or real datastore calls. NPC pair remains staged.


## 2026-12-05 — DataService follow-up 4 installed and verified

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Re-hashed editor and Source for all 54 client consumers immediately before this update; all matched their recorded baselines including the newly approved SkinModelController. DataService installed and editor LF SHA-256 `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53` → `90F2CFEB6ABF166622A3488A965BF105163083E8C5F2EB5F6458DFD16E635294`. Verified exclusive backup `C:\Users\dwens\dusty-finds-backups\DataService-2.studio-sec-preinstall-20261205.luau`. Updated through ScriptEditorService:UpdateSourceAsync. Projection fixture 8/8; Cashier 25/25, Haggle 13/13, Patience 23/23, CustomerQueue 22/22, Review 16/16, cashier integration 41/41, Restoration 53/53, Monetization 89/89; RemoteGuard Inventory 13/13, Cashier 18/18, Shipment 26/26, Travel 13/13. No rollback. The cloned modules were fresh, unparented and used fake dependencies. Data template including shopSounds unchanged; final Shared.Remotes hash matches the audit and includes RequestSetShopSound. CustomerNpcService and CustomerUIController hashes still match the pre-install records. No Play, real profile operations, Script Sync or Git changes. Actual join-time UI, live replication and datastore diagnostics remain unverified.


## 2026-12-05 — Follow-up 5 purchase and reward RemoteGuard candidates staged

Dwayne authorized staged review with Ace's approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Re-exported Shared.Remotes (LF SHA-256 `8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715`), reconciled the purchase/reward group, and matched fresh Studio/editor hashes for nine patched services. Staged six review diffs covering twelve remotes in `dusty-finds-wp1/security-review/followup-5`. RequestBuyCrate remains guarded and unchanged. The two Marketplace prompt remotes share a limit of one request per player per second. No receipt, template, remote signature, reward value or price changes. Full hashes, per-remote checks, risks and exact source diffs are in the review folder.

Fresh detached fixture results: 129/147 baseline, 147/147 candidate. CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, cashier integration 41/41, RestorationCheck 53/53 and MonetizationCheck 89/89 (including 89/89 with the proposed MonetizationService). RemoteGuard Inventory 13/13, Cashier 18/18, Shipment candidate 26/26, Travel 13/13. No Play, production Studio edits or backups, real grants, purchases, profile changes, Git or Script Sync changes. Review items for Ace include reward grant/marker durability, partial theme ownership writes, product-modal behavior with an unloaded profile and the native modal cadence. Live behavior and cross-server recovery remain unverified.


## 2026-12-05 — Follow-up 5 installation authorization

Dwayne authorized all six staged follow-up 5 patches with Ace's approval, in Edit mode only and no Play. The order is events, daily/group/free delivery, milestones/vouchers, skins/paints, upgrades, then passes/products. To honor the order for the shared MonetizationService file, the voucher-only intermediate applies only its guard and the shared import; the final pass/product update reaches the original combined staged hash.


## 2026-12-05 — Follow-up 5 installed: events

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports and editor hashes matched preflight. ScriptEditorService:UpdateSourceAsync verified by Source and editor SHA-256.

- EventService LF SHA-256 `392AB7BA832F15C1E6D50626DCC93D5FE5D5846ADFB029CA157972EE78D08440` → `E1D6E79AEA8DD41AEE1D0162AF9B5F72CB46200F37CCF99431C74003C2ACA104`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\EventService.studio-sec-preinstall-20261205.luau`.

Follow-up 5 fixture 130/147 on the installed mix; unchanged pending remotes retain only their expected staged baseline failures. Eight standing suites matched (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89). RemoteGuard counts 13, 18, 26, 13 for Inventory, Cashier, Shipment and Travel. Fresh detached instances and fake dependencies; no Play, real profile activity, rollback or sync changes.


## 2026-12-05 — Follow-up 5 installed: daily, group and free delivery

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports and editor hashes matched preflight. ScriptEditorService:UpdateSourceAsync verified by Source and editor SHA-256.

- DailyRewardService LF SHA-256 `0E0A01E70232C3165AF10BAAEDC4D4BEBFA198E137EEE8E29EFD771FC310E48F` → `64DF1FB4BB162C1298C5DEF2BE099E8B1CD2557118E411C87827FCF6D205DCDC`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\DailyRewardService.studio-sec-preinstall-20261205.luau`.
- GroupRewardService LF SHA-256 `EE709A1B7D7298E30739C79304FE58244EDA1FA70BB069382007D0EB7BD1DABA` → `A23B96712442D7F844C56534C7BC84C5B2A19EF451539CF1EF590C17EB08A967`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\GroupRewardService.studio-sec-preinstall-20261205.luau`.
- ShipmentService LF SHA-256 `1ED8A14C8607FFC5F7300AEDA47F9A6EF5DE59356C746C7ACCFA70E7F4721073` → `664E9F960C2F38A90D9E4991FBEDAD375039940ACB4873F2F9871C6FF2A54E84`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\ShipmentService-2.studio-sec-preinstall-20261205.luau`.

Follow-up 5 fixture 133/147 on the installed mix; unchanged pending remotes retain only their expected staged baseline failures. Eight standing suites matched (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89). RemoteGuard counts 13, 18, 26, 13 for Inventory, Cashier, Shipment and Travel. Fresh detached instances and fake dependencies; no Play, real profile activity, rollback or sync changes.


## 2026-12-05 — Follow-up 5 installed: milestones and vouchers

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports and editor hashes matched preflight. ScriptEditorService:UpdateSourceAsync verified by Source and editor SHA-256.

- ProgressionService LF SHA-256 `0E64C8364AD8A81FB4026F5FEA4150B893B649C9F7C4A3F3AAF70E658F4EDFD4` → `FCBD085F972B84ECDBC6ECDE25D92FDF4735E096312BFF76C42F73E4AA62E05E`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\ProgressionService.studio-sec-preinstall-20261205.luau`.
- MonetizationService LF SHA-256 `1F368BB759121FB5185B2B786B38A7B2DF29FD3AAA30661EFC83FE2AD4937580` → `99541EA57FF8FE852EFCC4CFC87476D18A37E864CFB0FF1C3F7ABD9E2680F590`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\MonetizationService.studio-sec-preinstall-20261205.luau`.

Follow-up 5 fixture 135/147 on the installed mix; unchanged pending remotes retain only their expected staged baseline failures. Eight standing suites matched (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89). RemoteGuard counts 13, 18, 26, 13 for Inventory, Cashier, Shipment and Travel. Fresh detached instances and fake dependencies; no Play, real profile activity, rollback or sync changes.


## 2026-12-05 — Follow-up 5 installed: skins and paints

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports and editor hashes matched preflight. ScriptEditorService:UpdateSourceAsync verified by Source and editor SHA-256.

- SkinService LF SHA-256 `7165D968B3A45DE02708BEFB720C34C389FC871ACFBEBB993C2A4A040499572F` → `CF8DA3108B2A37B0E1B75EB7708F3C689A20A069513520E45904106C80235E09`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\SkinService.studio-sec-preinstall-20261205.luau`.
- PaintService LF SHA-256 `6AB617ACC972CB0F51EBACA6F8D92D5DBEA71A7BDA3B17EE6E9752DDF7EB69A8` → `21A8D2541765CEE116F86D9AD2E5082FA9EDA381DF0B3397153A225F86E330A0`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\PaintService.studio-sec-preinstall-20261205.luau`.

Follow-up 5 fixture 138/147 on the installed mix; unchanged pending remotes retain only their expected staged baseline failures. Eight standing suites matched (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89). RemoteGuard counts 13, 18, 26, 13 for Inventory, Cashier, Shipment and Travel. Fresh detached instances and fake dependencies; no Play, real profile activity, rollback or sync changes.


## 2026-12-05 — Follow-up 5 installed: shop upgrades

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports and editor hashes matched preflight. ScriptEditorService:UpdateSourceAsync verified by Source and editor SHA-256.

- UpgradeService LF SHA-256 `74066F9B8CA088D5C954F7E3CE575088FD431F009AF9E5E4A2C24AC095DE34B8` → `9558CF43409090895DC70070D8A240934F5AF381A6974772F9B18D6FD38F014D`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\UpgradeService.studio-sec-preinstall-20261205.luau`.

Follow-up 5 fixture 139/147 on the installed mix; unchanged pending remotes retain only their expected staged baseline failures. Eight standing suites matched (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89). RemoteGuard counts 13, 18, 26, 13 for Inventory, Cashier, Shipment and Travel. Fresh detached instances and fake dependencies; no Play, real profile activity, rollback or sync changes.


## 2026-12-05 — Follow-up 5 installed: passes and products

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh exports and editor hashes matched preflight. ScriptEditorService:UpdateSourceAsync verified by Source and editor SHA-256.

- MonetizationService LF SHA-256 `99541EA57FF8FE852EFCC4CFC87476D18A37E864CFB0FF1C3F7ABD9E2680F590` → `0DD3284BBCCE0C89B93D915C1895485E1680BAFD3FA8F5C9BD48BC7A3E674CDA`. Exclusive backup `C:\Users\dwens\dusty-finds-backups\MonetizationService-2.studio-sec-preinstall-20261205.luau`.

Follow-up 5 fixture 147/147 on the installed mix; unchanged pending remotes retain only their expected staged baseline failures. Eight standing suites matched (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89). RemoteGuard counts 13, 18, 26, 13 for Inventory, Cashier, Shipment and Travel. Fresh detached instances and fake dependencies; no Play, real profile activity, rollback or sync changes.


Final follow-up 5 readback confirmed Edit mode, place 113871213495650, all nine installed service editor/source hashes matching the final staged candidates, and the existing Shared.Remotes and DataService hashes unchanged. Full per-assertion output for all six rounds and the hash/backup manifest are in `dusty-finds-wp1/security-review/followup-5/INSTALL-VERIFICATION-20261205.json` and `INSTALLED-SHA256-20261205.md`. The exact voucher-first and passes-last diffs are archived beside the staged diffs. No rollback; native UI cadence, real Robux prompts and cross-server profile behavior remain unverified.


## 2026-12-06 — Follow-up 6 ownership and RemoteGuard candidates staged

Dwayne authorized staged review with Ace's approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Re-exported Shared.Remotes LF SHA-256 `8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715`. Matched fresh Studio Source and editor hashes against all 13 latest recorded handler baselines, including the later InventoryService baseline documented at line 3807. Final readback showed no Studio drift. Wrote seven review diffs for 25 active remotes in `dusty-finds-wp1/security-review/followup-6`. Added RequestDisposeItems to the group audit and patch. Quick Sell remains guarded and informational. RequestLikeShop and legacy RequestCheckout have no registered service handler, and were left inactive. Shared.Layout remains disabled. Restoration step timing and measurement logging stay intact, and the staged score ceiling is untouched.

Fresh unparented fixtures with fake dependencies: 161/187 baseline, 187/187 candidates. Cashier 25/25, Haggle 13/13, Patience 23/23, CustomerQueue 22/22, Review 16/16, cashier integration 41/41, Restoration 53/53 and Monetization 89/89. Prior RemoteGuard fixtures 13/13 Inventory, 18/18 Cashier, 26/26 Shipment, 13/13 Travel. Follow-up 5 checks 147/147. The fixture exercised production handlers with simulated dependencies; geometry, profile operations and terminal disposal mutation remain fake. All seven diffs pass git apply --check on isolated baseline copies. Source/diff/hash manifests and full assertion output are in followup-6. Existing limits were preserved. Ace review items: same-UID stale Exit correlation requires a session token, visit/shutter policy and pending card replacement, and native Like prompt access and write durability. No Studio edit or backup, install, Play, real transactions, sync, Git staging, commit, push or publication. Native UI, live multi-client access and cross-server behavior remain unverified.


## 2026-12-06 — Follow-up 6 installation authorization

Dwayne authorized all seven staged follow-up 6 systems with Ace's approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Order is settings/tutorial, cosmetics, titles/perks, layouts, display/slots, visitors/doorbell, then restoration. No Play or real transactions.


## 2026-12-06 — Follow-up 6 installed: settings and tutorial

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- SettingsService LF SHA-256 `9D7069D078928C7FCA85EFACFA93E14927D1C1954847E6EBE26027BB73DCBA91` → `949550F63DFA49EFF9AE31A400C0F24C9F2852C001D890AE33DF64627174B19F`. Backup `C:\Users\dwens\dusty-finds-backups\SettingsService.studio-sec-preinstall-20261206.luau`.
- TutorialService LF SHA-256 `CC98772E2F4D866174B173A36FC39C825B64BA7C53C2D8620672100066AC165A` → `100E4C672311042959DEAF6A3D888C6FDE289B33CCC75756F892D2A471BD9684`. Backup `C:\Users\dwens\dusty-finds-backups\TutorialService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 163/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 installed: cosmetics

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- SkinService LF SHA-256 `CF8DA3108B2A37B0E1B75EB7708F3C689A20A069513520E45904106C80235E09` → `F8912423F7A18700D07F38717F31190014BA0F15C1CB4135AC4829CC26F030F1`. Backup `C:\Users\dwens\dusty-finds-backups\SkinService.studio-sec-preinstall-20261206.luau`.
- PaintService LF SHA-256 `21A8D2541765CEE116F86D9AD2E5082FA9EDA381DF0B3397153A225F86E330A0` → `8C0988D2784C13F8FAE1ED1D8A776254EFB035A0FC036FBC0E619B0FE4A23800`. Backup `C:\Users\dwens\dusty-finds-backups\PaintService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 167/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 installed: titles and perks

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- ProgressionService LF SHA-256 `FCBD085F972B84ECDBC6ECDE25D92FDF4735E096312BFF76C42F73E4AA62E05E` → `3FE6B21FFC7951FAD7C156E4802CF27A488FFED25C03ED07FC383C10C24CDF6F`. Backup `C:\Users\dwens\dusty-finds-backups\ProgressionService.studio-sec-preinstall-20261206.luau`.
- MonetizationService LF SHA-256 `0DD3284BBCCE0C89B93D915C1895485E1680BAFD3FA8F5C9BD48BC7A3E674CDA` → `81C7A2184208B0C83C7A2CF745746EB6F735EEAE29058BDE1634F41B9D5FAA3F`. Backup `C:\Users\dwens\dusty-finds-backups\MonetizationService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 171/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 installed: layouts

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- LayoutService LF SHA-256 `AB394A19193F0D18EB9BF80A379F733624F509FBCCE308E99C9B22C15F91BD14` → `8A5871F4597CB34E58CCDEAA5D5166FD520EF4F7C18B1F55745F08EB7216DE90`. Backup `C:\Users\dwens\dusty-finds-backups\LayoutService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 175/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 installed: display and slots

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- DisplayService LF SHA-256 `255856FAB1567F03BDE5229FD5A0B79F61ECB0FB125D116013E6C7D71E37E546` → `14E51DA800E93BB9B89002DDF98561F55BC4920A04694ADD04665514DC452520`. Backup `C:\Users\dwens\dusty-finds-backups\DisplayService.studio-sec-preinstall-20261206.luau`.
- UpgradeService LF SHA-256 `9558CF43409090895DC70070D8A240934F5AF381A6974772F9B18D6FD38F014D` → `471795EEFA654DE77EB28BA20C0E55BFE026AFA0067E5613CCCB4D1F92E6B03E`. Backup `C:\Users\dwens\dusty-finds-backups\UpgradeService.studio-sec-preinstall-20261206.luau`.
- InventoryService LF SHA-256 `EE4EFA1832A9D67DD1315C8485C7BCFF2A2C7240A3105716259855B9F6C6C27A` → `4838FFC9F2AFCCD7FB488B4625606EEF40CB43670C7A207177D1AB36839D5D94`. Backup `C:\Users\dwens\dusty-finds-backups\InventoryService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 180/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 installed: visitors and doorbell

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- ShopSocialService LF SHA-256 `8D4C6601D58EACC90C1B90B08DE35FB8A52EBA801C4D3939B9988898C42F7F91` → `B92A43F2BD783B0E55E2A99859F05EBD7359D0884B7C0A1E05CDC423B90F3E54`. Backup `C:\Users\dwens\dusty-finds-backups\ShopSocialService.studio-sec-preinstall-20261206.luau`.
- DoorbellService LF SHA-256 `093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B` → `2D2B6C84E9F37D82CE3AF49E25CA0EE6D8225CC543F2ED75E7647970FA332E0C`. Backup `C:\Users\dwens\dusty-finds-backups\DoorbellService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 184/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 installed: restoration

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Fresh Studio and editor exports matched the reviewed hashes, exclusive backups verified, and ScriptEditorService:UpdateSourceAsync installed the candidate hashes.

- RestorationService LF SHA-256 `EFEAFA86B64B72302D587B7308FAE8BDB061AB78C4932F1B0313F40128D92AB3` → `B5917A67E07B5175C20B2BB5A94AE01652E34677CD7F9E0234052468DA2B22BF`. Backup `C:\Users\dwens\dusty-finds-backups\RestorationService.studio-sec-preinstall-20261206.luau`.

Follow-up 6 187/187 on the installed mix with only recorded baseline failures for pending systems. Follow-up 5 147/147. All eight standing suites (CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, ReviewCheck 16/16, CashierIntegration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89) and four RemoteGuard fixtures passed. All tests used fresh detached modules and fakes. No Play, real profile activity, sync change or rollback.


## 2026-12-06 — Follow-up 6 final readback

All seven systems are installed in the authorized order. Final Source and editor hashes for all 13 services matched the staged candidates, and the connector still showed place 113871213495650 in Edit mode. Shared.Remotes, DataService and disabled Shared.Layout matched their existing hashes. Receipt processing/storage, the shop sound setter and the restoration score and timing logic were verified unchanged in the corresponding staged sections. The staged score ceiling was not installed. Full per-assertion output and every before/after hash and backup path are in `dusty-finds-wp1/security-review/followup-6/INSTALL-VERIFICATION-20261206.json` and `INSTALLED-SHA256-20261206.md`. No rollback or Play. Native layouts, controller cadence, actual visitor/shutter behavior, multi-client ordering and cross-server persistence remain unverified.


## 2026-12-06 — Follow-up 7 stopped at movement input hash preflight

Dwayne authorized staged-only follow-up 7 with Ace's approval. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. All 24 follow-up handler and helper source/editor hashes matched. The last recorded Shared.Config.Monetization LF SHA-256 `1171F6BD5F571471AB685A60E4EC4ACDBE484F2C4FE73B8DA729E51356313C4C` differs from the current Source and editor `B65AB82F73554FEAF36B5DAEF95CB400C50C401EC65D713EC0E5D03617854754`. The exact original export was hash verified before diffing. Unified diff saved as `dusty-finds-wp1/security-review/followup-7/MonetizationConfig.preflight.diff`. It adds skates/board/hoverboard at 35/38/41, changes Doorbell from Sound to Bell and adds pass icons. Stopped the batch on that mismatch. SprintController also differs from the Ace checkout reference, but no prior Studio hash was found to classify it as recorded drift.

Before the blocker, the draft coverage check classified all 46 current inbound declarations and detected three deliberate metadata errors, and the draft counters fixture was 7/15 baseline and 15/15 candidate on fresh detached modules. These drafts were not staged, standing regression reruns were not done, and the movement recommendation was not finalized. No Studio edit, backup, install, Play, real transaction, sync or Git change.


## 2026-12-06 — Follow-up 7 movement input baseline approved

Dwayne approved current Studio Shared.Config.Monetization LF SHA-256 `B65AB82F73554FEAF36B5DAEF95CB400C50C401EC65D713EC0E5D03617854754`. The verified preflight diff adds skates/board/hoverboard at 35/38/41 studs per second, changes Doorbell from Sound to Bell, and adds icons. Config drift is recorded and may proceed under Dwayne's stated rule; unapproved changes to relevant prices, reward amounts, odds or pass IDs still stop the batch.


## 2026-12-06 — Follow-up 7 stopped at CashierController preflight

Confirmed place 113871213495650 in Edit mode. The 24 required handler/helper hashes and approved Config.Monetization hash matched. CashierController is a movement-policy input and a script, so the config/data continuation rule does not apply. Its last recorded LF SHA-256 `49E86F2995525C74FAA30A3A7085223BEED40ED20B697AB9E4664676661159D2` differs from current Studio Source and editor `C5F92119EB70142BD79794C0D1A706F5277294DC7BB5BFF13C82EAD0BD75DB4D`. Verified unified diff against the exact recorded hash saved to `dusty-finds-wp1/security-review/followup-7/CashierController.preflight.diff`. Changes add Kitsune cashier visuals only, with no movement freeze, jump, remotes or checkout logic changed. Stopped before staging under the script mismatch rule.

Detached work captured before staging: 49/49 coverage (46 inbound plus 3 ride keys), deliberate missing/orphan/blank exemption and new ride key cases refused, counters 7/15 baseline to 15/15 candidate, each ride 8/8 against live source in a detached fixture. The eight standing suites, all four RemoteGuard fixtures, and follow-ups 5 (147/147) and 6 (187/187) passed with fresh unparented clones. All three ride keys have server caller-entitlement checks on equip; their Roblox pass IDs are still 0, so purchase prompting refuses them. No changes staged except preflight evidence. No Studio edit, install, Play, real transactions, sync or Git change.


## 2026-12-06 — Follow-up 7 CashierController baseline approved

Dwayne approved CashierController LF SHA-256 `C5F92119EB70142BD79794C0D1A706F5277294DC7BB5BFF13C82EAD0BD75DB4D`. The verified preflight diff changes Kitsune cashier visuals only; movement freeze, jump, checkout and remotes are unchanged. For follow-up 7, Dwayne authorized recording and proceeding past read-only reference drift unless it changes movement, freeze, speed, teleport, a remote, prices, rewards, odds or relevant pass IDs, or removes WP1–WP4 code. Patch-target hash mismatches still stop the batch.


## 2026-12-06 — Follow-up 7 completed as staged review only

Studio Edit, place 113871213495650. All 24 patch-target/handler/helper baselines and 32 rechecked reference/test hashes matched the prior observations after Dwayne approved CashierController. The SprintController hash `918B19A508DE4523DD077D7D5E9A9C82C0676BA7BE630571F044C065D863344A` matches the earlier observed Studio source. No prior approved Studio hash existed; the archived comparison `security-review/followup-7/audit/SprintController.ace-reference.diff` against Ace's checkout `172DC3EF436A6CC90548A3DCCE8C50B2187A6FE174CE01516987E24041267D33` shows existing ride/Sprint arbitration, not a new Studio change during this review. The approved CashierController and Monetization config unified diffs remain in the review folder. AdminFly was inspected as Studio-resident audit evidence only.

Staged locally for Ace: SecurityCoverageCheck, its minimal command-bar-only DevTools registration, RemoteGuard bounded refusal counters, and two MonetizationService telemetry labels that keep the existing shared rate bucket. Coverage 49/49 (46 inbound and 3 ride keys); deliberate inventory/key mismatch cases fail as intended. Counters 7/15 baseline → 15/15 candidate. Eight standing suites, all four prior RemoteGuard fixtures, follow-up 5 (147/147) and follow-up 6 (187/187) passed on fresh detached clones after approval. Each ride uses the caller's own server entitlement and all three Marketplace pass IDs remain 0. Movement proposal records 35/38/41 ride speeds, vehicles, plot/district relocations, cashier freeze and restore, provisional telemetry envelopes and no automatic penalties. Hashes, sources, diffs and assertions saved in `dusty-finds-wp1/security-review/followup-7` and diff applicability verified on isolated files. Final readback confirmed SecurityCoverageCheck is absent in Studio and the existing guard, DevTools, and MonetizationService are untouched. No Play, transactions, production edits/backup/install, sync, Git staging/commit/push or publication. Native cadence, authority transitions, geography and live network behavior remain unverified.


## 2026-12-06 — Follow-up 7 SecurityCoverageCheck installed inert

Dwayne authorized the new coverage module and RemoteGuard counters with Ace's approval. Place Dusty Finds: Restore & Sell (113871213495650), Edit. Confirmed the name was free, created only the unregistered ModuleScript `ServerScriptService.Server.Tests.SecurityCoverageCheck`, and verified path, name, parent, Source and editor. LF SHA-256 absent → `90279032E04FF9F67C1550BDB7F5E90DE4A264A765A02CC5BA9DDC2D9EC49BC5`. No backup applies to a new module. Fresh clone command-bar-equivalent check 49/49 and deliberate metadata negative fixtures as expected. Counter fixture retained its expected 7/15 baseline before installing telemetry. Eight standing suites, all four RemoteGuard fixtures and follow-ups 5 (147/147) and 6 (187/187) passed on fresh detached clones with fakes. DevTools registration and optional MonetizationService prompt labels remain staged. No Play, profile changes or sync.


## 2026-12-06 — Follow-up 7 RemoteGuard counters installed

Dusty Finds: Restore & Sell (113871213495650) remained in Edit mode. Fresh Source and editor LF-normalized SHA-256 `F71ACD3B607B2936D447944D363F012C0068496F6DD7A87F0F1A560CCE97E312` → `F73FF662A6FB0E25B37F94C56DF9A118E30C214C4B18C182C798D7EE1AD6C84A` via ScriptEditorService:UpdateSourceAsync. Exclusive verified backup `C:\Users\dwens\dusty-finds-backups\RemoteGuard.studio-sec-preinstall-20261206.luau`. Fresh detached coverage 49/49, counters 15/15, eight standing suites (25, 13, 23, 22, 16, 41, 53, 89), four RemoteGuard fixtures (13, 18, 26, 13), follow-ups 5 147/147 and 6 187/187. Full assertions after both installs are in `dusty-finds-wp1/security-review/followup-7/INSTALL-VERIFICATION-20261206.json`; no rollback. No cached production requires, Play or real transactions. Shared.Remotes, DataService, RestorationService, DevTools and MonetizationService still matched their existing hashes. DevTools registration and optional purchase prompt counter labels stay staged. Purchase prompts therefore use their current shared PurchasePrompt counter. Movement policy remains a written proposal. Native session cleanup, live diagnostic volumes and multi-client behavior remain unverified.


## 2026-12-06 | Security status documentation updated

Confirmed the Dusty Finds Obsidian vault is `C:\Users\dwens\dusty-finds\docs`. Updated `docs/STATUS.md` only. No separate status/dashboard note was found; the existing historical catch-up and handoff notes were left intact. Verified records against this Session Log and the security review folders, then compared 24 installed security script hashes with locally available `origin/main` at `b516f69` without fetching. Documented installed versus staged work, Ace decisions, live verification gaps, zero ride pass IDs, and the manual account/Roblox settings checklist. Last known Studio hashes are documentary evidence. Verified byte-for-byte backup `C:\Users\dwens\dusty-finds-backups\STATUS.security-preedit-20261206.md`. Full unified diff `C:\Users\dwens\AppData\Local\Temp\dusty-finds-STATUS-security-20261206.diff`. No .obsidian setting, Studio or script edits, Play, Git operation that changed state, commit, push or publish.


## 2026-12-06 | Follow-up 8 cleanup staged for Ace

Confirmed Dusty Finds: Restore & Sell (113871213495650), Edit. Scanned 157 source containers across the five client-readable roots, found two standalone tests in Shared.Tests, and staged ConfigCheck and FormulasCheck moves to Server.Tests with only dependency/path changes. Production DevTools ConfigCheck registration and testing guide path patches are staged; both moves need Ace. Two passive duplicate server test kits use the old registration, have identical observed source hashes without an earlier recorded digest, and have a separate mirror proposal for Ace. ConfigCheck 745/745 and FormulasCheck 123/123 produced identical before/after assertion traces in detached trees. Final readback confirmed both source modules stayed replicated, both proposed targets are absent, and DevTools still matches its baseline.

Ran .gitignore trial in a separate archive checkout copy of b516f69dac199b7c49110b63220e9b516636e908: 0 newly ignored among 490 tracked paths; environment/keys/config/editor/review probes matched expectations and sanitized env templates remained available. Final one-command Edit runner passed 18 suites and failed 0 using fresh unparented ModuleScripts, fake service dependencies and no production remote or DataStore calls. Corrected two early detached-bridge loader errors in the runner without changing existing tests. Verified all five proposed diffs with git apply --check in an isolated copy. Sources, diffs, hashes and output are in `dusty-finds-wp1/security-review/followup-8`. No Studio modifications, backups, Play, profile/transaction activity, sync changes, Git staging, commits, pushes or publication.


## 2026-12-06 | Follow-up 9 stopped at Studio place preflight

Dwayne authorized staged-only security decision packages for Ace. The Studio connector returned one session in mode `Unavailable`, with no place name or ID and state `Place is not open`. Could not confirm Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Stopped before source preflight, tests, or staging any package. No Studio, sync, Git, Play, profile or transaction changes.

## 2026-12-06 | Follow-up 9 decision packages reviewed in Edit mode

Dwayne authorized staged-only decision packages for Ace. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Recorded LF-normalized before/candidate hashes, unified diffs, fixture sources, outputs and decision notes in dusty-finds-wp1/security-review/followup-9. The baseline and corrected candidate runners passed 18/18 suites for each of the two theme options and for the dead Checkout/Like remote pair. The focused theme fixture reproduced partial ownership and partial client deltas after a failed paint write; both variants passed 5/5. The dead-remote fixture failed two removal assertions before the change and passed 3/3 with the paired candidate. The current Studio script search found no active caller or listener for either name.

Daily, group and free-delivery paths each reproduced an acknowledged claim with a refused marker and a remaining grant in detached fake data. Saved the failing fixture and two design options; no reward candidate was staged. Stopped restoration-token preflight on a newer RestorationController and movement preflight on newer PlotService and AdminService. Saved all three mismatch diffs. An unchanged UID-only Exit cannot distinguish a late request for the same item after resume from a current Exit. No Studio source, mappings, Play, profiles, transactions, Git state or Obsidian settings changed. Persistence, purchases, native prompts, movement telemetry and multi-client behavior remain unverified.

## 2026-12-06 | Follow-up 9 stopped at AdminService preflight

Reviewed all three saved preflight diffs under dusty-finds-wp1/security-review/followup-9 before accepting any hash. RestorationController now retries waiting for Workspace.Plots so bench restoration prompts can attach after streaming in. The diff leaves restoration requests, exit, resume, session tracking and item state logic intact. PlotService adds and removes the owner's model-streaming persistence when assigning and releasing a plot. It does not alter character movement or position. AdminService adds the /sbox grant command and lists it in the Items command category. The diff does not change the existing permission check or command transport. None of the three diffs removes WP1 to WP4 code or an installed security patch.

Stopped under condition (c) from Dwayne's conditional approval. No new baseline accepted, no package or decision-sheet edits, and no tests rerun. This entry is the only file change. Full AdminService diff: security-review/followup-9/05-movement/AdminService.preflight.diff.

## 2026-12-06 | Follow-up 9 repeat preflight

Re-read the three saved preflight diffs under the repeated conditional approval. RestorationController retries discovery of streamed plots before attaching bench prompts. PlotService manages per-owner plot streaming persistence on assignment and release. AdminService still adds the /sbox command and its Items listing, so condition (c) still applies. No permission or command transport edits or removal of WP1–WP4 or installed security changes appear in the three diffs. Stopped before accepting baselines, staging patches, editing the decision sheet or running tests. Only this Session Log entry was appended.

## 2026-12-06 | Follow-up 9 staged completion and admin review

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode and checked that Studio Source and script editor text matched. Dwayne approved these LF-normalized baselines after reviewing the streaming changes and the new admin command:

- RestorationController F3B3397DB9BAF76E276EBC33AE7FE3AD0471B484986D095B1521630D03E02272
- PlotService 6EEFE33AD33D2D4FD2150613CEAE245D0B1965B95450A82EC2969D5CD50C7E70
- AdminService 6F8D2EBA5843E828C64AC1613E24167E90AD2A45A08D72028193B4830A6D8874

Read-only /sbox review: server-resolved speaker and the shared server userId allowlist (three configured IDs), existing loaded-player selector, and no separate client route found by source scan. Live allowlisted admins can use /sbox. DevTools giveBox is Studio-only. Shared command logs are Studio-only. Explicit tier is restricted to Relic, Mythic or Secret; omitted tier chooses one of those three. The command ignored extra arguments and reported success on some failed writes. Saved Ace-only review patch for strict arity and all-or-nothing writes, dependent on the staged reward transaction. No installed AdminService change.

Staged Follow-up 9 reward transaction, restoration Exit options, advisory movement counters and authorized destination hooks, and an updated five-package decision sheet. Initial and expanded reward fixtures confirmed marker/award divergence; expanded baseline 8/15 and candidate 15/15 with in-memory rejoin, actual EconomyService and fake charm effects. Restoration handler baseline 3/4 and option B 5/5. Movement observer 11/11. Re-ran all 18 detached suites against the installed baseline and against the option B restoration server candidate with token-aware fixture inputs; both passed 18/18. Verified 21 candidate source variants by compilation without running their top-level code. Detached fixture variants used fresh unparented ModuleScripts. Native UI, actual saves/rejoins and full composed reward/movement runtime are unverified. Artifacts and hashes are in dusty-finds-wp1/security-review/followup-9.

No Studio or sync edits, Play, real grants, purchases, profile activity, Git state changes, publishing or Obsidian changes.

## 2026-12-06 | Follow-up 9 installed Package 1 rewards

Dwayne authorized installation under Ace's written decisions. Ace approved reward durability, theme Option A on top of it, removal of the two inactive remotes, silent live movement counters and Studio-only /sbox with strict arguments and atomic grants. Restoration Exit Option B waits for Sean. Receipts, score ceiling, committing and publishing remain held. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Before installation staged the /sbox gate and captured detached baseline 3/6 and candidate 6/6. The fresh place and repo scan found inactive declarations, documentation, fixture exemptions and an old comment, with no active caller, listener, matching attribute or StringValue.

Installed reward scripts from verified backups using ScriptEditorService. Installed/editor hashes agree. Fresh detached reward fixture 15/15 and security runner 18/18. The legacy guard suite uses a fake transaction adapter, the focused reward fixture uses the real installed DataService transaction with in-memory save snapshots. No Play or live transactions.

- DailyRewardService: 64DF1FB4BB162C1298C5DEF2BE099E8B1CD2557118E411C87827FCF6D205DCDC -> A47E116B3C9E587C5A32935F4BE8C902C75D1421390DA4305E36D38EB57C3CF7
- ShipmentService: 664E9F960C2F38A90D9E4991FBEDAD375039940ACB4873F2F9871C6FF2A54E84 -> 453F4DCB7546B7758262EF213E3D5D04507F2AD76C66C098C63A8A5C43C8539A
- GroupRewardService: A23B96712442D7F844C56534C7BC84C5B2A19EF451539CF1EF590C17EB08A967 -> 4680577A45430ADE03CC02D1B69C9CDA5A659EA1F33F09D10112F89374F1347B
- DataService: 90F2CFEB6ABF166622A3488A965BF105163083E8C5F2EB5F6458DFD16E635294 -> 821495B356559F9EF05598E88FC195191140FFC9107CB49EFD707BC98F7F8B00
- EventService: E1D6E79AEA8DD41AEE1D0162AF9B5F72CB46200F37CCF99431C74003C2ACA104 -> BF73B0188E7853FDE65A812AC615217609D79517C4AEB8423469E0F28C067AE3
- EconomyService: 42FBD2779D2D1CA4FAA622E6C205BF3D17B0118FF26AC206B092F9D76389EDF5 -> A4D911E732C329CB8A19E24F8C74730BF75B3B409D7199D7E626449BA1D66F4A

## 2026-12-06 | Follow-up 9 installed Package 2 theme purchases Option A

Installed the approved theme hunk on top of verified Package 1 DataService and replaced the paired PaintService source. New backups verified before update. Installed and editor hashes matched. Focused theme checks 5/5 and detached security runner 18/18. The follow-up-5 fixture binds the actual theme commit function to a fake profile. No Play, live purchases, Git or sync changes.

- PaintService: 8C0988D2784C13F8FAE1ED1D8A776254EFB035A0FC036FBC0E619B0FE4A23800 -> 9AC509242E726492E28CA92D83471AABB0799D779C65EECB6BACF6B27C1EC63A
- DataService: 821495B356559F9EF05598E88FC195191140FFC9107CB49EFD707BC98F7F8B00 -> 8EB92F4B92D187D2C9577E3AEFACF5EEBDE9CCA2D112B111F55606E19978DEE1

## 2026-12-06 | Follow-up 9 installed Package 4 inactive remote removal

Repeated the whole-place script/editor, Instance name and attribute scan and checked repo source, docs and captured historical snapshots. No caller or listener found. Installed the three script edits with verified backups, removed the two contract rows and added a STATUS note after backing up both docs. Editor and Source matched. Focused coverage checks 3/3 with 44 inbound declarations; security runner 18/18. No Play or changes to native prompt scripts.

- SecurityCoverageCheck: 90279032E04FF9F67C1550BDB7F5E90DE4A264A765A02CC5BA9DDC2D9EC49BC5 -> 1DF04644672D42A3F912674C03E4F9087AE6456798BC508AF8412DDC877CA0F2
- Remotes: 8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715 -> A84BDE1A19FC49E2461BACD21B1407892374BF8CE8AA298217D5BD49B622070C
- ShopSocialService: B92A43F2BD783B0E55E2A99859F05EBD7359D0884B7C0A1E05CDC423B90F3E54 -> D7B16F29CF5F205D0511553FA8BE4A5229F8699B7B3FCEB563F52F67577ED74B
- 03_Architecture.md: 51A1FE306EDC52F245CD14FDFEB51EADFD19E4AFE169C43C58677761332C03F5 -> 866E07F3A108529B9262163AA0299A30909935532119831DD92066A8CFD75174
- STATUS.md: 4B3C75AF8AE1B3185BE6ED6207ECBDB6433B69CFDF8BBD211AD22851B5D34C68 -> A7396F8EBC775B9A2DD202DB99C81663DF0C4CC79B2001180C4DF0C5025FA39F

## 2026-12-06 | Follow-up 9 installed Package 5 movement observer

Installed new server-only MovementTelemetry plus eight preflighted scripts with verified backups. The Main startup hook was applied last. The ShopSocialService hook preserves its Package 4 comment removal. Source and editor text match. No backup was needed for the new ModuleScript path. Focused observer fixture 11/11; detached security runner 18/18. No live printing, positions, enforcement, or Play. Server Heartbeat and native movement remain unverified.

- DoorbellService: 2D2B6C84E9F37D82CE3AF49E25CA0EE6D8225CC543F2ED75E7647970FA332E0C -> 6DFCD5978AAC437A9415DC0932B825911E9418E970EA833B06105E39EAA2FD72
- HoursService: 0E6335B35C59E4C12D178F646F62BEB37B51C81E7BE4EFDFEE49B694CF4E23E4 -> 4BB92F695D3E9557CB14DA725B835ECCCC421CA1D68972FD7637F5D05A1CD10A
- TricycleService: C15B34DC4B87C0B14103119BACE3EA3C411A728859C2B7645B91D0664590F198 -> 6831C4E113A108B8EDC84BBD8C6070975D4945DD5EDEF81A0060527EECB14A3C
- Main: E92A63C1C3338BC9AA4DBFCE027CC100E7C8495D48BB49BA0F609CDA68EEEC89 -> 238EDF13A7AFBA7EEA8E045BC2F8436C900B62B342F1893B99AF701D9F7CD439
- JeepneyService: AFD059E99B4DE908D02B47F71DB341AFB7729FF77CEB92688095DC5EA0D2D258 -> E5B8DDD2D085CF18D74AF1A4B735F46CE794564020023C8E203E3A0284B13CD1
- MovementTelemetry: new path -> 6435FEE7593A225FF1D49723B610A66BC2767126C8061C09EDF922EA4179203F
- TravelService: A6E165485ECBEFEFBB0AA4635E39389C64BB22A04C0B31D2813FA779CF86EE0F -> CF4C00A88D000AEEDF0B8BF5F80EB44A6D1512B9DC3BF0E19348CD7367304A12
- ShopSocialService: D7B16F29CF5F205D0511553FA8BE4A5229F8699B7B3FCEB563F52F67577ED74B -> 774B84C15BAAAB5F3EDDC7001B7A24A1568C35C1BE55AAB0490A9B4A648B9C84
- PlotService: 6EEFE33AD33D2D4FD2150613CEAE245D0B1965B95450A82EC2969D5CD50C7E70 -> B29CB7D24BF23CB511AD0E2F611F7120CEE893F4DCA4FF580EC57487EEC5A5CA

## 2026-12-06 | Follow-up 9 installed Package 6 Studio-only /sbox

Installed AdminService after re-export and verified backup. The shared server admin gate and other commands are unchanged. The command now privately refuses in live servers, rejects trailing arguments in Studio, and commits the whole fake-tested box through Package 1. Prepatch fixture 3/6; staged and installed fixture 6/6. Detached security runner 18/18 with full assertion details captured. Final readback matched 22 installed/held source and editor hash pairs, including all three restoration Exit sources left on their approved baselines. Edit mode throughout; no Play, live grants, purchases, publishing or Git/sync changes. Receipts and the score ceiling remain held.

- AdminService: 6F8D2EBA5843E828C64AC1613E24167E90AD2A45A08D72028193B4830A6D8874 -> 7DE34B2DE366546A49D8093935D4CAFB466DF2D21F3358B8D89A09CC5A5279FD

## 2026-12-06 | Restoration Exit Option B stopped at caller preflight

Dwayne relayed Ace's decision to use Option B and hold it until Sean approved. Dwayne relayed that Sean has now said OK, lifting that approval hold. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. The earlier Follow-up 9 installation was finished and reported, and this check matched all 19 installed Source/editor hash pairs.

The required caller scan found a second client sender: RestorationUIController:505 in Studio and src/Client/Controllers/RestorationUIController.luau:300 on disk send a UID-only Exit when the primary controller Exit function is unavailable. Studio also has the expected production RestorationService listener at line 343 and two historical DevToolsCheckKit RestorationService copies declaring a listener at line 310. Shared.Remotes declares the name and the coverage check records it. The repository also retains documentation and historical evidence copies. Stopped under Dwayne's explicit caller rule before rebuilding, writing tests, making backups or installing. Existing production still accepts the UID-only shape; the staged Option B would reject it at the guard before touching the session.

RestorationService SHA-256 B5917A67E07B5175C20B2BB5A94AE01652E34677CD7F9E0234052468DA2B22BF before and after. RestorationController SHA-256 F3B3397DB9BAF76E276EBC33AE7FE3AD0471B484986D095B1521630D03E02272 before and after. Source and editor hashes match. RestorationUIController SHA-256 BA66F6DB1A6B2807F4A46F625293398979EC77F70A28D166C6A232BD5BF5F5DA. No Play, source or mapping edits, worktree changes, Git actions or publish.

## 2026-12-06 | Restoration Exit Option B installed as a three-script set

Dwayne relayed Ace's decision to use Option B and wait for Sean, confirmed Sean said OK, and explicitly authorized including RestorationUIController. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. Previous Follow-up 9 installs had been completed and reported. RestorationUIController already stored the fifth RestoreSession argument, sessionId. Sender scan found only RestorationController and the known UI fallback in production, with no matching attributes or StringValues. The two archived DevToolsCheckKit listeners were untouched.

Preflight matched all three LF-normalized Source/editor baselines. Saved verified no-overwrite backups at C:\Users\dwens\dusty-finds-backups\RestorationService.studio-sec-preinstall-20261206-1.luau, C:\Users\dwens\dusty-finds-backups\RestorationController.studio-sec-preinstall-20261206.luau, and C:\Users\dwens\dusty-finds-backups\RestorationUIController.studio-sec-preinstall-20261206.luau. The focused test ran before edits: baseline 9/18 and candidate 18/18. Preinstall candidate security runner 18/18. Installed RestorationService, RestorationController and RestorationUIController in that order with ScriptEditorService. Installed focused fixture 18/18 and full detached runner 18/18, including RestorationCheck 53/53, all eight standing suites and Follow-ups 5 through 7. Each require used a fresh unparented module or a module under a fresh unparented fixture tree. No rollback was needed.

The same RequestExitRestore RemoteEvent now requires the existing server-issued session ID alongside the item UID on the wire. Missing, invalid or stale IDs leave the active session, saved progress and bench lock intact. The HUD fallback sends nothing without a confirmed ID. Preserved the plot streaming retry, step timing and presentation code. No Play, profiles, sales, grants, purchases, Git actions, sync mapping changes or publication. Live restoration, native fallback behavior and paired publishing remain unverified.

- RestorationService: B5917A67E07B5175C20B2BB5A94AE01652E34677CD7F9E0234052468DA2B22BF -> 57A87C9D8BDE2A0FE8D362495A1A8D588D7BD6014210B2098950E1F2C5AAF632
- RestorationController: F3B3397DB9BAF76E276EBC33AE7FE3AD0471B484986D095B1521630D03E02272 -> 26EF8C919C32F70E1A049967F2DBDC7C0D34C1B4A5D3B355AEECA44AB4B9DD8B
- RestorationUIController: BA66F6DB1A6B2807F4A46F625293398979EC77F70A28D166C6A232BD5BF5F5DA -> C3CB13424A0468327A7D74147E716C6B7466FDAE6DF6B86B0F88148B0E1B4084

## 2026-12-06 | Restoration Exit Option B verified on repeat request

The repeat request supplied preinstall hashes for the already completed three-script installation. Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode, matched all three recorded installed Source and editor hashes, and rescanned Studio for Exit senders. Only RestorationController and RestorationUIController send RequestExitRestore, each with the server-issued ID. No matching attributes or StringValues. No reinstall, backups, regression rerun, Play, mapping change, repo actions or publication. Prior detached evidence is preserved in C:\Users\dwens\dusty-finds-backups\RestorationExitOptionB-20261206-installed.json.

## 2026-12-06 | Prepared isolated Ace security documentation branch

Dwayne relayed Ace's instruction to fetch origin/Ace_LatestUpdates and use a separate branch for any future push. Ran git fetch origin only. The fetched branch is commit 06ae781592fc13dc60231156c14c34b573c78c71, 2026-12-06 18:23:58 +08:00, "Added Fixing of lag for all devices". Created C:\Users\dwens\dusty-finds-ace-branch from that exact commit on new local branch dwayne/security-20261206 with no upstream. Confirmed its initial tree was clean. Existing worktree branches, stash, files and .obsidian were untouched apart from this requested Session Log append.

Prepared 78 files in the new checkout, all unstaged. Three are tracked edits to .gitignore, docs/STATUS.md and docs/03_Architecture.md (82 insertions and 2 deletions). The other 75 are review documents, hash manifests, and the explicitly requested historical Edit command-bar runner and its README. Review copies are under docs/security-review so the root scratch ignore rule stays intact. Omitted production and fixture sources, code-bearing patches other than applying the requested .gitignore rules, raw output/exports, backups, binaries, Session Log and files over 1 MB. Scanned the exact set for keys, tokens, webhook URLs, passwords, cookies and private account IDs with no secret matches or printed values. Masked workstation usernames in the install hash report. Zero prepared or newly ignored tracked paths; git diff --check passed and the index is empty. Exact file sizes and SHA-256 are in the local temp prepared manifest and file-list report. No pull, merge, rebase, reset, clean, checkout in an existing worktree, Studio action, Play, sync change, commit or push. Await the exact text "commit and push" for the exact prepared files on the isolated branch only.

## 2026-12-06 | Published the approved security documentation branch

Dwayne replied exactly "commit and push". Verified the revised 76-file manifest byte-for-byte, with the command-bar runner and its README absent. Committed only that set in the isolated dusty-finds-ace-branch worktree. Commit dd97d32a7f19183e3410103f7df43b61570401a0, "docs(security): record Studio hardening and add review artifacts". Preserved 13 whitespace notices in the approved review documents rather than changing their content after approval. Pushed only the new origin/dwayne/security-20261206 branch and independently confirmed the remote SHA. The isolated worktree is clean. No pull request, merge, force push, Studio edit, or sync change.
