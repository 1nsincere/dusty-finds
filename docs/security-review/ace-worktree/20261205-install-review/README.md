# Security installation checkpoint

Review-only. Dwayne authorized installation and reported Ace's approval. The connector showed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. The four initial source/editor pairs matched the recorded hashes. The Edit DataModel reported PlaceVersion 955. The separately saved v986 checkpoint was not independently identified.

The installs were held at the observation requirement. Normal Play can open PlayerData_DEV, run removed-upgrade refunds on player load, and complete a customer sale automatically when the shop has eligible stock. The available connector Play route adds a player. No production script changes, backups, Play, sales, grants, profile operations, mapping changes or Git changes were performed.

Use the already-reviewed Part A candidates in the prescribed order. Verify fresh editor and Source hashes against the recorded baseline, back up each existing source before a source-guarded UpdateSourceAsync, verify editor and Source against the candidate full hash, and repeat the detached fixtures. A playerless or isolated smoke environment is needed to exercise startup without risking profile writes.

## New batch dependencies

- Sale and disposal payout starts from the Part A InventoryService and DataService candidates and the exported EconomyService. The new profile operation verifies the current item snapshot and balance, then removes the item and credits the balance and applicable sale counters in the same non-yielding block. Analytics, shelf refresh and client notifications follow the commit.
- Restoration score starts from the installed-timing candidate. Full credit becomes possible at the step minimum plus that minimum divided by the recipe step count. The result uses the lower of the reported score and the server ceiling. Current step order and final session consumption prevent replay. This choice can lower rewards for very fast legitimate players. Time alone cannot prove completion quality.
- Receipt durability starts from the payout DataService candidate and the current Studio MonetizationService. Existing vouchers.seen is reused for paint and voucher receipts in the same profile snapshot as the grant. This needs no template change or migration. ProfileStore's LastSavedData gates acknowledgement. The existing bound of 20 receipts remains, so history older than that can be evicted and a much older retry cannot be deduplicated by this design. Real retry delivery and cross-server save recovery are unverified. The tip jar grants no item and retains its existing behavior.

[Full assertion output and hashes](TEST-RESULTS.md)
