# 02: Progression & Economy

All numbers here are **starting values**. They go into `ReplicatedStorage/Shared/Config/*` and get tuned
from playtests. Never hardcode them in services.

Pacing targets (checked with a simple simulation, see §9):

| Milestone | Target time (new player) | Simulated median |
|---|---|---|
| First sale | < 3 min | ~2 min |
| First upgrade | < 5 min | ~1–4 min |
| Lv 5: Flea Market crates | ~25 min | 23 min |
| Back Room expansion | ~1 hour | 58 min |
| Lv 10 | ~1.5 hours | 83 min |
| Lv 15 (MVP level cap) | ~3 hours | 187 min |
| Showroom | ~4 hours | 211 min |
| Collection book (non-Golden) complete | 4–6 hours | depends on luck (Legendary 1%) |

MVP gives roughly **4–6 hours** of progression plus Golden-variant hunting. Updates add crate tiers (§8).

---

## 1. Starting state
| | |
|---|---|
| Starting cash | **$100** |
| Starting inventory capacity | 8 |
| Display slots | 3 |
| Exhibit pedestals | 4 (was 1; since 2026-11-24 all 4 downstairs pedestals are usable) |
| Workbenches | 1 |
| Free Delivery | 1 Tier-1 item every **3 minutes** (max 1 waiting) |
| First box | A guaranteed **Rubber Duck** waits at the door (tutorial) |

---

## 2. Rarity

| Rarity | Index | XP per restore | First-find bonus (Tier 1 / Tier 2) | Exhibit rating points |
|---|---|---|---|---|
| Common | 1 | 10 | $10 / $50 | 0 |
| Uncommon | 2 | 20 | $25 / $125 | 1 |
| Rare | 3 | 40 | $60 / $300 | 2 |
| Epic | 4 | 80 | $120 / $600 | 4 |
| Legendary | 5 | 160 | $300 / $1,500 | 8 |

- Tier 2 items give **×2 XP**.
- **Golden variant:** 2% chance on any roll, ×3 value, ×2 exhibit points, separate collection entry.

---

## 3. Crates (shipments)

Updated 2026-11-25 (Sean, three new crates; values = average sale value at 2★, Config/Crates.luau is the source of truth):

| Crate | Price | Unlock | Items | Tier | C / U / R / E / L odds | Special pulls | Expected value per crate | Value ÷ price |
|---|---|---|---|---|---|---|---|---|
| Free Delivery | free | Lv 1 | 2 | 1 | 75 / 20 / 5 / 0 / 0 | none | ~$40 | n/a |
| **Starter Crate** | $50 | Lv 1 | 5 | 1 | 60 / 25 / 10 / 4 / 1 | Time Capsule 1.5% | ~$190 | 3.8× |
| **Yard Sale Crate** *(new)* | $90 | Lv 3 | 5 | 1 | 54 / 28 / 12 / 4 / 2 | Time Capsule 2% | ~$220 | 2.4× |
| **Flea Market Crate** | $300 | Lv 5 | 6 | 2 | 53 / 28 / 12 / 5 / 2 | Relic 0.2%, Mythic 0.08%, Secret 0.02%, Capsule 3% | ~$1,430 | 4.8× |
| **Antique Dealer Crate** *(new)* | $800 | Lv 10 | 6 | 2 | 35 / 30 / 20 / 11 / 4 | Relic 0.5%, Mythic 0.15%, Secret 0.04%, Capsule 4% | ~$2,590 | 3.2× |
| **Estate Sale Crate** *(new)* | $11,000 | Lv 13 | 6 | 2 | 20 / 25 / 27 / 18 / 10 | Relic 1.5%, Mythic 0.4%, Secret 0.1%, Capsule 6% | ~$4,660 | **0.42×** (Sean 2026-11-25: premium chase crate) |

**Late-game crates (Sean, Ace OK 2026-11-29): shown as "Coming soon", not sold yet** (`comingSoon = true` in Config/Crates;
ShipmentService refuses them). They wait for Dev 2's tier 3 items (then: `tier = 3`, `comingSoon = false`, re-check values).
Until then each one stands out by a special pull. Designs: `assets/crate-designs/crate models.png`; 3D boxes: `tools/blender/crates.py`.
Values below are at today's tier 2 items, a first guess for Ace to tune:

