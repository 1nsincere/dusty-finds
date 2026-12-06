# Detached fixture results

New ModuleScript instances were created for each run inside detached hierarchies, so cached requires of live modules or earlier runs were not used. The fixtures used fake players, clock, transport and in-memory data as applicable. The ProfileStore fixture runs the exact two warning bodies in a detached module without loading the live package. No Play or production initialization was run. The first result for each focused fixture below is the original-source run. The original ReviewCheck expects the old public attributes and does not provide the recipient inbox, so its two failures remain visible.

## snapshot-baseline

```json
{
  "hashes": {
    "DataService": "A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53"
  },
  "checks": [
    "PASS all currently consumed roots survive bootstrap",
    "FAIL unknown saved root and unknown snapshot extra never leave the server",
    "FAIL nested private markers and fields are removed",
    "FAIL layout slots expose occupancy only",
    "FAIL whole and leaf deltas cannot publish receipt history or arbitrary extras",
    "PASS deletion and legitimate leaf deltas preserve their wire paths",
    "FAIL Studio warns if a required client root is missing",
    "PASS non-Studio missing field does not warn"
  ]
}
```

## snapshot-candidate

```json
{
  "hashes": {
    "DataService": "90F2CFEB6ABF166622A3488A965BF105163083E8C5F2EB5F6458DFD16E635294"
  },
  "checks": [
    "PASS all currently consumed roots survive bootstrap",
    "PASS unknown saved root and unknown snapshot extra never leave the server",
    "PASS nested private markers and fields are removed",
    "PASS layout slots expose occupancy only",
    "PASS whole and leaf deltas cannot publish receipt history or arbitrary extras",
    "PASS deletion and legitimate leaf deltas preserve their wire paths",
    "PASS Studio warns if a required client root is missing",
    "PASS non-Studio missing field does not warn"
  ]
}
```

## npc-baseline

```json
{
  "hashes": {
    "CustomerUIController": "F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D",
    "CustomerNpcService": "187C2BF2EEB312D1B801C099474CBF9D5ECB9B474CD14AAE3EBD7CD60D703292"
  },
  "checks": [
    "FAIL public rig has no quote or review for visitor inspection",
    "FAIL only the owner receives quote and review metadata",
    "PASS owner UI sees its quote and visitor UI sees none",
    "PASS owner UI sees its review and visitor UI sees none",
    "PASS expiry and review history retain existing behavior",
    "PASS clearing the quote removes private metadata"
  ]
}
```

## npc-candidate

```json
{
  "hashes": {
    "CustomerUIController": "973F4F94444D8FEA061A05DB24FA665CC9D677155861DEF896B3E59EE3E2A8D3",
    "CustomerNpcService": "60D94AFD145F2D5A89FC6547F89B7598457263AD788BD16AB84BD605135A8151"
  },
  "checks": [
    "PASS public rig has no quote or review for visitor inspection",
    "PASS only the owner receives quote and review metadata",
    "PASS owner UI sees its quote and visitor UI sees none",
    "PASS owner UI sees its review and visitor UI sees none",
    "PASS expiry and review history retain existing behavior",
    "PASS clearing the quote removes private metadata"
  ]
}
```

## logs-baseline

```json
{
  "hashes": {
    "ProfileStore": "AD43737203688B8E88CAB34EBE8C483000C157E53BFB41E35F1B49EE89D0C95F"
  },
  "checks": [
    "FAIL ProfileStore emits only generic error and overwrite messages",
    "PASS diagnostic signals retain their existing internal payloads"
  ]
}
```

## logs-candidate

```json
{
  "hashes": {
    "ProfileStore": "DAABC74014F702F46A00BF2C4C2E12A8FFEA332C6A98A4D321FB843249424599"
  },
  "checks": [
    "PASS ProfileStore emits only generic error and overwrite messages",
    "PASS diagnostic signals retain their existing internal payloads"
  ]
}
```

## six-baseline

