# 17. Temporary Staff (plan + prompt)

> Status: **built (server, tests, Staff window), 2026-12-11; staff NPCs walk and carry items since 2026-12-12 (STATUS).** Work all day, faster at night while shops are closed (Sean, 2026-12-12). Idea by Ace, design suggestions by Claude (2026-12-05). Decisions taken 2026-12-11: Restorer auto-picks the oldest dirty item it may take; "keep" = the existing shelf keep flag (the Merchandiser also never lists golden, mutated or above-maxRarity items); unlock levels Common 1 / Rare 5 / Epic 10 / Legendary 20; firing is allowed with no refund. Numbers: `src/Shared/Config/Staff.luau`.
> Builder: Sean (with his Claude Code). Data/economy parts touch Ace's area, restore parts touch Dwayne's: tell them before changing their files.

> **Changed 2026-12-12 (Sean), this wins over the text below:** no daily Hiring Board. New staff sit at a jeepney stop on some nights and are
> bought there; the HUD Staff window lists the staff you own and equips them for a shift that can't be stopped. Numbers: `Config/Staff`.

---

## Prompt to paste into Claude Code

```
Feature: Temporary Staff (hire a Restorer or a Merchandiser for 3 shifts). Owner: Dev 3 (Sean), with Dev 1 (data/economy) and Dev 2 (restore) informed.
Read: CLAUDE.md, docs/STATUS.md, docs/17_Staff_Plan.md (this whole file), docs/03_Architecture.md (§ services, remotes, data),
      docs/02_Economy.md, docs/11_Monetization_Plan.md (Robux rules), src/Shared/Config/Economy.luau, src/Shared/Config/Rarities.luau.
Goal: a player can hire temporary staff with in-game cash. A Restorer restores items for them (quality depends on the staff's
      rarity vs the item's rarity). A Merchandiser refills empty display spots after sales. Each hire works 3 shifts, then leaves.
Done when: in Studio I can hire a Common Restorer and a Common Merchandiser from the Hiring Board, watch the Restorer finish a
      Common item at ~80-90 quality, see the Merchandiser refill a shelf spot after a sale, see "shifts left" count down while
      I'm online, and see both leave after 3 shifts. Works in Start Server with 2 players (each has their own staff), and on a phone.
Rules: follow docs/17_Staff_Plan.md exactly; where it says "decide", ask me. All numbers go in a new Config/Staff.luau, not in
      services. The server decides everything (accuracy roll, timers, refills, payment). Cash only, never Robux.
Build in stages (§5 of the doc), one stage at a time, and test each before the next.
Plan first. This changes the player data template and adds remotes, so list those changes and wait for my "go".
```

---

## 1. What it is

Players hire **temporary staff** with in-game cash. Each hire works **3 shifts** and then leaves. Two roles to start:

| Role | What they do |
|---|---|
| **Restorer** | Takes a dirty item from your inventory, restores it at a free workbench, and gives it back finished. |
| **Merchandiser** | When an item sells, puts your next restored item on the empty display spot so the shop keeps selling. |

Later (not now): a **Cashier** who runs the till during rushes (docs/11_Mini_Events_Plan.md idea D).

Pillar check: staff help with the boring parts while the player is busy, but **the hands-on minigames stay the best way to play**.

## 2. Restorer

**Accuracy = the restore score (0-100)** the server rolls with `Random.new()` inside the range below. That score goes through
the existing quality rules (`Economy.QualityThreeStarMin = 90`, `QualityTwoStarMin = 70`), so stars and prices need no new rules.

| Staff rarity \ Item rarity | Common | Uncommon | Rare | Epic | Legendary |
|---|---|---|---|---|---|
| Common | 80-90 | 70-80 | 60-70 | refuses | refuses |
| Rare | 90-95 | 85-90 | 80-90 | 65-75 | refuses |
| Epic | 95-98 | 90-95 | 88-93 | 80-90 | 65-75 |
| Legendary | 95-100 | 95-100 | 92-96 | 88-94 | 80-90 |

- **Relic, Mythic and Secret items: staff never touch them.** Those reveals stay hands-on.
- **XP:** a staff restore gives the player **50%** of the normal restore XP.
- **Time:** one item takes about **150 s** at a bench (Config). It occupies that bench; the player can't use it meanwhile.
- **Which item:** the oldest dirty item they're allowed to take, or one the player assigns (decide: auto, assign, or both).
- Staff rarities: Common, Rare, Epic, Legendary (no Uncommon staff, to keep the table short). Decide whether to add more.

## 3. Merchandiser

After a sale empties a display spot, the server fills it with one of the player's **restored, unlisted** items.

| Staff rarity | Refill delay | How they choose | Sale price bonus |
|---|---|---|---|
| Common | 60 s | any restored item | +2% |
| Rare | 30 s | highest value first | +4% |
| Epic | 15 s | best items onto pedestals / Display Lights | +6% |
| Legendary | 5 s | also matches the next customer's wish | +8% |

