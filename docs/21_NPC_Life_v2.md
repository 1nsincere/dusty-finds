# 21: "Bayan Life", the living town update (final proposal)

> Status: **PROPOSAL, not built.** Written 2026-12-07 by Ace + Claude. Needs the team's "go" (it touches data, remotes and config).
> Sources: `docs/13_NPC_Life_Brief.md` (v1, mostly built), Studio doc `ServerStorage.Docs.NPCBehaviorProposal` (v2 brainstorm, not in Git:
> copy it into the repo), and the Studio assistant's "Pasko Festival Park" idea.
> Read `CLAUDE.md`, `docs/STATUS.md`, `src/Shared/Config/{Seasons,TownPoints,Townsfolk,Customers}.luau` first. Verify names in code.

---

## 0. The idea in one paragraph

Today the town NPCs are strangers on loops: they walk, sometimes stop, and nothing connects them to the shops. **Bayan Life** gives the town a
**cast**: named neighbours with jobs, routines, friends and opinions. The same people walk the park, sell at the stalls, shop in *your* store,
knock on your door as carolers, and gossip about what happens on the server. Everything is one shared universe (think how the MCU links its
films): every NPC belongs somewhere, and every system feeds the others. It's built as a **permanent base plus season packs**. Pasko (Christmas)
ships first, and Bagong Taon (New Year), Fiesta and later seasons are new *config and decor*, not new code.

---

## 1. Design rules (why it stays future-proof)

1. **Base vs season layer.** Everything splits into a permanent base (park layout, cast, routines, systems) and a swappable **season pack**
   (decor folder, outfits, lines, door visitors, donation rewards). Changing season = changing data, never code.
2. **One season source of truth:** `Config/Seasons.luau` (already exists, `SeasonService` reads it). Seasons get a `priority` so overlaps work
   (Pasko runs Dec 1 - Jan 6; Bagong Taon Dec 31 - Jan 1 beats it while active).
3. **Every system has a `default` and per-season overrides**, with fallback: no Pasko outfit → default outfit; no New Year lines → normal lines.
4. **Slots, not objects.** The park has named *slots* (Landmark, Stalls 1-4, Bridge arches 1-4, Lamp decor) that each season fills.
5. **Cosmetic first, economy small.** Town life never becomes a money farm. Rewards are mostly cosmetic and capped. **No Robux anywhere** in this update.
6. Town walkers stay **client-side and deterministic** (cheap, same for everyone). Anything with money or items (carolers, donations, customers) is **server-side**.

---

## 2. The park redesign (permanent base + Pasko pack)

**Permanent base (all year):**
| Area | Base design | NPC use (TownPoints rows) |
|---|---|---|
| Center (PlazaCore / PlazaInlay) | **Landmark slot**: a round raised platform that is the park's meeting point | gathering ring, photo spot, event crowd spot |
| Lawn ring + 4 PathLawns | real trees to break up the flat cream, **benches facing the center**, a small play area | sit, chat in pairs, kids play |
| 4 PathIslands | **4 stall frames** (roof, counter, sign slot): the stall goods swap per season | vendor + buyers |
| 4 bridges | **arch frames** at each entry (the "gates") | carolers / parade enter here |
| 8 lamps | keep, add **one warm light each** (not neon-only) | none |
| Notice board (new) | **"Chismis Board"**: a SurfaceGui with live town news (see 3.4) | NPCs stop and read it |

**Pasko pack** (folder `ServerStorage.SeasonDressing.Pasko`, cloned in by `SeasonService` while active):
- Landmark: the **Christmas tree with a parol on top**, and a **gift pile** at its base that grows with donations (section 3.3).
- Fairy lights on the lawn trees, parols on the bridge arches, wreaths on the lamps.
- Stalls: **bibingka, puto bumbong, tsokolate, and a "Pamasko" booth** (the donation point).
- Small snow effect over the island only, off with Reduce effects.

**Next packs, same slots (examples):** Bagong Taon = a countdown clock on the landmark, torotot / round-fruit stalls, a fireworks show at
midnight game time. Fiesta = a bandstand, banderitas over the bridges, a parade route.