```json
{
  "HaggleCheck": {
    "ok": true,
    "lines": [],
    "r1": [
      "PASS quote uses round-half-up cashier rounding",
      "PASS all type defaults match the existing factor",
      "PASS exact decline threshold stays at full price without tip",
      "PASS one decision per offer",
      "PASS other shop cannot answer the offer and its own offer is intact",
      "PASS non-front action is rejected",
      "PASS below the Teen threshold leaves once",
      "PASS stale action cannot resolve successor offer",
      "PASS refusal releases the reservation and advances the next index once",
      "PASS changed price replaces quote and rejects old action",
      "PASS accept applies only the server-held discount",
      "PASS expiry invalidates pending offer before deciding",
      "PASS no checkout or payout on haggle decisions"
    ],
    "r2": 13,
    "r3": 0
  },
  "CashierCheck": {
    "ok": true,
    "lines": [
      "[CashierCheck] 25 passed, 0 failed"
    ],
    "r1": [
      "PASS bills are 1, 5, 10, 20, 50",
      "PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)",
      "PASS fast window is a few seconds",
      "PASS angry penalty is negative and small",
      "PASS at least 2 mistakes before angry",
      "PASS right + fast, first try = done, fast bonus, Delighted",
      "PASS right at exactly the fast limit still counts as fast",
      "PASS right but slow, first try = done, +10%, Happy",
      "PASS right after a mistake (even fast) = done, no bonus, Upset",
      "PASS first wrong = not done, Upset, 1 mistake, no fraction",
      "PASS the last allowed wrong = done, penalty, Angry",
      "PASS being slow never makes a wrong answer right",
      "PASS $40 fast = +$10",
      "PASS $40 right = +$4",
      "PASS $40 upset = +$0",
      "PASS $40 angry = -$4 (pays $36)",
      "PASS style: no skin gives the default register (plain)",
      "PASS style: a non-cashier skin gives the default register",
      "PASS style: all 27 cashier skins resolve to a full palette",
      "PASS style: every tier is a known one",
      "PASS style: Mythic counters get the mythic tier",
      "PASS style: the Relic counter gets the rune tier",
      "PASS style: a Legendary counter gets at least shine",
      "PASS style: every theme pack counter has the theme tier",
      "PASS style: a Common counter stays plain"
    ],
    "r2": 25,
    "r3": 0
  },
  "PatienceCheck": {
    "ok": true,
    "lines": [
      "[PatienceCheck] PASS calm at first queue wait",
      "[PatienceCheck] PASS fidget threshold",
      "[PatienceCheck] PASS walking and browsing pause",
      "[PatienceCheck] PASS irritated threshold",
      "[PatienceCheck] PASS queue advancement pauses then resumes the same budget",
      "[PatienceCheck] PASS expiry requests one impatient Leave",
      "[PatienceCheck] PASS expiry cannot fire twice",
      "[PatienceCheck] PASS open service pauses just before expiry",
      "[PatienceCheck] PASS just served is absent even before removal callback",
      "[PatienceCheck] PASS other shop with same id is independent",
      "[PatienceCheck] PASS mid-wait removal cancels stale tick",
      "[PatienceCheck] PASS open and close between polls charges only waiting",
      "[PatienceCheck] PASS mid-interval opening charges prior wait only",
      "[PatienceCheck] PASS mid-interval closing resumes exact waiting",
      "[PatienceCheck] PASS service before deadline starts",
      "[PatienceCheck] PASS service spanning deadline prevents expiry",
      "[PatienceCheck] PASS opening at deadline is refused before cashier opens",
      "[PatienceCheck] PASS destroy fixture starts second in queue",
      "[PatienceCheck] PASS destroy requests Leave via waiting tick",
      "[PatienceCheck] PASS destroy advances next customer exactly once",
      "[PatienceCheck] PASS reparent fixture starts second in queue",
      "[PatienceCheck] PASS reparent requests Leave via waiting tick",
      "[PatienceCheck] PASS reparent advances next customer exactly once",
      "[PatienceCheck] 23 passed, 0 failed"
    ],
    "r1": 23,
    "r2": 0
  },
  "CashierIntegration": {
    "ok": true,
    "lines": [
      "PASS integration fixture line 79",
      "PASS integration fixture line 29",
      "PASS integration fixture line 81",
      "PASS integration fixture line 82",
      "PASS integration fixture line 69",
      "PASS integration fixture line 84",
      "PASS integration fixture line 85",
      "PASS integration fixture line 89",
      "PASS integration fixture line 90",
      "PASS integration fixture line 29",
      "PASS integration fixture line 93",
      "PASS integration fixture line 69",
      "PASS integration fixture line 97",
      "PASS integration fixture line 98",
      "PASS integration fixture line 114",
      "PASS integration fixture line 115",
      "PASS integration fixture line 116",
      "PASS integration fixture line 117",
      "PASS integration fixture line 120",
      "PASS integration fixture line 127",
      "PASS integration fixture line 29",
      "PASS integration fixture line 114",
      "PASS integration fixture line 115",
      "PASS integration fixture line 116",
      "PASS integration fixture line 117",
      "PASS integration fixture line 123",
      "PASS integration fixture line 124",
      "PASS integration fixture line 125",
      "PASS integration fixture line 127",
      "PASS integration fixture line 29",
      "PASS integration fixture line 114",
      "PASS integration fixture line 115",
      "PASS integration fixture line 116",
      "PASS integration fixture line 117",
      "PASS integration fixture line 123",
      "PASS integration fixture line 124",
      "PASS integration fixture line 125",
      "PASS integration fixture line 127",
      "PASS integration fixture line 134",
      "PASS integration fixture line 137",
      "PASS integration fixture line 138",
      "PASS integration fixture line 141"
    ]
  },
  "ReviewCheck": {
    "ok": true,
    "lines": [],
    "r1": [
      "PASS filters excluded terminal reasons",
      "PASS paid reviews fail closed without a trusted final mood",
      "PASS fake terminal hook maps Upset to neutral",
      "PASS fake terminal hook maps Happy to praise",
      "PASS fake terminal hook maps Delighted to praise",
      "PASS fake terminal hook maps Angry to complaint",
      "PASS same terminal visit records once",
      "PASS pathBlocked uses global outcome fallback",
      "PASS shops are independent and refusal is a complaint",
      "PASS history caps at ten and evicts oldest",
      "PASS trusted getter returns detached entries",
      "PASS owner departure clears only their history",
      "PASS terminal review publishes text and 2.5-second expiry",
      "PASS owner sees review and visitor does not",
      "PASS review expires exactly at deadline",
      "PASS already-destroyed rig records history only"
    ],
    "r2": 16,
    "r3": 0
  },
  "CustomerQueueCheck": {
    "ok": true,
    "lines": [
      "[CustomerQueueCheck] PASS retry succeeds without Leave",
      "[CustomerQueueCheck] PASS failed visit stops after two attempts",
      "[CustomerQueueCheck] PASS failed visit requests exactly one normal Leave for its reservation",
      "[CustomerQueueCheck] PASS next customer and second shop remain untouched",
      "[CustomerQueueCheck] PASS blocked exit stops without a second Leave",
      "[CustomerQueueCheck] PASS removal during path computation cancels without retry or Leave",
      "[CustomerQueueCheck] PASS a removed visit cannot start another walk",
      "[CustomerQueueCheck] PASS first spot is the till marker",
      "[CustomerQueueCheck] PASS six queue spots stay spaced behind the till",
      "[CustomerQueueCheck] PASS rotation reverses the line in the neighboring shop",
      "[CustomerQueueCheck] PASS line: places 1 and 2 stand straight behind the till",
      "[CustomerQueueCheck] PASS line: without a bench, place 3 bends sideways towards the door",
      "[CustomerQueueCheck] PASS line: place 4 keeps going that way",
      "[CustomerQueueCheck] PASS line: place 3 sits on the seat nearest the line",
      "[CustomerQueueCheck] PASS line: place 4 sits on the other seat",
      "[CustomerQueueCheck] PASS line: a sitter walks to just in front of its seat, on the floor",
      "[CustomerQueueCheck] PASS line: with the bench, place 5 stands in the bent line's first spot",
      "[CustomerQueueCheck] PASS the first customer takes the spot it chose",
      "[CustomerQueueCheck] PASS the second customer is nudged off the same spot",
      "[CustomerQueueCheck] PASS a freed spot can be taken again",
      "[CustomerQueueCheck] PASS another shop's customers do not block this spot",
      "[CustomerQueueCheck] PASS missing till marker has no queue point",
      "[CustomerQueueCheck] 22 passed; 0 failed"
    ],
    "r1": [
      "PASS retry succeeds without Leave",
      "PASS failed visit stops after two attempts",
      "PASS failed visit requests exactly one normal Leave for its reservation",
      "PASS next customer and second shop remain untouched",
      "PASS blocked exit stops without a second Leave",
      "PASS removal during path computation cancels without retry or Leave",
      "PASS a removed visit cannot start another walk",
      "PASS first spot is the till marker",
      "PASS six queue spots stay spaced behind the till",
      "PASS rotation reverses the line in the neighboring shop",
      "PASS line: places 1 and 2 stand straight behind the till",
      "PASS line: without a bench, place 3 bends sideways towards the door",
      "PASS line: place 4 keeps going that way",
      "PASS line: place 3 sits on the seat nearest the line",
      "PASS line: place 4 sits on the other seat",
      "PASS line: a sitter walks to just in front of its seat, on the floor",
      "PASS line: with the bench, place 5 stands in the bent line's first spot",
      "PASS the first customer takes the spot it chose",
      "PASS the second customer is nudged off the same spot",
      "PASS a freed spot can be taken again",
      "PASS another shop's customers do not block this spot",
      "PASS missing till marker has no queue point"
    ],
    "r2": 22,
    "r3": 0
  }
}
```