| Crate | Price | Unlock | Items | C / U / R / E / L odds | Special pulls (per item) | Expected value | Value ÷ price |
|---|---|---|---|---|---|---|---|
| Royal Auction Crate | $15,000 | Lv 18 | 6 | 15 / 22 / 30 / 21 / 12 | **Relic 3%**, Mythic 0.4%, Secret 0.1%, Capsule 7% | ~$5,800 | 0.38× |
| Clockwork Collector Crate | $25,000 | Lv 24 | 7 | 10 / 20 / 32 / 24 / 14 | Relic 2%, Mythic 0.5%, Secret 0.12%, **Capsule 15%** | ~$7,200 | 0.29× |
| Porcelain & Silk Vault | $40,000 | Lv 30 | 7 | 5 / 18 / 33 / 27 / 17 | Relic 2.5%, **Mythic 1.2%**, Secret 0.15%, Capsule 8% | ~$8,700 | 0.22× |
| Grand Museum Reliquary | $65,000 | Lv 38 | 8 | 0 / 12 / 35 / 32 / 21 | **Relic 4%, Mythic 1.5%**, Secret 0.2%, Capsule 10% | ~$12,500 | 0.19× |
| Sovereign Legacy Chest | $100,000 | Lv 45 | 8 | 0 / 0 / 35 / 38 / 27 | Relic 4%, Mythic 2%, **Secret 0.6%**, Capsule 12% | ~$15,900 | 0.16× |

Note for Ace: with only tier 2 items the value ÷ price drops fast (they are late-game money sinks with a jackpot chance).
With tier 3 items the values go up; re-tune prices then. Tier 2 has only 1 Epic and 1 Legendary item, which is why these wait.

**Odds ladder rule (Sean, 2026-11-25):** a pricier crate is never worse than a cheaper one on Rare, Epic or Legendary
(players compare the percentages on the Supply board). Yard Sale was 45/30/16/7/2 and beat Flea Market (55/27/12/5/1) on
all three, so Yard Sale went to 54/28/12/4/2 and Flea Market to 53/28/12/5/2. Check this rule when adding a crate.

**Crate price pass (2026-12-02, Ace + Claude).** The tables above still show the old first-guess numbers. Prices now come from a
measured 2-star expected value (6,000 simulated rolls per crate, `Ship.RollItem` + `Formulas.sellPrice`), with the return ratio
stepping down as crates get pricier (the rarer pulls are the jackpot in the expensive ones). Starter / Yard Sale untouched.

| Crate | Old price | New price | 2-star EV per crate | Ratio |
|---|---|---|---|---|
| Flea Market | $300 | **$600** | ~$1,500 | ~2.5x (was 5.0x: far too generous) |
| Antique Dealer | $800 | **$1,200** | ~$2,750 | ~2.3x |
| Estate Sale | $11,000 | **$2,500** | ~$4,960 | ~2.0x (was 0.45x: a guaranteed loss) |
| Royal Auction | $15,000 | **$13,000** | ~$25,000 | ~1.9x |
| Clockwork Collector | $25,000 | **$15,000** | ~$27,100 | ~1.8x |
| Porcelain & Silk Vault | $40,000 | **$21,500** | ~$36,900 | ~1.7x |
| Grand Museum | $65,000 | **$35,500** | ~$56,800 | ~1.6x |
| Sovereign Legacy Chest | $100,000 | **$45,000** | ~$67,200 | ~1.5x |

Antique Dealer and Estate Sale use tier 2 items for now (there are no tier 3 items yet); move them to tier 3 when Dev 2
adds those. The new crates are set to about 3× value so they don't make Starter / Flea Market pointless; their real
draw is fewer Commons per inventory slot and more Relic / Mythic / Secret chances. Models: `tools/blender/crates.py`.

**Odds are shown on the Supply Board** for every crate (good practice, and required by Roblox if crates were ever
bought with Robux-purchased currency; see `05_Monetization_QA.md` §K3).

A crate's expected sell value is about **2–3× its price** after restoration. That keeps crates feeling rewarding;
the real limit on income is **time spent restoring and customer flow**, not crate cost.

---

## 4. Item list (MVP: 20 items, 5 categories)

Categories: **Toys · Kitchen · Decor · Music · Electronics** (used by customer wishes).

### Tier 1: Starter (12 items)
| Item ID | Name | Rarity | Category | Base value | Recipe |
|---|---|---|---|---|---|
| RubberDuck | Rubber Duck | Common | Toys | $12 | Wipe → Polish |
| Teacup | Floral Teacup | Common | Kitchen | $14 | Wipe → Polish |
| ToyCar | Toy Race Car | Common | Toys | $16 | Wipe → Reassemble (wheel) → Polish |
| DeskLamp | Desk Lamp | Common | Decor | $18 | Wipe → Replace (bulb) → Test (switch) |
| AlarmClock | Alarm Clock | Uncommon | Electronics | $32 | Scrape → Reassemble (bell) → Test (wind) |
| SnowGlobe | Snow Globe | Uncommon | Decor | $35 | Wipe → Polish → Test (shake) |
| CassettePlayer | Cassette Player | Uncommon | Music | $38 | Wipe → Replace (button) → Test (play) |
| MusicBox | Music Box | Rare | Music | $80 | Scrape → Reassemble (dancer) → Polish → Test (wind) |
| RetroCamera | Retro Camera | Rare | Electronics | $85 | Wipe → Replace (lens) → Polish → Test (flash) |
| CopperKettle | Copper Kettle | Epic | Kitchen | $170 | Scrape → Reassemble (lid) → Polish → Test (whistle) |
| TinRobot | Vintage Tin Robot | Epic | Toys | $180 | Wipe → Scrape → Reassemble (left arm) → Polish → Test (wind) |
| Gramophone | Antique Gramophone | Legendary | Music | $450 | Wipe → Scrape → Replace (horn) → Polish → Test (play) |

