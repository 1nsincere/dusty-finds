# Detached Studio evidence

Each fixture loaded new ModuleScript instances in an unparented hierarchy. The fake dependencies prevented transactions against real services. The cashier integration runner supplied the fixture's fake user predicate, fake clock, recorded remote and configured Kid patience threshold. The PatienceCheck suite came from the saved fixture because the connected place lacks that test instance. Neither the six-suite regression pass nor the batch-specific test results represent native Play.

# Part A

## Doorbell expiry

Baseline LF SHA-256 `97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B`.
Candidate LF SHA-256 `093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B`.

Baseline 7/11
```text
FAIL expired answer before the sweep grants no access
FAIL expired answer clears pending and sends the existing cancel and no-answer message
FAIL repeated expired answer cannot admit
FAIL answer exactly at deadline grants no access
PASS before deadline accepts once even with a repeat
PASS wrong owner, stale visitor and malformed reply leave pending untouched
PASS timely decline keeps the existing refusal behavior
PASS visitor who disconnected cannot be admitted
PASS owner whose plot changed cannot admit
PASS test did not run sweep
PASS shared Validate rejects NaN, infinity, fractions and wrong types
```

Candidate 11/11
```text
PASS expired answer before the sweep grants no access
PASS expired answer clears pending and sends the existing cancel and no-answer message
PASS repeated expired answer cannot admit
PASS answer exactly at deadline grants no access
PASS before deadline accepts once even with a repeat
PASS wrong owner, stale visitor and malformed reply leave pending untouched
PASS timely decline keeps the existing refusal behavior
PASS visitor who disconnected cannot be admitted
PASS owner whose plot changed cannot admit
PASS test did not run sweep
PASS shared Validate rejects NaN, infinity, fractions and wrong types
```


## Disposal list validation

Baseline LF SHA-256 `BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A`.
Candidate LF SHA-256 `BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E`.

Baseline 4/7
```text
PASS dense list preserves order | calls=1
PASS duplicates retain existing handler order | calls=1
FAIL mixed keys rejected | calls=1
FAIL hole rejected | calls=1
FAIL invalid UID rejects entire list | calls=1
PASS oversized list rejected | calls=0
PASS wrong input type refused | calls=0
```

Candidate 7/7
```text
PASS dense list preserves order | calls=1
PASS duplicates retain existing handler order | calls=1
PASS mixed keys rejected | calls=0
PASS hole rejected | calls=0
PASS invalid UID rejects entire list | calls=0
PASS oversized list rejected | calls=0
PASS wrong input type refused | calls=0
```


## Restoration step timing

Baseline LF SHA-256 `DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6`.
Candidate LF SHA-256 `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`.

Baseline 2/6
```text
FAIL missing minimum | accepted=true reason=nil writes=2
FAIL zero minimum | accepted=true reason=nil writes=2
FAIL negative minimum | accepted=true reason=nil writes=2
FAIL nonfinite minimum | accepted=true reason=nil writes=2
PASS before the minimum | accepted=false reason=tooFast writes=0
PASS at the minimum | accepted=true reason=nil writes=2
```

Candidate 6/6
```text
PASS missing minimum | accepted=false reason=tooFast writes=0
PASS zero minimum | accepted=false reason=tooFast writes=0
PASS negative minimum | accepted=false reason=tooFast writes=0
PASS nonfinite minimum | accepted=false reason=tooFast writes=0
PASS before the minimum | accepted=false reason=tooFast writes=0
PASS at the minimum | accepted=true reason=nil writes=2
```


## DataService v14 request limit and redactions

Baseline LF SHA-256 `6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC`.
Candidate LF SHA-256 `9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67`.

