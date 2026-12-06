# DataService v14 security candidates for Ace

| Source | LF-normalized SHA-256 |
| --- | --- |
| Installed v14 baseline | `6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC` |
| Initial-state request limit only | `B55C83F124695C24B7644508BFFE43085F20108CBB10D0D05E35306544A5BA73` |
| Both ProfileStore redactions only | `9C75E52E4FF5F8F1E55A1990E15A4EA2123F6DA23DBCDED0938868E27D7D5146` |
| Combined candidate | `9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67` |
| Installed Shared.Remotes, read-only dependency check | `8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715` |

The request guard allows one pending snapshot per player and releases the slot on completion, disconnect or an exception. A concurrent duplicate receives nil. Both ProfileStore callbacks emit generic warnings, reducing the detail available for incident diagnosis. The original hunks matched v14 exactly and applied independently in either order with byte-identical results. The data template, shopSounds and the RequestSetShopSound declaration remain intact.

[Full test output](TEST-RESULTS.md) records 5/10 baseline and 10/10 combined assertions. Live caller retry behavior and real ProfileStore behavior still need verification.

## Install and rollback

1. Confirm the right place is in Edit mode. Save a new backup of the current DataService editor text. Compare the editor and Source after LF normalization and confirm the baseline hash above. Stop and review a diff if either has changed.
2. Review DataService.v14.combined.diff and use ScriptEditorService to apply DataService.v14.combined.luau to DataService only. The split diffs are available for individual review.
3. Verify Source and editor against the chosen hash. Re-run the detached tests with fresh ModuleScripts. If verification fails, check for concurrent edits before restoring the backup and rechecking the baseline hash.