**Performance budget (phones first):** at most **12 real lights** in the park (glowing Neon for the rest), **1 particle emitter** for snow,
the season folder under 400 parts, all decor `CanCollide = false` / `CanQuery = false` unless walked on.
**Before building in Studio:** back up the current park to `ServerStorage.ParkBackup_<date>` (as with `PlazaBackup_*`).

---

## 3. The systems

### 3.1 The Cast (the connected universe)
A new `Config/Cast.luau`: about **10-12 named townsfolk**. Each one has:
- `name`, `role` (vendor, tanod, jeepney driver, lola, kid...), `home` zone, `customerType` (Kid / Teen / Grandpa / Collector).
- `schedule` by game clock (morning stall, noon park bench, afternoon shopping, evening carols in Pasko). This uses the existing `Hours` clock.
- `friends` (who they chat with in the park) and `lines` per mood/season, with placeholders (`{shop}`, `{item}`, `{friend}`).
- `outfits = { default = "...", Pasko = "...", BagongTaon = "..." }` (falls back to `default`).

Example cast (names are placeholders, change freely): **Mang Ramon** (fishball vendor), **Lola Nena** (park bench, loves antiques),
**Ate Joy** (Panaderia), **Kuya Jun** (jeepney driver), **Tanod Berto** (runs the Tanod recovery post from the robber system),
**Bunso and Totoy** (kids, the carolers), **Ma'am Cora** (teacher, Collector type). **Don Kritiko** and the **Sneaky Visitor** (robber)
already exist and join the cast officially.

**How they connect:**
- Cast members walk the town graph like normal walkers, but **on their schedule**, and they stop at *their* places.
- They **visit player shops as named customers** (`CustomerNpcService` picks a cast member when one is "out shopping" in the schedule).
  While they're in a shop, their town copy hides (an attribute the client reads), so you never see two Lola Nenas.
- Their lines reference each other and the server: "Mang Ramon says your toys are the best!", "Did you hear? {shop} got Critic's Choice!".
- Everyone else stays as generic "extras" (same walkers as today, with better outfits, 3.5).

### 3.2 Activities (no more just walking)
Upgrade `TownPoints` stops into **activities** (new `kind` values, same table):
`sit` (bench), `chat` (two cast friends face each other and trade lines), `buy` (stall, then walk away holding the food prop),
`play` (kids chase round the landmark), `photo` (pose at the landmark), `read` (Chismis Board), `gather` (crowd at the landmark during events:
Don Kritiko, Lost Boxes, the New Year countdown). Bubbles keep the 50-stud / Reduce-effects rules. All client-side, no server cost.

### 3.3 Door Visitors: carolers ("Namamasko") at every shop
One server system, **DoorVisitorService**. The season pack sets *who* knocks. Pasko = carolers. Bagong Taon = kids with torotot.
Fiesta = the marching band.
- Once per game day per online shop (late afternoon, shop open, owner online and near), 2-3 cast kids walk to the shop door and sing (a bubble + jingle).
- A prompt on them opens a small choice:
  1. **Give pamasko (cash):** 3 fixed tiers from config, scaled to the player's level so it's always "small" (e.g. ~2% / 5% / 10% of an average sale).
     They thank you by name, and you earn **Bayanihan points** (3.4). The top tier also gives a cosmetic "Salamat" card in the Collection Book.
  2. **Give an unrestored item you don't want:** Common/Uncommon **only** (Rare+ is blocked so nobody loses a good find by mistake). The item
     leaves your inventory, you earn more Bayanihan points, and **it appears in the park's gift pile** under the tree.
  3. **"Pasensya na po"** (sorry, not today): they wave and leave. **No penalty, no guilt.** Kids play this game.
- Rules: the server decides everything (amounts from config, ownership, distance, cooldown, item checks). It's a sink for junk items and spare cash,
  not a source of money.

