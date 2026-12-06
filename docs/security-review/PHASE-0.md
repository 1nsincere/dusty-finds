# Phase 0 — Studio source inventory

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Captured 104 source containers across Server.Services, Server.Lib, Server entrypoints, and ReplicatedStorage.Shared. Snapshot SHA-256 values and unchanged verification are in the manifest. No RemoteEvent, UnreliableRemoteEvent or RemoteFunction was instantiated in Edit. Shared.Remotes declares the following runtime set; registrations were located statically. Owner labels follow source headers where available (Dev 1 = Ace, Dev 2 = Dwayne, Dev 3 = Sean). No Play or tests ran.

Docs used: 03_Architecture §§6–7 and saving, 05_Monetization_QA, 11_Monetization_Plan, Customer_Server, Restoration_Contract. Runtime sources supersede older checkout/quick-sell examples and draft restoration wording.

| Inbound remote | Handler | Arguments (sender injected) | Owner | Controls and gaps |
|---|---|---|---|---|
| RequestOpenBox | ShipmentService:506 | uid | Dev 1 (Ace) | Owned unopened UID, own delivery point distance, server rolls and inventory capacity. |
| RequestBuyCrate | ShipmentService:519 | crateId | Dev 1 (Ace) | Config ID, market hours, supply counter distance, server price, cash and delivery cap. |
| RequestClaimFreeDelivery | ShipmentService:545 | None | Dev 1 (Ace) | Sender's delivery point and server cooldown/cap. |
| RequestStartRestore | RestorationService:292 | uid, benchName | Dev 1 (Ace) for these rules (agreed with Dwayne); the minigames and RestorationController are Dev 2 (Dwayne) | Owned UID, valid item state, own plot bench and distance; string lengths are unbounded. |
| ReportStepComplete | RestorationService:316 | uid, stepIndex, score, sessionId | Dev 1 (Ace) for these rules (agreed with Dwayne); the minigames and RestorationController are Dev 2 (Dwayne) | Session and step match, server minimum duration, finite score clamped; score not independently authenticated (SEC-02). |
| RequestExitRestore | RestorationService:324 | uid | Dev 1 (Ace) for these rules (agreed with Dwayne); the minigames and RestorationController are Dev 2 (Dwayne) | String UID must match sender's session; no reward path. |
| RequestPlaceDisplay | DisplayService:330 | uid, slotIndex | Dev 1 (Ace) for these server rules (agreed with Sean so only one person edits this file); Dev 3 (Sean) draws | String UID; server resolves own plot, index and proximity or existing shop fallback. Service checks owned item, state and slot. |
| RequestPlaceExhibit | DisplayService:343 | uid, slotIndex | Dev 1 (Ace) for these server rules (agreed with Sean so only one person edits this file); Dev 3 (Sean) draws | Same ownership and state design as display, with exhibit slots. |
| RequestRemoveFromSlot | DisplayService:356 | kind, slotIndex | Dev 1 (Ace) for these server rules (agreed with Sean so only one person edits this file); Dev 3 (Sean) draws | Allowed kind, bounded integer, own slot/shop proximity; reservation and capacity checks. |
| RequestCheckout | None found | None | Shared declaration (Ace) | Declared compatibility remote with no handler in the captured scope; counter uses native prompt. |
| RequestQuickSell | InventoryService:340 | _uid | Dev 1 (Ace) | Compatibility handler returns notice only, no sale. |
| RequestBuyUpgrade | UpgradeService:155 | upgradeId | Dev 1 (Ace) | Known upgrade, level/prerequisite and price; physical decor purchase checks market and location. |
| RequestUnequipDecor | UpgradeService:187 | upgradeId | Dev 1 (Ace) | Known decor and owned level; only toggles sender's decor. |
| RequestLikeShop | None found | None | Shared declaration (Ace) | Declared compatibility remote with no handler in the captured scope; likes use native prompt. |
| RequestVisit | ShopSocialService:192 | ownerUserId | Dev 3 (Sean) | Integer target ID; server resolves present target and its shop. No arbitrary coordinates. |
| RequestSaveSettings | SettingsService:91 | settings | Dev 1 (Ace) for the server rules; the settings screen that calls it is Dev 3 (SettingsController) | Allowlisted boolean keys only. Separate writes can partially succeed; presentation/preferences scope. |
| RequestTutorialStep | TutorialService:100 | stepId | Dev 3 (Sean) | Bounded step ID; checks server-observable tutorial predicates in ReportStep. |
| RequestGiveChange | CashierService:215 | amount | Dev 1 (Ace), speed/mistake rules Dev 3 (Sean) | Bounded integer and own counter distance; existing active till decides correctness, bonus and transaction. |
| RequestCloseCashier | CashierService:229 | None | Dev 1 (Ace), speed/mistake rules Dev 3 (Sean) | No arguments; sender's till only, throttled. |
| RequestTravel | TravelService:122 | placeId | Dev 1 (Ace) | Bounded symbolic ID and configured destination, cooldown, alive, seat and restoration checks. Server chooses PivotTo destination. |
| RequestBuySkin | SkinService:420 | skinId | Dev 3 (Sean) | Known skin, market hours, location, rotation, ownership and affordability checked in service. |
| RequestApplySkin | SkinService:436 | kind, skinId | Dev 3 (Sean) | Known slot kind and owned skin or reset; changes sender's shop. |
| RequestBuyPaint | PaintService:350 | paintId | Dev 1 (Ace) | Known paint, market and physical counter, price/ownership checked in service. |
| RequestApplyPaint | PaintService:366 | kind, paintId | Dev 1 (Ace) | Allowed kind and owned paint or reset. |
| RequestBuyTheme | PaintService:375 | themeId | Dev 1 (Ace) | Known theme, market/counter, owned parts and server pricing; pass-only themes refused. |
| RequestApplyTheme | PaintService:392 | themeId | Dev 1 (Ace) | Known theme, entitlement/ownership and sender's plot. |
| RequestSetWishlist | SkinService:446 | skinId, on | Dev 3 (Sean) | Known skin and boolean; sender's saved wishlist only. |
| RequestPurchasePass | MonetizationService:500 | key | Dev 1 (Ace) | Server catalog key and platform prompt. Ownership established with Roblox API, not this request. |
| RequestPurchaseProduct | MonetizationService:509 | key | Dev 1 (Ace) | Server catalog key and platform prompt. Fulfillment via ProcessReceipt. |
| RequestRedeemVoucher | MonetizationService:518 | skinId | Dev 1 (Ace) | Configured skin, rarity, ownership, persisted voucher balance. Review multi-write failure handling with SEC-01. |
| RequestSetShopSound | MonetizationService:542 | kind, choice | Dev 1 (Ace) | Pass-gated, allowlisted kind and sound ID/reset. |
| RequestSetVip | MonetizationService:533 | field, value | Dev 1 (Ace) | VIP required, typed/allowlisted settings. Custom title  length/content checked and TextService broadcast filter fails closed. |
| RequestSaveLayoutSlot | LayoutService:415 | slot | Dev 1 (Ace) | Feature paused. Saved slot index checked against entitlement-aware limit. |
| RequestLoadLayoutSlot | LayoutService:425 | slot | Dev 1 (Ace) | Feature paused. Validated saved slot, applies to sender plot. |
| RequestSaveLayout | LayoutService:393 | raw | Dev 1 (Ace) | Feature paused. Validator checks finite coordinates, piece count and identifiers. Keep disabled pending nested-field verification. |
| RequestDisposeItems | InventoryService:349 | list | Dev 1 (Ace) | Bounded array length and UID item checks, but extra keys/shape not rejected; see SEC-03 and SEC-06. |
| RequestDoorbell | DoorbellService:360 | ownerUserId | Dev 1 (Ace) | Integer owner ID; server resolves target, request state and cooldown. Bound ID before engine lookup. |
| RequestDoorbellAnswer | DoorbellService:368 | visitorUserId, accept | Dev 1 (Ace) | Integer visitor ID and boolean, pending owner and visitor match. Deadline checked by sweep, not at decision (SEC-05). |
| RequestKickVisitor | DoorbellService:396 | visitorUserId | Dev 1 (Ace) | Integer visitor ID, verifies current grant belongs to sender's plot. |
| RequestClaimDaily | DailyRewardService:87 | None | Dev 3 (Sean) | Server day/streak, delivery cap and claimed state (SEC-03). |
| RequestClaimGroupReward | GroupRewardService:133 | None | Dev 3 (Sean) | Server membership and one-time state; inspect grant/marker durability (SEC-03). |
| RequestGuessPrice | EventService:1021 | amount | Dev 3 (Sean) | Bounded integer, open event and one guess per round in SubmitGuess. |
| RequestSetTitle | ProgressionService:182 | titleId | Dev 3 (Sean) | Known unlocked title ID or reset, not raw public text. |
| RequestClaimMilestone | ProgressionService:192 | level | Dev 3 (Sean) | Bounded integer, server level, claim marker before grant and rollback if grant fails. |
| GetInitialState | DataService:417 | None | Dev 1 (Ace) | Rate limit and load timeout; yields and returns sender's copied snapshot, with no per-player in-flight cap (SEC-04). |

Other than the two unused declarations above, every inbound registration found calls Validate.rateLimit. Values are bounded by each handler/service; common argument size/shape and aggregate pending limits are uneven. Extra positional arguments are generally ignored, and are not used for ownership or pricing. The only RemoteFunction is GetInitialState. All other declared endpoints are RemoteEvents.

| Outbound remote | Sender(s) | Payload summary (recipient implicit) |
|---|---|---|
| StateChanged | DataService:358,365 | path, value |
| Notify | Multiple owning services | kind, message |
| BoxOpened | ShipmentService:478 | box UID, item reveal data |
| RestoreSession | RestorationService:96 | session payload |
| ItemRestored | RestorationService:263 | completion details |
| SaleMade | InventoryService:219,321 | total, wish match, tip |
| Announcement | Event/Skin/Critic/Shipment services | announcement payload |
| CashierUpdate | CashierService:91 | till view/state payload |
| AdminPanel | AdminService:868 | admin card payload |
| DoorbellPrompt | DoorbellService:99,149,202,389,421,436 | request/admitted/cancel payload |
| EventEnded | EventService:637 | event result payload |
| FounderArrived | GroupRewardService:125 | founder announcement payload |
| CriticVerdict | CriticService:528 | verdict and mutation summary |
