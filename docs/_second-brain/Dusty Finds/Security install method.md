---
tags: [security, workflow]
updated: 2026-12-11
---

# Security install method (also used for the notification fix)

Hub: [[Dusty Finds hub]] | Related: [[Security hardening program]], [[Studio vs Git workflow]]

1. Compute LF-normalized SHA-256 of the Studio source and compare to the recorded "Before". On mismatch stop and show a unified diff.
2. Save a new dated backup in dusty-finds-backups (never overwrite).
3. Install with ScriptEditorService:UpdateSourceAsync.
4. Verify editor text, Source hash and a fresh unparented clone all equal the "After" hash.
5. Print the per-check output. Roll back paired scripts together only on genuine failure.

Standing approval for teammate-changed read-only client scripts: stop only if diffs change snapshot reads, movement, remotes, prices, rewards, odds, pass ids or patch targets, or remove earlier security code.
