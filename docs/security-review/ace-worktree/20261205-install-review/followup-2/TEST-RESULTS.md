# Detached Studio results

Dusty Finds: Restore & Sell (113871213495650), Edit mode. Every suite used freshly allocated ModuleScripts in an unparented hierarchy. Runner adapters isolated service and config imports, fake players and clocks, fake remotes, in-memory profiles and a fake MarketplaceService. The supplied MonetizationCheck source differs in exactly its cap assertion. Its external runner supplies the new receipt API by connecting a fake profile to the candidate DataService and uses an immediate copied snapshot for the legacy test's save behavior. The separate receipt fixture covers delayed, failed and interrupted saves. Existing RestorationCheck expectations were left unchanged.

## New score fixture

Installed timing-only baseline, 6/14

```text
FAIL perfect claim at the minimum is capped | 100
PASS first step cannot be accepted twice | wrongStep
FAIL above-ceiling final claim is capped | 100
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
PASS legitimate 82-point Wipe at the configured 3.00-second minimum keeps its score | 82
FAIL four-step recipe caps fake perfect claim on step 1 | 100
FAIL four-step recipe caps fake perfect claim on step 2 | 100
FAIL four-step recipe caps fake perfect claim on step 3 | 100
FAIL four-step recipe caps fake perfect claim on step 4 | 100
FAIL four minimum-time steps average 83, below 100 | 100
FAIL equal extra time is evaluated against each step's own minimum | 100, 100, 100, 100
```

Revised candidate, 14/14

```text
PASS perfect claim at the minimum is capped | 83
PASS first step cannot be accepted twice | wrongStep
PASS above-ceiling final claim is capped | 88
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
PASS legitimate 82-point Wipe at the configured 3.00-second minimum keeps its score | 82
PASS four-step recipe caps fake perfect claim on step 1 | 83
PASS four-step recipe caps fake perfect claim on step 2 | 83
PASS four-step recipe caps fake perfect claim on step 3 | 83
PASS four-step recipe caps fake perfect claim on step 4 | 83
PASS four minimum-time steps average 83, below 100 | 83
PASS equal extra time is evaluated against each step's own minimum | 88, 87, 88, 100
```


## New receipt fixture
### installed

```text
FAIL normal voucher grants only after the snapshot contains value and receipt
PASS retried durable receipt does not grant or save twice
FAIL save error returns pending without a durable grant
FAIL retry after failed save persists the original grant exactly once
PASS inactive profile refuses the grant
FAIL crash window leaves both marker and paint outside the saved snapshot
FAIL retry after crash saves paint and marker together
FAIL receipt older than 20 newer purchases still deduplicates
FAIL voucher and paid-paint PurchaseIds share one saved list
FAIL receipt history stays at 100 and evicts the oldest saved marker
```

### dedicated

```text
PASS normal voucher grants only after the snapshot contains value and receipt
PASS retried durable receipt does not grant or save twice
PASS save error returns pending without a durable grant
PASS retry after failed save persists the original grant exactly once
PASS inactive profile refuses the grant
PASS crash window leaves both marker and paint outside the saved snapshot
PASS retry after crash saves paint and marker together
PASS receipt older than 20 newer purchases still deduplicates
PASS voucher and paid-paint PurchaseIds share one saved list
PASS receipt history stays at 100 and evicts the oldest saved marker
PASS v14 migration retains the legacy receipt and voucher balance
PASS saved v14 marker is recognized before first v15 save
PASS v15 persists new markers in receipts and preserves old markers
PASS dedicated history is absent from client snapshot
```

### shared

```text
PASS normal voucher grants only after the snapshot contains value and receipt
PASS retried durable receipt does not grant or save twice
PASS save error returns pending without a durable grant
PASS retry after failed save persists the original grant exactly once
PASS inactive profile refuses the grant
PASS crash window leaves both marker and paint outside the saved snapshot
PASS retry after crash saves paint and marker together
PASS receipt older than 20 newer purchases still deduplicates
PASS voucher and paid-paint PurchaseIds share one saved list
PASS receipt history stays at 100 and evicts the oldest saved marker
```


## Existing project suites
### HaggleCheck