### 3.4 Bayanihan Drive (the server goal that links shops together)
- Every donation (cash tier or item) adds to a **server-wide gift pile** and to your **personal Bayanihan points for this season**.
- The gift pile under the tree grows in visible stages. When the server goal is reached, the park runs **"Noche Buena"**: the cast gathers, there
  are lights and a short show, and everyone online gets a small cosmetic reward. Then the goal resets bigger.
- Personal points fill a **season reward track** (cosmetic only: a parol for your shop front, a caroler-hat aura, a title). Next season, same
  track system with new rewards from config.
- The **Chismis Board** shows the server's story: the gift pile progress, the top donors (opt-out in Settings), Critic's Choice, the last
  Mythic found, "Sneaky Visitor caught by {player}!".
  **Built 2026-12-08:** Server Lib `TownNews` -> Workspace `ChismisNews`; client `ChismisBoardController`. Top donors are left out until there is a Settings opt-out.

### 3.5 Outfits (avatars without the risk)
- Dress the rigs **once in Studio** and save them as models in `ReplicatedStorage.Assets.Outfits` (the client walkers need them there):
  **one designed outfit per cast member per season** (the team designs these, so no one's real avatar is used), plus about **20 extras** built
  from the avatars of people who agreed.
- No runtime avatar loading at all: nothing can fail, nothing lags on phones. Customers, town walkers and carolers all pick from the same models.
- More looks later = more models, no code.

---

## 4. Shipping plan

**Pasko release (target ~Dec 20). Must-have:**
| Stage | What | Owner (suggested) |
|---|---|---|
| 1 | Park base redesign + Pasko pack folder + `SeasonService` clones it in | Sean (with the Studio assistant, backup first) |
| 2 | Outfit models (cast Pasko outfits + extras) + walkers and customers use them | Ace pipeline, Dwayne / Sean dressing |
| 3 | `Config/Cast` + schedules + activities (sit, chat, buy, play, photo, gather) | Dwayne |
| 4 | DoorVisitorService + carolers + the 3 choices | Dwayne (behaviour) + Ace (cash / items / validation) |
| 5 | Bayanihan points, gift pile stages, Noche Buena, Chismis Board | Ace (data) + Sean (board UI) |
| 6 | Full pass: Play, 2-player server, phone, Reduce effects, no Output errors, `*Check` tests | everyone |

**If time runs short, cut in this order:** Noche Buena show → reward track (keep points only) → Chismis Board → cast customers in shops.
**Never cut:** the park, outfits, activities and carolers. Those are the "town feels alive" core.

**Bagong Taon pack (target ~Dec 30, small):** landmark countdown clock, torotot kids as door visitors, New Year lines, a fireworks show at the
countdown (reuse the Noche Buena show code). **Config + decor only.** If it needs code, the base was built wrong.

**Later updates (parked):** Suki regulars (cast members who become *your* suki: they fit straight into the cast), the Three Patrons event
(start at 2x / 3x / 5x, not 15x), Turista, Bargain Hunter, the Fiesta pack.

---

## 5. Contracts this touches (needs "go", CLAUDE.md 6.2 / 6.6)

- **Data template (Ace OK needed):** `bayanihan = { season = "Pasko2026", points = 0, claimed = {} }`, and the Salamat cards in the collection data.
  Keyed by season + year so next year starts fresh.
- **Remotes:** one new client→server remote `RequestDoorVisitorChoice(choice, arg)` (validated: type, owner, distance, cooldown, tier from config,
  item uid owned / unrestored / rarity allowed). Add it to `Shared/Remotes.luau` + `docs/03` §6.
- **Config:** new `Cast.luau`, `DoorVisitors.luau`, `Bayanihan.luau`. Extended `Seasons.luau` (`priority`, `dressing`, `doorVisitor`) and
  `TownPoints.luau` (new kinds).
- **Studio:** `ServerStorage.SeasonDressing/`, `ReplicatedStorage.Assets.Outfits/`, park slots named exactly as in section 2.

## 6. Risks to watch

- **Exploit:** opening cheap crates only to donate items for points. Points per day are capped, and rewards are cosmetic.
- **Two copies of one cast member** (town + shop): the hide rule in 3.1 must be tested with 2 players.
- **Performance** of the park dressing and of extra animated walkers: profile on a phone at stage 1 and stage 3.
- **Scope:** this is big for 13 days. Stick to the cut order above. Better a smaller update that works than a broken big one.

## 7. Decisions (Ace, 2026-12-07)

1. Cast names/roles: OK. Outfits: templated for now, built from cool catalog looks (no real players' avatars needed).
2. `bayanihan` data field + the new remote: **approved**.
3. Pamasko tiers and point caps: Claude decides (in `Config/DoorVisitors` / `Config/Bayanihan`, tune later).
4. Noche Buena reward: a **placeholder** Pasko cosmetic for now, final art later in Blender.
5. Claude builds the whole park (Blender art + Studio + code). Full redesign approved.

## 8. Performance contract (fits `docs/18_Performance_Handoff.md`)

Golden rule from doc 18: **no new lag**. High-end devices keep full quality, and everything scales down through `GraphicsController` tiers.
- **Mesh reuse:** every repeated piece (bench, tree, stall, arch, lantern) is ONE uploaded mesh cloned, never unique copies.
- **Triangles:** under 20k per mesh. The whole park dressing is under ~60k triangles; benches/props a few hundred each.
- **Lights:** the park adds **at most 12** real lights (the tree's glow is Neon, the twinkle is colour changes on ~40 Neon bulbs).
  `GraphicsController` already caps lights per tier: new lights must be normal `PointLight`s so it can find them.
- **Particles:** reuse the existing `ChristmasController` snow; no new emitters except one small one at Noche Buena (off on Low tiers).
- **Collision:** decor `CanCollide/CanQuery/CanTouch = false`, `CollisionFidelity = Box`, all anchored, `RenderFidelity = Automatic`.
- **NPCs:** town walkers stay client-side and deterministic. Cast members are the SAME walkers with a name and a schedule, not extra rigs.
  Activities are animation + bubble only (no pathfinding per frame). Walker cap stays 30 (8 on phones).
- **Lazy-load:** park-only client code (Chismis Board, Noche Buena show) loads through the Client Main proximity triggers (doc 18 Phase 3.1).
- **Server:** the door visitors are short-lived server NPCs (one group per shop per game day, despawn after), like the robber.
- **Check:** before/after numbers in Studio (instances, primitives, lights, fps) + the Low tier, written into STATUS.

## Built 2026-12-08, part 2: the plaza
- Food carts rebuilt in Blender (`tools/blender/food_carts.py`, `tools/studio/BuildFoodCarts.luau`) in a new layout: a hawker nook
  (ihaw-ihaw, banana cue, fishball) with a karinderya between the carts, pandesal by the museum path, halo-halo west, taho north.
- Plaza props (`tools/blender/plaza_life.py`, `tools/studio/BuildPlazaLife.luau`): banderitas on bamboo poles, monobloc chairs + tables
  (EatSeat1..6), clay pots. The park island layout is no longer an even ring (`tools/studio/LayoutBayanPark.luau`).
- ParkLifeController adds plaza slots: `buy` at each cart (Config ParkLife.CartBuyers) and `eat` at the tables (ParkLife.EatSeats),
  arriving along the plaza ring path (ParkLife.PlazaRingR). Same budget rules as the park (reduced mode halves them).

## Built 2026-12-08, part 3: visitors, pond, bridges, plaza details
- Visitors: `Cast` entries with `foreigner = true` (Marco, Giulia) are placed by ParkLifeController (ParkLife.Visitors /
  VisitorChatSpot / VisitorEatSeat), never in the normal rotation. A chat pair with a visitor plays `ParkLife.Convos` in order.
- Pond: `BayanPark.Pond` (pads, lotus, reeds, stones, `Koi` folder swum by the client). Optional `RippleImage` attribute.
- Bridges: canal bridge art over the moat (`BayanPark.Bridges`), arch-shaped invisible walkways in `Park.BridgeWalk`.
- Plaza details: `CanalTownAssembly.PlazaDetails` (tarpaulins, piko, crates, aspin, cat, bike). Season text on Tarp1.
