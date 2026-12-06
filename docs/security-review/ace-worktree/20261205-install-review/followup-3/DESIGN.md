# Inbound remote guards — design and audit

Dusty Finds: Restore & Sell (113871213495650), Edit mode. The recorded baseline matched on 47 checked source containers, with intentional installation hashes taken from the latest security entries. All 46 inbound declarations in the hash-verified Shared.Remotes are classified below. The checked server source has 44 direct registrations. Two event modules, LostBoxes and ShootingStars, have no recorded Studio source hash and their bodies were not read. The handler inventory is static and does not claim native runtime wiring.

**Proposed change.** Add one Lib/RemoteGuard module. Call sites supply the result of a cheap fixed-shape validation before calling Validate.rateLimit. Invalid arguments do not consume a player's action budget. Refusals return normally. A Studio-only warning is throttled globally and contains only a fixed remote name and refusal class. Existing remote strings, valid envelopes, cooldowns, affordability, and transaction logic remain. No kick/ban and no new profile data. Treat unsupported values (including Instances, tables, nil, NaN, infinities, fractions and invalid ranges) as refused by their type/format gates. Surplus positional arguments remain ignored elsewhere, even where the core payload is marked OK.

| Target | Existing rate kept | Rationale and limit to verify |
| --- | ---: | --- |
| RequestQuickSell | 3 per second | Compatibility notice only. Valid UID keeps the notice. There is no normal sale path to throttle. |
| RequestCheckout | — | No handler. Leave it inactive to avoid adding a second checkout path. |
| RequestGiveChange | 4 per second | One explicit submit per attempt, not each coin tap. Existing maximum change stays authoritative. |
| RequestOpenBox | 3 per second | Each request is one box interaction and reveal. Legitimate repeat-click timing needs gameplay measurement. |
| RequestBuyCrate | 3 per second | Each request is an explicit crate purchase interaction. Fast repeated legitimate clicks cannot be ruled out in detached tests. |
| RequestTravel | 2 per second | Existing server travel cooldown and known destination checks stay in force. |

All rates are existing per-player, per-remote limits, implemented as one-second counters. A real-player claim that nobody can reach them cannot be made from this audit.

## Audit

