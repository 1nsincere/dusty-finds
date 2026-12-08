# 23: "Busy Shop, Good Neighbours" (final proposal, version 1)

Status (2026-12-08): **steps 1, 1b, 2 and 3 built, need testing** (v1 skips the parcel, travel lock and counter requests). New Year pack moved to next week (release planned next week). Combines Ace's mess idea, Sean's favor idea and the ideas in `ServerStorage.Docs`.

**Loop:** customers visit → they leave messes → a clean shop earns bonuses → a customer asks for something → you restore it and deliver it → more neighbours and stories later.

## Step 1: Shop messes + Spotless bonus (no data change)
- A customer leaves a pile in front of a stocked shelf (Kid: mud, others: dust). Max 2, at most one per 3 min. None in the tutorial, below level 3 or while closed.
- That shelf cannot sell until swept: walis tambo, 3 swings/taps. No physical blocking; CustomerService leaves that shelf out of what customers can buy.
- **Spotless:** no mess left longer than 1 min for 10 min → higher tip chance until one is. Not saved.
- Files: `Config/Messes`, `Services/MessService`, `CustomerService`, `RobberService.ShowSweep`, `/mess`.

## Step 1b: Decline a customer (no data change, one new remote)
**Problem:** once a customer wants a displayed item, the owner cannot move it (for example to a pedestal) until the visit ends.

- When you try to move a reserved item, ask: **"A customer wants this. Decline them?"** (Decline / Keep for them).
- Decline: the customer leaves disappointed ("Sayang naman!"), the item is free, and the move goes ahead.
- **Consequence:** no tips on your next 3 sales, and the next customer takes 60 s longer to arrive. No money, items or rating are lost.
- Not allowed once that customer is being served at the till. Owner only; a visitor cannot decline.
- Numbers live in `Config/Economy`. Not saved.
- Files: `Shared/Remotes` (`RequestDeclineCustomer`), `docs/03_Architecture.md` §6, `CustomerService`, `CustomerNpcService`, the display window in the client.
- Done when: declining frees the item and applies the penalty once; keeping changes nothing.

## Step 2: Customer habits (no data change)
Kid runs to toys; Grandpa rests on the bench; Teen checks their phone, may just look; Collector admires exhibits first; everyone complains at messes and claps for very rare items.
Files: `Config/Customers`, `Config/CustomerLines`, `Services/CustomerNpcService`.

## Step 3: Favors (adds saved field `favors`, needs Ace's OK)
- A named customer asks at your counter, or a neighbour asks at their door. 1 active, 3 per day, no timer, droppable.
- Ask = category + minimum stars. Deliver to a random house in town (`Config/Favors.Houses`), marked 📦. Pay about 1.3x item value + XP.
- Files: `Config/Favors`, `Services/FavorService`, `Controllers/FavorController`, `Remotes`, `DataService.TEMPLATE`; 4 house markers in Studio.

| Neighbour (existing `Config/Cast`) | Favor | Comes from the Studio doc's |
|---|---|---|
| Ate Joy (baker) | Something for the kitchen | Mang Tomas kitchen quests |
| Ma'am Cora (teacher, collector) | Rare or better piece | Museum Curator + Collector |
| Lola Nena (antiques) | Something old for the home | Aling Rosa errands |
| Bunso (kid) | A toy | New |

Check the category names against `Config/Items` when building.

## Goal for passes: make them wanted, never needed
Flow: short first delivery (learn it free) → longer, better-paid deliveries → "a ride would be nice" → one quiet button to the store.

| Moment | Pass it points to | How |
|---|---|---|
| Long delivery | Roller Skates / Skateboard / Hoverboard | small button on the favor bar (built) |
| Inventory full while saving favor items | Big Storage Room | later |
| Busy day of favors | 2x XP | later |

Rules: every favor is fully doable on foot (Sprint is free); no popups, timers or fake urgency; nothing is slowed down or made worse to sell a fix; favors can always be dropped; the button hides if you own a ride or the pass is not on sale.

**To do before release:** create the three ride passes on the Creator Dashboard and put their ids in `Config/Monetization` (`passId` is 0 now).

## Later updates (in this order)
1. **Secret finds:** an old photo or letter inside a restored item starts a story favor (replaces "message in a bottle").
2. **Hidden crates and litter** around town, with daily limits.
3. **Tanod patrol:** shoo sneaky visitors with the broom (with Tanod Berto).
4. Closing-time report, neighbour friendship, more mess types, Tourist and Bargain Hunter customers.

**Not doing:** Legends multipliers, fires, countdown timers, losing items, ridable boats, lamp lighting.

## Done when
- A mess blocks one shelf's sales and sweeping restores them.
- All four customer types show their habit and still finish their visit.
- A favor pays exactly once, survives a rejoin and respects the daily limit.
- Works with 2 players and on a phone.