## six-candidate

```json
{
  "HaggleCheck": {
    "ok": true,
    "lines": [],
    "r1": [
      "PASS quote uses round-half-up cashier rounding",
      "PASS all type defaults match the existing factor",
      "PASS exact decline threshold stays at full price without tip",
      "PASS one decision per offer",
      "PASS other shop cannot answer the offer and its own offer is intact",
      "PASS non-front action is rejected",
      "PASS below the Teen threshold leaves once",
      "PASS stale action cannot resolve successor offer",
      "PASS refusal releases the reservation and advances the next index once",
      "PASS changed price replaces quote and rejects old action",
      "PASS accept applies only the server-held discount",
      "PASS expiry invalidates pending offer before deciding",
      "PASS no checkout or payout on haggle decisions"
    ],
    "r2": 13,
    "r3": 0
  },
  "CashierCheck": {
    "ok": true,
    "lines": [
      "[CashierCheck] 25 passed, 0 failed"
    ],
    "r1": [
      "PASS bills are 1, 5, 10, 20, 50",
      "PASS fast bonus (+25%) is bigger than the normal checkout bonus (+10%)",
      "PASS fast window is a few seconds",
      "PASS angry penalty is negative and small",
      "PASS at least 2 mistakes before angry",
      "PASS right + fast, first try = done, fast bonus, Delighted",
      "PASS right at exactly the fast limit still counts as fast",
      "PASS right but slow, first try = done, +10%, Happy",
      "PASS right after a mistake (even fast) = done, no bonus, Upset",
      "PASS first wrong = not done, Upset, 1 mistake, no fraction",
      "PASS the last allowed wrong = done, penalty, Angry",
      "PASS being slow never makes a wrong answer right",
      "PASS $40 fast = +$10",
      "PASS $40 right = +$4",
      "PASS $40 upset = +$0",
      "PASS $40 angry = -$4 (pays $36)",
      "PASS style: no skin gives the default register (plain)",
      "PASS style: a non-cashier skin gives the default register",
      "PASS style: all 27 cashier skins resolve to a full palette",
      "PASS style: every tier is a known one",
      "PASS style: Mythic counters get the mythic tier",
      "PASS style: the Relic counter gets the rune tier",
      "PASS style: a Legendary counter gets at least shine",
      "PASS style: every theme pack counter has the theme tier",
      "PASS style: a Common counter stays plain"
    ],
    "r2": 25,
    "r3": 0
  },
  "PatienceCheck": {
    "ok": true,
    "lines": [
      "[PatienceCheck] PASS calm at first queue wait",
      "[PatienceCheck] PASS fidget threshold",
      "[PatienceCheck] PASS walking and browsing pause",
      "[PatienceCheck] PASS irritated threshold",
      "[PatienceCheck] PASS queue advancement pauses then resumes the same budget",
      "[PatienceCheck] PASS expiry requests one impatient Leave",
      "[PatienceCheck] PASS expiry cannot fire twice",
      "[PatienceCheck] PASS open service pauses just before expiry",
      "[PatienceCheck] PASS just served is absent even before removal callback",
      "[PatienceCheck] PASS other shop with same id is independent",
      "[PatienceCheck] PASS mid-wait removal cancels stale tick",
      "[PatienceCheck] PASS open and close between polls charges only waiting",
      "[PatienceCheck] PASS mid-interval opening charges prior wait only",
      "[PatienceCheck] PASS mid-interval closing resumes exact waiting",
      "[PatienceCheck] PASS service before deadline starts",
      "[PatienceCheck] PASS service spanning deadline prevents expiry",
      "[PatienceCheck] PASS opening at deadline is refused before cashier opens",
      "[PatienceCheck] PASS destroy fixture starts second in queue",
      "[PatienceCheck] PASS destroy requests Leave via waiting tick",
      "[PatienceCheck] PASS destroy advances next customer exactly once",
      "[PatienceCheck] PASS reparent fixture starts second in queue",
      "[PatienceCheck] PASS reparent requests Leave via waiting tick",
      "[PatienceCheck] PASS reparent advances next customer exactly once",
      "[PatienceCheck] 23 passed, 0 failed"
    ],
    "r1": 23,
    "r2": 0
  },
  "CashierIntegration": {
    "ok": true,
    "lines": [
      "PASS integration fixture line 79",
      "PASS integration fixture line 29",
      "PASS integration fixture line 81",
      "PASS integration fixture line 82",
      "PASS integration fixture line 69",
      "PASS integration fixture line 84",
      "PASS integration fixture line 85",
      "PASS integration fixture line 89",
      "PASS integration fixture line 90",
      "PASS integration fixture line 29",
      "PASS integration fixture line 93",
      "PASS integration fixture line 69",
      "PASS integration fixture line 97",
      "PASS integration fixture line 98",
      "PASS integration fixture line 114",
      "PASS integration fixture line 115",
      "PASS integration fixture line 116",
      "PASS integration fixture line 117",
      "PASS integration fixture line 120",
      "PASS integration fixture line 127",
      "PASS integration fixture line 29",
      "PASS integration fixture line 114",
      "PASS integration fixture line 115",
      "PASS integration fixture line 116",
      "PASS integration fixture line 117",
      "PASS integration fixture line 123",
      "PASS integration fixture line 124",
      "PASS integration fixture line 125",
      "PASS integration fixture line 127",
      "PASS integration fixture line 29",
      "PASS integration fixture line 114",
      "PASS integration fixture line 115",
      "PASS integration fixture line 116",
      "PASS integration fixture line 117",
      "PASS integration fixture line 123",
      "PASS integration fixture line 124",
      "PASS integration fixture line 125",
      "PASS integration fixture line 127",
      "PASS integration fixture line 134",
      "PASS integration fixture line 137",
      "PASS integration fixture line 138",
      "PASS integration fixture line 141"
    ]
  },
  "ReviewCheck": {
    "ok": true,
    "lines": [],
    "r1": [
      "PASS filters excluded terminal reasons",
      "PASS paid reviews fail closed without a trusted final mood",
      "PASS fake terminal hook maps Upset to neutral",
      "PASS fake terminal hook maps Happy to praise",
      "PASS fake terminal hook maps Delighted to praise",
      "PASS fake terminal hook maps Angry to complaint",
      "PASS same terminal visit records once",
      "PASS pathBlocked uses global outcome fallback",
      "PASS shops are independent and refusal is a complaint",
      "PASS history caps at ten and evicts oldest",
      "PASS trusted getter returns detached entries",
      "PASS owner departure clears only their history",
      "FAIL terminal review publishes text and 2.5-second expiry",
      "PASS owner sees review and visitor does not",
      "FAIL review expires exactly at deadline",
      "PASS already-destroyed rig records history only"
    ],
    "r2": 14,
    "r3": 2
  },
  "CustomerQueueCheck": {
    "ok": true,
    "lines": [
      "[CustomerQueueCheck] PASS retry succeeds without Leave",
      "[CustomerQueueCheck] PASS failed visit stops after two attempts",
      "[CustomerQueueCheck] PASS failed visit requests exactly one normal Leave for its reservation",
      "[CustomerQueueCheck] PASS next customer and second shop remain untouched",
      "[CustomerQueueCheck] PASS blocked exit stops without a second Leave",
      "[CustomerQueueCheck] PASS removal during path computation cancels without retry or Leave",
      "[CustomerQueueCheck] PASS a removed visit cannot start another walk",
      "[CustomerQueueCheck] PASS first spot is the till marker",
      "[CustomerQueueCheck] PASS six queue spots stay spaced behind the till",
      "[CustomerQueueCheck] PASS rotation reverses the line in the neighboring shop",
      "[CustomerQueueCheck] PASS line: places 1 and 2 stand straight behind the till",
      "[CustomerQueueCheck] PASS line: without a bench, place 3 bends sideways towards the door",
      "[CustomerQueueCheck] PASS line: place 4 keeps going that way",
      "[CustomerQueueCheck] PASS line: place 3 sits on the seat nearest the line",
      "[CustomerQueueCheck] PASS line: place 4 sits on the other seat",
      "[CustomerQueueCheck] PASS line: a sitter walks to just in front of its seat, on the floor",
      "[CustomerQueueCheck] PASS line: with the bench, place 5 stands in the bent line's first spot",
      "[CustomerQueueCheck] PASS the first customer takes the spot it chose",
      "[CustomerQueueCheck] PASS the second customer is nudged off the same spot",
      "[CustomerQueueCheck] PASS a freed spot can be taken again",
      "[CustomerQueueCheck] PASS another shop's customers do not block this spot",
      "[CustomerQueueCheck] PASS missing till marker has no queue point",
      "[CustomerQueueCheck] 22 passed; 0 failed"
    ],
    "r1": [
      "PASS retry succeeds without Leave",
      "PASS failed visit stops after two attempts",
      "PASS failed visit requests exactly one normal Leave for its reservation",
      "PASS next customer and second shop remain untouched",
      "PASS blocked exit stops without a second Leave",
      "PASS removal during path computation cancels without retry or Leave",
      "PASS a removed visit cannot start another walk",
      "PASS first spot is the till marker",
      "PASS six queue spots stay spaced behind the till",
      "PASS rotation reverses the line in the neighboring shop",
      "PASS line: places 1 and 2 stand straight behind the till",
      "PASS line: without a bench, place 3 bends sideways towards the door",
      "PASS line: place 4 keeps going that way",
      "PASS line: place 3 sits on the seat nearest the line",
      "PASS line: place 4 sits on the other seat",
      "PASS line: a sitter walks to just in front of its seat, on the floor",
      "PASS line: with the bench, place 5 stands in the bent line's first spot",
      "PASS the first customer takes the spot it chose",
      "PASS the second customer is nudged off the same spot",
      "PASS a freed spot can be taken again",
      "PASS another shop's customers do not block this spot",
      "PASS missing till marker has no queue point"
    ],
    "r2": 22,
    "r3": 0
  }
}
```