| Inbound remote | Handler | Verdict | Requests per second | Argument/state coverage |
| --- | --- | --- | ---: | --- |
| RequestOpenBox | ShipmentService:506 | Partial | 3 | String at handler; inventory UID ownership/state and distance; no early UID length/charset gate. |
| RequestBuyCrate | ShipmentService:519 | Partial | 3 | String and catalog lookup; no early size bound before market/location checks. |
| RequestClaimFreeDelivery | ShipmentService:545 | OK | 2 | No payload consumed; extra args ignored; own delivery point, free delivery state. |
| RequestStartRestore | RestorationService:307 | Partial | 3 | UID and bench strings; valid bench/state and proximity; UID/bench lengths not bounded at ingress. |
| ReportStepComplete | RestorationService:331 | Partial | 2 | Session/order checks, finite score clamped, minimum server duration; ingress UID length and positional arity open. |
| RequestExitRestore | RestorationService:339 | Partial | 3 | String UID; own session match; no early length/arity bound. |
| RequestPlaceDisplay | DisplayService:330 | Partial | 4 | String UID and resolved slot; slot state/ownership and proximity; UID length open at handler. |
| RequestPlaceExhibit | DisplayService:343 | Partial | 4 | String UID and resolved slot; slot state/ownership and proximity; UID length open at handler. |
| RequestRemoveFromSlot | DisplayService:356 | OK | 4 | Allowlisted kind and bounded integer slot, own plot and proximity; surplus arguments ignored. |
| RequestCheckout | none found | Missing handler / inactive | — | Unused compatibility declaration; checkout uses a server-connected native prompt. |
| RequestQuickSell | InventoryService:338 | Partial | 3 | Turned off; UID ignored and the handler sends an informational notice only. |
| RequestBuyUpgrade | UpgradeService:155 | Partial | 3 | String catalog key, existing server affordability and eligibility checks; no explicit ingress length. |
| RequestUnequipDecor | UpgradeService:187 | Partial | 5 | String catalog key, valid purchased decor only; no explicit ingress length. |
| RequestLikeShop | none found | Missing handler / inactive | — | Unused compatibility declaration; likes use a native prompt. |
| RequestVisit | ShopSocialService:192 | Partial | 1 | Finite integer user ID (no name), but no explicit positive or safe-integer upper bound. |
| RequestSaveSettings | SettingsService:91 | Partial | 2 | Allowlist with boolean values in the service; inspect early table size limits and extra arguments. |
| RequestTutorialStep | TutorialService:100 | OK | 2 | String capped at 20; separate validation of tutorial facts; extra args ignored. |
| RequestGiveChange | CashierService:215 | OK | 4 | Finite integer from 0 through CashierMaxChange; sender's till and own counter distance; extra args ignored. |
| RequestCloseCashier | CashierService:229 | OK | 4 | No payload consumed; extra args ignored; sender's till only. |
| RequestTravel | TravelService:122 | OK | 2 | String capped at 32; destination table and movement cooldown; extra args ignored, unknown ids reach travel helper. |
| RequestBuySkin | SkinService:420 | Partial | 2 | Service config lookup and stock/ownership checks; no explicit early string limit before market branch. |
| RequestApplySkin | SkinService:436 | Partial | 4 | Service kind and catalog/owned skin checks; no explicit early string bound. |
| RequestBuyPaint | PaintService:350 | Partial | 2 | Service config/location and affordability; no explicit early string bound. |
| RequestApplyPaint | PaintService:366 | Partial | 4 | Service kind plus owned paint/reset rules; no explicit early string bound. |
| RequestBuyTheme | PaintService:375 | Partial | 2 | Service config/location and server price; no explicit early string bound. |
| RequestApplyTheme | PaintService:392 | Partial | 3 | Service theme and entitlement validation; no explicit early string bound. |
| RequestSetWishlist | SkinService:446 | Partial | 4 | Service catalog ID and boolean, own wishlist; no explicit early string bound. |
| RequestPurchasePass | MonetizationService:525 | Partial | 2 | Service catalog key and Roblox confirmation; no explicit early string bound. |
| RequestPurchaseProduct | MonetizationService:534 | Partial | 2 | Service catalog key and platform prompt; no explicit early string bound. |
| RequestRedeemVoucher | MonetizationService:543 | Partial | 2 | Service config and balance/ownership; no explicit early string bound. |
| RequestSetRide | MonetizationService:567 | Partial | 3 | Service pass key or reset, pass ownership; no explicit early string bound. |
| RequestSetShopSound | MonetizationService:576 | Partial | 3 | Allowed kind and sound-list choice/reset, pass ownership; no explicit early string bound. |
| RequestSetVip | MonetizationService:558 | Partial | 3 | Service field/type validation and title length/filtering; inspect uniform envelope limits. |
| RequestSaveLayoutSlot | LayoutService:415 | OK | 2 | Feature gate, allowed slot and entitlement; extra args ignored. |
| RequestLoadLayoutSlot | LayoutService:425 | OK | 2 | Feature gate, allowed slot and entitlement; extra args ignored. |
| RequestSaveLayout | LayoutService:393 | Partial | 2 | Feature gate and structured payload validation; recheck unknown nested keys and bounded iteration before re-enabling. |
| RequestDisposeItems | InventoryService:347 | OK | 2 | Dense bounded UID array; distinguishes extra or missing table keys, rejects malformed entire list; extra positional args ignored. |
| RequestDoorbell | DoorbellService:360 | Partial | 2 | Finite numeric owner user ID plus pending/cooldown checks; explicit positive/safe upper ID bounds absent. |
| RequestDoorbellAnswer | DoorbellService:368 | Partial | 1 | Finite numeric visitor user ID and boolean; exact owner/visitor pending state and deadline; explicit ID range absent. |
| RequestKickVisitor | DoorbellService:403 | Partial | 1 | Finite numeric visitor user ID and exact grant/plot owner; explicit ID range absent. |
| RequestClaimDaily | DailyRewardService:87 | OK | 1 | No payload consumed; extra args ignored; server day and claim state. |
| RequestClaimGroupReward | GroupRewardService:133 | OK | 1 | No payload consumed; extra args ignored; server membership, in-flight and one-time state. |
| RequestGuessPrice | EventService:1021 | OK | 2 | Service finite integer bounded by event config; active round and per-round eligibility; extra args ignored. |
| RequestSetTitle | ProgressionService:182 | Partial | 3 | Service title lookup/unlock or reset; no explicit early string bound. |
| RequestClaimMilestone | ProgressionService:192 | OK | 2 | Service validates finite level and membership in milestone config; extra args ignored. |
| GetInitialState | DataService:471 | OK | 2 | Payload unnecessary; surplus ignored; rate limit, one per-player in-flight slot and timeout. |

## Next priority

1. Store and purchase requests: RequestPurchaseProduct, RequestPurchasePass, RequestRedeemVoucher, RequestBuyUpgrade, RequestUnequipDecor, RequestBuySkin, RequestBuyPaint, RequestBuyTheme, RequestClaimFreeDelivery, RequestClaimDaily, RequestClaimGroupReward, RequestClaimMilestone, and RequestDisposeItems.
2. Restoration progression and inventory ownership: ReportStepComplete, RequestStartRestore, RequestExitRestore, RequestPlaceDisplay, RequestPlaceExhibit, RequestRemoveFromSlot.
3. Visitor IDs and transaction UX: RequestDoorbellAnswer, RequestDoorbell, RequestKickVisitor, RequestVisit, RequestCloseCashier, review inactive RequestLikeShop separately.
4. Bounded structures and client state: RequestSaveLayout, RequestSaveLayoutSlot, RequestLoadLayoutSlot, RequestSaveSettings, GetInitialState.
5. Cosmetics, tutorial and events: RequestSetVip, RequestSetShopSound, RequestSetRide, RequestApplySkin, RequestApplyPaint, RequestApplyTheme, RequestSetWishlist, RequestSetTitle, RequestTutorialStep, RequestGuessPrice.
