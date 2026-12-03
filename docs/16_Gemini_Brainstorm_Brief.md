# Dusty Finds: Restore & Sell — Full-game brief for brainstorming (2026-12-03)

> Paste this whole file into Gemini. It is a state-of-the-game report, written honestly, with open questions at the end.
> Goal of the brainstorm: decide what to build, cut, or fix next, then turn it into a **master prompt** for Claude Code (our coding assistant).
> Gemini: please do NOT jump to a final prompt. First ask us questions, challenge weak spots, and offer options with trade-offs.

## 1. What the game is
Roblox cozy restoration simulator + shop tycoon + collection game. Players own a small shop (one plot each, 6 per server).
Core loop: shipment arrives -> open crate (mystery item, rarity reveal) -> restore it with hands-on minigames (wipe, scrape, reassemble, polish, test)
-> sell on shelves to NPC customers (they have wishes, personalities, haggle) or keep as a pedestal exhibit -> money + XP + shop rating -> upgrades,
expansions, better crates. Friends can visit shops. Audience: ages 9-14 core, casual adults secondary. PC + mobile. Solo-first, friends welcome.
Team: 3 beginner devs (Ace = systems/data, Dwayne = restoration/items, Sean = world/customers/UI). Sean and Dwayne are mostly paused, so Ace works with Claude Code alone.
Tech: Luau, server-authoritative (server owns money, rolls, prices, saving), ProfileStore saves, config-driven content, ~1800 automated checks, all green.

## 2. What exists today (built and tested by script; most NOT yet hand-played by several humans)
- **Progression:** Lv 1-50 (MVP was Lv 15), restorer titles, milestone boxes, tool levels 1-5, shop rating (stars), 6 crate tiers (late ones "coming soon"), special pulls (Time Capsule, Relic, Mythic, Secret), Golden variants (2%).
- **Restoration:** 6 interaction types, 2-4 steps per item, 1-3 star quality, ~30 items (5 categories), item families + colourways, unrestored items can be disposed.
- **Shop:** shelves (up to 16), pedestals/exhibits, back room, showroom, upstairs floor, storage, shop sign looks, decor, wall/floor paints, edit mode, walk-in preview.
- **Customers:** NPC personalities, wishes (x1.25), haggling, queue + bench, tips, cashier register minigame (make change; fast = bonus, mistakes = penalty), doorbell visitors, opening hours/day clock.
- **Events:** Rush Hour, Restoration Contest, Lost Boxes, Cashier Challenge, Lucky Delivery, Golden Box, Guess the Price, Shooting Stars, VIP Rush; a robber at night (hit with a walis broom); Don Kritiko the travelling critic (pedestal mutations).
- **Cosmetics / collecting:** skin system for shelves, pedestals and cash counters (Common -> Mythic, colour looks + 3D model skins with auras), colourways, stock stall restocking every 5 min (shared stock), collector score + auras, titles (incl. a dev-only "One of One"), custom player list, wishlist.
- **Theme packs:** Sakura Starlight, Retro Arcade, Cozy Cabin, Parolt Pasko (Christmas, seasonal), Beach, Banig, Spooky, Winter. Each = shelf/pedestal/counter skins + shop-front decor + wall finish textures. NEW this week: themed cash-register window per equipped cashier skin (rarity flair), Arcade/Cabin/Pasko decor, Neon Grid + Log Wall textures.
- **World:** Warehouse Market square, Travel to a Depot (tricycle), Tanod post, 6 plots.
- **Onboarding:** Tutorial 2.0 (guaranteed first Rubber Duck, guided first steps).
- **Monetization (designed, not live):** collector-score auras earned not bought; VIP is cosmetic-only; passes exist in code with all ids = 0 (no real Robux product created yet); trading OFF; nothing random costs Robux; tip jar. Decision: sell cosmetics from stalls/edit mode, never pop-ups.
- **Tools:** DevTools command runner, analytics events instrumented (not yet seen on a live dashboard).