## RestorationCheck

```json
{
  "ok": true,
  "lines": [
    "PASS start: Dirty item becomes InProgress, session opens at step 1",
    "PASS start: recipe has the 5 TinRobot steps",
    "PASS start: a second start is refused while restoring",
    "PASS start: unknown uid refused",
    "PASS start: an Unopened box can't be restored",
    "PASS start: a Restored item can't be restored again",
    "PASS start: bad bench names refused",
    "PASS start: Bench2 needs the Back Room",
    "PASS start: Bench2 works once the Back Room is owned",
    "PASS report: no active session for another uid",
    "PASS report: wrong step index refused (2 while on 1)",
    "PASS report: fractional / nil step index refused",
    "PASS report: bad scores refused",
    "PASS report: Wipe in 2.9 s is too fast",
    "PASS report: Wipe at exactly 3 s is accepted, score clamped to 100",
    "PASS report: progress is saved in the item (stepIndex 2)",
    "PASS report: the same step can't be reported twice",
    "PASS report: Scrape needs 4 s from the previous step",
    "PASS report: negative score is clamped to 0",
    "PASS exit: wrong uid refused, right uid ends the session",
    "PASS exit: reporting after exit has no session",
    "PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)",
    "PASS resume: starts again at step 3",
    "PASS finish: average 80 gives 2 stars",
    "PASS finish: item is Restored with 2 stars and 5 scores",
    "PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)",
    "PASS finish: stats.restored is 1 and collection has best stars 2",
    "PASS finish: value shown = sellPrice 2 stars ($180)",
    "PASS finish: the session is closed",
    "PASS quality: all 100 -> 3 stars",
    "PASS quality: all 90 -> 3 stars",
    "PASS quality: all 89 -> 2 stars",
    "PASS quality: all 70 -> 2 stars",
    "PASS quality: all 69 -> 1 star",
    "PASS quality: all 0 -> 1 star",
    "PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars",
    "PASS tools: bonus is capped at +10 (average 59 stays 1 star)",
    "PASS tools: level 1 tools add nothing (average 60 stays 1 star)",
    "PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)",
    "PASS XP: tier 2 Common gives 10 x 2 = 20 XP",
    "PASS session: start returns a session id",
    "PASS session: a wrong or missing id is refused as staleSession",
    "PASS session: a new session gets a new id; the old id is stale",
    "PASS save fails mid-recipe: refused with saveFailed",
    "PASS save fails mid-recipe: session stays on step 1",
    "PASS save fails mid-recipe: the same step works on retry",
    "PASS save fails: an extra score may be saved in the item",
    "PASS resume trims the unfinished step's score",
    "PASS final save fails: saveFailed, nothing awarded",
    "PASS final save fails: item is still InProgress and the session is open",
    "PASS final step works on retry: Restored once, stats paid once",
    "PASS a Restored item can't be started again (no double reward)",
    "PASS report after the item is done has no session"
  ],
  "output": [
    "[EconomyService] Init",
    "[InventoryService] Init",
    "[CollectionBookService] Init",
    "[RestorationService] Init",
    "[RestorationService] Mock1 reported Wipe in 2.9s: too fast",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=150 stagedCeiling=83",
    "[RestorationService] Mock1 reported Scrape in 3.9s: too fast",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=-20 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=100 stagedCeiling=83",
    "[EconomyService] level up -> 2",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=100 stagedCeiling=83",
    "[EconomyService] level up -> 2",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=90 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=90 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=90 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=90 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=90 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=89 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=89 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=89 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=89 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=89 stagedCeiling=83",
    "[EconomyService] level up -> 3",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=70 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=70 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=70 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=70 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=70 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=69 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=69 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=69 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=69 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=69 stagedCeiling=83",
    "[EconomyService] level up -> 4",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=0 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=0 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=0 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=0 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=0 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=59 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=59 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=59 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=59 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=59 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=60 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Scrape stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Reassemble stepIndex=3 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Polish stepIndex=4 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=TinRobot step=Test stepIndex=5 elapsedSeconds=1.000000 minimumSeconds=1.000000 clientScore=100 stagedCeiling=83",
    "[EconomyService] level up -> 2",
    "[STEPLOG] recipeId=VinylRecord step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[STEPLOG] recipeId=VinylRecord step=Polish stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "[RestorationService] Mock5: saving step 1 of 88840ca0-6d61-4853-969b-c603bb90f2cb failed",
    "[STEPLOG] recipeId=TinRobot step=Wipe stepIndex=1 elapsedSeconds=11.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=100",
    "[RestorationService] Mock5: saving step 2 of 88840ca0-6d61-4853-969b-c603bb90f2cb failed",
    "[STEPLOG] recipeId=Teacup step=Wipe stepIndex=1 elapsedSeconds=3.000000 minimumSeconds=3.000000 clientScore=100 stagedCeiling=83",
    "[RestorationService] Mock6: finishing 32b0bbc1-bf2c-468b-893c-eb8ae653544a failed to save",
    "[STEPLOG] recipeId=Teacup step=Polish stepIndex=2 elapsedSeconds=4.000000 minimumSeconds=4.000000 clientScore=100 stagedCeiling=83",
    "PASS start: Dirty item becomes InProgress, session opens at step 1",
    "PASS start: recipe has the 5 TinRobot steps",
    "PASS start: a second start is refused while restoring",
    "PASS start: unknown uid refused",
    "PASS start: an Unopened box can't be restored",
    "PASS start: a Restored item can't be restored again",
    "PASS start: bad bench names refused",
    "PASS start: Bench2 needs the Back Room",
    "PASS start: Bench2 works once the Back Room is owned",
    "PASS report: no active session for another uid",
    "PASS report: wrong step index refused (2 while on 1)",
    "PASS report: fractional / nil step index refused",
    "PASS report: bad scores refused",
    "PASS report: Wipe in 2.9 s is too fast",
    "PASS report: Wipe at exactly 3 s is accepted, score clamped to 100",
    "PASS report: progress is saved in the item (stepIndex 2)",
    "PASS report: the same step can't be reported twice",
    "PASS report: Scrape needs 4 s from the previous step",
    "PASS report: negative score is clamped to 0",
    "PASS exit: wrong uid refused, right uid ends the session",
    "PASS exit: reporting after exit has no session",
    "PASS exit: the item keeps its progress (InProgress, step 3, 2 scores)",
    "PASS resume: starts again at step 3",
    "PASS finish: average 80 gives 2 stars",
    "PASS finish: item is Restored with 2 stars and 5 scores",
    "PASS finish: Epic gives 80 XP (level 2, 40 xp left, +$100)",
    "PASS finish: stats.restored is 1 and collection has best stars 2",
    "PASS finish: value shown = sellPrice 2 stars ($180)",
    "PASS finish: the session is closed",
    "PASS quality: all 100 -> 3 stars",
    "PASS quality: all 90 -> 3 stars",
    "PASS quality: all 89 -> 2 stars",
    "PASS quality: all 70 -> 2 stars",
    "PASS quality: all 69 -> 1 star",
    "PASS quality: all 0 -> 1 star",
    "PASS tools: Tester Kit L3 + Polisher L3 = +10 (Repair Toolkit removed 2026-11-28), so 60 reaches 70 = 2 stars",
    "PASS tools: bonus is capped at +10 (average 59 stays 1 star)",
    "PASS tools: level 1 tools add nothing (average 60 stays 1 star)",
    "PASS golden: 3 stars Golden TinRobot is worth $702 (180 x 1.3 x 3)",
    "PASS XP: tier 2 Common gives 10 x 2 = 20 XP",
    "PASS session: start returns a session id",
    "PASS session: a wrong or missing id is refused as staleSession",
    "PASS session: a new session gets a new id; the old id is stale",
    "PASS save fails mid-recipe: refused with saveFailed",
    "PASS save fails mid-recipe: session stays on step 1",
    "PASS save fails mid-recipe: the same step works on retry",
    "PASS save fails: an extra score may be saved in the item",
    "PASS resume trims the unfinished step's score",
    "PASS final save fails: saveFailed, nothing awarded",
    "PASS final save fails: item is still InProgress and the session is open",
    "PASS final step works on retry: Restored once, stats paid once",
    "PASS a Restored item can't be started again (no double reward)",
    "PASS report after the item is done has no session",
    "[RestorationCheck] 53 passed, 0 failed"
  ],
  "pass": 53,
  "fail": 0
}
```

