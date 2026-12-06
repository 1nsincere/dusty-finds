# Remote validation and rate limiting — review for Ace

Staged only. Dusty Finds: Restore & Sell (113871213495650) stayed in Edit mode. The 47 recorded server/remote scripts matched after accounting for the previously installed security batches. Dwayne approved CustomerUIController `F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D` as the current Studio baseline, and the detached ReviewCheck used it.

## Review order

1. Add `src/Server/Lib/RemoteGuard.luau` from [RemoteGuard.diff](lib/RemoteGuard.diff), then apply any approved per-system diff against the matching baseline below.
2. Review the [static audit, exclusions and priority list](DESIGN.md). RequestCheckout has no registered server handler in the checked source, so that declaration remains inactive. No changes to RequestLikeShop or other handlers.
3. Repeat the detached fixtures using fresh ModuleScript identities before integration. Installed native callers, latency, and input cadence still need verification. The old README records the earlier preflight stop before Dwayne approved the new UI hash.

| Handler | Existing limit preserved | Validation before the limiter |
| --- | ---: | --- |
| RequestQuickSell | 3/s | One existing UID shape; valid requests still get the disabled-sale notice. |
| RequestGiveChange | 4/s | One bounded finite integer in the current cashier range. |
| RequestOpenBox | 3/s | One nonempty UID, at most 64 bytes with the existing inventory alphabet. |
| RequestBuyCrate | 3/s | One catalog ID, at most 64 bytes. |
| RequestTravel | 2/s | One known destination ID, at most 32 bytes. Existing post-validation cooldown remains. |

Malformed calls leave the valid-action budget untouched. Request refusals add no kicks, bans, new remotes or profile fields. The helper logs only a static remote name and refusal class, at most once every five seconds across the Studio server. Normal-client compatibility at the current rates remains unmeasured, especially rapid box opens and crate clicks.

## Test and hash summary

| System | Baseline LF SHA-256 | Candidate LF SHA-256 | Baseline checks | Candidate checks |
| --- | --- | --- | ---: | ---: |
| ShipmentService | `7B08EF4E0AF1A47D6B37D8EE6C22EC6B536DBAE3F117B9F5AD77A56469C8ECCA` | `1ED8A14C8607FFC5F7300AEDA47F9A6EF5DE59356C746C7ACCFA70E7F4721073` | 15/25 | 26/26 |
| TravelService | `9E30B18A3B6E64C4A7F8EF04A97BEDB7387569DCEF6B66192B59BCC8B98EC43B` | `A6E165485ECBEFEFBB0AA4635E39389C64BB22A04C0B31D2813FA779CF86EE0F` | 8/12 | 13/13 |
| CashierService | `14FFC7A1E39B381572C4B411582F224F10B3640C6FCFE3CC05B962860122020C` | `BBB8080B80D13FE4A37A426FA3DCEEE73B70A8E872A2C0440A3D290D1A6FB2D7` | 15/17 | 18/18 |
| InventoryService | `17F68C0EE1D8832F949BB66A03C1129C4086E28BF9E9B6D54C61E327708C3503` | `EE4EFA1832A9D67DD1315C8485C7BCFF2A2C7240A3105716259855B9F6C6C27A` | 4/12 | 13/13 |

New RemoteGuard LF SHA-256 `F71ACD3B607B2936D447944D363F012C0068496F6DD7A87F0F1A560CCE97E312`.

All six standing suites passed: Cashier 25/25, Haggle 13/13, Patience 23/23, CustomerQueue 22/22, Review 16/16, Cashier integration 41/41. The supplementary RestorationCheck 53/53 and MonetizationCheck 89/89 also passed on detached copies. The Cashier fixture loaded the guarded candidate. RestorationCheck loaded the guarded InventoryService. ShipmentService and TravelService were exercised by their own handler fixtures. The standalone suites do not establish live network performance or cover every optional Studio test.

[Full per-assertion baseline and candidate output](TEST-RESULTS.md) · [File hashes](SHA256.txt) · [Approved source preflight registry](PREFLIGHT-SHA256.csv)
