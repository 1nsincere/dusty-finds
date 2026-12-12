# 33. SIDE QUESTS PLAN (README): favors that use the new town

**Status (2026-12-11): plan only.** Owner: Dev 1 (Ace) for FavorService/data, Dev 3 (Sean) for boards, UI and neighbours.
Goes with `31_Remap_Master_Plan.md` (commons, favor boards, decor spots) and `32_Jeepney_NPC_Plan.md` (far deliveries).
Rules from doc 23 still hold: **no** Legends multipliers, fires, countdown timers, losing items, ridable boats.

---

## 1. Goal

Side quests send players **out of the shop and across the new map** with items they restored, so the town feels used, not
decorative. Every favor feeds the core loop: it takes a restored item and pays money + XP (more than the shelf), and it
points the player at a part of town they haven't seen yet.

**Done when:** a player can read a favor board at their commons, accept a favor, walk or ride to the address, deliver, get paid,
and the "need testing" items from doc 23 are ticked off.

## 2. What exists (read from the code, 2026-12-11)

| Piece | Where | Facts |
|---|---|---|
| Config | `src/Shared/Config/Favors.luau` | `PerDay` 3, `PayMultiplier` 1.3 x shelf price, `FarStuds` 220 -> `FarPayMultiplier` 1.6, `Xp` 15, `Reach` 12. 13 `Houses` (delivery spots at Y 8.5), 4 `Neighbours`: AteJoy (Kitchen 2★), Bunso (Toys), LolaNena (Decor 2★), MaamCora (Rare+ 2★). |
| Server | `src/Server/Services/FavorService.luau` | `Talk(player, id)` accepts, `Deliver(player, house)` pays; picks a matching item from inventory; data key `favors` = `{ day, done, active }` (data v19). Notifies with `Remotes.Notify`. |
| Remote | `Shared/Remotes.luau` | `RequestDropFavor` (give up). Talk/deliver go through prompts. |
| Client | `src/Client/Controllers/FavorController.luau` | Marker + prompt for the active favor. |
| Status | doc 23, STATUS | Built, marked **"need testing"**. |
| Items | `Config/Items.luau` categories | Decor 29, Music 10, Toys 9, Electronics 7, Kitchen 6. **No neighbour asks for Music or Electronics.** |

## 3. Design

- **Favor boards** at each of the 6 plot commons (doc 31 R4) plus one at the plaza. A board shows today's open favors from
  the neighbours of that district (SurfaceGui, read-only; accept still happens by talking to the neighbour, no new remote).
- **One neighbour per district**, standing at a real door near their district's landmark, so favors spread players over the whole map:

| District | Neighbour (new ids in caps are proposals) | Wants | Why there |
|---|---|---|---|
| Fiesta plaza | AteJoy (exists, move spot only if needed) | Kitchen 2★ | panaderia by the plaza |
| West gardens | LolaNena (exists) | Decor 2★ | old houses, the hills |
| South salvage | Bunso (exists) | Toys | near the warehouse |
| City side | MaamCora (exists) | Rare+ 2★ | collector, by the overpass |
| North fishing village | `KUYABERT` (proposal) | Music | plays at the pier at night |
| East city | `TITOJUN` (proposal) | Electronics | repair stall by the deck stop |

- **Far deliveries** (already in config): a house more than `FarStuds` away pays x1.6. After the Grand Loop ships, the long
  ones are naturally "take the jeep" trips. No new rule needed.
- **Decor-only spots (Ace, 2026-12-11): fishing spots and photo spots are decoration for now**, built from Parts with real
  materials: pier stools (WoodPlanks), rod racks (Wood + Metal), bait buckets (Metal cylinders), photo frames (Wood/Marble
  frame + Neon accent), "selfie" footprints (Slate tiles). No prompts, no data, no rewards. They give each place a reason to stop and look.

## 4. Phases

### Q0: Test what is built (no new code)
1. Play: talk to each of the 4 neighbours, accept, deliver with a matching item, check pay = shelf price x 1.3 (x1.6 if far),
   XP +15, `PerDay` limit 3, `RequestDropFavor` works, data saves across a rejoin.
