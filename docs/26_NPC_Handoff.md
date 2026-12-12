# 26: Customer NPCs, progress and handoff

> Written 2026-12-09 (Ace + Claude). Progress first, then the prompt to paste into Roblox Studio's assistant.

## Built already (do not rebuild)

- Customers visit only shelves with items for sale; rarer items pull harder (`CustomerNpcService.browseDisplays`).
- They face each item and sometimes comment (`CustomerLines.inspect`).
- Point at rare items, chat in pairs (`remark` / `reply`), cheer an Epic+ sale (`cheer`). One chat per shop, 30 s cooldown.
- New players' shop shutters stay open at night so customers can get in during the tutorial.
- Data: `CustomerService.ForSale(player)` returns `{ uid, itemId, slot }`.

Not verified yet: chat and cheer in a busy shop, 2 players, phone.

## Built 2026-12-09 (Claude Code; the Studio assistant hit its limit before changing anything)

- `Config.CustomerOutfits` (starter looks) + `NpcOutfitService` (dressing, /npcoutfit, DataStore `NpcOutfits_v1` / `NpcOutfits_DEV`, topic `DF_NpcOutfits`).
- /admin > NPCs tab: add my look, fetch a username, replace, remove.
- `Config.Customers`: Collector `exhibitStops = 2`, Kid `prefersCategory = "Toys"`.

- Townsfolk looks (street walkers + park extras): `/npcoutfit add TownVendor [username]`, NPCs tab > Townsfolk. New `TownOutfitController`; `Assets.TownsfolkOriginal` is made at runtime for named characters. **Written, not yet tested in Play.**

Not verified: cross-server update (needs a published game with two servers), phone, 2 players, Kid and Collector walking order seen in play.

## To do

1. Later: Turista and Bargain Hunter.

Decided against for now: developer patrons paying 5x to 15x.

The prompt below is kept for reference; do not run it again.

## Prompt for Roblox Studio's assistant

Before pasting: **commit your work**, close or pause Claude Code, and keep Script Sync connected so edits reach the files.