## MonetizationCheck

```json
{
  "ok": true,
  "lines": [
    "PASS config: pass and product ids are unique and indexed",
    "PASS config: the Theme Bundle only includes real theme passes and costs less than buying them one by one",
    "PASS config: every premium paint has a Robux product that lists it, and every paint product only lists premium paints",
    "PASS config: premium prices are 25-49 R$ for one paint and 99-199 R$ for a set (Signature sets up to 199)",
    "PASS config: every pass has a name, a positive price and a Roblox id (0 = not created yet)",
    "PASS config: a theme pass grants only paints and skins that are marked with that pass",
    "PASS config: the approved passes exist",
    "PASS config: Big Storage gives the approved +16 slots",
    "PASS storage: the Big Storage pass adds 16 slots on top of the racks, nothing else changes it",
    "PASS config: VIP choice lists are filled",
    "PASS themes: pass-only skins never appear in the stock roll",
    "PASS prompt: an unknown pass or a non-string key is refused",
    "PASS prompt: a pass opens Roblox's purchase window",
    "PASS prompt: a pass not created on Roblox yet is refused as comingSoon",
    "PASS prompt: a tip opens the product window",
    "PASS prompt: an unknown product is refused",
    "PASS set theme: no piece of the set = refused, no window",
    "PASS set theme: 1 piece = the Robux window opens",
    "PASS set theme: all 3 pieces = refused (claim it free instead)",
    "PASS owns: nothing at the start",
    "PASS purchase finished but Roblox does not show it as owned: nothing is granted",
    "PASS purchase window closed without buying: nothing is granted",
    "PASS purchase finished and Roblox confirms: the pass is saved",
    "PASS prompt: an owned pass can't be bought twice",
    "PASS grant: an unknown pass is refused",
    "PASS grant: granting twice is harmless",
    "PASS grant: a failed save is refused",
    "PASS grant: a player with no data is refused",
    "PASS themes: the Arcade pass gives its paints and skins",
    "PASS themes: another theme's items are not given",
    "PASS bundle: it owns itself and every included pass, with all their paints and skins",
    "PASS bundle: passes outside it are not given",
    "PASS bundle: granting it twice is harmless",
    "PASS re-check: passes Roblox says you own are restored on join",
    "PASS receipt: a tip is granted (thank-you only, nothing else changes)",
    "PASS receipt: the same purchase again is still granted, never double-processed",
    "PASS receipt: a player who left is retried later",
    "PASS receipt: a product that isn't ours is not consumed",
    "PASS premium: a premium paint opens the product window",
    "PASS premium: if saving the paint fails the receipt is NOT confirmed (Roblox retries)",
    "PASS premium: the receipt saves the paint for good, then confirms",
    "PASS premium: the same receipt twice is harmless",
    "PASS premium: a paint you already own is never prompted (no double charge)",
    "PASS premium: a set gives every paint in it",
    "PASS premium: a set is not prompted once everything in it is owned",
    "PASS premium: a premium receipt for a player who left is retried later",
    "PASS voucher: the product window opens",
    "PASS voucher: if saving fails the receipt is NOT confirmed (Roblox retries)",
    "PASS voucher: the receipt saves one voucher of the tier, then confirms",
    "PASS voucher: the same receipt twice gives only ONE voucher",
    "PASS voucher: a second purchase is a second voucher",
    "PASS voucher: a Legendary voucher is its own count",
    "PASS voucher: a receipt for a player who left is retried later",
    "PASS voucher: only the last receipt ids are remembered (the list stays short)",
    "PASS voucher: the test skins are the rarities they should be",
    "PASS redeem: an unknown skin and a non-string are refused",
    "PASS redeem: a Rare skin can't be bought with a voucher",
    "PASS redeem: a theme (pass) skin can't be bought with a voucher",
    "PASS redeem: a failed save keeps the voucher and gives nothing",
    "PASS redeem: an Epic voucher gives the chosen Epic skin and is used up",
    "PASS redeem: with no voucher left the next Epic skin is refused",
    "PASS redeem: a skin you already own is refused and the voucher is kept",
    "PASS redeem: a Legendary voucher gives a Legendary skin",
    "PASS redeem: an Epic voucher can't be spent on a Legendary skin",
    "PASS redeem: a player with no data is refused",
    "PASS vip: choices need the VIP pass",
    "PASS vip: a pet from the list is saved",
    "PASS vip: a pet that isn't in the list is refused",
    "PASS vip: pet colour and aura style from the lists are saved",
    "PASS vip: an unknown aura style or field is refused",
    "PASS vip: a non-string value is refused",
    "PASS vip: a preset title is saved",
    "PASS vip: a title that is too long is refused",
    "PASS vip: a title with odd characters is refused",
    "PASS vip: an empty custom title (spaces only) is refused",
    "PASS vip: \"\" clears a choice",
    "PASS vip: a failed save is refused",
    "PASS slots: none without a pass, 3 with Saved Layouts, +1 with VIP, 4 with both",
    "PASS slots: saving without a pass is refused",
    "PASS slots: with the pass, slot 1 keeps a copy of the saved layout",
    "PASS slots: slot 4 needs VIP, 0 and 1.5 and text are not slots",
    "PASS slots: VIP adds a 4th slot",
    "PASS slots: an empty (default) shop can be saved too",
    "PASS slots: using an empty slot is refused",
    "PASS slots: using a slot you can't have is refused",
    "PASS slots: without the pass nothing can be used (even a saved slot)",
    "PASS slots: a failed save is refused",
    "PASS slots: a profile without the slots field is refused safely",
    "PASS themes: a theme paint can't be bought with cash"
  ],
  "output": [
    "[MonetizationService] Init",
    "[MonetizationService] purchase of BigStorage reported but Roblox does not show it as owned yet",
    "[MonetizationService] ? owns BigStorage",
    "[MonetizationService] ? owns ThemeArcade",
    "[MonetizationService] ? owns ThemeBeach",
    "[MonetizationService] ? owns ThemeBanig",
    "[MonetizationService] ? owns ThemeSpooky",
    "[MonetizationService] ? owns ThemeWinter",
    "[MonetizationService] ? owns ThemeBundle",
    "[MonetizationService] ? owns Companion",
    "[MonetizationService] ? owns VIP",
    "[MonetizationService] ? redeemed a Epic voucher for ShelfTeal",
    "[MonetizationService] ? redeemed a Legendary voucher for ShelfGilded",
    "[MonetizationService] ? owns VIP",
    "[LayoutService] Init",
    "[PaintService] Init",
    "[MonetizationCheck] 89 passed, 0 failed"
  ],
  "pass": 89,
  "fail": 0
}
```