2. 2 players: two different favors at once, no mix-up.
3. Edge cases: no matching item (clear message), inventory changes mid-favor, tutorial not done.
4. Fix only bugs found; mark doc 23 "need testing" items done. **Gate before Q1.**

### Q1: Addresses follow the remap (config only)
- After each map phase (R2-R4), re-check every `Houses` entry still sits on open ground in front of a real door.
  If a house went to the archive (doc 31 R3), move the address with it in `Config/Favors` in the same commit.
- Add addresses in districts that have none (north village, east city, gardens), so the random pick covers the whole map.
- Tool: a read-only Studio check (raycast down + 6-stud head room at each address), run after every phase.

### Q2: Favor boards (Studio + client, no new remote)
- 7 boards (Wood frame, Plaster panel, ClayRoofTiles cap) in `Remap.R4_Commons`, each with attribute `District`.
- `FavorController` fills a SurfaceGui per board from the neighbours whose new config field `district` matches, using data it
  already has (ClientState). Text only, no images.
- Config change: add `district = "Plaza"` etc. to each neighbour (shared contract: **needs Ace "go"**).

### Q3: Two new neighbours (config + Studio NPC)
- Add KuyaBert (Music, 1★) and TitoJun (Electronics, 2★) to `Neighbours` with real Taglish lines (see the NPC dialogue memory/style:
  Gen Z + Taglish, not textbook English). Models from `ServerStorage.NPCs`/Cast looks.
- **Built 2026-12-12** (Ace asked for it, including the new config ids):
  - Houses 16-18 were added at the end of `Houses`.
  - Models: `ServerStorage.NPCs.KuyaBert` (a Jogger copy) and `TitoJun` (a Vendor copy).
  - Both spawn with their talk prompt, and FavorService logged no warnings.
  - A full deliver test still needs a profile with the tutorial done.
- Check `PerDay` 3 still feels right with 6 neighbours (it should: 3 favors, more choice).

### Q4: Decor spots (Studio only, real materials)
- 13 fishing spots (piers, canal quays, basin) and about 17 photo spots (landmarks, hill towers, overpass deck, plaza stairs).
  Placed during R2-R7, each a small Model in its phase folder named `FishingSpot_N` / `PhotoSpot_N` so a later system can find them.
- No prompts, no scripts. Under 25 parts each.

### Q5 (later, needs a separate "go"): make the spots playable
**Built 2026-12-12, the part that saves nothing** (`src/Client/Controllers/PhotoSpotController.luau`, in Client Main ORDER):
- **What the player sees:** every Model with `PhotoSpot = true` (18) gets a local "📸 Picture!" prompt. Pressing it:
  - turns you to face the camera and plays a wave
  - frames you through the photo frame (or with the landmark) for 3.5 s, with the HUD hidden
  - shows a shutter flash, a "click" sound and a "Smile! Screenshot time" caption
- **How the camera is placed:** it tries 4-5 directions and takes the clearest, pulling in if something is in the way.
- **Rules kept:** client only, no remote, nothing saved.
- **Tested in Play** at PhotoSpot 2, 3 and the Fiat: clear view each time, the HUD comes back, 0 errors.
- **Streaming:** spots that stream in later get their prompt when their parts arrive.
- **Still a decision for Ace:** the postcard collection page and the fishing minigame (data template / economy).
Ideas only, not scheduled: a photo "postcard" collection page (would touch the data template: CLAUDE.md 6.6), a calm fishing
minigame that finds dusty items (would touch Items/Crates config and the economy). Decide after the remap ships and players have tried the map.

## 5. Contracts this touches
| Change | Contract | Needs "go" |
|---|---|---|
| `district` field on neighbours | Config schema (Favors) | yes |
| 2 new neighbour ids | Config ids | yes |
| Address moves | Config values | no (part of each map phase) |
| Q5 anything | data template / economy | yes, separate decision |

## 6. Test checklist (every phase)
1. Accept + deliver one favor in each district touched.
2. 2 players: favors independent; boards show the same open favors to both.
3. Phone: board text readable, prompts reachable.
4. Output: no warnings from `[FavorService]` / `[FavorController]`.
5. Rejoin: active favor and the day count saved.
