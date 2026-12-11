# 35. Security audit (docs/34 Track A), 2026-12-11

Written by the Duet Claude (cloud, no Studio) from reading the code on `claude/project-thread-5w0914`. Nothing here was
playtested. "Entry" means the handler itself checks it before calling the service; "svc" means the service function
does it. A dash means the check doesn't apply to that remote.

## A1. Every client→server remote

Every handler below rejects extra arguments (`select("#", ...) == 0`), rate-limits through `RemoteGuard.allow` or
`Validate.rateLimit`, and checks types with `Validate` (which refuses NaN and ±infinity). No remote takes an Instance.

| Remote | Handler | Args checked | Ownership | Distance | State | Rate /s | Afford | Verdict |
|---|---|---|---|---|---|---|---|---|
| RequestOpenBox | ShipmentService:561 | uid | svc (own inventory) | DeliveryPoint | svc (Unopened) | 3 | - | OK |
| RequestBuyCrate | ShipmentService:575 | config id | - | Supply counter | market hours, level, box cap | 3 | svc Spend | OK |
| RequestClaimFreeDelivery | ShipmentService:602 | none | - | DeliveryPoint | svc timer (CommitReward) | 2 | - | OK |
| RequestAnnounceFind | ShipmentService:621 | uid | own held finds only | - | held list | 5 | - | OK |
| RequestStartRestore | RestorationService:315 | uid, bench name | own plot's bench | bench | bench InUse, svc | 3 | - | OK |
| ReportStepComplete | RestorationService:340 | uid, step, score 0-100, session | session | - | step order, min time | 2 | - | **A1-3** score is the client's |
| RequestExitRestore | RestorationService:350 | uid, session | session | - | svc | 3 | - | OK |
| RequestPlaceDisplay | DisplayService:373 | uid, slot | svc | own shop | Restored, not stolen, not story | 4 | - | OK |
| RequestPlaceExhibit | DisplayService:387 | uid, slot | svc | own shop | Restored, not stolen | 4 | - | OK |
| RequestRemoveFromSlot | DisplayService:401 | kind, slot | own slots | own shop | reserved check | 4 | - | OK |
| RequestSetKeep | DisplayService:414 | slot, bool | own slots | own shop | svc | 4 | - | OK (was missing from the coverage test) |
| RequestDeclineCustomer | DisplayService:434 | slot | own slots | own shop | at-till check | 2 | - | OK |
| RequestQuickSell | InventoryService:382 | uid | - | - | always refused (notice only) | 3 | - | OK |
| RequestDisposeItems | InventoryService:392 | list of uids, capped | svc | - | Dirty only | 2 | - | OK |
| RequestBuyUpgrade | UpgradeService:156 | config id | - | decor counter | market hours, stock | 3 | svc | OK |
| RequestUnequipDecor | UpgradeService:186 | config id | owned decor only | - | - | 5 | - | OK |
| RequestVisit | ShopSocialService:195 | user id | - | - | restoring; **night** | 1 | - | **A1-1 fixed** |
| RequestSaveSettings | SettingsService:104 | known keys, booleans | - | - | - | 2 | - | OK |
| RequestTutorialStep | TutorialService:101 | step id | - | - | step proven by saved data; reward once | 2 | - | OK |
| RequestIntroBeat | IntroService:241 | beat 0..LAST | - | svc | order | 2 | - | OK |
| RequestGiveChange | CashierService:216 | integer 0..max | own till | counter | open till, one sale | 4 | - | **A1-4** (report) |
| RequestCloseCashier | CashierService:228 | none used | own till | - | - | 4 | - | OK |
| RequestTravel | TravelService:125 | place id | - | - | cooldown, seated, restoring | 2 | - | OK |
| RequestBuySkin / RequestBuyPaint / RequestBuyTheme | Skin/PaintService | config id | - | - | market hours, owned | 2 | svc | OK |
| RequestApplySkin / RequestApplyPaint / RequestApplyTheme | Skin/PaintService | kind, id | svc (owned) | - | - | 3-4 | - | OK |
| RequestSetWishlist | SkinService:471 | id, bool | - | - | - | 4 | - | OK |
| RequestPurchasePass / RequestPurchaseProduct | MonetizationService:629/639 | config key | - | - | prompt only, Roblox charges | 1 | Roblox | OK |
| RequestRedeemVoucher | MonetizationService:649 | skin id | svc (vouchers held) | - | tier, owned | 2 | voucher | OK |
| RequestSetVip | MonetizationService:665 | field, string | VIP pass | - | lists; custom title filtered | 3 | - | OK |
| RequestSetRide | MonetizationService:675 | ride pass id | svc (pass owned) | - | - | 3 | - | OK |
| RequestSetShopSound | MonetizationService:685 | kind, choice in list | svc | - | - | 3 | - | OK |
| RequestSaveLayout / SaveLayoutSlot / LoadLayoutSlot | LayoutService:401/428/439 | table cleaned / slot 1-4 | own plot | - | Edit mode is off (`Layout.ENABLED`) | 2 | - | OK |
| RequestDoorbell | DoorbellService:364 | user id | - | svc | night only, per-owner cooldown | 2 | - | OK |
| RequestDoorbellAnswer | DoorbellService:373 | user id, bool | own pending ring | - | expiry | 1 | - | OK |
| RequestKickVisitor | DoorbellService:409 | user id | own plot's guest | - | - | 1 | - | OK |
| RequestClaimDaily | DailyRewardService:96 | none | - | - | day (CommitReward) | 1 | - | OK |
| RequestClaimGroupReward | GroupRewardService:163 | none | - | - | member, once (CommitReward) | 1 | - | OK |
| RequestClaimPlaytimeReward | PlaytimeService:197 | index | - | - | time played, once a day (CommitReward) | 3 | - | OK |
| RequestDrinkPotion | PotionService:213 | kind (svc: known) | held count | - | running boost | 3 | - | OK |
| RequestGuessPrice | EventService:1060 | integer 0..maxGuess | - | - | Guess event on, once a round | 2 | - | OK |
| RequestSetTitle | ProgressionService:196 | title id | unlocked | - | - | 3 | - | OK |
| RequestClaimMilestone | ProgressionService:207 | level | level reached | - | marked before the grant | 2 | - | OK |
| RequestDropFavor | FavorService:348 | none | own favor | - | - | 1 | - | OK |
| RequestDoorVisitorChoice | DoorVisitorService:190 | visit id, choice | own visit | - | unanswered | 2 | - | OK |
| RequestAdminAction | AdminService:1137 | action, args | Config/Admins first | - | known action | 5 (own limiter) | - | OK |
| GetInitialState (function) | DataService:831 | none | own data | - | one call in flight | 2 | - | OK |

