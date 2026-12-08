# 23: "Busy Shop, Good Neighbours" (final proposal, version 1)

Status: **PROPOSAL, waiting for "go"** (2026-12-08). Nothing built. Combines Ace's mess idea, Sean's favor idea and the ideas in `ServerStorage.Docs`.

**Loop:** customers visit → they leave messes → a clean shop earns bonuses → a customer asks for something → you restore it and deliver it → more neighbours and stories later.

## Step 1: Shop messes + Spotless bonus (no data change)
- A customer leaves a pile in front of a stocked shelf (Kid: mud, others: dust). Max 2, at most one per 3 min. None in the tutorial, below level 3 or while closed.
- That shelf cannot sell until swept: walis tambo, 3 swings/taps. No physical blocking; the server leaves the item out of `DisplayService.GetAvailable`.
- **Spotless:** no mess left longer than 1 min for 10 min → higher tip chance until one is. Not saved.
- Files: `Config/Messes`, `Services/MessService`, `DisplayService`, small client effect and alert.

## Step 2: Customer habits (no data change)
Kid runs to toys; Grandpa rests on the bench; Teen checks their phone, may just look; Collector admires exhibits first; everyone complains at messes and claps for very rare items.
Files: `Config/Customers`, `Config/CustomerLines`, `Services/CustomerNpcService`.

## Step 3: Favors (adds saved field `favors`, needs Ace's OK)
- A named customer asks at your counter, or a neighbour asks at their door. 1 active, 3 per day, no timer, droppable.
- Ask = category + minimum stars. Deliver the parcel on foot (fast travel off). Pay about 1.3x item value + XP.
- Files: `Config/Favors`, `Services/FavorService`, `Controllers/FavorController`, `Remotes`, `DataService.TEMPLATE`; 4 house markers in Studio.

| Neighbour (existing `Config/Cast`) | Favor | Comes from the Studio doc's |
|---|---|---|
| Ate Joy (baker) | Something for the kitchen | Mang Tomas kitchen quests |
| Ma'am Cora (teacher, collector) | Rare or better piece | Museum Curator + Collector |
| Lola Nena (antiques) | Something old for the home | Aling Rosa errands |
| Bunso (kid) | A toy | New |

Check the category names against `Config/Items` when building.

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