## 3. Honest assessment — where it is awkward or weak
**Content vs. polish imbalance.** We have a huge cosmetic/theme catalogue (8 theme packs) but the *moment-to-moment fun* is the least verified part. Hand-feel of the minigames, pacing, and the cashier/robber/critic have been verified by scripts and screenshots, not by real players.
**No outside playtests.** Zero fresh testers have been timed. All pacing numbers come from a Python simulation (first sale ~2 min, Lv 5 ~25 min, Lv 15 ~3 h). Lv 16-50 pacing is unproven and may be a grind.
**Late game is thin.** Lv 50 exists, but late-game crates are "Coming soon". After the collection book there is little to chase except cosmetics. Risk: players finish quickly or get bored before the cosmetic economy matters.
**Cosmetics lead; Robux doesn't exist yet.** Zero live passes/products, so nothing is monetized and nothing proves anyone will pay. Theme packs are gated behind passes that cannot be bought yet.
**Retention hooks are weak.** No daily login reward, no daily/weekly quests, no streaks, no limited-time seasons except Pasko, no friend co-op beyond visiting. Events are random and short.
**Social is shallow.** Visit and like only. Trading off by choice. Nothing to do *together* (no co-op restoration, no shared goals, no gifting).
**Complexity creep.** Many systems (skins, auras, titles, paints, themes, events, critic, robber, haggling, cashier) for a beginner team. Risk: new players are overwhelmed; the HUD has many buttons; the team can't test it all.
**Mobile.** Built for touch but only checked in the device simulator; the click-precision minigames (polish, scrape) and the cashier window are risky on phones.
**Solo dev bottleneck.** Sean and Dwayne are paused; Studio-only assets (templates, decor, finish holders) are not in Git, so one unsaved place = lost work.
**Item/art variety.** ~30 items is small for a collection game. Models come from a Blender/GLB pipeline, which is slow.
**Economy.** Crate EV is 2.4-4.8x price (target 2-3x for steady states), and the test profile is $999M, so nobody has felt a real mid-game squeeze. Sinks for late-game money are unclear.
**Discovery moment.** The unboxing show (tap crate, shake, glow) is planned/partly built, not seen by real people. It is our biggest "wow" and our biggest TikTok-able moment, so it deserves more care than a themed cashier window.

## 4. What is genuinely good (do not break)
- Server-authoritative design and 1800 tests: cheats are hard and regressions get caught.
- Cosy, consistent visual identity (Filipino-flavoured cosy shop: capiz, banig, parol, tricycle, tanod).
- Clear economy rules (config-driven), clear rarity ladder, a non-pay-to-win monetization philosophy.
- Skin pipeline that lets us add a theme in a day.

## 5. Constraints for any plan
- 3 beginner devs, effectively 1 active. Must be shippable and publishable, not a tech demo.
- Don't change the saved data template or DataStore keys without a deliberate decision.
- No Robux/random-paid items without explicit approval. All current passes unpriced (id 0) on purpose until the game is ready.
- Every feature must be tested in Studio (Play + 2 players + phone) and documented.

## 6. Open questions for the brainstorm (please push on these)
1. **Is the loop fun for 10 minutes without cosmetics?** What single change would make the first 10 minutes stickier (unboxing drama, bigger reveals, faster first sale, a mystery/story hook)?
2. **What is the retention engine?** Daily quests, login streaks, weekly shipments, seasons/battle-pass-like cosmetic tracks (non-pay-to-win)? Which fit a cozy game?
3. **What should the late game be (Lv 20-50+)?** Prestige/"reopen the shop" resets, bigger buildings, staff NPCs, auctions, museum wings, customer reputation tiers?
4. **Social/co-op:** what is the smallest feature that makes friends want to play together (shared shop, co-restoring one item, gifting, visiting rewards, a server-wide goal)? Should trading ever return, and how to keep it safe for kids?
5. **Monetization timing:** launch free with no passes, then add? Which 3 products first (VIP cosmetic, theme packs, 2x-speed convenience)? How to avoid backlash from a 9-14 audience and parents?
6. **Scope cut:** which existing systems should we freeze or remove to focus (e.g. events, haggling, auras)? What is the minimum "publishable v1"?
7. **Marketing/discovery:** Roblox thumbnails, trailer moments, codes, social clips, group. What is our "hook" (unboxing, restoring satisfaction ASMR, Filipino theme)?
8. **Content:** how to scale item count (30 -> 100) with a one-person Blender pipeline? AI-generated models? Simple themed families?
9. **Testing:** how do we recruit fresh testers and measure pacing before launch (funnels, drop-off points)?
10. **Order of work:** given everything, what are the top 5 things for the next 2 weeks, and what should we explicitly NOT do?

## 7. What we want back from Gemini
- A shortlist of 3-5 directions with pros/cons for a solo dev, not a feature wishlist.
- A recommended **next two weeks** plan, ordered, each item with "done when".
- Finally, a **master prompt** for Claude Code: goal, constraints from section 5, ordered task list, test criteria, and what to ask us before starting.
