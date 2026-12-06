# Ride entitlement audit — read-only

Approved Studio Config.Monetization LF SHA-256 `B65AB82F73554FEAF36B5DAEF95CB400C50C401EC65D713EC0E5D03617854754`. The original comparison is saved in MonetizationConfig.preflight.diff. All three entries have kind Ride and Roblox passId 0 in this snapshot.

| Config key | Speed | Server equip entitlement | Coverage key |
| --- | ---: | --- | --- |
| RollerSkates | 35 | Caller must own RollerSkates | Checked |
| Skateboard | 38 | Caller must own Skateboard | Checked |
| Hoverboard | 41 | Caller must own Hoverboard | Checked |

The only inbound handler that equips a ride is MonetizationService:573–579. It checks arity, string size, configured Ride kind and 3/s, then calls SetRide:491–504. SetRide checks the same key via Has:60–62 against the caller's server profile entitlements before writing that caller's DF_Ride. The blank string allows dismount for anyone. PublishCosmetics:94–97 clears a no-longer-owned ride. PerksPanel and RideController use the keys for display/input; CollectorsCornerController and HudLayoutController references are presentation only.

The other inbound consumer of the same pass catalog is RequestPurchasePass (MonetizationService:527–536 → PromptPass:179–207). It resolves the configured key and checks whether the caller already owns it, to refuse a redundant purchase prompt. Ownership is not a prerequisite for a legitimate purchase prompt. The three IDs are zero now, so each is refused as coming soon before invoking MarketplaceService. OnPassPurchaseFinished:321–334 and CheckOwnedPasses:165–176 verify platform ownership before granting positive-ID passes. The trusted Grant helper itself accepts a server call and checks catalog/data; admin/dev-only uses rely on their own authorization. AdminService:605, :617, :666 and DevTools:120 are server-side admin/dev paths or theme selection, not alternative client ride endpoints. A static scan found no separate remote handler for any one of the three keys.

SecurityCoverageCheck records RequestSetRide as guarded and compares all three declared keys. A synthetic extra catalog key produces a test failure. Detached ride checks were 8/8 for each key, including an unowned caller with another player's entitlement present, placeholder purchase refusal and dismount. These checks used fake profiles and marketplace, and did not open a Roblox purchase dialog.

**Gap for movement policy:** RideController applies speed on the client after the server grants DF_Ride. Entitlement checks protect server ride selection; they cannot establish that client-owned movement stays at the configured speed. The movement proposal keeps this advisory until Ace reviews the false-positive data.