## A2. Admin and DevTools

- Panel (`AdminService.luau:1048`) and chat commands (`:997`) both check `Config/Admins` on the server before anything else.
- `DevTools` only exists in Studio (`DevTools.luau:769`), as a BindableFunction in ServerStorage. No remote reaches it.

## A3. Money, items and XP

Cash, crates and potions are granted only by server code. Daily, playtime, group, offline earnings, free delivery and
Robux cash or potion packs all go through `DataService.CommitReward`. Milestones (`ProgressionService.luau:112`) and the
tutorial (`TutorialService.luau:34`) mark "claimed" before they grant. Likes are saved per day and capped. Favors keep
their PerDay limit. A Tanod claim charges once per item. No double-claim found.

## A4. Robux

- Repeat receipts don't grant twice: the purchase id is saved with the grant (`receipts`, last 30; vouchers keep their
  own list). Tips and paints are safe to repeat.
- **A4-1:** `PurchaseGranted` is returned once the in-memory profile holds the grant, not after ProfileStore has written
  it. If the server crashes in that gap, Roblox has charged and the grant is lost. The usual fix is to wait for the
  profile save before returning `PurchaseGranted`. **Fixed 2026-12-11 (Ace OK):** `DataService.ConfirmSaved` waits for a
  ProfileStore save holding the grant; otherwise `NotProcessedYet`. See STATUS 2026-12-11.

## A5. Server load

Every per-player table in `Server/` is cleared on PlayerRemoving. Every `while true` loop waits. `thanked` in
MonetizationService (one entry per purchase id, per server) was never cleared (A5-1); since 2026-12-11 it is kept per
player and cleared on PlayerRemoving.
