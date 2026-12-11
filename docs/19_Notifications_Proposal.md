# 19: Notifications overhaul: findings + proposal (2026-12-06). PROPOSAL, nothing built

> Asked by Ace: notifications must match what they are about (rarity restocks, events, robber, Don Kritiko...), events must be impossible to miss,
> and the whole notification layer needs a pass. Claude swept every sender and every screen. This doc is the list; **no code was changed**.
> Owners: Ace (systems), Sean (UI: dock, banners, event chips).

> **STATUS (2026-12-07): BUILT, all 6 phases (see docs/STATUS.md). Changes from this plan: the event START moment is Sean's EventInfoCard (no second signboard); the look was slimmed to 2 fonts (Nunito + Merriweather) and one plate shape for every theme; the event chip and glow stay where Sean put them.** All decisions are answered (section 6). The look and the fonts were
> redone in **section 8, which supersedes the look in sections 3 and 7** (first preview was rejected as generic "AI slop"). Sections 1, 2, 4, 5, 6 still hold.
> Design preview (two boards: the looks, and the type): the claude.ai artifact "Dusty Finds: Notifications design preview"
> (https://claude.ai/artifact/CrX5ZvHrCirPthjDL6V6Av, private to Ace). If it is gone, the looks are fully described in section 8.

## How to resume (for the next session)
1. Read this file, then `docs/STATUS.md`. Ace has approved: all 6 phases, the event START takeover as ONE big card in the MIDDLE of the screen only (not soft, not aggressive),
   the 3 new settings keys (data-template change OK), Don Kritiko = the critic, Epic = a toast.
2. Ask Ace for the last word on the section 8 looks and fonts ("go" or what to change), then build in order: Phase 1 quick fixes, 2 tiers + categories,
   3 event takeover, 4 robber + Don Kritiko, 5 history + settings, 6 sounds + polish. Test each phase in Play and finish with `DevTools testAll`.
3. Keep: no new remotes, server stays the source of truth, Reduce effects respected, nothing flashes faster than 2 times a second.
4. Known live bugs this fixes (Phase 1): Announcement ignores its rarity; robber siren never plays (kind "Robber" is never sent); "Skins" kind has no style;
   a restock can drop its best banner (queue of 3).

## 1. How it works today (verified in the code)
- **62 server call sites** in 26 services send `Remotes.Notify(kind, text)` or `Remotes.Announcement(text, rarity, details)`.
- Everything lands in `Client/NotificationDock.luau`: **3 toasts**, top-centre, 380 px wide, **4 s each**, identical ones merge ("x2"), and **one purple "priority banner"** (5 s, queue of 3) for announcements.
- Events show as a **chip in the HUD top row** + a **soft edge glow that sits BEHIND the HUD** (`DisplayOrder -1`) + a jingle + one "Event" toast about a minute before. The results card comes at the end.
- Big moments that already have their own screen: Secret reveal cinematic, Founder arrival, Architect arrival, Don Kritiko verdict card, box-open reveal cutscene.

## 2. What is wrong (findings)
| # | Finding | Effect |
|---|---|---|
| 1 | **The rarity of an announcement is thrown away.** `HudController.onAnnouncement(text, _rarity)` ignores it. | A restocked Epic skin, a Legendary find and a Mythic all show the SAME purple banner and the SAME "reveal" sound. Only Secret has its own cinematic. |
| 2 | **40 of 44 notifications are kind `"Info"`.** Only 6 toast styles exist (Delivery, LevelUp, Upgrade, Sale, Info, Event). | A great reward, a warning ("delivery spot full"), an error ("can't afford") and chatter ("shops are open") look identical: grey-blue. |
| 3 | **The robber alarm never plays.** SoundController listens for kind `"Robber"`, but RobberService and the robber-night heads-up send `"Info"`. | The red-alert beeping that was made for the robber is dead code. |
| 4 | **Wishlist toast has no style.** SkinService sends kind `"Skins"`, `UiSkin.TOAST` has no `Skins`. | Falls back to the generic Info look. |
| 5 | **A restock can lose announcements.** One banner is sent per Legendary/Mythic/Relic/Secret skin in the restock; the banner queue holds 3 and drops the oldest. | In a rich restock the best skin's banner can be dropped. |
| 6 | **Events are small and easy to miss.** A chip in the top row (left of centre), a glow behind the buttons, and a 4 s toast. There is no "EVENT STARTING" moment. | Players don't notice Rush Hour, Lost Boxes, Critic Day... |
| 7 | **Every toast lasts 4 s**, important or not, and a toast is gone for good. There is no history. | Miss it = lost (a reward claim result, why a purchase failed, what Don Kritiko said). |
| 8 | **No importance levels, no categories, no player control.** Only one setting ("Show announcements"). | Can't mute chatter and keep the events, can't see what matters first. |
| 9 | Sounds exist for only 6 situations (LevelUp, Upgrade, Delivery, Robber (dead), Event warning, Announcement). | Most notifications are silent or share one sound. |
| 10 | "Don Romantico" is not in the code. | I assumed Ace means **Don Kritiko** (the critic). Please confirm. |

## 3. Proposal: five tiers, one look per meaning
Every notification gets a **tier** (how loud) and a **category** (what it is). Tier decides size, duration and sound; category decides colour, icon and wording style. All numbers live in a new `Config/Notifications.luau` (data, not code).

| Tier | What it is | Look | Time | Example |
|---|---|---|---|---|
| **T0 Quiet** | chatter | small toast, no sound | 3 s | "Layout saved", "Welcome home" |
| **T1 Normal** | most things | typed toast (colour + icon), soft sound | 4 s | sale, delivery, level up, claim result |
| **T2 Important** | needs a reaction | bigger toast, stays 8 s (or until tapped), own sound | 8 s | doorbell ring, delivery spot full, robber warning, wishlist skin in stock |
| **T3 Banner** | server-wide moment | wide centre-top banner, rarity/event themed, sting sound | 5-6 s | Legendary/Mythic/Relic finds and restocks, event start / last orders |
| **T4 Takeover** | unmissable | full-width screen moment (short, skippable), big sound | 3-6 s | event START, robber alarm, Don Kritiko arrives, Secret (keeps its cinematic) |

### 3.1 Categories (colour + icon + sound family)
Good (green) · Money (teal) · Warning (amber) · Problem (soft red, never scary) · Social/visitors (blue) · Event (orange) · **Danger = robber (red-purple + siren)** · Rarity (the rarity's own colour) · System (grey). Every category has an icon, so meaning never depends on colour alone.

### 3.2 Rarity-matched announcements (the restock / find vibe)
| Rarity | Where | Look | Sound vibe |
|---|---|---|---|
| Rare | toast only | blue, small sparkle | soft chime |
| **Epic** | toast (T1), not a banner (avoids spam) | purple, shimmer border | richer chime, 2 notes |
| **Legendary** | T3 banner | gold + sunburst, star pops | short fanfare (we already use the royal fanfare for the Founder) |
| **Mythic** | T3 banner, bigger | crimson / ruby, flame-edged text, brief screen-edge flash | deep boom + rising swell |
| **Relic** | T3 banner + a dimmed-sky strip for 2 s | ancient bronze / jade, glyph ring | big gong + low drone |
| **Secret** | T4 (keeps the existing cinematic, unchanged) | black + iridescent | the existing Secret sounds |
Restocks send **one summary banner** ("Restock! 4 new skins, best: Mythic Kitsune Shrine") themed by the best rarity, followed by smaller lines for the rest, so nothing gets dropped.

### 3.3 Events that cannot be missed (T3 + T4)
1. **Warning (T-60 s):** T3 banner in the event's colour with a live countdown, bell sound, and the chip starts pulsing.
2. **START:** a **T4 takeover**: a big card in the upper-middle ("RUSH HOUR! Fill your shelves, the hot category is Toys"), event-colour flash, jingle, held ~3.5 s, then it **shrinks into the chip**. Reduce-effects: static card, no flash.
3. **The chip grows up:** larger, event-coloured, pulsing, moved to the centre-top (it is small and off to the left today); on phones it sits under the money pill.
4. **The edge glow moves IN FRONT of the HUD** and is thicker for the first 10 s (today it is behind the buttons).
5. **Last orders:** T3 banner + a 10-second ticking countdown.
6. Per-event extras: Lost Boxes: an arrow to each falling box; Guess the Price: the input box opens by itself; Cashier Challenge: the till tile pulses; Critic Day: see 3.4.
7. Photosensitivity rule: nothing flashes faster than 2 times a second.

### 3.4 Visitors and special NPCs
- **Robber:** T4 "SNEAKY VISITOR!" takeover + the siren (fixes finding 3), red-purple screen-edge pulse, and a **direction arrow to your shop** while you are away; progress toasts (the lock being picked, the loot, the escape) as T2; the Tanod whistle line when he escapes; a clear "you recovered it" good-news toast.
- **Don Kritiko (the critic):** T4 arrival takeover (hat-tip icon, trumpet sting, door chime) for the owner, a T3 banner for everyone else ("Don Kritiko is judging Ana's shop"), his verdict card unchanged but with a result banner for the server ("Ana's shop got 5 stars!").
- **Doorbell guests / visits:** T2 with the doorbell sound and the card (exists), friendlier wording.
- **Customers** (impatient, wants something): T0/T1, no sound, so they never compete with the big ones.
- Founder / Architect arrival: already grand; just hooked into the same queue so they don't overlap an event takeover.

### 3.5 History and control
- A small **bell button** in the HUD opens a list of the **last 30 notifications** (with time) and an unread dot, so nothing is lost.
- **Settings:** switches for *Rare finds, Events, Visitors & shop chatter* (Danger and Event START are always on). Respect Reduce Effects and the existing "Show announcements".
- **Don't disturb while restoring:** T0/T1 wait until the minigame closes (T3/T4 still show).

## 4. How it would be built (phases, each tested in Play)
| Phase | Work | Files |
|---|---|---|
| **1. Quick fixes** (small, safe) | make Announcement use its rarity (banner colour + sound per rarity); fix the Robber kind so the siren plays; style the `Skins` kind; group restock announcements; stop the queue dropping rare banners | `HudController`, `NotificationDock`, `SoundController`, `Config/UiSkin`, `RobberService`, `EventService`, `SkinService` |
| **2. Tiers + categories** | `Config/Notifications.luau`; dock reads tier/category; re-tag the ~40 "Info" call sites with a real kind (mechanical) | new Config, `NotificationDock`, ~20 services (one-line each) |
| **3. Event takeover** | event START/warning/last-orders cards, bigger centred chip, glow in front | `EventBannerController`, new `AlertController` (takeover cards), `Config/Events` |
| **4. Robber + Don Kritiko** | takeover, arrow, server banner | `RobberService`, `CriticService`, `AlertController` |
| **5. History + settings** | bell button + list, 3 toggles | `HudLayoutController`, `NotificationDock`, `SettingsService` (**data change, needs Ace OK**) |
| **6. Sounds + polish** | pick and audition sounds per tier/rarity; phone layout; reduce-effects; 2-player test | `Config/Sounds` |
Rules kept: **no new remotes** (kinds and the existing rarity argument carry everything), server stays the source of truth, nothing is saved except the 3 toggles (phase 5).
Test tool: a DevTools command `notifytest <kind|rarity|all>` that fires every type so the team can review the whole set in one minute.

## 5. Decisions needed from Ace
1. **Don Romantico** = Don Kritiko? (or a new NPC?)
2. Epic: toast only (my pick) or a banner too?
3. Event START takeover: OK to be this loud (big centred card ~3.5 s)? It can be made shorter for repeat players.
4. Bell + history and 3 notification switches: OK? (the switches add a few settings keys = a data-template change, your approval per CLAUDE.md 6.6)
5. Build order: all 6 phases, or Phase 1 first (the quick fixes) and review?
6. Sound taste: I will pick library sounds per tier/rarity, but **only a human can judge the vibe**: Ace/Sean listen and swap ids.

## 6. Decisions (Ace, 2026-12-06): all answered
1. "Don Romantico" = **Don Kritiko**.
2. Epic = toast (T1) with a shimmer, not a banner (default accepted).
3. **Event START takeover: one big card in the MIDDLE of the screen only. Not soft, not aggressive** (about 3.5 s, then it shrinks into the chip).
4. The **3 settings keys are approved** (data-template change OK): the switches for Rare finds, Events, Visitors and shop chatter. Danger (robber) and Event START are always on.
5. **Build all 6 phases.** Quality bar: "wow", well made, matches Ace's expectations.
6. Sounds: Claude picks library sounds per tier/rarity; Ace/Sean audition and swap ids.

## 7. Design language ("wow") summary
- **Same family as the game's HUD:** chunky rounded shapes, a 3-5 px "lip" under every card, bright gradients, Fredoka titles + Nunito body.
- **Meaning by shape AND colour AND icon** (never colour alone): toast = small pill, banner = wide ribbon with a medallion, takeover = centred card with a halo.
- **Rarity escalates:** each step adds one thing: Epic = shimmer, Legendary = gold + sheen + rising sparkles, Mythic = crimson + edge flash, Relic = bronze/jade + dimmed sky, Secret = iridescent + the existing cinematic.
- **Motion with purpose:** pop-in with a small overshoot, one light sheen sweep, sparkles that float up; Reduce effects = no flash, no sheen, no sparkles, still readable.
- **Safety:** nothing flashes faster than 2 times a second; every colour pair is readable (dark ink on gold, light ink on crimson).
- **Interactive preview** of all of this: the artifact "Dusty Finds: Notifications design preview" (claude.ai).

## 8. Redesign (Ace, 2026-12-06): "not AI slop" + a better font. Supersedes the look in section 3 and 7
Ace rejected the first preview as generic. New direction: **every notification is a physical object from the shop**, in the game's own palette (walnut, cream, gold, ink, the HUD tile colours with a lip). No neon, no glow halos, no confetti, no dark-purple space look; motion is physical (swing on chains, paper thump, stamp, wipe the dust off).
| Notification | Object |
|---|---|
| Sale / Epic | HUD walnut toast with a coloured medallion (Epic gets one light shine) |
| Legendary | brass plaque on two chains, a single glint |
| Mythic | red lacquer sign with a gold pinstripe, a few embers |
| Relic | aged bronze tablet with verdigris; the dust is wiped off it (restoration!) |
| Secret | black lacquer with mother-of-pearl; the existing cinematic stays |
| Restock | the skins stall's hanging sign with price tags |
| Event warning | sari-sari chalkboard |
| **Event START** | a painted jeepney-style signboard on two ropes, **centre of the screen only**, then it shrinks into the chip |
| Robber | tanod notice (BABALA!) pinned up and stamped URGENT |
| Don Kritiko | engraved invitation with a wax seal |
| History | a ledger page |
**Fonts (all exist in Roblox, weights verified):** Plaque = Merriweather Heavy; Tag = Special Elite; Body = Nunito Bold/ExtraBold/Heavy; Chalk/hand = Patrick Hand; Invitation = Fondamento (Don Kritiko only). Replaces Oswald + Titillium Web for notifications (decision on the rest of the UI: Ace).
Preview: artifact "Dusty Finds: Notifications design preview" (two boards: the looks, and the type).