```text
PASS quote uses round-half-up cashier rounding
PASS all type defaults match the existing factor
PASS exact decline threshold stays at full price without tip
PASS one decision per offer
PASS other shop cannot answer the offer and its own offer is intact
PASS non-front action is rejected
PASS below the Teen threshold leaves once
PASS stale action cannot resolve successor offer
PASS refusal releases the reservation and advances the next index once
PASS changed price replaces quote and rejects old action
PASS accept applies only the server-held discount
PASS expiry invalidates pending offer before deciding
PASS no checkout or payout on haggle decisions
```

### CashierCheck

```text
PASS bills are 1, 5, 10, 20, 50
PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)
PASS fast window is a few seconds
PASS angry penalty is negative and small
PASS at least 2 mistakes before angry
PASS right + fast, first try = done, fast bonus, Delighted
PASS right at exactly the fast limit still counts as fast
PASS right but slow, first try = done, +10%, Happy
PASS right after a mistake (even fast) = done, no bonus, Upset
PASS first wrong = not done, Upset, 1 mistake, no fraction
PASS the last allowed wrong = done, penalty, Angry
PASS being slow never makes a wrong answer right
PASS $40 fast = +$10
PASS $40 right = +$4
PASS $40 upset = +$0
PASS $40 angry = -$4 (pays $36)
PASS style: no skin gives the default register (plain)
PASS style: a non-cashier skin gives the default register
PASS style: all 27 cashier skins resolve to a full palette
PASS style: every tier is a known one
PASS style: Mythic counters get the mythic tier
PASS style: the Relic counter gets the rune tier
PASS style: a Legendary counter gets at least shine
PASS style: every theme pack counter has the theme tier
PASS style: a Common counter stays plain
```

### PatienceCheck

```text
[PatienceCheck] PASS calm at first queue wait
[PatienceCheck] PASS fidget threshold
[PatienceCheck] PASS walking and browsing pause
[PatienceCheck] PASS irritated threshold
[PatienceCheck] PASS queue advancement pauses then resumes the same budget
[PatienceCheck] PASS expiry requests one impatient Leave
[PatienceCheck] PASS expiry cannot fire twice
[PatienceCheck] PASS open service pauses just before expiry
[PatienceCheck] PASS just served is absent even before removal callback
[PatienceCheck] PASS other shop with same id is independent
[PatienceCheck] PASS mid-wait removal cancels stale tick
[PatienceCheck] PASS open and close between polls charges only waiting
[PatienceCheck] PASS mid-interval opening charges prior wait only
[PatienceCheck] PASS mid-interval closing resumes exact waiting
[PatienceCheck] PASS service before deadline starts
[PatienceCheck] PASS service spanning deadline prevents expiry
[PatienceCheck] PASS opening at deadline is refused before cashier opens
[PatienceCheck] PASS destroy fixture starts second in queue
[PatienceCheck] PASS destroy requests Leave via waiting tick
[PatienceCheck] PASS destroy advances next customer exactly once
[PatienceCheck] PASS reparent fixture starts second in queue
[PatienceCheck] PASS reparent requests Leave via waiting tick
[PatienceCheck] PASS reparent advances next customer exactly once
[PatienceCheck] 23 passed, 0 failed
```

### CashierIntegration

```text
PASS integration fixture line 79
PASS integration fixture line 29
PASS integration fixture line 81
PASS integration fixture line 82
PASS integration fixture line 69
PASS integration fixture line 84
PASS integration fixture line 85
PASS integration fixture line 89
PASS integration fixture line 90
PASS integration fixture line 29
PASS integration fixture line 93
PASS integration fixture line 69
PASS integration fixture line 97
PASS integration fixture line 98
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 120
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 29
PASS integration fixture line 114
PASS integration fixture line 115
PASS integration fixture line 116
PASS integration fixture line 117
PASS integration fixture line 123
PASS integration fixture line 124
PASS integration fixture line 125
PASS integration fixture line 127
PASS integration fixture line 134
PASS integration fixture line 137
PASS integration fixture line 138
PASS integration fixture line 141
```

### ReviewCheck

