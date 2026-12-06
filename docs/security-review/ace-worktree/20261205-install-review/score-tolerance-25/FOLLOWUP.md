# Score tolerance and receipt retention follow-up

Staged for review. The score ceiling and receipt durability candidates were exercised on detached ModuleScripts, with fake time, fake in-memory profiles and a fake MarketplaceService. No Play session ran.

## Restoration score tolerance

Formula: `min(100, floor(100 * elapsed / (minimum + minimum / stepCount) * 1.25))`. The existing timing check is unchanged. The original transition interval is one minimum-duration share per recipe step, which was 1.50 seconds for the two-step Wipe fixture. Its old full-credit threshold was 4.50 seconds. The 25% tolerance lowers the effective full-credit threshold to 3.60 seconds. At the 3.00-second configured gate, the old cap was 66 and the new cap is 83. A two-step fixture clearing Wipe in exactly 3.00 seconds kept an 82-point legitimate score, which the prior candidate cut to 66. This is a synthetic boundary, with no measured human clear time. At four steps, the tolerance can allow 100 at the existing minimum.

LF-normalized hashes

- Installed timing patch `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`
- Previous staged score candidate `F454C6342E5A1D9613D2423026ED48B04BF00D1A03AB9B2C32A104995AC5486D`
- Revised staged score candidate `AFD7FA7744C4959882257893DBC38F736813886C10E4693F0D8F309B4D467916`

### Installed timing patch

```text
FAIL perfect claim at the minimum is capped | 100
PASS first step cannot be accepted twice | wrongStep
FAIL above-ceiling final claim is capped | 100
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
PASS legitimate 82-point Wipe at the configured 3.00-second minimum keeps its score | 82
```

### Previous score candidate against the revised assertions

```text
FAIL perfect claim at the minimum is capped | 66
PASS first step cannot be accepted twice | wrongStep
FAIL above-ceiling final claim is capped | 72
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
FAIL legitimate 82-point Wipe at the configured 3.00-second minimum keeps its score | 66
```

### Revised score candidate

```text
PASS perfect claim at the minimum is capped | 83
PASS first step cannot be accepted twice | wrongStep
PASS above-ceiling final claim is capped | 90
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
PASS legitimate 82-point Wipe at the configured 3.00-second minimum keeps its score | 82
```

## Receipt history

I kept the existing 20-entry cap. The installed `ServerScriptService.Server.Tests.MonetizationCheck:307` explicitly asserts `#store[p].vouchers.seen <= 20`. I did not modify that test or the receipt candidate.

| Reader or writer | Role |
| --- | --- |
| Installed `DataService:59` and profile reconciliation | Declares the empty history and supplies it for old saves. ProfileStore persists the full profile, including the list. |
| Installed `MonetizationService.voucherState`, lines 213–231 | Reads and copies the list when building a voucher snapshot. |
| Installed `MonetizationService.grantVoucher`, lines 233–249 | Checks for a duplicate PurchaseId, appends a new voucher receipt, and evicts the oldest entries at the cap. Writes the complete vouchers table through DataService. |
| Installed `MonetizationService.RedeemVoucher`, lines 253–280 | Writes the complete vouchers table on debit and on compensation. The copied history is preserved. |
| Installed `MonetizationCheck`, lines 209 and 307 | Seeds the fake history and asserts its cap. |
| Staged `DataService.receiptSeen` | Checks live or durably saved purchase markers. |
| Staged `DataService.CommitProductReceipt` | Appends and evicts purchase markers, does not evict an unsaved marker, and applies the voucher or paint entitlement and marker together. |
| Staged `MonetizationService.HandleReceipt` | Calls the receipt helper for voucher and paint grants. It does not write the list directly. The staged version removes the old grantVoucher writer. |

`SkinShopController` reads voucher tier counters only. The generic DataService snapshot and replication paths carry the vouchers table without using the history to make a decision. Tip-jar products use a session-only thank-you marker. Currently only voucher purchase IDs inhabit this list. The staged version uses one FIFO list for voucher and paint **PurchaseIds**, so those two categories can evict one another. **ProductId** selects a product and is never written to the list.

### Installed receipt behavior

- DataService LF SHA-256 `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53`
- MonetizationService LF SHA-256 `1F368BB759121FB5185B2B786B38A7B2DF29FD3AAA30661EFC83FE2AD4937580`

```text
FAIL normal voucher grants only after the snapshot contains value and receipt
PASS retried durable receipt does not grant or save twice
FAIL save error returns pending without a durable grant
FAIL retry after failed save persists the original grant exactly once
PASS inactive profile refuses the grant
FAIL crash window leaves both marker and paint outside the saved snapshot
FAIL retry after crash saves paint and marker together
FAIL receipt history is capped with oldest saved marker evicted
```

### Staged receipt behavior

- DataService LF SHA-256 `00D48B7F2266419C88AFFE402F55845A490F53CBF7956EA1C4901ECB524D4D22`
- MonetizationService LF SHA-256 `1CFF9476FBAA7E4CC4EB5C232D39BDA460941EFED62548435276388EE49FCFA9`

```text
PASS normal voucher grants only after the snapshot contains value and receipt
PASS retried durable receipt does not grant or save twice
PASS save error returns pending without a durable grant
PASS retry after failed save persists the original grant exactly once
PASS inactive profile refuses the grant
PASS crash window leaves both marker and paint outside the saved snapshot
PASS retry after crash saves paint and marker together
PASS receipt history is capped with oldest saved marker evicted
```