```text
You are working on "Dusty Finds: Restore & Sell", a Roblox restoration shop game (Luau, Filipino-Italian canal town).
Scripts are synced to Git with Studio Script Sync. Other teammates work in this place, so change only what is listed.

READ FIRST (do not guess, open them):
- ServerScriptService.Server.Services.CustomerNpcService
- ServerScriptService.Server.Services.CustomerService
- ReplicatedStorage.Shared.Config.Customers and CustomerLines
- ServerStorage.NPCs (R15 rigs: Kid, Teen, Grandpa, Collector, DonKritiko)

ALREADY BUILT, DO NOT REWRITE: browsing of stocked shelves (browseDisplays), facing items, comments, point and cheer
emotes, paired chat, the queue, patience, haggling.

TASK 1: curated outfits
- New ModuleScript ReplicatedStorage.Shared.Config.CustomerOutfits: 3 to 4 outfits for each of Kid, Teen, Grandpa,
  Collector, built from free Roblox catalog item ids (shirts, pants, hair, hats, glasses). These starter outfits use no player
  usernames or user ids.
- Styles: Kid = bright casual; Teen = streetwear; Grandpa = muted and plain; Collector = vest or blazer, glasses.
- When a customer spawns, pick one outfit ofts personality and apply it to the cloned rig inside pcall.
  If it fails, keep the rig's normal look. Re-apply the rig's body scale afterwards (Kid must stay small).
- Load each outfit once and cache it. DonKritiko is never changed.

TASK 2: personality browsing
- Collector: look at occupied exhibit / pedestal slots first, then shelves.
- Kid: try shelves holding toy-category items first (use the category in Config.Items).
- Put these preferences in Config.Customers, not hardcoded in the service.
- Never walk to an empty shelf or empty pedestal. If a spot cannot be reached, keep the existing behaviour.

TASK 3: a "NPCs" tab in the existing /admin panel that changes customer outfits live on every server
Read these first and copy their patterns, do not build a second admin system:
- AdminPanelController: the TABS list (Announce, Events, Items, Players, Give, Progress, Commands). Add
  { id = "NPCs", icon = "🧑", label = "NPCs" } in the same style as the other tabs. It is Sean's panel: change nothing else.
- AdminService: onAdminAction (RequestAdminAction) already checks Config.Admins and rate limits; panel buttons run
  entries in COMMANDS with action "cmd" and string args. Add one entry, COMMANDS.npcoutfit, and put it in CATEGORY.
- AnnounceService: how a message reaches every server (MessagingService publish + subscribe, pcall, skip your own).
The tab shows:
- a row of type buttons: Kid, Teen, Grandpa, Collector
- the saved outfits of that type, numbered, each with a preview, "Replace with my look" and "Remove" (confirm first)
- "Add my look" to save what the admin's character is wearing right now
- a username box and "Fetch": shows that player's avatar as a preview, then "Add this look" or "Replace #n". Nothing
  is saved until the admin presses one of those after seeing the preview
- a status line with the server's answer ("Saved, sent to every server" or why not)
The same actions work as chat commands: /npcoutfit <add|replace|remove|list> <type> [n] [username]
(no username = the admin's own look).
Details:
- Fetching by username happens on the server: check the text (3 to 20 letters, numbers or _), then
  Players:GetUserIdFromNameAsync and Players:GetHumanoidDescriptionFromUserId, both in pcall. Cooldown of 3 s.
  Save only the clothing / accessory ids and body colours: never the username, user id, face or head.
  The customer keeps its normal game name.
- At most 12 outfits per type.
- The server reads the HumanoidDescription itself and saves only clothing / accessory ids and body colours.
  Never accept asset ids or descriptions sent by the client. Keep head and face default.
- Save in a NEW DataStore "NpcOutfits_v1" ("NpcOutfits_DEV" in Studio) with UpdateAsync inside pcall.
- After saving, publish on MessagingService topic "DF_NpcOutfits" (send only "reload"). Every server then reads the
  store again; servers also read it at start. If that fails, use Config.CustomerOutfits.
- New customers use the new outfits; customers already in a shop keep theirs.
- Works with touch (phone emulator).

RULES
- The server owns customers. Reuse the existing admin remote; add no new RemoteEvents. The only new DataStore is the
  one in task 3. Do not touch ProfileStore, player data, prices, odds or monetization.
- Do not change the signature of walkTo: other services use it.
- No new always-running loops, particles or physics. Use task.wait / task.delay.
- Do not delete or rename existing instances, remotes, config ids or folders.
- If something here does not match the code you read, stop and tell me instead of improvising.

BEFORE EDITING: reply with a short plan (files, what changes) and wait for my "go".
AFTER EDITING: list the changed files and how to test in Play. Test: several customers of each type spawn dressed
correctly, Kid stays small, a Collector goes to a pedestal first, "Add my look" in the NPCs tab changes the next customer, no errors in Output.
Cross-server updates can only be confirmed in a published game with two servers; say so if you cannot test it.
```

## After it finishes

Ask Claude Code to review the changes, then update this file's "Built already" list.

- 2026-12-09: townsfolk page has More / Fewer extra walkers (template attribute `ExtraWalkers`, saved in the outfits key as `Extra`, max 5 per look). "Add NPC" (brand new people, e.g. jeepney stops) is a greyed-out button, not built.

- 2026-12-09: each townsfolk type holds up to 6 custom looks, each with its own walker count (0-5, `walkers` on the saved outfit). The server builds `Assets.TownsfolkVariants`; a type with custom looks walks exactly those instead of its share of the normal crowd (phones: 1 per look, 30 custom walkers max). Command: `/npcoutfit more|fewer TownJogger <number>`. Replaces the single "wearing now" look.

- 2026-12-12 (Sean): whole avatars. This replaces the rule above "never the face or head": a look now also saves body part ids, head, face, scales and the rig type (R6 / R15) in `outfit.body`. Usernames and user ids are still never saved. Only copy people who agree to it. Customers: `NpcOutfitService.Pick`, then `Body`, or `Dress` for clothes-only looks.