```text
PASS filters excluded terminal reasons
PASS paid reviews fail closed without a trusted final mood
PASS fake terminal hook maps Upset to neutral
PASS fake terminal hook maps Happy to praise
PASS fake terminal hook maps Delighted to praise
PASS fake terminal hook maps Angry to complaint
PASS same terminal visit records once
PASS pathBlocked uses global outcome fallback
PASS shops are independent and refusal is a complaint
PASS history caps at ten and evicts oldest
PASS trusted getter returns detached entries
PASS owner departure clears only their history
PASS terminal review publishes text and 2.5-second expiry
PASS owner sees review and visitor does not
PASS review expires exactly at deadline
PASS already-destroyed rig records history only
```

### CustomerQueueCheck

```text
PASS retry succeeds without Leave
PASS failed visit stops after two attempts
PASS failed visit requests exactly one normal Leave for its reservation
PASS next customer and second shop remain untouched
PASS blocked exit stops without a second Leave
PASS removal during path computation cancels without retry or Leave
PASS a removed visit cannot start another walk
PASS first spot is the till marker
PASS six queue spots stay spaced behind the till
PASS rotation reverses the line in the neighboring shop
PASS line: places 1 and 2 stand straight behind the till
PASS line: without a bench, place 3 bends sideways towards the door
PASS line: place 4 keeps going that way
PASS line: place 3 sits on the seat nearest the line
PASS line: place 4 sits on the other seat
PASS line: a sitter walks to just in front of its seat, on the floor
PASS line: with the bench, place 5 stands in the bent line's first spot
PASS the first customer takes the spot it chose
PASS the second customer is nudged off the same spot
PASS a freed spot can be taken again
PASS another shop's customers do not block this spot
PASS missing till marker has no queue point
```