### Tier 2: Flea Market (8 items)
| Item ID | Name | Rarity | Category | Base value | Recipe |
|---|---|---|---|---|---|
| VinylRecord | Vinyl Record | Common | Music | $70 | Wipe → Polish |
| EnamelMug | Enamel Camp Mug | Common | Kitchen | $75 | Scrape → Polish |
| RotaryPhone | Rotary Phone | Uncommon | Electronics | $170 | Wipe → Reassemble (handset) → Test (ring) |
| Marionette | Wooden Marionette | Uncommon | Toys | $180 | Wipe → Reassemble (leg) → Polish |
| PocketWatch | Pocket Watch | Rare | Decor | $400 | Scrape → Replace (gear) → Polish → Test (tick) |
| TubeRadio | Tube Radio | Rare | Electronics | $420 | Wipe → Replace (tube) → Polish → Test (tune) |
| ShipInBottle | Ship in a Bottle | Epic | Decor | $900 | Wipe → Reassemble (mast) → Polish → Test (light) |
| Jukebox | Mini Jukebox | Legendary | Music | $2,250 | Wipe → Scrape → Replace (record) → Polish → Test (play) |

**Art budget tip:** 20 items × simple part-built models is realistic. Build Common items first (2-step recipes)
so the game is playable early; Epic/Legendary models can be prettier and come last.

---

## 5. Selling prices

```
price = baseValue × qualityMult × variantMult × wishMult + tip
```
| Factor | Values |
|---|---|
| qualityMult | ★ 0.8 · ★★ 1.0 · ★★★ 1.3 |
| variantMult | Normal 1 · Golden 3 |
| wishMult | 1.25 if the item's category matches the customer's wish, else 1 |
| tip | chance = 5% + 5% × rating stars; amount = 10–25% of price |
| Checkout bonus (the till) | Owner serves at the till and counts out the change (Dev 3, 2026-11-23): right + fast (first try, within `CashierFastSeconds` = 8 s) **+25%**; right first try **+10%**; right after a mistake **+0%** (customer upset); `CashierMaxMistakes` (2) wrong hand-overs = customer angry, pays **-10%** and leaves. Unserved customers auto-pay after `AutoCheckoutSeconds` with no bonus and no tip |
| **Quick Sell** | **Off for players since 2026-11-25** (restored items sell only on shelves). Formula kept: 70% of `baseValue × qualityMult × variantMult` (no wish, no tip) |
| **Auto sell** (2026-11-25) | Settings → Auto sell: a new item of a switched-on rarity (`Economy.AutoSellRarities` = Common, Uncommon, Rare, Epic; all OFF by default) is sold the moment its box opens for the **Dispose price** (`Formulas.disposePrice`, ~40% of its 2★ value) and needs no inventory slot. Legendary and up and Golden items are never auto-sold |

Customer pace by shop level (2026-12-09, `Economy.CustomerPace`):

| Level | Seconds between arrivals | Max inside | Patience |
|---|---|---|---|
| 1-3 | 45 | 2 | x1.5 |
| 4-9 | 40 | 3 | x1.25 |
| 10-19 | 36 | 3 | x1 |
| 20+ | 32 | 3 | x1 |

Then x 0.9 per Shop Sign level (minimum 15 s). Shop rating stars no longer speed arrivals up. Showroom +2 inside, hard cap 6. While the owner restores (up to 180 s) queued customers keep their patience and at most 1 more arrives. Shelf items marked **Keep** are never sold; the **Close my shop** setting stops new arrivals.
Max simultaneous customers: 3 (Showroom: 5).

**Rush Hour** (mini event, once per in-game day, `Config/Events`, 2026-11-29): for 150 s, shops of level 3+ players get arrivals **×0.3** as far apart and **+2** customers inside. One random **hot category**: 60% of rush customers wish for it, and selling an item of that category to a rush customer pays **+20% of its price** on top (paid by `EventService`, counted for the Top 3).

