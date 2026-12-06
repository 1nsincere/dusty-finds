# Batch 5 — Doorbell guest request expiry (review only)

DoorbellService belongs to Ace. No Studio changes or Play occurred. The live module matched the security snapshot (LF SHA-256 `97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B`). Lib.Validate was the only other installed source used, and its LF SHA-256 matched `0F770DDAFB8B47CAB275731B89CD3337799582BD24020D196DC08963F7143669`.

## Change

In RequestDoorbellAnswer, after matching the pending owner and visitor, clear it as before. If the server clock is at or past expiresAt, send the existing sweep cancellation and no-answer notification, and return before resolving admission. The sweep, cooldowns, timings, remotes and data contract are untouched. Risk is low: an owner whose answer reaches the server exactly at or after expiry will be refused immediately rather than depending on sweep timing.

## Review and verify

Compare DoorbellService.diff to the audit export. Review the boundary and verify that expired declines also close the old card without sending the timely-decline copy. DoorbellExpiryCheck expects the baseline and Lib.Validate text as arguments; run it in a fresh unparented ModuleScript before and after applying the diff to a detached copy. The fixture captures the actual registered answer handler, seeds only detached pending requests, uses fake clock/players/remote sinks, spies on admissions, and never runs the sweep. Each run requires distinct ModuleScript instances. The production numeric validator is loaded; fake players use a stubbed rate limit. No native collision, prompt or multi-client behavior is claimed. No named DoorbellCheck was installed. HoursCheck and other installed test sources were outside the frozen hash manifest, so were not loaded under this batch's source preflight. This fixture covers the applicable shared Validate checks without invoking live systems.

### Baseline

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

### Patched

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

## Installation and rollback for Ace

1. Confirm place 113871213495650 in Edit mode. Compare LF-normalized live Source and editor text with the manifest and review any difference before writing. Export a new non-overwriting preinstall backup; the staged source is a candidate, not authority over newer Studio content.
2. Run this fixture against the candidate. Apply only the reviewed hunk to DoorbellService through ScriptEditorService.UpdateSourceAsync. Confirm installed Source and editor equal the candidate hash below. Run the same detached fixture from the installed text. Preserve every assertion and error before deciding on rollback.
3. On genuine failure, restore the verified preinstall backup and recheck both Source and editor against the base hash. This is a one-script rollback. Native and multi-client verification needs separate approval.

Candidate LF SHA-256: 093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B