## guard-InventoryService

```json
[
  "PASS RequestQuickSell forwards a valid envelope once",
  "PASS RequestQuickSell refuses a surplus argument",
  "PASS RequestQuickSell refuses a missing argument",
  "PASS RequestQuickSell refuses a table argument",
  "PASS RequestQuickSell refuses an Instance argument",
  "PASS RequestQuickSell refuses an oversized string",
  "PASS RequestQuickSell refuses an empty string",
  "PASS RequestQuickSell refuses an invalid identifier",
  "PASS RequestQuickSell invalid calls leave room for a valid action",
  "PASS RequestQuickSell preserves the rate and isolates two players",
  "PASS RequestQuickSell next window reopens the budget",
  "PASS RequestQuickSell player-removal cleanup clears the rate window",
  "PASS diagnostics omit payload and player data and are globally throttled"
]
```

## guard-CashierService

```json
[
  "PASS RequestGiveChange forwards a valid envelope once",
  "PASS RequestGiveChange refuses a surplus argument",
  "PASS RequestGiveChange refuses a missing argument",
  "PASS RequestGiveChange refuses a table argument",
  "PASS RequestGiveChange refuses an Instance argument",
  "PASS RequestGiveChange refuses NaN",
  "PASS RequestGiveChange refuses infinity",
  "PASS RequestGiveChange refuses negative",
  "PASS RequestGiveChange refuses fraction",
  "PASS RequestGiveChange refuses above maximum",
  "PASS RequestGiveChange refuses huge",
  "PASS RequestGiveChange refuses numeric string",
  "PASS RequestGiveChange invalid calls leave room for a valid action",
  "PASS RequestGiveChange preserves the rate and isolates two players",
  "PASS RequestGiveChange next window reopens the budget",
  "PASS RequestGiveChange player-removal cleanup clears the rate window",
  "PASS RequestGiveChange retains the existing distance check",
  "PASS diagnostics omit payload and player data and are globally throttled"
]
```