**Lucky Delivery** (mini event, 2026-11-29, `Config/Events.LuckyDelivery`): for 180 s while the Warehouse Market is open, crates bought roll **Rare and up x2** (`ShipmentService.LuckyOdds`: e.g. Starter Rare+ 15% -> 30%; Common/Uncommon give up the difference; Relic/Mythic/Secret unchanged). **Lost Boxes** gives one free crate per paid crate tier (5 boxes, any level may grab), and one of them is a **Golden Box** that always holds a Time Capsule (2 bonus Rare/Epic/Legendary items).

**Golden charms** (Shooting Stars mini event, 2026-11-29): every star caught = 1 charm (max 5, server memory only). A charm doubles the Golden chance (2% -> 4% per item) of the next crate that arrives, one charm per crate. **VIP Rush** (25% of Rush Hours): Collectors only, every sale +25% of its price. **Guess the Price** pays no money (points only).

---

## 6. Upgrades, decor, expansions

### Tools
| Upgrade | Lv 1 | Lv 2 | Lv 3 | Effect per level |
|---|---|---|---|---|
| Cleaning Brush | $150 (Lv 1) | $1,500 (Lv 5) | $8,000 (Lv 10) | Wipe/Scrape +25% speed |
| Tester Kit (new 2026-11-28) | $300 (Lv 3) | $2,200 (Lv 6) | $8,000 (Lv 10) | Test step green zone +4 / +8 / +12% wider; L3 +5 quality (took over the Repair Toolkit's bonus) |
| Polisher | $200 (Lv 2) | $1,800 (Lv 5) | $8,500 (Lv 10) | Polish +30% speed; L3 +5 quality |

> **Repair Toolkit removed 2026-11-28 (Sean):** its L1/L2 effects were never built (the repair hints are free for everyone) and only L3's +5 quality worked. Owners are refunded on join (`Economy.RemovedUpgradeRefunds`, `UpgradeService.RefundRemovedUpgrades`): $250 / $2,250 / $11,250 for L1 / L2 / L3.

### Shop
| Upgrade | Lv 1 | Lv 2 | Lv 3 | Effect |
|---|---|---|---|---|
| Display Shelves | $120 (Lv 1) | $900 (Lv 3) | $4,000 (Lv 7) | +3 display slots each (3 → 12). **Lv 4: $12,000 (Lv 11), Lv 5: $25,000 (Lv 14)**, each +2 shelves upstairs (+6 slots → 18 → 24), both need the Showroom (`levelRequires`; Sean 2026-11-28, first guess, Ace to tune). **Lv 6: $28,000 (Lv 15), Lv 7: $35,000 (Lv 17)** = shelf island downstairs (→ 30 → 36); **Lv 8: $45,000 (Lv 20), Lv 9: $55,000 (Lv 23)** = Upper Back Room shelves (→ 42 → 48), need the Upper Back Room (Sean 2026-11-29) |
| Storage Racks | $100 (Lv 1) | $1,000 (Lv 4) | $5,000 (Lv 8) | Capacity 8 → 16 → 24 → 40. **Lv 4: $14,000 (Lv 12) → 60, Lv 5: $30,000 (Lv 16) → 80** (2026-11-28) |
| Shop Sign | $300 (Lv 2) | $2,500 (Lv 6) | $12,000 (Lv 12) | −10% customer interval each. The sign changes look: painted / lit (lamps at night) / neon + floating name tag; **Lv 3 also +1 customer inside** (3 → 4, Showroom 5 → 6) |
| Delivery Van (new) | $1,500 (Lv 4) | $6,000 (Lv 9) | | Boxes waiting 3 → 4 → 5 (a full pile must be opened completely before more arrive); free delivery every 180 → 150 → 120 s |
| Comfy Waiting Bench (new) | $800 (Lv 3) | $4,000 (Lv 8) | | Customers wait +25% / +50% longer at the till (x Config/CustomerPatience) |
| Display Lights (new) | $2,000 (Lv 5) | $7,000 (Lv 9) | $18,000 (Lv 13) | Shelf items sell for +5 / +10 / +15% (before till bonus and tip; the till asks the same price) |

New-upgrade prices are a first guess (Sean, 2026-11-28): Ace to tune with the economy sim.

### Decor (one-time, fixed slots, rating points)
> **Switched off 2026-11-24 (Sean + Ace):** decor will be sold in a decor shop once the shop edit mode exists. Until then `Economy.ClosedUpgradeTabs = { Decor = true }`: the Decor tab is hidden, the server refuses decor purchases (reason `"closed"`), and decor models are not shown. Decor already bought stays saved and **keeps its rating points**. The table below is the old price list, kept for the decor shop.

| Decor | Cost | Points |
|---|---|---|
| Potted Plants (×2) | $80 each | 1 each |
| Rug | $150 | 2 |
| Wall Posters | $200 | 2 |
| Pendant Lamps | $400 | 3 |
| Neon "RE:STORE" Sign | $1,500 | 5 |
| Fish Tank (Back Room) | $3,000 | 6 |
| Fountain (Showroom) | $10,000 | 10 |

### Expansions
| Expansion | Cost | Unlock | Adds | Rating pts |
|---|---|---|---|---|
| **Back Room** (first expansion) | $6,500 | Lv 4 | A big room behind the shop (full width); the 4 downstairs exhibit pedestals move into it (the downstairs arches hide); Fish Tank slot. The 2nd workbench was removed (2026-11-24) | 3 |
| **Showroom** (second floor) | $20,000 | Lv 10 | Stairs + upstairs gallery with **6 pedestals of its own**, Fountain slot (upstairs), customer cap 5. The "+6 premium display slots" in Config are not built yet (customers stay downstairs) | 8 |

| **Upper Back Room** (second floor above the Back Room, 2026-11-26) | $35,000 | Lv 12, needs the Back Room | A gallery above the Back Room joined to the Showroom gallery: the Showroom's arched gallery wall and its 6 pedestals move into it, plus **4 new pedestals (11-14)** that count only together with the Showroom (14 pedestals in total). First-guess price, tune with the economy sim | 6 |

### Shop rating
Points = decor + expansions + exhibits. Stars: **1★ 0 · 2★ 8 · 3★ 20 · 4★ 40 · 5★ 65.**

---

## 7. XP and levels
- XP to go from level *L* to *L+1* = **round(40 × L^1.6)** for levels 1-14. **From level 15 (2026-11-29, Sean, Ace OK):** each level costs **220 XP more** than the one before (`Economy.XpLinearFrom`, `XpLinearStep`; Lv 14→15 = 2,948, Lv 49→50 = 10,428). Cumulative: Lv 5 ≈ 760 · Lv 10 ≈ 5,350 · Lv 15 ≈ 16,100 · Lv 20 ≈ 33,000 · Lv 30 ≈ 83,400 · Lv 40 ≈ 155,800 · **Lv 50 ≈ 250,200** (was ≈ 392,000 on the steep curve).
- **XP sources:** restoring (by rarity, tier 2 ×2), **selling** an item = 20% of the XP its restore gave (`Economy.SaleXpFraction`, min 1), **mini events**: 1st 200 · 2nd 120 · 3rd 60 · anyone else who scored 20 (`Economy.EventXp`, `EventXpTakingPart`).
- **Level-up reward:** $50 × new level, plus unlock popups ("Flea Market crates unlocked!").
- **Level cap: 50** (`Economy.MaxLevel`; raised from 15 on 2026-11-20, this doc caught up 2026-11-29).
- **Likes (social, docs/01 E):** an owner gets **$25 per like**, cash for at most **10 likes per UTC day** (more likes still count, no cash). A visitor can like each shop once per UTC day. Config: `Economy.LikeReward`, `Economy.LikeRewardMaxPerDay`.
- **Playtime rewards + potions (2026-12-08, Sean, Ace OK; `Config/Playtime`, `Config/Potions`, `PlaytimeService`, `PotionService`):**
  minutes played **today** (UTC day, like Daily Rewards; counted by the server, saved, so rejoining keeps them) unlock 6
  rewards, each taken once a day from Menu → Playtime: **5 min** $150 + $60 × level · **10 min** XP Potion · **20 min**
  Flea Market crate · **30 min** Money Potion · **45 min** Antique Dealer crate + $300 + $120 × level · **60 min** Super
  Potion. A crate the player's level can't open yet becomes the best unlocked one (`Daily.crateFor`).
  **Potions** (earned from playtime, and since 2026-12-08 also sold for Robux, see "Robux cash and boosts" below): Money Potion = **+50% of each customer sale's price**
  for 10 min · XP Potion = **2× XP** for 10 min · Super Potion = both for 15 min. **One of each at a time** (2026-12-09):
  a potion can't be drunk while its own boost runs (it stays in the bag); a different one can. Super has its own timer,
  so it adds on top: Money + Super = +100% sales, XP + Super = 3× XP. Longer Potions doubles every potion's time. The
  bag holds 20 of each. Timers only run while the player is online. Admin / DevTools XP is never
  boosted. The sale bonus stacks with the friend boost (both are % of the base price, not of each other).
- **Robux cash and boosts (2026-12-08, Sean, Ace OK; docs/05 K; `Config/Monetization`, `MonetizationService`):** sold on the
  Collector's Corner **Boosts** tab. Fixed amounts, the same at every level.

  | Product | Robux | Gives |
  |---|---|---|
  | Cash Pouch | 49 | $5,000 |
  | Cash Bag | 129 | $15,000 |
  | Cash Chest | 299 | $50,000 |
  | Cash Vault | 599 | $125,000 |
  | Money / XP Potion | 25 each | 1 potion |
  | Super Potion | 49 | 1 potion |
  | Potion Crate | 119 | 3 Super Potions |
  | **2x Cash** pass | 399 | +100% of each customer sale's price, forever |
  | **2x XP** pass | 249 | +1x XP, forever (not admin / DevTools XP) |
  | **Longer Potions** pass | 149 | every drink lasts 2x, boost cap 120 min |
  | **Busy Shop** pass | 249 | customers arrive 1.5x as often (the wait between arrivals / 1.5; still capped by MaxCustomers) |
  | **Fast Unbox** pass | 79 | every box item uses the quick unbox show (looks only, Passes tab) |
  | **Swift Hands** pass | 199 | Wipe / Polish need 1.5x less work, Scrape 1.5x fewer rust layers (rounded up), and the server's MinStepSeconds is / 1.5. Reassemble, Replace and Test unchanged |
  | **Offline Earnings** pass | 349 | on join: 25% of the average shelf price x the customers who would have come while away (away time / SpawnInterval), from 5 min up to 2 h. Items stay on the shelves; no other boosts apply. Level 50 with Busy Shop: about $37k for 1 h |

  Boosts **add**, they never multiply each other: 2x Cash + Money Potion = 2.5x a sale's price (plus friend boost, tip, etc.);
  2x XP + XP Potion = 3x XP. Bought potions ignore the 20-per-kind bag limit. 2x Cash does not touch cash packs or rewards.
  For scale: crates cost $50 to $45,000, so the Vault is about 2.8 top crates.
- **Friend boost (2026-11-29, Sean):** every Roblox friend in your server adds **+5%** of each customer sale's price as extra cash, up to **+25%** (5 friends). Free, never sold for Robux. Config: `Economy.FriendBoostPerFriend`, `Economy.FriendBoostMax`; server: `FriendBoostService` + `InventoryService.CompleteSale`.

| Level | Unlock |
|---|---|
| 1 | Starter Crate, Brush, Shelves, Storage, basic decor |
| 2 | Toolkit, Polisher, Shop Sign |
| 4 | Back Room |
| 5 | **Flea Market Crate**, Brush 2, Polisher 2 |
| 10 | **Showroom** (second floor), Brush 3, Polisher 3 |
| 10 | Antique Dealer Crate |
| 12 | Sign 3 |
| 13 | Estate Sale Crate |
| 14 | Display Shelves 5 |
| 16 | Storage Racks 5 |
| 22 | Brush 4, Polisher 4 |
| 25 | Tester Kit 4 |
| 35 | Brush 5, Polisher 5 |
| 38 | Tester Kit 5 |

### 7b. Restorer titles and milestone boxes (2026-11-29, Sean, team OK; `Config/Titles`)
Titles unlock by level; the player picks which owned title to wear in the **Titles** window (Menu), saved as `titleChoice` ("" = Auto: the newest one; group members' Auto stays "Vault Insider", the group title, renamed from "Shop Insider" on 2026-12-09). Milestone boxes are claimed in the same window and need room at the delivery spot (saved in `milestonesClaimed`). An admin can also give any title that isn't `locked` (saved in `titlesGiven`, 2026-12-08): that is the only way to get **Content Creator**. **Founder** belongs to one account (`Config/Titles.FounderUserId`). **Leaderboard titles** (2026-12-09): the top 5 of each board (Cash, Best Item, Collectors, Restorers) wear their place in it ("💰 #2 Tycoon", "💎 #1 Treasure Keeper", "📖 #1 Collector", "🧽 #3 Restorer") while they stay in the top 5.

**Community group gift** (2026-12-09, `Config/GroupReward`): once per account, $2,500 + 3 **Insider Crates** (group only, never sold: 4 items each, Rare 60 / Epic 30 / Legendary 10 from the tier 1-2 Rares and up, no special pulls) + the **Emerald Vault** skin set (plinth, counter, showcase; Legendary, group only, never in the stall or for vouchers) + the **Vault Insider** title. Players who claimed the old gift ($500, one crate, the pink Insider's Plinth) get $2,000 + the crates + the set once. **Members earn +10% on every customer sale** while in the group (`GroupReward.SaleBonus`, added like the friend boost; membership checked by the server when they join).

| Level | Title | Milestone box |
|---|---|---|
| 1 | Novice Cleaner | |
| 5 | Apprentice | |
| 10 | Tinkerer | |
| 15 | Restorer | |
| 20 | Journeyman | Flea Market Crate |
| 25 | Craftsman | Antique Dealer Crate |
| 30 | Expert Restorer | Antique Dealer Crate |
| 35 | Master Restorer | Estate Sale Crate |
| 40 | Grand Curator | Estate Sale Crate |
| 45 | Legendary Curator | Estate Sale Crate |
| 50 | Living Legend | Estate Sale Crate + Time Capsule |

### 7d. Don Kritiko's mutations (2026-11-29, Sean, Ace OK; `Config/Mutations`, `Config/Critic`)
Every 3rd game day (never a robber night) the critic scores each shop out of 100 and gives 1-5 stars; the stars roll mutations on that shop's pedestal items. Mutations multiply the sale price: Polished Gleam x1.25, Antique Patina x1.5, Starlit x2, Critic's Masterpiece x3 (5 stars only). Up to 1 / 1 / 2 / 3 / 3 items roll at 1-5 stars, with a 25 / 50 / 60 / 70 / 85% chance each. Only an upgrade replaces an existing mutation; an item is never made worse. Free, never sold for Robux.

### 7c. Tool levels 4-5 (2026-11-29, Sean, Ace OK): small, dear late-game steps
| Tool | L4 | L5 |
|---|---|---|
| Cleaning Brush (wipe / scrape speed) | ×1.9 · $30,000 · Lv 22 | ×2.0 · $75,000 · Lv 35 |
| Polisher (polish speed) | ×2.05 · $30,000 · Lv 22 | ×2.2 · $75,000 · Lv 35 |
| Tester Kit (green zone) | +14% · $25,000 · Lv 25 | +16% · $60,000 · Lv 38 |

Quality bonus stays at most +10 (Polisher L3+ +5, Tester Kit L3+ +5). The server's minimum step time (`Economy.MinStepSeconds`) still applies, so small items stop getting faster once a step hits it.

---

## 8. Early, mid, late game

```mermaid
timeline
    title Dusty Finds progression (MVP)
    Early (0-30 min) : Starter crates : First tools, shelves, storage : Learn all 6 interactions : Reach Lv 5
    Mid (30 min-2 h) : Flea Market crates : Back Room : Tool Lv 2 : 3-star rating
    Late (2-6 h) : Showroom : Tool Lv 3 : Exhibit Epics and Legendaries : Complete collection : Hunt Golden variants
    Updates : Antique Dealer & Estate Sale tiers : Co-op helping : Events and new item sets
```

## 9. Balancing method (avoid grinding)
1. **Keep the economy in one spreadsheet** (items, crates, upgrades) that mirrors the Config files.
2. **Rule of thumb:** the next meaningful purchase should always be **≤ 10 minutes** away early, **≤ 20 minutes** mid-game. If a gap is longer, add a cheaper intermediate purchase (decor) rather than lowering everything.
3. **Expected value check:** crate EV after restoration should stay 2–3× price. Under 1.5× feels bad; over 4× makes crates trivial.
4. **Income is time-bound, not crate-bound:** restoration speed (~1.4 items/min early) and customer flow cap income. Tools raise speed; Sign and rating raise flow. These are the real progression levers.
5. **Simulation used for this doc** (Python, 200 runs, solo player, greedy buying, ~1.4 items/min base, +15% per tool level): results in the table at the top. Re-run it when you change numbers (Claude Code can maintain `tools/econ_sim.py`).
6. **Playtest truth beats math:** record real times-to-milestone from 3–5 fresh testers (§L4 in `05_Monetization_QA.md`) and adjust.
7. Use **analytics funnels** after launch (`AnalyticsService`) for tutorial steps, first upgrade, Lv 5, Back Room. Where players drop off is where pacing is wrong.

### Pacing re-check with the playable loop (Dev 1, 2026-11-16)
Simulated a steady new player for 30 minutes (200 runs): opens boxes at once, restores with step times Wipe 6 s, Scrape 8, Reassemble 6, Replace 6, Polish 7, Test 4 plus 12 s walking and opening per item, 3 stars, buys the 50 Starter crate whenever it can and Display Shelves L1 at 120, customers every 30 s (Collectors only buy Rare+).
- Average earned: about $350 at 5 min, $720 at 10 min, $1,500 at 20 min, $2,270 at 30 min; about 44 items sold in 30 min (of at most 60 customers).
- First sale about 1.5 to 2 min and first upgrade (Shelves $120) at about 2 to 3 min, both inside the targets above.
- Level 5 needs 761 XP in total (40 + 121 + 232 + 368); at about 19 XP per restored item that is about 38 items, so about 25 min, on target.
- The shelves are empty about 60% of the time: early pacing is limited by how fast the player restores, not by customers. Real minigames that take longer than these step times will slow income; re-run this once Wipe and Polish are final.
- Not simulated: wishes (x1.25), tips, the Checkout bonus (included as a flat 5%), other upgrades, Golden items, level-up cash.

## 3b. Special pulls: Relics and Time Capsules (proposal on branch `ace/relics`, not on main yet)
Two surprises on top of the normal crate odds. Names and wording are ours: tier **Relic** (above Legendary), pull 1 the **Lost Masterpiece**, pull 2 the **Time Capsule**.
- **Relic tier** (`Rarities.Relic`, index 6): XP per restore 400 (x2 for tier 2 = 800), first-find bonus $800 / $4,000, exhibit points 16, display colour icy cyan `8CF0FF` (UiTheme). Relic is in no crate's odds table (all keep `Relic = 0`), so crate odds still add up to 100.
- **Lost Masterpiece:** each rolled item from a Flea Market crate has a 0.2% chance (`Economy.RelicChance`, 1 in 500) to be a Relic instead; never Golden, never from Free Delivery or Starter. Two Relics: **Starlight Orrery** (Decor, $6,000, Wipe, Scrape, Reassemble Ring, Polish, Test Wind) and **Clockwork Carousel** (Toys, $9,000, Wipe, Scrape, Replace Horse, Polish, Test Play). Opening one announces to the whole server: "✨ LOST MASTERPIECE! {name} unearthed the {item}!".
- **Time Capsule:** each bought crate has a chance (`Economy.TimeCapsuleChance`: Flea Market 3%, Starter 1.5%) to hold a sealed capsule: 2 bonus items (`TimeCapsuleBonusItems`) from Rare 60% / Epic 35% / Legendary 5% join the same box. The buyer gets the toast "⏳ TIME CAPSULE! Your crate held a sealed capsule: bonus treasures inside!". No new data field and no new remote.
- **Economy impact:** Flea Market average item value rises from about $204 to about $219 (+7%); capsules add about $9 (Starter) to $24 (Flea Market) of expected value per crate. A Relic restore is worth 800 XP (about a level 1 to 5 jump) and $6,000-$9,000 per sale: it is meant to be a once-in-a-session event. Tune `RelicChance` and the XP if it feels too generous.
- **Tests:** ConfigCheck 264 (relic and capsule config rules), SystemsCheck 137 (relic frequency about 0.2%, never from Free Delivery or Starter, never Golden; forced capsule adds the bonus items to the same box), `testAll` 604 passed.
- **Needs from the team before merging to main:** Dwayne: real models for `StarlightOrrery` and `ClockworkCarousel` (cyan-white placeholders exist). Sean: a Relic colour check on the Collection Book (the tier 2 page now has 10 of its 12 tiles filled), the Discovery reveal for a Relic, and the announcement style.

## 4b. Item mix v2 (Ace's decision, 2026-11-16, merged from branch `ace/items-mix`)
26 items instead of 22: **Tier 1 (15)** Rubber Duck, Floral Teacup, Toy Race Car, Spinning Top, Slime Jar, Sticker Album (Common); Alarm Clock, Snow Globe, Plush Bunny, Pocket Compass (Uncommon); Music Box, Instant Camera (Rare); Sir Clank the Tin Robot, The Brass Baron Kettle (Epic); The Silver-Tongue Gramophone (Legendary). **Tier 2 (9 + 2 Relics)** Vinyl Record, Camp Mug, Lunch Box (Common); Rotary Phone, Lava Lamp (Uncommon); Pocket Watch, Boombox (Rare); The Pixel Brick (Epic); The Midnight Neon Jukebox (Legendary); Relics Starlight Orrery and The Golden Cartridge. Removed: Desk Lamp, Marionette, Cassette Player, Retro Camera, Tube Radio, Ship in a Bottle, Clockwork Carousel (the hardest builds). Epic and Legendary have proper names; config IDs of kept items are unchanged. New values: Spinning Top $15, Slime Jar $17, Sticker Album $19, Plush Bunny $36, Pocket Compass $34, Instant Camera $85, Lunch Box $72, Lava Lamp $165, Boombox $410, Pixel Brick $890, Golden Cartridge $9,000. Crate averages stay on target (Starter about $37.6, Flea Market about $215 including the Relic chance; SystemsCheck passes). The Collection Book now splits Starter over two pages ("Starter", "Starter 2") because a page holds 12 tiles. `DataService.migrate` drops saved items and collection entries whose id no longer exists in Config, so old test profiles do not break. Models: all 26 exist in `ReplicatedStorage.Assets.Items`; the 25 placeholders are scaled to the duck's size (`Scaled` attribute), spots 0.6 studs on the outer surface. `testAll` 632 passed, 0 failed; ConfigCheck 292.