- Never lists items in the **Collection / exhibits**, and never sells anything the player marked "keep". Decide how "keep" is marked
  if it doesn't exist yet.
- The price bonus stacks with Display Lights but stays small, so it never beats an upgrade.

## 4. Shifts, hiring, prices

- **1 shift = 30 minutes online on your own plot** (Config `ShiftSeconds = 1800`). Time only counts while the player is in the
  game, so nobody loses a paid hire while offline. There is no in-game day cycle yet; if one is added later, a shift can follow it.
- **Hiring Board:** a board in the shop (Sean's UI) shows **3 candidates that change every real day** (same for the day,
  like the skin stock). Each card shows role, rarity, accuracy or refill speed, and price **before** hiring: no random pulls.
  Higher player levels unlock higher-rarity candidates (decide the levels).
- **Slots:** 1 Restorer + 1 Merchandiser at a time to start (Config). More slots could be a later upgrade.
- **Price:** cash only. Aim for a hire to earn a bit more than it costs over its 3 shifts, not a lot more. Starting numbers
  (balance in docs/02 after testing): Common 250, Rare 1,200, Epic 5,000, Legendary 20,000.
- **No Robux, ever.** Staff are an earning advantage (docs/11 rule: Robux never buys advantage).
- Firing early: allowed, no refund (decide).

## 5. Build stages (one at a time, test each)

1. **Config + data:** `src/Shared/Config/Staff.luau` (roles, rarities, accuracy table, delays, prices, ShiftSeconds, slots).
   Data template: `staff = { restorer = nil | {rarity, shiftsLeft, secondsIntoShift}, merchandiser = ... }`.
   **Ask Ace before changing the template.** Add a `StaffCheck` test (accuracy ranges, refusals, shift countdown).
2. **StaffService (server):** hire (validate: type, slot free, candidate is in today's board, affordable, level), shift timer
   (only while online), leaving after 3 shifts, `StateChanged` updates. Admin commands for testing: `/staff me restorer epic`,
   `/unstaff me`, `/shift me` (skip a shift).
3. **Restorer job:** bench claim, timer, roll the score, finish the item through the same path a normal restore uses (ask Dwayne
   which function), half XP. A simple NPC standing at the bench is enough at first.
4. **Merchandiser job:** hook the "item sold" moment in the display/customer code, wait the delay, list the chosen item.
   **Progress 2026-12-12:** the stage 3 and 6 NPCs are built in `src/Client/StaffNpcs.luau`. It reads the plot attributes
   `StaffRestorer` / `StaffRestorerItem` / `StaffMerchandiser`, which StaffService publishes.
   - The Restorer stands at Bench1 and steps away while you stand at the bench (tested in Play).
   - The Merchandiser stands by Shelf1.
   - Looks change per rarity, with Taglish bubbles.
   - **Later the same day:**
     - The Legendary Merchandiser matches wishes: `Config/Staff` Legendary has `wishMatch = true`. `PickShelfItem` prefers a
       restored item in a category that an unserved customer in the shop wishes for (read-only `CustomerService.GetCustomers`).
     - Sounds:
       - When the Restorer finishes, a 3D "restored" chime plays at the NPC.
       - When the Merchandiser lists an item, the server bumps the plot attribute `StaffMerchandiserListed`. The NPC
         points, says a line and plays a "click".
     - testAll passes (StaffCheck 58/0).
     - The listing reaction needs a real sale to see in Play (not yet seen).
5. **Hiring Board UI + staff panel:** cards, Hire button (fires a `RequestHireStaff` remote), "shifts left" on the HUD or panel,
   phone layout.
6. **Polish:** staff NPC looks per rarity, a "your Restorer finished a Tin Robot (2 stars)" toast, sounds.

## 6. What it touches (for the plan)

| Area | Change | Who to tell |
|---|---|---|
| Data template | new `staff` field | Ace (must approve) |
| Remotes | `RequestHireStaff`, `RequestFireStaff` (+ docs/03 §6) | Ace |
| Restore code | a server path to finish an item without the minigame | Dwayne |
| Display / customer code | an "item sold" hook | Sean / Ace |
| UI | Hiring Board, staff panel, toast | Sean |
| Docs | this file, docs/02 (prices), docs/03 (remotes, data), STATUS | whoever builds it |

## 7. Open questions (answer before stage 1)

1. Is this inside the MVP scope (docs/04 §I), or after launch?
2. Restorer: auto-picks items, player assigns, or both?
3. How does a player mark an item "keep" so the Merchandiser won't sell it?
4. Which player levels unlock Rare / Epic / Legendary candidates?
5. Early firing: allowed? Refund?