## Related project suites
### monInstalled · 89 pass, 0 fail

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```

### monShared · 89 pass, 0 fail

```text
PASS config: pass and product ids are unique and indexed
PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one
PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints
PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)
PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)
PASS config: a theme pass grants only paints and skins that are marked with that pass
PASS config: the approved passes exist
PASS config: Big Storage gives the approved +16 slots
PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it
PASS config: VIP choice lists are filled
PASS themes: pass-only skins never appear in the stock roll
PASS prompt: an unknown pass or a non-string key is refused
PASS prompt: a pass opens Roblox's purchase window
PASS prompt: a pass not created on Roblox yet is refused as comingSoon
PASS prompt: a tip opens the product window
PASS prompt: an unknown product is refused
PASS set theme: no piece of the set = refused, no window
PASS set theme: 1 piece = the Robux window opens
PASS set theme: all 3 pieces = refused (claim it free instead)
PASS owns: nothing at the start
PASS purchase finished but Roblox does not show it as owned: nothing is granted
PASS purchase window closed without buying: nothing is granted
PASS purchase finished and Roblox confirms: the pass is saved
PASS prompt: an owned pass can't be bought twice
PASS grant: an unknown pass is refused
PASS grant: granting twice is harmless
PASS grant: a failed save is refused
PASS grant: a player with no data is refused
PASS themes: the Arcade pass gives its paints and skins
PASS themes: another theme's items are not given
PASS bundle: it owns itself and every included pass, with all their paints and skins
PASS bundle: passes outside it are not given
PASS bundle: granting it twice is harmless
PASS re-check: passes Roblox says you own are restored on join
PASS receipt: a tip is granted (thank-you only, nothing else changes)
PASS receipt: the same purchase again is still granted, never double-processed
PASS receipt: a player who left is retried later
PASS receipt: a product that isn't ours is not consumed
PASS premium: a premium paint opens the product window
PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)
PASS premium: the receipt saves the paint for good, then confirms
PASS premium: the same receipt twice is harmless
PASS premium: a paint you already own is never prompted (no double charge)
PASS premium: a set gives every paint in it
PASS premium: a set is not prompted once everything in it is owned
PASS premium: a premium receipt for a player who left is retried later
PASS voucher: the product window opens
PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)
PASS voucher: the receipt saves one voucher of the tier, then confirms
PASS voucher: the same receipt twice gives only ONE voucher
PASS voucher: a second purchase is a second voucher
PASS voucher: a Legendary voucher is its own count
PASS voucher: a receipt for a player who left is retried later
PASS voucher: only the last receipt ids are remembered (the list stays short)
PASS voucher: the test skins are the rarities they should be
PASS redeem: an unknown skin and a non-string are refused
PASS redeem: a Rare skin can't be bought with a voucher
PASS redeem: a theme (pass) skin can't be bought with a voucher
PASS redeem: a failed save keeps the voucher and gives nothing
PASS redeem: an Epic voucher gives the chosen Epic skin and is used up
PASS redeem: with no voucher left the next Epic skin is refused
PASS redeem: a skin you already own is refused and the voucher is kept
PASS redeem: a Legendary voucher gives a Legendary skin
PASS redeem: an Epic voucher can't be spent on a Legendary skin
PASS redeem: a player with no data is refused
PASS vip: choices need the VIP pass
PASS vip: a pet from the list is saved
PASS vip: a pet that isn't in the list is refused
PASS vip: pet colour and aura style from the lists are saved
PASS vip: an unknown aura style or field is refused
PASS vip: a non-string value is refused
PASS vip: a preset title is saved
PASS vip: a title that is too long is refused
PASS vip: a title with odd characters is refused
PASS vip: an empty custom title (spaces only) is refused
PASS vip: "" clears a choice
PASS vip: a failed save is refused
PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both
PASS slots: saving without a pass is refused
PASS slots: with the pass, slot 1 keeps a copy of the saved layout
PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots
PASS slots: VIP adds a 4th slot
PASS slots: an empty (default) shop can be saved too
PASS slots: using an empty slot is refused
PASS slots: using a slot you can't have is refused
PASS slots: without the pass nothing can be used (even a saved slot)
PASS slots: a failed save is refused
PASS slots: a profile without the slots field is refused safely
PASS themes: a theme paint can't be bought with cash
```

### restInstalled · 53 pass, 0 fail

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
PASS report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
PASS finish: average 80 gives 2 stars
PASS finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
PASS finish: stats.restored is 1 and collection has best stars 2
PASS finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
PASS quality: all 100 -> 3 stars
PASS quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

### restCandidate · 45 pass, 8 fail

```text
PASS start: Dirty item becomes InProgress, session opens at step 1
PASS start: recipe has the 5 TinRobot steps
PASS start: a second start is refused while restoring
PASS start: unknown uid refused
PASS start: an Unopened box can't be restored
PASS start: a Restored item can't be restored again
PASS start: bad bench names refused
PASS start: Bench2 needs the Back Room
PASS start: Bench2 works once the Back Room is owned
PASS report: no active session for another uid
PASS report: wrong step index refused (2 while on 1)
PASS report: fractional / nil step index refused
PASS report: bad scores refused
PASS report: Wipe in 2.9 s is too fast
FAIL report: Wipe at exactly 3 s is accepted, score clamped to 100
PASS report: progress is saved in the item (stepIndex 2)
PASS report: the same step can't be reported twice
PASS report: Scrape needs 4 s from the previous step
PASS report: negative score is clamped to 0
PASS exit: wrong uid refused, right uid ends the session
PASS exit: reporting after exit has no session
PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)
PASS resume: starts again at step 3
FAIL finish: average 80 gives 2 stars -> 1
FAIL finish: item is Restored with 2 stars and 5 scores
PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)
FAIL finish: stats.restored is 1 and collection has best stars 2
FAIL finish: value shown = sellPrice 2 stars ($180)
PASS finish: the session is closed
FAIL quality: all 100 -> 3 stars
FAIL quality: all 90 -> 3 stars
PASS quality: all 89 -> 2 stars
PASS quality: all 70 -> 2 stars
PASS quality: all 69 -> 1 star
PASS quality: all 0 -> 1 star
PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars
PASS tools: bonus is capped at +10 (average 59 stays 1 star)
PASS tools: level 1 tools add nothing (average 60 stays 1 star)
FAIL golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3) -> 540
PASS XP: tier 2 Common gives 10 x 2 = 20 XP
PASS session: start returns a session id
PASS session: a wrong or missing id is refused as staleSession
PASS session: a new session gets a new id; the old id is stale
PASS save fails mid-recipe: refused with saveFailed
PASS save fails mid-recipe: session stays on step 1
PASS save fails mid-recipe: the same step works on retry
PASS save fails: an extra score may be saved in the item
PASS resume trims the unfinished step's score
PASS final save fails: saveFailed, nothing awarded
PASS final save fails: item is still InProgress and the session is open
PASS final step works on retry: Restored once, stats paid once
PASS a Restored item can't be started again (no double reward)
PASS report after the item is done has no session
```

