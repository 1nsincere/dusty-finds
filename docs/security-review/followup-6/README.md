# Follow-up 6 — seven staged security patches for Ace

Staged from the current Studio source. Place 113871213495650 was in Edit mode. The report contains full baseline/candidate hashes, reviewed diffs, the tested fixture, recorded cases and every assertion. No production source was edited or installed.

- Restoration and slots continue to resolve the player's actual inventory and plot server-side. The restoration service still gates steps by its server clock and still uses its existing scoring logic. The new score range check only validates the already defined 0–100 input; the proposed time-derived score ceiling remains separate.
- Layout Save additionally rejects unknown fields at ingress and still acknowledges an invalid placement without storing part of it. Layout is disabled in the current Shared.Layout:13; the detached fixture explicitly exercised it enabled. The candidate doesn't enable Studio or live layout.
- Cosmetic/perk changes preserve ownership, configured presets, title filtering and reset values. Doorbell expiry, per-target cooldown and guest grant checks are unchanged.
- Inventory disposal moves its already installed dense-list parsing into the admission path and adds exact arity. The payout/receipt code remains unchanged.

## Evidence and remaining limits

Follow-up 6 detached checks **161/187 on the baseline and 187/187 on the candidates**. Baseline contract failures concern ignored surplus arguments and an ignored nested layout key. Fresh unparented ModuleScripts are constructed per route and variant, with fresh Validate/RemoteGuard modules, keeping cached requires out of the check. The fixture invokes the production callback registrations and real restoration progression, display ownership and layout Save/Validate. Profiles, inventory writes, geometry, UI, Roblox filtering, and marketplace APIs are synthetic. It seeds answer/kick state and stubs collision geometry, transform/render output and the terminal disposal mutation. No payment, sale, saved profile, or real remote is used. Lua fixture cases include another player's or missing UID, repeated start/exit, server-timed admission, refused writes and valid retries. See TEST-RESULTS.json for complete individual output. All eight standing checks, prior RemoteGuard fixtures and the follow-up 5 checks pass. RestorationCheck and MonetizationCheck used their proposed replacements; prior Inventory guard and overlapping follow-up 5 fixtures also used the proposed services.

## Policy decisions for Ace

1. **Medium · Exit correlation.** The approved wire takes only uid. A stale Exit for the same UID cannot be distinguished from an Exit for a newly resumed session. Changing that requires a token on the wire and matching client changes. No evidence in this fixture of duplicate grants or item loss from repeat Start/Exit.
2. **Medium · Visitor policy.** Visit intentionally doubles as Return Home and routes to the configured Spawn. Ring's directory action intentionally works remotely, whereas the native bell checks distance. Review actual spawn/shutters and whether a per-owner pending-card policy should protect an outstanding request from being replaced by another visitor. This batch leaves those gameplay decisions for team review.
3. **Medium · Native interactions.** RequestLikeShop is an inactive declaration. Actual likes use the dedicated prompt with its own rate and owner/daily checks; consider a dedicated server distance/access gate and an atomic multi-profile write as a separate change. Do not activate the dormant RemoteEvent.
4. **Low · Layout enablement.** Validate layout moves and slot entitlement at both disabled and enabled states in the isolated test place before enabling it anywhere. Confirm every authored cosmetic ID is within the 96-byte boundary before introducing longer ID conventions. Account for negative synthetic Studio UserIds when selecting a legitimate multi-player test.

## Install, rollback and native checks

For an approved install, verify the place and mode and compare each new editor/source export with SHA256.txt. Verify RemoteGuard and Shared.Remotes dependencies, inspect any mismatch diff and stop on unexpected edits. Export exclusive backups, apply one system at a time with ScriptEditorService:UpdateSourceAsync, verify editor/source hashes and rerun detached checks. If a genuine failure occurs, restore only the task's edits from the corresponding backups after confirming no concurrent changes. Keep a paired system together.

When Play is separately approved, check restoration bench 1/2, Exit and resume, saved step gating, inventory display/exhibit and pickup, own versus visitor slots, disposal confirmation, saved layouts in an enabled test place, skin/paint/theme and wishlist, perks/title/sound/ride reset, setting and tutorial changes, Return Home/Visit, native likes, two owners and a visitor answering or kicking at closed shutters. Use approved non-live fixtures for any state-changing path; native UI cadence, real cross-client behavior and cross-server persistence are unverified.

To rerun the focused fixture, supply the service name, selected Source, Validate Source, RemoteGuard Source and its rows from TEST-CASES.json to the function returned by tests/OwnershipRemoteGuardCheck.luau, on a new unparented runner ModuleScript. The rows contain remote name and normal synthetic arguments.
