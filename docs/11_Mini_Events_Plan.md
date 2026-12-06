# Mini Events Plan: Rush Hour first

> Status: **Rush Hour built 2026-11-29** (§7, Ace OK'd his parts). Written by Sean with Claude Code. Combo and extra tips (§3.5) are NOT built.
>
> **Decisions (Sean, 2026-11-29):**
> - Rush Hour goes in **before launch** (add it to `04_Team_Roadmap_MVP.md` §I1 when building starts).
> - **No till help** (no patience boost, no Quick Checkout): §2 stays as a known risk; tune with the numbers in §3.3.
> - **ONE mini event per in-game day**, at a random time while shops are open, picked at random from all mini events, and it must
>   finish before closing (§3.1). Not more: the night robber already comes every other night and players shouldn't feel overwhelmed.
> - **Hot category: yes** (§3.3).
> - **Top 3 card at the end** (§3.4): the 3 players who earned the most during the event, with customers served.

---

## 1. The idea in one paragraph

At random times while shops are open, the town gets busy. Everyone on the server gets a **warning about 60 seconds ahead** ("Rush Hour in 1:00:
stock your shelves!"), then for about **2-3 minutes** customers arrive much faster and more of them fit in the shop. Players who prepared
(full shelves, a free till) earn a lot; at the end everyone sees a **summary card** of what they earned. It is a shared server moment,
like the night robber, but a good one.

```mermaid
flowchart LR
    I[Normal day] -->|random gap ends,<br/>scheduler picks Rush Hour| W[WARNING ~60 s<br/>banner + countdown<br/>bell sound]
    W --> A[RUSH ~2-3 min<br/>fast arrivals<br/>+2 customers inside]
    A --> S[SUMMARY<br/>served, earned,<br/>best sale]
    S --> I
```

## 2. The problem to design around: the till

Customers no longer pay by themselves: each one waits at the till until the owner checks them out, and leaves after their patience
runs out (`Config/CustomerPatience`: Kid 54 s, Teen 72 s, Collector 90 s, Grandpa 135 s; the Comfy Waiting Bench stretches it).
In a rush the **till is the bottleneck**, not the shelves. If we only speed up arrivals, players get a line of 6 angry customers and
the event feels like a punishment.

**Recommendation: pick one or two of these:**

| Option | What it does | Trade-off |
|---|---|---|
| **A. Rush customers are patient** (recommended) | Patience x1.5 during the rush. | Easy (one multiplier next to `PatienceMult`). Doesn't speed the line up. |
| **B. Quick Checkout** (recommended) | During the rush the till skips the "give change" step: one tap pays. | Faster, feels busy and fun. Touches CashierService **(Ace)**. |
| C. Express lane | Customers who wait too long pay anyway at 80% price instead of leaving. | Nobody leaves angry, but less skill. |
| D. Hire help (later) | An upgrade: a helper NPC runs the till during rushes. | Great long-term goal for upgrades. Bigger build. |

## 3. Rush Hour: how it works

### 3.1 When: one random scheduler for every mini event
The in-game day (`Config/DayNight`) is 30 real minutes. Shops are open 7:00-19:00 game time = **about 21 real minutes**, closed
(night) about 9 real minutes. All times below are REAL seconds (like `Config/Robber`).

| Setting | Suggested | Why |
|---|---|---|
| Events per in-game day | **1** (decision) | the robber already has the nights |
| Earliest warning | **90 s after opening** | players restock after the night first |
| Warning | **60 s** | time to walk back and fill shelves |
| Rush Hour length | **150 s** (2.5 min) | each event sets its own length |
| Last orders | **30 s** | the customers already inside can still pay; then the Top 3 card |

- **When in the day:** each morning the server rolls ONE random start time between "90 s after opening" and the latest time that
  still fits (`warning + length + last orders` before closing). Rush Hour needs 60 + 150 + 30 = 240 s, so the window is roughly
  the first 90 s of the day to ~4 real minutes before closing (~17 real minutes of possible start times). Worked out from server
  time, so it can't drift and can't reach the night.
- A server that starts mid-day rolls inside what is left of today's window (or skips today if it has passed).
- **Which event:** a weighted random pick from `Config/Events` (e.g. Rush Hour weight 3, a later event weight 2), never the same
  event twice in a row. Each event has its own `minLevel`, `warningSeconds` and `lengthSeconds`.
- Rolls use `Random.new()` on the server.

### 3.2 The warning (your idea)
- **~60 s real time before**, all players: a HUD banner with a countdown ("🔔 RUSH HOUR in 0:58: fill your shelves!"), a bell
  or jeepney-horn sound, and a toast.
- **Personal hint:** the banner shows *your* empty shelf slots ("You have 4 empty slots") and a button that opens the inventory.
  That's the reason the warning exists, so make it useful.
- The **sign stand** outside each shop shows "RUSH HOUR SOON", then "RUSH HOUR!".
- Players far from their shop see the same banner, so they have time to walk back.

### 3.3 During the rush
- Arrivals: the spawn interval x **0.3** (`CustomerService.SpawnInterval`).
- Customers inside: **+2** (`CustomerService.MaxCustomers`), so the bench line actually fills.
- Optional (open question): a **hot category**. Every customer already wishes for one category (Kitchen, Toys, Music,
  Electronics, Decor: the thought bubble over their head), and a wished item sells for a bonus. A hot category picks ONE of
  them at random for the rush ("🔥 Everyone wants Toys!" in the warning), so most rush customers wish for it and those sales
  pay +20%. Players who see the warning and put their toys out earn more. It could also be its own mini event (Trend of the Day).
- No till help (decision): the risk is a long line where customers leave before the owner reaches them. If playtests show that,
  lower the arrival speed-up (x0.3 -> x0.5) before adding anything new.
- Only shops with **at least 1 item on display** get the extra customers. An empty shop isn't punished, it just misses out.

### 3.4 Top 3 card (decision)
- When the last orders end, every player on the server sees a card: **the 3 players who earned the most** during the event, each
  with avatar, name, cash earned and customers served. Ties: more customers served wins.
- Below the podium: **your own row** ("You: #5 · $300 · 4 served"), so everyone sees their result, not only the winners.
- Counted: sales (price + tip) of customers who arrived during the rush, paid before last orders end. Only players who served at
  least 1 customer are ranked. If nobody served: "Nobody served this rush. Next time!"
- The server counts everything (players can't fake their numbers); clients only show the card.

### 3.5 Other rewards (not decided, not in the first build)
- **Rush combo:** each customer served within a few seconds of reaching the till raises a small multiplier (x1.0 -> x1.5 max) on
  the sale price. It resets if someone leaves unhappy. It makes the till exciting instead of stressful.
- **More tips:** tip chance +10% during the rush.
- Optional, later: a **"Rush Hours survived"** stat or a Collection Book stamp.

### 3.6 Who it applies to
- Level 3+ (like the robber's `MinLevel`), so brand-new players in the tutorial aren't flooded.
- AFK owners: their customers leave as normal. Make sure an impatient rush customer **does not lower the shop rating** (check
  how leaving works today before building).

## 4. How it would be built (for the team)

| Piece | Where | Owner |
|---|---|---|
| `Config/Events.luau`: slots, chances, warning seconds, duration, multipliers, min level | `src/Shared/Config/` | Sean |
| `EventService`: the schedule and state (Idle -> Warning -> Active -> Summary), counts per player | `src/Server/Services/` | Sean |
| Hooks: `SpawnInterval` x mult, `MaxCustomers` + bonus, patience x mult, hot category in `PickWish` | `CustomerService`, `CustomerNpcService` | Sean |
| Quick Checkout / combo price | `CashierService` | **Ace** |
| Banner, countdown, empty-slot hint, end card | new `EventBannerController` (client) | Sean |
| Sign stand text | `PlotService.applySignStand` | Sean |
| Sound | `Config/Sounds` | anyone |

- **No new remotes needed for the banner:** the server publishes Workspace attributes `EventId`, `EventPhase` (`Warning` /
  `Active`), `EventEndsAt` (server time), like `ShopOpen` today. Clients read them.
- The **end card** needs per-player numbers: send them with the existing `Notify` remote first. Add a real remote only if the
  card needs more (that would update `03_Architecture.md` §6).
- **Performance:** 6 shops x (cap + 2) customers can mean ~40 walking NPCs. Keep the bonus at +2 and test with 2 players and a
  full server before raising it.
- **Testing:** a DevTools command `rush(player)` that starts the warning now, and an `EventCheck` test for the schedule
  (no rush past closing, chances, min level).

## 5. Other mini events (same EventService, later)

Each reuses the same schedule, banner and attributes, so after Rush Hour each new event is mostly Config:

| Event | What happens | Why it's fun |
|---|---|---|
| **Collector's Visit** | One special Collector NPC visits each shop with a specific wish ("Looking for an Epic Toy") and pays x2. | Rewards your collection, a "do I have it?" moment. |
| **Trend of the Day** | One category is "trending" all day: +25% price, the sign says so. | Makes you choose what to restore. No extra NPCs, nearly free to build. |
| **Flash Sale at the Warehouse** | For 2 minutes one crate costs 30% less. Warning + countdown. | A reason to visit town and walk together. Uses the same banner. |
| **Jeepney Tourists** | A jeepney drops a group of tourists who tip more and buy Golden items first. | Uses the existing JeepneyService. Feels alive. |

More ideas (2026-11-29, not decided):

| Event | What happens | Reuses |
|---|---|---|
| **Restoration Contest** | 5 minutes: restore as many items as you can; the Top 3 card ranks by total stars. | Restoration + the Top 3 card. Smallest next build. |
| **Golden Hour** | Boxes opened during the event have double the Golden chance (server roll, never Robux). | ShipmentService.RollItem. Tiny. |
| **Lost Boxes** | 5 dusty boxes appear around town (plaza, canal, market). The first to reach each gets a free box. | DeliveryPoint box models, ProximityPrompts. Gets players exploring. |
| **Shop Judge** | A judge NPC visits every shop and scores shelves + exhibits + decor; the winner gets a trophy on their sign until tomorrow. | Shop rating, CustomerNpcService walking. Bragging rights. |
| **Fiesta** | Bunting in the plaza, music, all tips doubled for everyone. | SoundController, tip formula. Feels like a celebration. |

Not recommended now: weather events (`Lighting` is Ace's, no edits), anything that takes money or items away (the robber already
does that), and anything that costs Robux.

## 5b. Lost Boxes + Restoration Contest (built 2026-11-29, Ace OK; Sean: points per step, full delivery spot blocks, NO per-player limit, one box per crate)

All three events share the once-a-day scheduler (random pick, never the same twice in a row), the top-row chip, and the
Top 3 card. The card becomes general: each row has a **score** and a **count**, and each event says how to show them.

| | Rush Hour (built) | Restoration Contest | Lost Boxes |
|---|---|---|---|
| Warning (60 s) | "Toys wanted · 18 empty slots" | "Get your dirty items ready · 4 waiting" | "Lost boxes soon · make room at your delivery spot" |
| Event | 150 s, customers flood in | **180 s**: restore as much as you can, as well as you can | **150 s**: 5 boxes **fall one by one** (every 20 s, random order) at random spots around town; the first player to reach a landed box and press **Grab** gets that crate free |
| Score / count | $ earned / customers served | **points** (each step finished during the contest = its step score, up to 100) / items finished | boxes found / (none) |
| Who | level 3+ shops | everyone | everyone, any level may grab any box, no limit per player; one box per paid crate (Starter, Yard Sale, Flea Market, Antique Dealer, Estate Sale) |

**Restoration Contest (at night, Sean 2026-11-29):** it runs after closing (no customers, players focus on restoring), never on a robber night: on those days the scheduler picks a day event instead (`when = "night"` in Config). one hook in `RestorationService.ReportStepComplete` (Ace's file) after a step is accepted. Points
are per **step finished during the contest**, not per item, so players can't half-restore a pile of items beforehand and finish them
all at the start for full marks. Honest note: the step score (0-100) comes from the player's own minigame (that's how
restoration already works); the server's minimum step times stop anyone going faster than allowed, but a cheater could report
100 on every step. Fine for bragging rights, no money prize.

**Lost Boxes:** 5 boxes, each landing at one of 15 spots in Config (plaza, park, market, shop streets; checked reachable in
Studio). They fall one by one: a light beam marks the spot, the box falls and bounces down, everyone gets a toast with where
it fell, then the Grab prompt switches on. All in a new `Workspace.EventProps` folder (never inside `Environment`). Grab = a
server ProximityPrompt (distance checked by the server, first come first served).
The prize is that box's own crate, free, through `ShipmentService.GrantCrate`: one box per paid crate, each labelled with
its crate (the beam and label colour show how good it is, so players race for the best one). Any level may grab any box
(Sean, 2026-11-29; `respectCrateLevel = false`). It obeys the "clear the delivery spot" rule: with a full delivery spot you can't grab ("Open your boxes
first!") and the box stays for someone else. The warning tells you to make room, the same way Rush Hour tells you to fill
your shelves. Boxes nobody grabbed vanish when the event ends.

| # | File | Change | Owner |
|---|---|---|---|
| 1 | `Shared/Config/Events.luau` | 2 new entries (`RestorationContest`, `LostBoxes` with 15 spots and one crate per box) + how each card shows score / count | Sean |
| 2 | `Server/Services/EventService.luau` | general score / count rows; per-event warning hints; `RecordRestoreStep`; starts / stops Lost Boxes | Sean |
| 3 | `Server/Events/LostBoxes.luau` (new folder + module) | spawn boxes, Grab prompts, claim -> GrantCrate, clean up | Sean |
| 4 | `Server/Services/RestorationService.luau` | 1 hook after an accepted step (nil-safe) | **Ace** |
| 5 | `Shared/Remotes.luau` comment + `docs/03` §6 | `EventEnded` rows become `{ userId, name, score, count }` (was earned / served) | **contract: Ace** |
| 6 | `Client/Controllers/EventBannerController.luau` | chip texts per event (dirty items waiting, boxes left), card labels per event | Sean |
| 7 | `Server/Tests/EventCheck.luau` | contest points, box claiming (first come, no limit, crate level, full delivery spot), card rows | Sean |
| 8 | Docs | this file, STATUS, 02_Economy, 04 MVP list | Sean |

Not touched: CustomerService, CashierService, ShipmentService (only calls GrantCrate), town art, saved data (nothing new is saved).

## 5c. Batch 3: 4 events, 2 variants, robber heads-up (batch A and B BUILT 2026-11-29. Sean: Shooting Stars prize = golden charm; robber = night-wide heads-up only)

With these the rotation has **7 events**: day = Rush Hour, Lost Boxes, Cashier Challenge, Lucky Delivery; night (non-robber
nights only) = Restoration Contest, Guess the Price, Shooting Stars. Still one event per in-game day.

| Event | When | What happens | Score / count | Hooks |
|---|---|---|---|---|
| **Cashier Challenge** | day, 3 min | every till checkout scores: super fast right change 3 pts, right first try 2, right after a mistake 1, angry 0; customers come a bit faster (x0.6) so there is till work | points / customers served | 1 hook in `CashierService` after a sale (**Ace**) + reuses Rush's arrival hook |
| **Lucky Delivery** | day, 3 min, **while the Warehouse Market is open** (closes 18:25) | crates BOUGHT during the event roll Rare and up twice as often (Common takes the difference) | crates bought / Rare+ found | `ShipmentService.RollItem` gets an optional luck multiplier (**Ace**) |
| **Guess the Price** | night, 5 rounds x 25 s | a restored item (icon, name, stars, golden or not) pops up for everyone; type your guess from anywhere; after each round: "It was $420! Closest: Sean ($400)" | points (100 minus % off, per round) / rounds won | new remote `RequestGuessPrice(amount)` (**contract**), a small guess window (client) |
| **Shooting Stars** | night, 2 min | glowing stars fall around town (one every ~6 s, each lasts 20 s); run through one to catch it | stars caught | new `Server/Events/ShootingStars.luau` (falls like Lost Boxes); reward per star: see question 1 |

Variants (picked when the event starts):
- **VIP Rush** (25% of Rush Hours): every customer is a Collector (they only look at Rare and up), and VIP sales pay +25% (paid like the hot bonus). Chip: "⭐ VIP RUSH". Hook: `CustomerService.PickType` uses the event's type (**Ace**).
- **Golden Box** (every Lost Boxes): one of the 5 boxes is golden (gold beam, sparkles). It always holds a **Time Capsule**: 2 bonus Rare / Epic / Legendary items in the same box (reuses `ShipmentService.MaybeAddTimeCapsule`, no change to it). Everyone hears who found it.

Robber heads-up (the night robber is Dwayne / Ace's system, `RobberService`):
- On a **robber night**, as the shops close, everyone gets "🌙 Sneaky visitors are about tonight: stay near your shop!" and a dark chip "⚠️ ROBBER NIGHT" in the top row for the first few minutes of the night. Worked out on the client from the clock + `Config/Robber.EveryNthNight` (same rule as the robber), so **RobberService is not changed**.
- Ace chose (2026-11-27) that a robber sprints in with NO wait once its toast shows. Giving each targeted owner an extra "a visitor is coming to your shop in 10 s" warning would change that: question 2.

Suggested build order: **batch A** (small, mostly Sean's files): robber heads-up, Cashier Challenge, Lucky Delivery, Golden Box.
**Batch B** (new UI / remote / world objects): Guess the Price, Shooting Stars, VIP Rush.

## 6. Open questions

1. Combo and extra tips (§3.5): leave out of the first build? (The Top 3 card is the end-of-event moment.)

## 7. Build plan (built 2026-11-29)

As built: the hot-category bonus is paid by `EventService.RecordSale` (InventoryService is untouched); the sign stand text was left
out (the banner is enough); tests are `EventCheck` (36) plus 6 "event:" lines in `CustomerCheck`. Studio test:
`game.ServerStorage.DevTools:Invoke("event", game.Players:GetPlayers()[1], "RushHour", 10)`.

| # | File | Change | Owner |
|---|---|---|---|
| 1 | `src/Shared/Config/Events.luau` (new) | the day schedule numbers + the Rush Hour entry (warning, length, minLevel, x0.3 arrivals, +2 customers, hot category +20%) | Sean |
| 2 | `src/Server/Services/EventService.luau` (new) | rolls the day's start time, runs Warning -> Active -> LastOrders -> Ended, publishes Workspace attributes, counts each player's earned / served, sends the Top 3 | Sean |
| 3 | `src/Server/Main.server.luau` | add EventService after CashierService | Ace (one line) |
| 4 | `src/Server/Services/CustomerService.luau` | 4 small hooks: arrival interval, customer cap, hot-category wish + price, record each paid sale | **Ace's file: needs his OK** |
| 5 | `src/Shared/Remotes.luau` + `docs/03_Architecture.md` §6 | new server -> client remote `EventEnded` (the Top 3 + your own row) | **shared contract: Ace** |
| 6 | `src/Client/Controllers/EventBannerController.luau` (new) + `src/Client/Main.local.luau` | warning banner + countdown (empty slots, hot category), "RUSH HOUR!" banner, Top 3 card | Sean |
| 7 | `src/Server/Services/DevTools.luau` + `src/Server/Tests/EventCheck.luau` (new) | `event(player, "RushHour")` starts the warning now; tests for the schedule, never past closing, top-3 order | Sean |
| 8 | Docs | this file, `STATUS.md`, `02_Economy.md` (numbers), `04_Team_Roadmap_MVP.md` §I1 (now a launch feature) | Sean |

- **Not touched:** CashierService, CustomerNpcService (the bench line works as is), RobberService, HoursService, Lighting, Facade, the player data template (nothing new is saved: events and counts live in server memory).
- The Workspace attributes (`EventId`, `EventPhase`, `EventEndsAt`, `EventHotCategory`) let the banner work without a new remote; only the Top 3 card needs `EventEnded`.
- **Test plan:** EventCheck in Play; then `event` in Play: banner + countdown, customers flood in, the bench line fills, the Top 3 card shows the right numbers; 2 players (Start Server) for the ranking; phone emulator for the banner and card.

## 8. Event info cards + taller beams (built 2026-12-06, Sean)
- **Why:** players only saw a one-line toast ("Rush Hour is coming in about 3 minutes!") and a short chip: new players did not know what an event is or how to get ready.
- **The card** (`Client/EventInfoCard.luau`, shown by `EventBannerController`): header in the event's mood colour (`Events.Moods`), icon badge, name, a countdown pill (coral + pulsing in the last 10 s), the tagline, **How to prepare | What to do** side by side, a gold reward strip (the XP line is built from `Economy.EventXp`, never typed), chunky buttons, a timer bar. Shrinks to fit any screen (height and width). Reduce effects = no shine / pulse / pop.
- **When:** COMING (from the heads-up, 3 min before a day event / at closing for a night event; or at the warning if the player missed the heads-up), STARTING ("It's on!", what to do now; not for Guess the Price, which has its own window), joining mid-event, robber nights, and any time the event chip (or the ROBBER NIGHT chip) is tapped. Once per event; waits while the main menu is up. Settings "Announcements" off = no pop-up (the chip still opens it). Closes with "Got it!" or after `Events.InfoCardSeconds` (15). Rush / Contest / Cashier cards have "📦 Open Inventory" (the chip's old shortcut).
- **Texts:** `Config/Events.About[eventId]` = `tagline`, `prepare`, `todo`, `reward` (+ `RushHourVip`, `RobberNight`); EventCheck checks every event has them and no line is longer than 48 characters (phones).
- **New Workspace attributes** (EventService.publish): `EventNextId` + `EventNextAt` (server time the coming event becomes Active), set from the heads-up until its warning starts. While they are set the event chip counts down: "📦 LOST BOXES IN 2:42 · Tap to see how to prepare". No new remote.
- **Client Main** (`Main.local.luau` lazy triggers): the banner also loads on `EventNextId` and `RobberNightUntil` (it used to load only on `EventPhase`, so a robber night without an event never showed its chip).
- **Beams:** Lost Boxes column 40 -> 180 studs, Neon, wider; Shooting Stars now get a 150-stud column once landed (they had none). Both are `ModelStreamingMode = Persistent` so far-away players always receive them (the place streams in).
