## 2026-12-05 addendum — current inbound remote declarations

Compared the current Studio Shared.Remotes (LF SHA-256 8B8C96733793F8D4FE5A428C86A96EF3BD64FA7B87D63D2DA63E2371AF3B5715) with the inbound index in PHASE-0.md. Current declarations: 46. Phase 0 entries: 45. The only unlisted inbound declaration is RequestSetRide. RequestSetShopSound already appears in Phase 0 and was rechecked by request.

| Remote | Verdict and gap rank | Installed handler and checks | Limit |
| --- | --- | --- | --- |
| RequestSetRide | Partial · Low | MonetizationService:567–575 → SetRide:490–503. Accepts an empty string for dismount, or a string matching a configured Ride pass. Requires the sender's server-held entitlement, then sets only that sender's DF_Ride. Rejects unknown/wrong-type values, but has no explicit byte or surplus-argument gate before lookup. | 3 requests/second per player |
| RequestSetShopSound | Partial · Low | MonetizationService:576–584 → SetShopSound:464–480. Kind must be music or doorbell; choice must be a string, empty for reset or a valid ID in the corresponding list. Checks that sender's pass and loaded settings before writing. No explicit byte or surplus-argument gate. | 3 requests/second per player |

Smallest optional follow-up for Ace: add byte limits and exact-arity checks while preserving the reset values and configuration allowlists. Read-only static evidence. No new remotes or handler edits in follow-up 4.

