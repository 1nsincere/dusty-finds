# Tutorial Workflow 2.0 (design, not built yet)

> Owner: Dev 3 (Sean) for UI, Dev 1 (Ace) for server rules. Written 2026-12-03 by Ace + Claude.
> Status: **proposal, waiting for "go"**. Nothing in this file is in the game yet.
> Read with: `src/Shared/Tutorial.luau` (steps), `TutorialService.luau` (server), `TutorialController.luau` (client).

## 1. The problem today

- The welcome card has a **Skip tutorial** button, and a **Skip** button sits on every step card. A new player can leave in 5 seconds without learning the core loop, then does not know how to restore, shelve or sell.
- Steps only show a short hint ("Open your free box at the door"). Nothing explains **why** or what just happened, so players tap through without understanding.
- Nothing stops the player from wandering off (Travel, Warehouse, Upgrades) while a step is waiting.

## 2. The goal

A first-time player **must** finish the first half of the core loop before they can skip or leave the tutorial:

```
Open box  ->  Restore  ->  Shelve  ->  (skip unlocks here)  ->  Sell  ->  Buy crate  ->  Upgrade
  step 1       step 2       step 3                              step 4     step 5         step 6
```

Rule of thumb: **the first half of the steps (1-3) is locked, the second half (4-6) can be skipped with a confirmation.** Steps 1-3 are the loop a player cannot play the game without. Steps 4-6 (selling, the Warehouse, upgrades) the game explains again later through normal play.

## 3. Restrictions on a first-time player (steps 1-3)

| What | Rule |
|---|---|
| Skip button | **Removed** from the welcome card and from every step card until step 3 is done. |
| Welcome card | Only a **Let's go** button. It cannot be closed any other way. |
| Travel / Warehouse / Upgrades / Collection buttons | **Greyed out** with a small lock icon and the toast "Finish the tutorial first". Only the step's own target is usable. |
| Other windows | Inventory is allowed (the player needs it to pick the item). The rest stay closed. |
| Shop doors | The player can walk inside the shop and storage room only. A soft invisible wall stops them leaving the plot. |
| Customers | Only **one** tutorial customer, guaranteed to want the shelved item (so step 4 can never stall). |
| Robbers, events, Don Kritiko, daily reward popups | **Paused** until the tutorial is done or skipped. |
| Admin commands | Still work (testing), but `/reset` restarts the tutorial. |

All of the above is a **client look** (greyed buttons, arrow, glow) **plus a server rule**: the server rejects requests for locked features while `tutorial.step < 3` and `not tutorial.done`. The client is never trusted.

## 4. How each step teaches (not just points)

Every step has three beats: **Do, See, Say.**

| # | Step id | Do (action) | See (feedback) | Say (one short line, shown after) |
|---|---|---|---|---|
| 1 | `opened` | Open the free box at the door | Box pops, item revealed with its rarity glow | "Every box hides a dusty treasure. Rarer ones sell for more." |
| 2 | `restored` | Restore it at the workbench | The item visibly goes from dirty to clean, stars shown | "Cleaning raises its value. More stars, more money." |
| 3 | `displayed` | Put it on an empty shelf | Shelf lights up, item shown with its price | "Customers buy what is on your shelves." |
| 4 | `sold` | Serve the customer at the till | Cash number pops, customer smiles | "That is the whole loop: find, restore, sell." |
| 5 | `bought` | Buy a crate at the Warehouse | Crate appears at the door | "Better crates have rarer finds." |
| 6 | `upgraded` | Buy the first upgrade | Upgrade glows on the shop | "Upgrades make the shop earn faster." |

Rules for the "Say" line: one sentence, max about 60 characters, shown in a card the player must tap to continue (so it is actually read). No paragraphs.

## 5. Never let the player get stuck

Because skipping is locked, the tutorial must never dead-end:

