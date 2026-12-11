# TikTok launch plan v3 (2026-12-09, DRAFT for Ace)

Based on the pasted 3-video funnel, re-checked against the code, then revised with Ace's answers. Nothing here is built or posted yet.

## 0. Roles
- **Claude:** capture-mode scripts (in-game), VO scripts, captions, shot lists, hook variants, the pinned replies.
- **Ace:** recording, CapCut editing, voice (Taglish), Studio playtests, picking the best take.
- **Ace + Sean + Dwayne:** the real barkada session (V3). Nothing scripted there.

## 1. Fact check: pasted plan vs the game

| Plan said | Game actually has | Fix |
|---|---|---|
| Video 2: "skins in crates", "1 in 200", "0.5%" | Crates drop **items**. Skins are shelf / pedestal / theme skins for in-game cash. Robux crates are ruled out (docs/11). | Video 2 is about **items and Secrets**. |
| Secret = "1 in 200" | `Economy.SecretChance`: Flea Market 0.0002 (1 in **5,000** items), Estate Sale 0.001 (1 in 1,000), Sovereign Chest 0.006 (about 1 in 167). | Put the real config numbers on screen. |
| Filipino skins | Only the jeepney ride, tricycle, Taglish townsfolk, Chismis Board. | Show what exists. |
| "Drops this week" | No schedule (Ace: it's random). | Lean on the randomness, promise no date. |
| Free to play, no catch | Ride passes have `passId = 0` (release blocker, STATUS 2026-12-08). | Fix or hide before traffic. |

## 2. Pre-flight (before posting Video 1)
1. Fix the `passId = 0` blocker, or hide the ride buttons.
2. Fresh-account run: join, first restore, first sale, first crate in under 5 minutes, no confusion.
3. Game name easy to search on Roblox. Link in bio and a pinned comment.
4. Server load check: a spike of cold players must not break saving or NPCs.
5. Build capture mode (section 3) and test every scene.
6. Check TikTok's AI-content label rules for the AI-voice variant.

## 3. Capture mode (Claude builds, Ace records)
Admin-only, server-authoritative (CLAUDE.md rules), gated by `Config/Admins`. Reuse `AdminService` commands first. A plan and Ace's "go" come before code (it touches Remotes).

Scenes, each started with a command (for example `/capture restore`), then it plays by itself:
- `restore`: HUD hidden except cash, smooth camera, optional slow-mo, dusty to shiny.
- `sale`: restored items sold one by one, cash pop shown for every rarity tier.
- `crates`: forced sequence (common, common, rare, near-miss, Secret) for the V2 montage.
- `secret`: the Secret cutscene on demand, uncut.
- `guess`: mystery item to restore to sale, with a pause for the price reveal (for V4).
- `npc`: stages the funny NPC encounters (for V5).
- Same camera path every take, so five takes are easy to compare.

Rules:
- Forced results are **b-roll for V1, V2, V4, V5 only**.
- **Never** use a forced pull in V3, and never say "I found a Secret" over staged footage.
- Studio-side setup (camera anchor parts etc.) is listed as manual steps.

## 4. Anti-"AI slop" rules
The risk is the **format**: "In this Roblox game you make money" + AI voice is the slop template. The game itself (Taglish NPCs, Chismis Board, Appraiser stamps, Secret cutscenes) is handmade, so show that.
1. **Human Taglish voice on the lead video.** Phone mic is fine. AI Taglish voice is the A/B variant only.
2. **Handmade proof in every video:** an NPC Taglish line, the Chismis Board, the Appraiser stamp, the Secret whisper text.
3. **Show the makers:** "3 magkakaibigan gumawa nito", a 1-2s Studio / Blender clip.
4. **One no-VO ASMR cut** with no "make money" framing.
5. **Pre-made reply for "AI slop":** a 10s real Studio / code clip, answered by a human.
6. Never fake a "random user", never present forced footage as natural, never over-claim rarity.

## 5. The videos

### Video 1: THE LOOP (reach, about 15s)
Cuts from the same footage:
- **V1a** human Taglish VO (lead), **V1b** AI Taglish VO (test), **V1c** ASMR, no VO.
- 0-1s: one frame of the Secret shockwave and light shaft.
- 1-5s: dusty to shiny. VO: "Sa Roblox game na 'to, kinukuha mo yung mga maruming lumang gamit..."
- 5-10s: restore, display, sale, cash number pops (non-negotiable beat).
- 10-14s: Secret cutscene slow-mo. VO: "...tapos may Secret tier na halos walang nakakakuha."
- 14-16s: game name, "free siya". Link in the pinned comment.
- Make 4 hook variants. Only claim "almost nobody has pulled one" if analytics support it, else "sobrang rare".

### Video 2: THE HUNT (ceiling)
- Crate openings escalate: Free Delivery (flat), Flea Market, Estate Sale.
- On screen: "Secret: 1 in 5,000 items (Flea Market)" (from config).
- Cliffhanger: silhouette of one Secret set (Kitsune Shrine is newest, STATUS 2026-12-05), cut to black before the full view.
- Caption: "sipag at tiyaga 🙏 sana all swerte". Frame it as collecting, not gambling (many viewers are under 13).
- No date promise. "Random lang talaga, walang nakakaalam kung kailan."

### Video 3: THE PROOF (raw, no VO)
- Ace + Sean + Dwayne, one real session. Tagalog reactions, honest bad-luck crate.
- Posted as us playing our own game: "kami ang gumawa nito, scammed kami ng crate 💀".
- Real organic proof: 3-5 Filipino micro-creators given early access, posting with their own disclosure.
- A Secret pull appears only if it happens naturally.

### Video 4: "MAGKANO KAYA?" (views, repeatable series)
**Why it gets views:** a comment-bait game people join by guessing. Filipinos love hulaan and presyo (Price Is Right energy, sari-sari / tawad culture). It is cheap to make with capture mode.
- 0-3s: a dusty mystery item on a bench. Text: "Magkano kaya 'to pag na-restore? Hulaan mo."
- 3-10s: restore in fast cuts, tension music, Appraiser look.
- 10-13s: **the price reveal** with the cash pop (the dopamine beat).
- 13-15s: "Ilang % ang nakahula? Comment mo guess mo." Reply to the closest guesser in the next video.
- Rules: the price shown is the real server-computed sale value (record it from `sale`), never edited. Series: "Magkano kaya #2, #3...".
- Variant: "Ano ang rarity?" (guess Common to Secret).
- Why it also helps the game: each video is a free hook test, and the item names and mystery are the game's own content.

### Video 5: "CHISMIS SA BAYAN" (views, shareable, entertainment-first)
**Why it gets views:** it isn't an ad. It's funny NPC moments, and Filipino TikTok shares comedy and chismis more than it shares game promos.
- A compilation of 3-4 short NPC bits on a "balita sa bayan" frame: the Italian visitors, the nosebleed Pinoys, the Chismis Board headlines, a customer haggling in real Taglish.
- Voice: real NPC lines on screen as subtitles, plus one human reaction line ("grabe sila 😭").
- Caption asks a question: "Sinong NPC ang pinaka-kupal? 😭" for comments.
- Capture mode `npc` stages these encounters. All lines are the game's real dialogue (see the NPC dialogue style notes), so no fake lines.
- Christmas tie-in (it's December and Filipino Christmas is huge): if `ChristmasController` content is ready and looks good, shoot a Pasko version of this. I haven't verified what's in it, so check before planning around it.

### Video 6+ idea bank (only if V1-V5 land)
- "Pinaka-mahal na nabenta ko" (best sale of the week).
- "Restore with me" ASMR, 30s, no VO, evergreen.
- Dev diary: "gumawa kami ng jeepney sa Roblox".
- Reply-to-comment videos: the best comments become the next video.

## 6. Schedule (about 2 weeks)
- Day 0: V1a, Day 1: V1b + V1c (A/B), Day 3: V2.
- Day 5: V4 #1. Day 7: V3. Day 9: V5. Day 11: V4 #2 using the best guess.
- Creator seeding starts Day 2.
- Reply to comments in the comment's language, within the first hour if you can.

## 7. Measure
- TikTok: 3s hold, completion, shares, comments, per variant.
- Roblox Creator Dashboard: visits, D1 / D7 retention, session length.
- Kill rule: D1 under about 15% after 500 visits means fix onboarding before posting more.
- Keep a running table of which hook and voice won, and cut more of those.

## 8. Decisions (Ace, 2026-12-09)
1. No drop schedule, random is fine (the plan leans on it). 2. Admin panel for cutscene b-roll: yes. 3. Barkada session: Ace, Sean, Dwayne. 4. Taglish AI voice accepted, kept as the test variant (§4.1). 5. Ace records, edits and does the voice. Claude does the scripts and capture mode.

## 9. Self-rating
- v1: 7/10. v2: 8.5/10. v3 (adds the capture workflow and two views-driven series): **8.7/10**. The remaining points need real data (hold rate, D1 retention, first 5 minutes).

## 10. Next steps
1. Claude reads `AdminService`, then writes the capture-mode plan for Ace's "go".
2. Ace runs the fresh-account first-5-minutes test.
3. Fix `passId = 0`.