Baseline 5/10
```text
PASS first loading request waits
FAIL same-player duplicate returns without queuing | second=waiting, state=suspended
PASS second player waits independently
FAIL original request returns one snapshot | snapshot reads=2
PASS disconnect cancels a waiting request
PASS request after disconnect cancellation can return
FAIL snapshot exception returns nil without escaping | protected=false
PASS request slot is usable after snapshot exception
FAIL ProfileStore error emits only the generic diagnostic | synthetic fields leaked=true
FAIL ProfileStore overwrite emits only the generic diagnostic | synthetic fields leaked=true
```

Candidate 10/10
```text
PASS first loading request waits
PASS same-player duplicate returns without queuing | second=nil, state=dead
PASS second player waits independently
PASS original request returns one snapshot | snapshot reads=1
PASS disconnect cancels a waiting request
PASS request after disconnect cancellation can return
PASS snapshot exception returns nil without escaping | protected=true
PASS request slot is usable after snapshot exception
PASS ProfileStore error emits only the generic diagnostic | synthetic fields leaked=false
PASS ProfileStore overwrite emits only the generic diagnostic | synthetic fields leaked=false
```



# Existing suites

## HaggleCheck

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

## CashierCheck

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

## PatienceCheck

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

## CashierIntegration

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

## ReviewCheck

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

## CustomerQueueCheck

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


# Part B

## Sale and disposal payout

- DataService LF SHA-256 `9262FA2ED1650C3E63DE161D6CE50B52045817B20C6C2A16E35D5FCA0AD5FE67` → `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53`
- InventoryService LF SHA-256 `BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E` → `17F68C0EE1D8832F949BB66A03C1129C4086E28BF9E9B6D54C61E327708C3503`
- EconomyService LF SHA-256 `BBE19B59A49FEEE69C680F001AC4DC4A19B064D85224629D4DF1179947FD9C32` → `42FBD2779D2D1CA4FAA622E6C205BF3D17B0118FF26AC206B092F9D76389EDF5`

Baseline 3/7
```text
FAIL unavailable cash rejects quick sell and preserves the item
FAIL failed disposal payout preserves the item
FAIL failed customer sale preserves the shelf item
FAIL nonfinite price leaves inventory and cash unchanged
PASS negative price leaves inventory and cash unchanged
PASS duplicate disposal pays once per UID
PASS two overlapping sale requests have exactly one successful payout
```

Candidate 7/7
```text
PASS unavailable cash rejects quick sell and preserves the item
PASS failed disposal payout preserves the item
PASS failed customer sale preserves the shelf item
PASS nonfinite price leaves inventory and cash unchanged
PASS negative price leaves inventory and cash unchanged
PASS duplicate disposal pays once per UID
PASS two overlapping sale requests have exactly one successful payout
```


## Restoration score ceiling

Baseline LF SHA-256 `90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA`.
Candidate LF SHA-256 `F454C6342E5A1D9613D2423026ED48B04BF00D1A03AB9B2C32A104995AC5486D`.

Baseline 5/7
```text
FAIL perfect claim at the minimum is capped | 100
PASS first step cannot be accepted twice | wrongStep
FAIL above-ceiling final claim is capped | 100
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
```

Candidate 7/7
```text
PASS perfect claim at the minimum is capped | 66
PASS first step cannot be accepted twice | wrongStep
PASS above-ceiling final claim is capped | 83
PASS replaying a completed token cannot award twice | noSession
PASS prior token is rejected after a new start | staleSession
PASS lower client score stays lower | 20
PASS full credit is still possible after the full duration | 100
```



## Receipt durability

- DataService LF SHA-256 `A352150D53B8C7485CDA26420887A4E361F1FA5E2C8D79E0B128732FD8BB5D53` → `00D48B7F2266419C88AFFE402F55845A490F53CBF7956EA1C4901ECB524D4D22`
- MonetizationService LF SHA-256 `1F368BB759121FB5185B2B786B38A7B2DF29FD3AAA30661EFC83FE2AD4937580` → `1CFF9476FBAA7E4CC4EB5C232D39BDA460941EFED62548435276388EE49FCFA9`

Baseline 2/8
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

Candidate 8/8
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