- **Idle help:** after 20 s with no progress the arrow pulses; after 45 s a plain-words hint appears ("Walk to the glowing box").
- **Item dropped / unrestored item lost:** the server re-gives a dirty tutorial item if the player has none at step 2.
- **Shelf full or no shelf:** step 3 always has a free shelf reserved for the tutorial item.
- **No customer arrives:** at step 4 the server spawns the tutorial customer immediately (ignores the arrival timer and the customer cap).
- **Minigame fumbled or abandoned:** the player can retry; no penalty during the tutorial.
- **Disconnect mid-tutorial:** progress is saved in `tutorial.step`; the player resumes on the same step.
- **Bug escape hatch (admins only):** `/tutorial skip <who>` and `/tutorial reset <who>` for testing.

## 6. Skipping from step 4 on

From step 4 a **Skip** appears. Tapping it opens a confirm card:

> **Skip the rest?** You will not get the starter gift (250 cash + a Yard Sale crate). You can replay the tutorial any time from Settings.
> [Keep going] [Skip]

- Reward stays **only for finishing** (unchanged: `Tutorial.Reward`), so skipping always costs something.
- Replay stays available from Settings and never gives the reward twice (`tutorial.rewarded`).

## 7. Returning players and edge cases

- Existing players who already have `tutorial.done = true`: **never** see locks or the welcome card.
- Existing players mid-tutorial (`step` 1-3): they get the new locks from their saved step.
- Friends visiting a shop: the lock applies to **your own shop's** tutorial only; visiting is blocked until step 3 is done (you cannot learn from someone else's shop yet).
- Players on touch: lock icons and cards use the same size rules as the rest of the HUD (min tap size, Reduce effects respected).

## 8. Data and contracts

- **No new save field.** The lock is derived: `locked = not tutorial.done and tutorial.step < 3`. Uses the existing `tutorial = { step, done, rewarded }`.
- **No new remote required.** `RequestTutorialStep("skip")` stays, but the server now **rejects** it while `step < 3`. If we later want the "Say" cards acknowledged by the server, add `RequestTutorialAck` (would update `docs/03_Architecture.md` section 6).
- Config-driven: add `lockUntilStep = 3` and a `say` line per step to `Shared/Tutorial.luau`, so the team can tune it without touching services.

## 9. Files that would change

| File | Change |
|---|---|
| `src/Shared/Tutorial.luau` | `LockUntilStep`, a `say` line per step, `Locked(data)` helper |
| `src/Server/Services/TutorialService.luau` | reject skip while locked; pause robbers/events; re-give the tutorial item; spawn the tutorial customer |
| `src/Client/Controllers/TutorialController.luau` | remove skip while locked; "Say" cards; idle hints; confirm-skip card |
| HUD button controllers (Travel, Upgrades, Collection, Supply) | greyed + lock icon while locked |
| `src/Server/Services/CustomerService.luau` | guaranteed tutorial customer (uses the existing crowd/spawn helper) |
| `src/Server/Services/RobberService.luau`, `EventService.luau`, `CriticService.luau` | do nothing while the owner is in the locked tutorial |
| `src/Server/Tests/` (new `TutorialCheck`) | locked skip is rejected, unlock at step 3, resume, no double reward |
| `docs/STATUS.md`, `docs/01_GameDesign.md` section J5 | update |

## 10. Test plan (Studio)

1. New player (reset data): welcome card has no skip. Try `RequestTutorialStep("skip")` from the console: **server refuses**.
2. Try Travel / Upgrades / Collection during steps 1-3: greyed, toast, and the server refuses a forged request.
3. Complete steps 1-3: skip appears at step 4 with the confirm card; skipping gives no reward.
4. Finish all 6 steps: reward paid once; replay from Settings gives nothing.
5. Disconnect at step 2, rejoin: same step, item still there (or re-given).
6. Delete the item / fill the shelves / block the customer: the tutorial recovers.
7. Two players: each has their own tutorial; locks do not leak to the other.
8. Phone emulator: cards, lock icons and the confirm card fit and are tappable.

## 11. Open questions for the team

1. **Where does the lock end?** This doc says after step 3 (half of 6). Do we want step 4 (the first sale) locked too? Selling is the payoff, so it is the strongest case for keeping players in.
2. **Visiting is blocked** until step 3. OK for friends who join together, or should friends be allowed to visit?
3. **Robux or free?** The tutorial reward stays free. Confirm no Robux offer appears during the tutorial.
4. **Voice / sound:** short sound on each "Say" card, or silent?
