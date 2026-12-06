# Current Studio purchase and reward remotes

All changed handlers were **partial**: existing server-side decisions and per-player rates, but no exact arity validation. The detached tests demonstrate the contract gap only with in-memory inputs. String lengths were not capped at these boundaries. All new limits are per-player one-second windows.

| Remote | Baseline handler | Existing server checks | Candidate admission and rate |
| --- | --- | --- | --- |
| RequestBuyUpgrade | UpgradeService:155; BuyUpgrade:48–113 | Config ID, loaded profile, next level, required level/dependencies, server VIP-adjusted price, affordability, decor stock/hours/counter proximity | Known ID, exactly one argument, 3/s. Existing rate allows quick level upgrades. |
| RequestBuySkin | SkinService:420; Buy:229–272 | Config ID, loaded ownership, rotating stock, market hours, distance to either allowed stall, configured price and cash | Known ID, exactly one, 2/s. Existing rate covers single purchases and normal retry. |
| RequestBuyPaint | PaintService:350; Buy:135–169 | Config ID, loaded ownership, no pass-only/set-only/Robux-only paint, market hours, counter distance, server price and cash | Known ID, exactly one, 2/s. Existing rate. |
| RequestBuyTheme | PaintService:375; BuyTheme:236–276 | Config ID, not a pass theme, saved paint/skin ownership, set eligibility, market hours, counter distance, server bundle price and cash | Known ID, exactly one, 2/s. Existing rate. |
| RequestPurchasePass | MonetizationService:525; PromptPass:178–206 | Configured positive Roblox ID, loaded entitlements, not owned, bundle eligibility; sender is modal recipient | Known key, exactly one, shared 1/s with product. One modal action via two buttons. |
| RequestPurchaseProduct | MonetizationService:534; PromptProduct:304–316 | Configured positive Roblox ID, won't offer already-owned premium paints, sender is modal recipient | Known key, exactly one, shared 1/s with pass. No receipt or profile-loading policy change. |
| RequestRedeemVoucher | MonetizationService:543; RedeemVoucher:253–282 | Config ID, eligible rarity and non-pass, loaded ownership and sufficient voucher balance; refund on failed ownership write | Known skin, exactly one, 2/s. Existing rate and normal retry. |
| RequestClaimDaily | DailyRewardService:87; Claim:32–76 | Loaded day/streak/level, UTC eligibility, server-config reward and crate capacity | Zero args, 1/s. Existing rate for a once-daily action. |
| RequestClaimGroupReward | GroupRewardService:133; Claim:53–85 | Server-side membership, per-player in-flight guard, claimed flag and loaded-profile recheck, crate capacity | Zero args, 1/s. Existing rate for a one-time action. |
| RequestClaimMilestone | ProgressionService:199; ClaimMilestone:90–113 | Finite integer 1–1000, configured milestone/crate, player level, not claimed, mark before grant; roll back marker on capacity/refusal | Known milestone integer, exactly one, 2/s. Existing rate supports sequential milestone claims. |
| RequestClaimFreeDelivery | ShipmentService:548; ClaimFreeDelivery:379–402 | Own plot and DeliveryPoint proximity, loaded timer and upgrade cooldown, free box and total capacity, configured free crate | Zero args, 2/s. Existing rate so a normal single request or retry has room. |
| RequestGuessPrice | EventService:1021; SubmitGuess:402–418 | Active Guess event and open round before server deadline, finite integer 0 to configured max, one per player per round | Exactly one bounded integer, 2/s. Existing rate leaves room to correct input; round participation remains server-owned. |
| RequestBuyCrate | ShipmentService:521 | **OK, unchanged.** RemoteGuard checks exact arity, config ID and 3/s; server checks shop hours, SupplyCounter distance, configured availability/price, cash and capacity | No new patch. Existing guard fixture passed using the new ShipmentService candidate. |

Limits other than the shared modal budget are existing product choices. The modal choice is justified by one dialog and a single click in the normal flow. Native cadence for all of these still needs an approved UI check.
