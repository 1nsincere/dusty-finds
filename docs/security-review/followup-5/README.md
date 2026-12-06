# Follow-up 5 — purchase and reward RemoteGuard candidates

Staged only for Ace, with Dwayne's authorization. Studio place Dusty Finds: Restore & Sell (113871213495650) was in Edit mode. Each baseline came from live Studio Source and matched the editor and last recorded hash. ProgressionService used the later explicitly approved achievement-title baseline. The starting design was in dusty-finds-ace-latest/security-review/20261205-install-review/followup-3/DESIGN.md. Current Shared.Remotes contains 46 inbound declarations, including GetInitialState; no other inbound purchase or reward route was found beyond the requested list and already-guarded RequestBuyCrate. Lost Box and Shooting Stars interactions are outside this remote batch.

## Change and risk

Each patch adds RemoteGuard admission at the existing handler. Arity, type, range and config checks precede the existing body. String IDs must be in config and within 96 bytes. Malformed payloads and throttles take the existing silent refusal shape with the helper's throttled, Studio-only diagnostic, including malformed guesses that formerly could show a generic validation toast. Valid requests still use the existing server checks and UI messages. No receipts, save ordering, profile templates, config, marketplace prices or reward values changed. RequestSetShopSound and shopSounds remain untouched.

The two request types that open a Roblox purchase dialog share a one-per-second budget per player. A rapid click across the two buttons is suppressed. This is a request throttle, not a promise about everything the Roblox modal can do if someone retries over several seconds. A longer quiet period or a modal lifecycle lock requires Ace's UX choice and native checks. Other limits preserve the installed rates; real input cadence was not measured.

## Duplicate behavior

- Daily and free delivery use an existing in-memory day/timer guard. Their current grant path is synchronous through ShipmentService/InventoryService/DataService. Voucher redemption reads the skin and balance and writes both synchronously. These paths were left unchanged.
- Group claims already guard the yielding membership lookup per player and recheck the profile and flag after it returns. The remaining grants are synchronous. The fixture suspended that lookup and sent a second simulated request in a later rate window.
- Milestones mark before granting and undo on refusal. Guess the Price reserves one entry per user for the active guess round before returning.
- Rebuying an owned cosmetic is refused. An upgrade with another available level is deliberately a different valid purchase; this patch does not deduplicate successive legitimate upgrades.

## Decisions for Ace

1. **High · Reward durability.** Daily, group and free delivery put the grant before the final marker and ignore some write return values (DailyRewardService:51–75, GroupRewardService:76–84, ShipmentService:395–399). The normal in-server path does not yield in the inspected chain, but request guards cannot make a failed write or session interruption atomic. Review a shared grant-and-marker transaction separately.
2. **Medium · Partial theme purchase.** PaintService:262–272 can refund the full payment after a failed later ownership write while earlier ownership writes remain. Decide whether to use one owned-paints write and explicit rollback. This batch did not touch the purchase transaction.
3. **Medium · Product prompt readiness.** MonetizationService:304–315 does not require a loaded profile for repeatable products. Decide whether valid repeatable products should show a purchase prompt while data is loading. Receipt handling stays separate and unmodified.
4. **Low · Modal cadence.** Confirm the one-second shared throttle in a Roblox sandbox. No real prompt behavior or input cadence was measured here.

## Tests and limits

The focused fixture ran on the checked-out-of-Studio originals first, then on the new candidates. Each remote case creates fresh unparented production ModuleScript instances and new Validate and RemoteGuard instances, so requires cannot be served from an earlier run. The production handler registrations and business checks ran with fake profiles, fake clocks, faked Roblox APIs and in-memory grants. Geometry, stock, theme contents, group membership, free-delivery rolls, analytics, cloud writes and purchase prompts were substituted or recorded; the guess round is set locally in the fixture. Scope assertions cover malformed and out-of-config values, rejected requests without gameplay mutation, valid outputs, independent budgets, one-time repeats, an in-flight membership lookup and shared purchase prompt limits. No real grants or profile access.

Focused fixture: 129/147 before, 147/147 after. All eight standing suites and all four prior RemoteGuard fixtures passed; MonetizationCheck also passed against the proposed MonetizationService and the Shipment fixture used the proposed ShipmentService. The other standing suites exercised their usual unchanged dependencies. Full results are in TEST-RESULTS.json.

## Install and rollback

For a separately approved install, get fresh Editor and Source hashes for each exact file and recheck Shared.Remotes and the RemoteGuard dependency. Compare against SHA256.txt and stop with a diff on a mismatch. Export exclusive preinstall backups. Apply only approved pieces with ScriptEditorService:UpdateSourceAsync; verify saved and editor SHA-256, then rerun detached checks. Keep related files together. For a genuine failure, restore the verified backups only after comparing against the candidate hashes to preserve any concurrent changes.

Test first in a non-live place with authorized fixtures. Inspect the warehouse upgrade, skin and paint/theme purchase UIs; Collector's Corner pass and product modal placement with no purchase confirmation; voucher redemption; Daily, Group and milestone claims; Plot delivery proximity and cooldown; and the Guess the Price submit/duplicate flow. Verify button cadence and independent players. Roblox modal lifecycle, live profile/session recovery and cross-server save durability remain unverified.

## Reproduce the focused fixture

Pass the service name, selected source, Validate source, RemoteGuard source and test rows to `PurchaseRewardGuardCheck.luau`. The rows are `[remoteName, argumentName, limit, validValue]`, where an empty argument name means zero payload arguments. See TEST-CASES.json. Create a fresh unparented runner ModuleScript for each source and dispose of it after invoking its returned function.

Apply patches 03 and 05 in that order for MonetizationService. Patch 05 has the voucher hunk against the post-03 hash. The full candidate includes both hunks. The fixtures ran against the combined candidate. The baseline and intermediate hashes are in SHA256.txt.
