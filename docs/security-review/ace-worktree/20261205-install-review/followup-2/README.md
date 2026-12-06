# Security follow-up for Ace

Review-only candidates. The installed place stayed in Edit mode. Completion and purchase behavior here comes from detached fixtures.

## Restoration score

The new maximum starts at 78 plus a fixed five-point allowance. Each step gains up to 17 further points over its own first 25% of extra time above the configured minimum. The server floors the result and takes the lower of the ceiling and submitted score. At its exact minimum, every step caps at 83 regardless of how many steps the recipe has. For four steps this gives 332 of 400 points and an average of 83 before existing tool bonuses and star conversion.

| Recipe steps | Configured items | Max sum at minimum | Mean cap at minimum |
| --- | ---: | ---: | ---: |
| 2 | 6 | 166 / 200 | 83 |
| 3 | 9 | 249 / 300 | 83 |
| 4 | 19 | 332 / 400 | 83 |
| 5 | 26 | 415 / 500 | 83 |

Record real server elapsed time and the observed legitimate score separately for each `Shared.Config.Economy.MinStepSeconds` key: Reassemble 3s, Test 1s, Replace 3s, Scrape 4s, Wipe 3s, Polish 4s. Use representative items, input types and relevant upgrades. The fixture's 82-point Wipe at 3.00 seconds is synthetic. A 100-point report clipped to 83 at the exact gate, and the same additional time affected different step types differently. Waiting long enough can still reach the ceiling, so duration alone cannot verify input quality.

The new fixture passed 14/14. The unchanged RestorationCheck passed 53/53 on the installed timing-only service and 45/53 on the score candidate. Eight assertions depend on the old scoring, stars or payout when steps are reported at the exact minimum. Review those balance expectations before any score installation. No existing score assertions were changed.

## Receipt choices

- **Shared list (v14).** Raises `vouchers.seen` from 20 to 100. The only change in MonetizationCheck is the literal bound from 20 to 100. This is a deliberate retention expansion that keeps older retries deduplicated for longer. The existing 30-purchase test cannot exercise the 100-entry eviction boundary by itself. The new fixture fills the list to 100 and verifies one-out/one-in, and retries a receipt after 30 newer purchases. Voucher and paid-paint PurchaseIds share the list and can evict one another's oldest saved entries.
- **Dedicated list (v15 alternative).** Adds a server-only `receipts` table and migrates the legacy history while retaining legacy metadata. The saved v14 marker is recognized before the first v15 save, and new snapshots persist the grant and new list together. The new table is excluded from client snapshots and generic writes. This option still uses a shared FIFO for voucher and paid-paint IDs. Plan a rollback that carries forward v15 purchase markers before returning to a build that reads only the v14 field.
- Both options retain a finite history. Retries after eviction and real ProfileStore save acknowledgements and server transfers need separate review and verification.

The shared candidate passed 10/10, and the dedicated candidate passed 14/14 including migration. Existing MonetizationCheck with only the cap assertion changed passed 89/89 on the shared candidate using the detached fake-profile adapter. The six named existing customer/cashier suites also passed.

## LF-normalized SHA-256

| Source or test | Installed or baseline | Staged |
| --- | --- | --- |
| RestorationService | `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA` | `A1BE9759CFC5E786E5E28640C3C5704A9170FD672FAA92A40E1DA718ACC7B9BB` |
| DataService, shared receipt list | `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53` | `C5EEC55873F561DCDA910B68B63260CCC696C31995B9880CC13E9C04F17854B7` |
| DataService, dedicated receipt list | `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53` | `C9C3F414868E385AEB99BA87FC14A52B793D3C373DECE6295EC85B3253F81F19` |
| MonetizationService, either receipt option | `1F368BB759121FB5185B2B786B38A7B2DF29FD3AAA30661EFC83FE2AD4937580` | `1CFF9476FBAA7E4CC4EB5C232D39BDA460941EFED62548435276388EE49FCFA9` |
| MonetizationCheck, shared list assertion | `D5828DD2E6078CC4E4D82187A6495754B6009A6CB82D56109341E7AD4E814522` | `9F052F458FD16B4331771ABCC2583F36F3DD116A5AFB0085D0EDE648015943FF` |
| RestorationCheck, unchanged | `7A37887A4CE403F29E7F7EA66950C6B541EBC09AF0D2923EAA9B8BF14B88587C` | `7A37887A4CE403F29E7F7EA66950C6B541EBC09AF0D2923EAA9B8BF14B88587C` |

[Full assertions](TEST-RESULTS.md)