## guard-ShipmentService

```json
[
  "PASS RequestOpenBox forwards a valid envelope once",
  "PASS RequestOpenBox refuses a surplus argument",
  "PASS RequestOpenBox refuses a missing argument",
  "PASS RequestOpenBox refuses a table argument",
  "PASS RequestOpenBox refuses an Instance argument",
  "PASS RequestOpenBox refuses an oversized string",
  "PASS RequestOpenBox refuses an empty string",
  "PASS RequestOpenBox refuses an invalid identifier",
  "PASS RequestOpenBox invalid calls leave room for a valid action",
  "PASS RequestOpenBox preserves the rate and isolates two players",
  "PASS RequestOpenBox next window reopens the budget",
  "PASS RequestOpenBox player-removal cleanup clears the rate window",
  "PASS RequestOpenBox retains the existing distance check",
  "PASS RequestBuyCrate forwards a valid envelope once",
  "PASS RequestBuyCrate refuses a surplus argument",
  "PASS RequestBuyCrate refuses a missing argument",
  "PASS RequestBuyCrate refuses a table argument",
  "PASS RequestBuyCrate refuses an Instance argument",
  "PASS RequestBuyCrate refuses an oversized string",
  "PASS RequestBuyCrate refuses an empty string",
  "PASS RequestBuyCrate refuses an invalid identifier",
  "PASS RequestBuyCrate invalid calls leave room for a valid action",
  "PASS RequestBuyCrate preserves the rate and isolates two players",
  "PASS RequestBuyCrate next window reopens the budget",
  "PASS RequestBuyCrate player-removal cleanup clears the rate window",
  "PASS diagnostics omit payload and player data and are globally throttled"
]
```

## guard-TravelService

```json
[
  "PASS RequestTravel forwards a valid envelope once",
  "PASS RequestTravel refuses a surplus argument",
  "PASS RequestTravel refuses a missing argument",
  "PASS RequestTravel refuses a table argument",
  "PASS RequestTravel refuses an Instance argument",
  "PASS RequestTravel refuses an oversized string",
  "PASS RequestTravel refuses an empty string",
  "PASS RequestTravel refuses an invalid identifier",
  "PASS RequestTravel invalid calls leave room for a valid action",
  "PASS RequestTravel preserves the rate and isolates two players",
  "PASS RequestTravel next window reopens the budget",
  "PASS RequestTravel player-removal cleanup clears the rate window",
  "PASS diagnostics omit payload and player data and are globally throttled"
]
```
