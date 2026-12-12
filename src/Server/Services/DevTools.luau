-- DevTools.luau
-- Purpose: Studio-ONLY test commands (give cash, set level, give items or boxes, max upgrades, reset a test profile).
-- Owner: Dev 1 (Ace). Depends on: DataService, EconomyService, InventoryService, ShipmentService, PlotService, Config.
-- Does nothing outside Studio: no remote, no object, no commands. Inside Studio it creates a BindableFunction
-- ServerStorage.DevTools (never visible to clients) that you call from the command bar while Playing (Server):
--   game.ServerStorage.DevTools:Invoke("help")    -- see docs/STUDIO_TESTING.md for every command

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)

local DevTools = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("DevTools", DEBUG)

local S: { [string]: any } = {}

local commands: { [string]: any } = {} -- each command returns (ok, value)

function commands.help()
	local names = {}
	for name in commands do
		table.insert(names, name)
	end
	table.sort(names)
	return true, "commands: " .. table.concat(names, ", ")
end

-- notifytest(player, which?): fires sample notifications at that player so the team can review the whole set (docs/19).
-- which = a toast kind ("Good", "Danger", ...), a plate theme ("Legendary", "Mythic", "Relic", "Secret", "Critic", "Event"),
-- "toasts", "plates", "takeovers" or "all" (default). Only this player sees them; nothing is saved or paid.
local NOTIFY_SAMPLES = {
	toasts = {
		{ "Quiet", "Welcome home! The door is always open for you." },
		{ "Info", "Layout saved in slot 2!" },
		{ "Sale", "Sold! +$120\nTeacup bought by a Collector" },
		{ "Good", "Bonk! They dropped your Tin Robot! It's back in your inventory." },
		{ "Problem", "The Warehouse Market is closed. It opens at 6:00 AM." },
		{ "Warning", "Your delivery spot is full! Open ALL your boxes, then come back for this one." },
		{ "Delivery", "Crate delivered!" },
		{ "LevelUp", "Level 7! New crates unlocked." },
		{ "Upgrade", "Cleaning Brush upgraded!" },
		{ "Event", "Rush Hour starts in 1 minute! Stock your shelves." },
		{ "Skins", "On your wishlist: Ruby Shelf (Shelf) is in stock at the skins stall!" },
		{ "Visitor", "Ana invited you in! The door is open for 30 more seconds." },
		{ "Danger", "Your shop's shutter is being pried open!" },
		{ "Epic", "Mika found an Epic Brass Gramophone!" },
	},
	plates = {
		{ "Legendary", "Ana found a Legendary Sovereign Orrery!", { find = true } },
		{ "Mythic", "Restock! Kitsune Shrine\nAlso new: Ruby Shelf, Capiz Pedestal.", { stock = true } },
		{ "Relic", "LOST MASTERPIECE! Sean unearthed the Jade Idol!", { find = true } },
		{ "Critic", "Don Kritiko gave Ana's shop ★★★★!" },
		{ "Event", "Last orders: Rush Hour!\nIt ends in 30 seconds. Finish what you are doing." },
	},
	takeovers = {
		{ "Robber", "💜 A sneaky visitor is near your shop! Hurry back, take out your Broom and bonk them 3 times!" },
		{ "Critic", "🎩 Don Kritiko is at YOUR shop! Go greet him (+20 pts)!" },
	},
}

function commands.notifytest(player: Player, which: any)
	if not Validate.isPlayer(player) then
		return false, "player?"
	end
	local Remotes = require(ReplicatedStorage.Shared.Remotes)
	local groups = if which == nil or which == "all" then { "toasts", "plates", "takeovers" }
		elseif NOTIFY_SAMPLES[which] then { which } else {}
	local count = 0
	task.spawn(function()
		for _, group in groups do
			for _, sample in NOTIFY_SAMPLES[group] do
				if group == "plates" then
					local details = sample[3] and table.clone(sample[3]) or {}
					details.userId = 0 -- someone else's find (so the Rare finds switch applies)
					Remotes.Announcement:FireClient(player, sample[2], sample[1], details)
				else
					Remotes.Notify:FireClient(player, sample[1], sample[2])
				end
				task.wait(if group == "toasts" then 1.2 elseif group == "plates" then 6 else 8)
			end
		end
		-- one kind / theme by name
		if #groups == 0 then
			for _, group in { "toasts", "plates", "takeovers" } do
				for _, sample in NOTIFY_SAMPLES[group] do
					if sample[1] == which then
						if group == "plates" then
							Remotes.Announcement:FireClient(player, sample[2], sample[1], sample[3])
						else
							Remotes.Notify:FireClient(player, sample[1], sample[2])
						end
					end
				end
			end
		end
	end)
	for _, group in groups do
		count += #NOTIFY_SAMPLES[group]
	end
	return true, if #groups > 0 then `firing {count} notifications` else `firing "{tostring(which)}"`
end

-- dailyNextDay(player): makes a TEST profile's last daily claim one day earlier, so the next streak day can be claimed now
-- (dailyNextDay twice in a row = a missed day: the streak resets). dailyReset(player): back to "never claimed".
function commands.dailyNextDay(player: Player)
	local daily = S.DataService.GetValue(player, "daily")
	if type(daily) ~= "table" then
		return false, "no daily data"
	end
	return S.DataService.Set(player, "daily", { lastDay = (daily.lastDay or 0) - 1, streak = daily.streak or 0 }), nil
end

function commands.dailyReset(player: Player)
	return S.DataService.Set(player, "daily", { lastDay = 0, streak = 0 }), nil
end

-- playtime(player, minutes): adds played minutes today (Sean 2026-12-08), so playtime rewards can be tested without waiting.
-- playtimeReset(player): today back to 0 minutes, nothing claimed.
function commands.playtime(player: Player, minutes: any)
	local m = tonumber(minutes) or 5
	return S.PlaytimeService.AddSeconds(player, m * 60), nil
end

function commands.playtimeReset(player: Player)
	S.PlaytimeService.Unload(player)
	return S.DataService.Set(player, "playtime", { day = 0, seconds = 0, claimed = {} }), nil
end

-- potion(player, kind, count): puts potions in the bag ("Money" | "Xp" | "Super").
function commands.potion(player: Player, kind: any, count: any)
	return S.PotionService.Give(player, tostring(kind or "Money"), tonumber(count) or 1)
end

-- restricted(player, on): pretend Roblox marks this account "paid random items restricted" (true) or not (false), to test that
-- cash packs, cash potions and the 2x Cash / Longer Potions passes hide and are refused. Studio only, like every command here.
function commands.restricted(player: Player, on: any)
	local flag = on == true or on == "on" or on == "true"
	S.MonetizationService.SetPolicyLookup(function()
		return { ArePaidRandomItemsRestricted = flag }
	end)
	return S.MonetizationService.RefreshPolicy(player) == flag, nil
end

-- receiptSaveFail(player, on): make every Robux receipt act as if its save never landed (docs/34 A4-1). With it on, a fake
-- receipt still gives its cash once but answers NotProcessedYet, as Roblox would see a failed save. Turn it off and send the
-- same receipt again: PurchaseGranted, with no second payout. Run:
--   game.ServerStorage.DevTools:Invoke("receiptSaveFail", game.Players:GetPlayers()[1], true)
function commands.receiptSaveFail(_player: Player, on: any)
	local flag = on == true or on == "on" or on == "true"
	S.DataService.SetReceiptSaveFailForTesting(flag)
	return true, flag
end

-- fakeReceipt(player, productKey, purchaseId): hand MonetizationService the receipt Roblox would send for a product in
-- Config/Monetization (default "CashPouch"), without spending Robux. Reuse the same purchaseId to play Roblox's retry.
-- Returns the decision's name. Run:
--   game.ServerStorage.DevTools:Invoke("fakeReceipt", game.Players:GetPlayers()[1], "CashPouch", "test-1")
function commands.fakeReceipt(player: Player, productKey: any, purchaseId: any)
	local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
	local product = Monetization.BY_PRODUCT[tostring(productKey or "CashPouch")]
	if product == nil or (product.productId or 0) <= 0 then
		return false, "unknown product id (see Config.Monetization PRODUCTS)"
	end
	local decision = S.MonetizationService.HandleReceipt({
		PlayerId = player.UserId,
		ProductId = product.productId,
		PurchaseId = tostring(purchaseId or "devtools-test"),
	})
	return true, decision.Name
end

-- offline(player, minutes): pretend the player left `minutes` ago (default 60) and collect Offline Earnings now (needs the pass:
-- the game owner has it automatically in Studio; others use givePass). Returns the cash paid.
function commands.offline(player: Player, minutes: any)
	local m = tonumber(minutes) or 60
	S.DataService.Set(player, "lastOnline", os.time() - math.floor(m * 60))
	return S.OfflineEarningsService.Collect(player), nil
end

-- groupRewardReset(player, "old"?): lets a TEST profile claim the group reward again (the skins it got stay owned).
-- "old" = act like a player who claimed the OLD gift, so the claim gives the Emerald Vault top-up.
function commands.groupRewardReset(player: Player, mode: any)
	local ok = S.DataService.Set(player, "groupRewardClaimed", mode == "old")
	return ok and S.DataService.Set(player, "groupVaultGift", false), nil
end

-- introReset(player): a TEST profile sees the new-player intro again on the next join (docs/24). A lantern already in the
-- bag is reused (IntroService never gives a second one). Restore it again by setting its state to Dirty with giveItem if needed.
-- introDone(player): marks the intro as seen right now (to test what comes after it, like the tutorial).
function commands.introDone(player: Player)
	local intro = S.DataService.GetValue(player, "intro")
	local given = type(intro) == "table" and intro.lanternGiven == true
	return S.DataService.Set(player, "intro", { done = true, beat = 5, lanternGiven = given }), nil
end

-- tutorialReset(player): the tutorial shows again from the first step not done in this save (no reward again if already paid).
function commands.tutorialReset(player: Player)
	local tutorial = S.DataService.GetValue(player, "tutorial")
	local rewarded = type(tutorial) == "table" and tutorial.rewarded == true
	return S.DataService.Set(player, "tutorial", { done = false, step = 0, rewarded = rewarded }), nil
end

-- introReset(player, beat?): beat (0-4, default 0) replays from that point: 0 = the whole intro, 2 = the pier,
-- 3 = the walk to the plaza (lantern stays restored), 4 = only the ending.
function commands.introReset(player: Player, beat: any)
	local from = if type(beat) == "number" then math.clamp(math.floor(beat), 0, 4) else 0
	local ok = S.DataService.Set(player, "intro", { done = false, beat = from, lanternGiven = from >= 2 })
	-- the test lantern goes back to dusty (when the restore is still ahead) so the real minigames run again;
	-- the one above the counter comes down
	local data = S.DataService.Get(player)
	for uid, item in (data and data.inventory or {}) do
		if type(item) == "table" and item.itemId == "LastLantern" and from < 3 then
			S.InventoryService.Update(player, uid, { state = "Dirty" })
		end
	end
	local plot = S.PlotService.GetPlot(player)
	local hung = plot and plot:FindFirstChild("KeeperLantern")
	if hung then
		hung:Destroy()
	end
	return ok, "rejoin (stop + Play) to see the intro"
end

-- giveCash(player, amount)
function commands.giveCash(player: Player, amount: any)
	if not Validate.isInteger(amount, 0, 1e9) then
		return false, "amount must be a whole number 0 - 1,000,000,000"
	end
	return S.EconomyService.AddCash(player, amount, "Dev"), nil
end

-- takeCash(player, amount): removes cash from a TEST profile (never below 0), to undo a giveCash
function commands.takeCash(player: Player, amount: any)
	if not Validate.isInteger(amount, 0, 1e9) then
		return false, "amount must be a whole number 0 - 1,000,000,000"
	end
	local cash = S.DataService.GetValue(player, "cash") or 0
	return S.DataService.Set(player, "cash", math.max(0, cash - amount)), nil
end

-- setUpgrade(player, upgradeId, level): sets one upgrade level on a TEST profile (0 = not owned), e.g. to undo a test purchase
function commands.setUpgrade(player: Player, upgradeId: any, level: any)
	local def = Upgrades[upgradeId]
	if def == nil or not Validate.isInteger(level, 0, def.maxLevel) then
		return false, "unknown upgrade or level out of range"
	end
	S.DataService.Set(player, "upgrades." .. upgradeId, level)
	S.PlotService.RefreshSlots(player)
	return true, nil
end

-- givePass(player, passId, on): grants (on = true, default) or takes back (false) a Robux pass for testing the perks without paying
function commands.givePass(player: Player, passId: any, on: any)
	if type(passId) ~= "string" then
		return false, "passId must be a string (see Config.Monetization)"
	end
	if on == false then
		local ok = S.DataService.Set(player, "entitlements." .. passId, nil)
		S.MonetizationService.PublishCosmetics(player)
		return ok, nil
	end
	return S.MonetizationService.Grant(player, passId, true)
end

-- rideGears(player, on): grants (on = true, default) or takes back (false) all three ride passes for testing, then lists the
-- ride gears now in the Backpack (GearService). Same as givePass for each ride; nothing is bought.
function commands.rideGears(player: Player, on: any)
	if S.GearService == nil then
		return false, "GearService is not running"
	end
	for _, id in S.GearService.RideIds() do
		commands.givePass(player, id, on)
	end
	S.GearService.Refresh(player)
	local names = {}
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, child in holder:GetChildren() do
				if S.GearService.RideOf(child) then
					table.insert(names, child.Name)
				end
			end
		end
	end
	return true, "ride gears: " .. (if #names > 0 then table.concat(names, ", ") else "none")
end

-- gearPasses(player, on): grants (on = true, default) or takes back (false) the gear passes (Payong, Selfie Camera) for
-- testing, then lists the Config.Gears gear now in the Backpack. Same as givePass for each; nothing is bought.
function commands.gearPasses(player: Player, on: any)
	if S.GearService == nil then
		return false, "GearService is not running"
	end
	for _, id in S.GearService.GearPassIds() do
		commands.givePass(player, id, on)
	end
	S.GearService.Refresh(player)
	local names = {}
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, child in holder:GetChildren() do
				local id = S.GearService.GearOf(child)
				if id and S.GearService.RideOf(child) == nil then
					table.insert(names, child.Name)
				end
			end
		end
	end
	return true, "gears: " .. (if #names > 0 then table.concat(names, ", ") else "none")
end

-- gear(player, gearId, on): gives (on = true, default) or takes back (false) a Config.Gears gear (e.g. "Payong") for this
-- session, even if its giveTo isn't "Everyone". A gear given to everyone can't be taken back this way.
function commands.gear(player: Player, gearId: any, on: any)
	if S.GearService == nil then
		return false, "GearService is not running"
	end
	if type(gearId) ~= "string" or not S.GearService.GrantForTesting(player, gearId, on ~= false) then
		return false, "gearId must be a Config.Gears id, e.g. \"Payong\" or \"Camera\""
	end
	return true, nil
end

-- useSkin(player, skinId): grants a skin and puts it in use (e.g. "ShelfArcade", "CashierClassic"); for testing skin looks in Play
function commands.useSkin(player: Player, skinId: any)
	if type(skinId) ~= "string" then
		return false, "skinId must be a string (see Config.Skins)"
	end
	return S.SkinService.Grant(player, skinId, true)
end

-- useTheme(player, themeId): the same as the admin /theme command (pass, paints, skins, then apply), e.g. "RetroArcade", "ParolPasko".
-- "CapizCream" is the default look (pair it with clearSkins to undo a test).
function commands.useTheme(player: Player, themeId: any)
	local Themes = require(ReplicatedStorage.Shared.Config.Themes)
	local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
	local theme
	for _, t in Themes.LIST or Themes do
		if type(t) == "table" and t.id == themeId then
			theme = t
			break
		end
	end
	if theme == nil then
		return false, "unknown theme id (see Config.Themes)"
	end
	local pass = theme.pass and Monetization.BY_PASS[theme.pass]
	if pass and not S.MonetizationService.Grant(player, pass.id, true) then
		return false, "pass grant failed"
	end
	for _, slot in Themes.SLOTS do
		local paintId = theme.looks and theme.looks[slot]
		if type(paintId) == "string" and paintId ~= "" and not S.PaintService.Grant(player, paintId, false) then
			return false, "paint grant failed: " .. paintId
		end
	end
	if not S.PaintService.ApplyTheme(player, theme.id) then
		return false, "ApplyTheme failed"
	end
	return true, nil
end

-- clearSkins(player): back to the default shelf / pedestal / cashier (empty slots), e.g. after testing skin looks
function commands.clearSkins(player: Player)
	for _, kind in { "Shelf", "Pedestal", "Cashier" } do
		local ok, why = S.SkinService.Apply(player, kind, "")
		if not ok then
			return false, `{kind}: {why}`
		end
	end
	return true, nil
end

-- setLevel(player, level): sets level directly and clears XP (no level-up rewards)
function commands.setLevel(player: Player, level: any)
	if not Validate.isInteger(level, 1, Economy.MaxLevel) then
		return false, `level must be 1 - {Economy.MaxLevel}`
	end
	S.DataService.Set(player, "xp", 0)
	return S.DataService.Set(player, "level", level), nil
end

-- addXp(player, amount): goes through EconomyService, so level-ups and their rewards happen like in the real game
function commands.addXp(player: Player, amount: any)
	if not Validate.isInteger(amount, 0, 1e9) then
		return false, "amount must be a whole number 0 - 1,000,000,000"
	end
	return S.EconomyService.AddXp(player, amount, true) -- exact: never boosted by an XP Potion
end

-- giveItem(player, itemId, state?, stars?, golden?): state defaults to "Dirty"; Restored/Displayed/Exhibited get stars (default 2)
function commands.giveItem(player: Player, itemId: any, state: any, stars: any, golden: any)
	if not Validate.isConfigId(itemId, Items) then
		return false, "unknown itemId"
	end
	local itemState = state or "Dirty"
	local uid, reason = S.InventoryService.Add(player, itemId, { state = itemState, golden = golden == true })
	if uid == nil then
		return false, reason
	end
	if itemState == "Restored" or itemState == "Displayed" or itemState == "Exhibited" then
		S.InventoryService.Update(player, uid, { stars = stars or 2 })
	end
	return true, uid
end

-- giveBox(player, crateId): a rolled box of Unopened items, like a bought crate but free
function commands.giveBox(player: Player, crateId: any)
	if not Validate.isConfigId(crateId, Crates) then
		return false, "unknown crateId"
	end
	local boxId = HttpService:GenerateGUID(false)
	local uids = {}
	for _ = 1, Crates[crateId].itemCount do
		local itemId, golden = S.ShipmentService.RollItem(crateId)
		local uid = itemId and S.InventoryService.Add(player, itemId, { state = "Unopened", golden = golden, crateId = crateId, boxId = boxId })
		if uid then
			table.insert(uids, uid)
		end
	end
	return #uids > 0, uids
end

-- autoRestore(player, uid, score?): runs a whole recipe through the REAL RestorationService rules (session, step order,
-- minimum times via a synthetic clock, stars, XP, collection) so the loop can be tested without the minigames.
-- score defaults to 100 for every step. Returns the final result { stars, xp, value, average } or the refusal reason.
function commands.autoRestore(player: Player, uid: any, score: any)
	if type(uid) ~= "string" then
		return false, "uid must be a string (see dump)"
	end
	local stepScore = if score == nil then 100 else score
	if not Validate.isNumber(stepScore) then
		return false, "score must be a number 0 - 100"
	end
	local Res = S.RestorationService
	local open = Res.GetSession(player)
	if open then -- a minigame left open (or a test that broke off): close it first
		Res.ExitRestore(player, open.uid)
	end
	local ok, reason, info = Res.StartRestore(player, uid, "Bench1", 0)
	if not ok then
		return false, reason
	end
	local session = Res.GetSession(player)
	local clock = 0
	local last
	for stepIndex = info.stepIndex, #info.recipe do
		clock += Economy.MinStepSeconds[info.recipe[stepIndex].type] or 0
		local stepOk, stepReason, result = Res.ReportStepComplete(player, uid, stepIndex, stepScore, session.id, clock)
		if not stepOk then
			Res.ExitRestore(player, uid)
			return false, stepReason
		end
		last = result
	end
	return true, last
end

-- whyStuck(player): a plain-language list of what the player can do next, or why they can't progress (first-10-minutes check)
function commands.whyStuck(player: Player)
	local data = S.DataService.Get(player)
	if data == nil then
		return false, "no data loaded"
	end
	local lines = {}
	local counts = { Unopened = 0, Dirty = 0, InProgress = 0, Restored = 0, Displayed = 0, Exhibited = 0 }
	for _, item in data.inventory do
		counts[item.state] = (counts[item.state] or 0) + 1
	end
	local capacity = S.InventoryService.GetCapacity(player)
	local counted = counts.Dirty + counts.InProgress + counts.Restored + counts.Displayed + counts.Exhibited
	table.insert(lines, `cash ${data.cash}, level {data.level}; inventory {counted}/{capacity} (Unopened boxes {counts.Unopened}, Dirty {counts.Dirty}, InProgress {counts.InProgress}, Restored {counts.Restored}, on shelves {counts.Displayed}, exhibits {counts.Exhibited})`)
	local cheapest = math.huge
	for _, crate in Crates do
		if crate.price > 0 and crate.requiredLevel <= data.level then
			cheapest = math.min(cheapest, crate.price)
		end
	end
	local problems = 0
	if counts.Unopened > 0 then
		table.insert(lines, `NEXT: open a box at the delivery point ({counts.Unopened} waiting)` .. (if counted >= capacity then " - BLOCKED: the inventory is full" else ""))
		if counted >= capacity then
			problems += 1
		end
	end
	if counts.Dirty + counts.InProgress > 0 then
		table.insert(lines, `NEXT: restore a Dirty item at the bench ({counts.Dirty + counts.InProgress} waiting)`)
	end
	if counts.Restored > 0 then
		table.insert(lines, `NEXT: put a Restored item on a shelf or pedestal ({counts.Restored} waiting)`)
	end
	if counts.Displayed > 0 then
		table.insert(lines, `customers can buy {counts.Displayed} displayed item(s)`)
	end
	if counted >= capacity and counts.Restored + counts.Displayed + counts.Exhibited == 0 then
		problems += 1
		table.insert(lines, "STUCK: the inventory is full of items that can't be sold yet (Dirty items can't be quick-sold). Needs the restoration UI, or buy Storage Racks, or this DevTools: autoRestore / resetProfile.")
	end
	if counted == 0 and counts.Unopened == 0 then
		if data.cash >= cheapest then
			table.insert(lines, `NEXT: buy a crate at the Supply Warehouse (cheapest ${cheapest})`)
		else
			problems += 1
			table.insert(lines, `STUCK: no items, no boxes and only ${data.cash} (cheapest crate ${cheapest}). Claim the free delivery when it is ready.`)
		end
	end
	local sessionNow = S.RestorationService.GetSession(player)
	if sessionNow then
		table.insert(lines, `restoration session open on {sessionNow.uid} (step {sessionNow.stepIndex})`)
	end
	table.insert(lines, if problems == 0 then "verdict: not stuck" else `verdict: {problems} problem(s)`)
	return true, lines
end

-- e2e(player): walks the player through the whole loop on the LIVE services (see Tests/EndToEndCheck), then restores the profile
function commands.e2e(player: Player)
	local EndToEndCheck = require(script.Parent.Parent.Tests.EndToEndCheck)
	local lines, passed, failed = EndToEndCheck.run(S, player, function(command: string, ...)
		local handler = commands[command]
		if handler == nil then
			return false, "unknown command"
		end
		local ok, success, value = pcall(handler, player, ...)
		if not ok then
			return false, "command errored: " .. tostring(success)
		end
		return success, value
	end)
	return failed == 0, { passed = passed, failed = failed, lines = lines }
end

-- testAll(player, withE2E?): runs EVERY automated check one after another and returns one summary (name, passed, failed, first failures).
-- Each check works on copies and fake data, so your profile is safe. withE2E = true also walks the live loop (about 70 s, restores your profile after).
local ALL_CHECKS = {
	{ "ConfigCheck", function() return ReplicatedStorage.Shared:FindFirstChild("Tests") and ReplicatedStorage.Shared.Tests:FindFirstChild("ConfigCheck") end },
	{ "SystemsCheck", function() return script.Parent.Parent.Tests:FindFirstChild("SystemsCheck") end },
	{ "PlotCheck", function() return script.Parent.Parent.Tests:FindFirstChild("PlotCheck") end, true },
	{ "DisplayCheck", function() return script.Parent.Parent.Tests:FindFirstChild("DisplayCheck") end },
	{ "CustomerCheck", function() return script.Parent.Parent.Tests:FindFirstChild("CustomerCheck") end },
	{ "CustomerQueueCheck", function() return script.Parent.Parent.Tests:FindFirstChild("CustomerQueueCheck") end },
	{ "EventCheck", function() return script.Parent.Parent.Tests:FindFirstChild("EventCheck") end }, -- Dev 3: mini events schedule, top 3, Rush Hour hooks
	{ "CriticCheck", function() return script.Parent.Parent.Tests:FindFirstChild("CriticCheck") end }, -- Dev 3: Don Kritiko: score, stars, mutation rolls, Critic Day
	{ "ProgressionCheck", function() return script.Parent.Parent.Tests:FindFirstChild("ProgressionCheck") end }, -- Dev 3: titles, milestone boxes, XP road, tool levels 4-5
	{ "AchievementCheck", function() return script.Parent.Parent.Tests:FindFirstChild("AchievementCheck") end }, -- Dev 3: achievements progress + achievement titles
	{ "TownGraphCheck", function() return script.Parent.Parent.Tests:FindFirstChild("TownGraphCheck") end },
	{ "RobberCheck", function() return script.Parent.Parent.Tests:FindFirstChild("RobberCheck") end },
	{ "RestorationCheck", function() return script.Parent.Parent.Tests:FindFirstChild("RestorationCheck") end },
	{ "SettingsCheck", function() return script.Parent.Parent.Tests:FindFirstChild("SettingsCheck") end },
	{ "TutorialCheck", function() return script.Parent.Parent.Tests:FindFirstChild("TutorialCheck") end },
	{ "IntroCheck", function() return script.Parent.Parent.Tests:FindFirstChild("IntroCheck") end }, -- Dev 1: intro beats in order, lantern once, pedestal distance (fakes)
	{ "DailyCheck", function() return script.Parent.Parent.Tests:FindFirstChild("DailyCheck") end }, -- Dev 3: daily login rules + claims (fakes)
	{ "GroupRewardCheck", function() return script.Parent.Parent.Tests:FindFirstChild("GroupRewardCheck") end }, -- Dev 3: group reward claim + group skin (fakes)
	{ "PlaytimeCheck", function() return script.Parent.Parent.Tests:FindFirstChild("PlaytimeCheck") end }, -- Dev 3: playtime rewards + potions (fakes)
	{ "OfflineEarningsCheck", function() return script.Parent.Parent.Tests:FindFirstChild("OfflineEarningsCheck") end }, -- Dev 3: Offline Earnings pass (fakes)
	{ "MinigamesCheck", function() return script.Parent.Parent.Tests:FindFirstChild("MinigamesCheck") end },
	{ "CashierCheck", function() return script.Parent.Parent.Tests:FindFirstChild("CashierCheck") end }, -- Dev 3: till speed/mistake rules
	{ "StorageShelfCheck", function() return script.Parent.Parent.Tests:FindFirstChild("StorageShelfCheck") end }, -- Dev 3: storage room shelf rule
	{ "SkinCheck", function() return script.Parent.Parent.Tests:FindFirstChild("SkinCheck") end }, -- Dev 3: skins stall stock + buy / apply / draw
	{ "LayoutCheck", function() return script.Parent.Parent.Tests:FindFirstChild("LayoutCheck") end }, -- Dev 1: edit-mode layout rules (RequestSaveLayout)
	{ "PersonalityCheck", function() return script.Parent.Parent.Tests:FindFirstChild("PersonalityCheck") end }, -- Dev 1: customer personalities + haggle roll + buy chance
	{ "MonetizationCheck", function() return script.Parent.Parent.Tests:FindFirstChild("MonetizationCheck") end }, -- Dev 1: Robux passes, tips, VIP choices (fake Marketplace)
	{ "CollectorCheck", function() return script.Parent.Parent.Tests:FindFirstChild("CollectorCheck") end }, -- Dev 1: collector score, tiers, CollectorService
	{ "PaintCheck", function() return script.Parent.Parent.Tests:FindFirstChild("PaintCheck") end }, -- Dev 1: paints (buy / apply / draw) + skin wishlist
	{ "HoursCheck", function() return script.Parent.Parent.Tests:FindFirstChild("HoursCheck") end }, -- Dev 1: game clock, opening hours, shutters
	{ "DoorbellCheck", function() return script.Parent.Parent.Tests:FindFirstChild("DoorbellCheck") end }, -- Dev 1: a guest is walked out when the owner leaves
	{ "GearCheck", function() return script.Parent.Parent.Tests:FindFirstChild("GearCheck") end }, -- Dev 3 / Dev 1: ride passes as gears (Tools, sync)
	{ "StaffCheck", function() return script.Parent.Parent.Tests:FindFirstChild("StaffCheck") end }, -- Dev 3 / Dev 1: staff rules (docs/17): board, accuracy, refusals, bonus
	{ "VipLoungeCheck", function() return script.Parent.Parent.Tests:FindFirstChild("VipLoungeCheck") end }, -- Dev 1: VIP Lounge gate (collision groups)
	{ "SeasonCheck", function() return script.Parent.Parent.Tests:FindFirstChild("SeasonCheck") end }, -- Dev 1: seasons (dates) + seasonal decor visibility
	{ "DevToolsCheck", function() return script.Parent.Parent.Tests:FindFirstChild("DevToolsCheck") end, true },
}

function commands.testAll(player: Player, withE2E: any)
	local summary = {}
	local totalPassed, totalFailed = 0, 0
	for _, entry in ALL_CHECKS do
		local name, find, commandBarOnly = entry[1], entry[2], entry[3]
		local module = find()
		if commandBarOnly then
			-- these two clone scripts and read their Source, which only the Studio command bar may do; running them here would
			-- crash halfway and leave a copy of the plots in Workspace
			table.insert(summary, `{name}: SKIPPED here, run it from the command bar: require(game.ServerScriptService.Server.Tests.{name}).run()`)
		elseif module == nil then
			table.insert(summary, `{name}: MISSING (not in this place)`)
			totalFailed += 1
		else
			local ok, lines, passed, failed = pcall(function()
				local first, second, third = require(module).run()
				if type(first) == "number" then
					return {}, first, second -- ConfigCheck returns pass, fail, text
				end
				return first, second, third
			end)
			if not ok and string.find(tostring(lines), "capability", 1, true) then
				-- PlotCheck and DevToolsCheck clone scripts and read their Source: only the Studio command bar may do that
				table.insert(summary, `{name}: SKIPPED here (run it from the command bar: require(game.ServerScriptService.Server.Tests.{name}).run())`)
			elseif not ok then
				totalFailed += 1
				table.insert(summary, `{name}: CRASHED {tostring(lines)}`)
			else
				passed, failed = tonumber(passed) or 0, tonumber(failed) or 0
				totalPassed += passed
				totalFailed += failed
				local text = `{name}: {passed} passed, {failed} failed`
				if failed > 0 and type(lines) == "table" then
					for _, line in lines do
						if string.sub(line, 1, 4) == "FAIL" then
							text ..= "\n    " .. line
							break
						end
					end
				end
				table.insert(summary, text)
			end
		end
	end
	if withE2E == true then
		local ok, success, value = pcall(commands.e2e, player)
		if ok and value then
			totalPassed += value.passed
			totalFailed += value.failed
			table.insert(summary, `EndToEnd (live loop): {value.passed} passed, {value.failed} failed`)
		else
			totalFailed += 1
			table.insert(summary, "EndToEnd: CRASHED " .. tostring(success))
		end
	end
	table.insert(summary, `ALL: {totalPassed} passed, {totalFailed} failed -> {if totalFailed == 0 then "GREEN" else "RED"}`)
	return totalFailed == 0, summary
end

-- maxUpgrades(player): every upgrade to its max level for free (also shows decor and slots)
-- WP1 test: maxes the upgrades, puts n restored items on shelf slots 1..n and sends n customers in AT ONCE (ignores the arrival timer and
-- the customer cap) to test the queue at the till. Run: game.ServerStorage.DevTools:Invoke("crowd", player, 6)
function commands.crowd(player: Player, count: any)
	local n = math.clamp(tonumber(count) or 6, 1, 8)
	commands.maxUpgrades(player)
	task.wait(1.5) -- the newly unlocked shelf slots switch on a moment after the upgrade
	local itemIds = { "RubberDuck", "Teacup", "ToyCar", "AlarmClock", "SnowGlobe", "RubberDuck", "Teacup", "ToyCar" }
	local placed = 0
	for i = 1, n do
		local uid = S.InventoryService.Add(player, itemIds[i], { state = "Restored" })
		if uid then
			S.InventoryService.Update(player, uid, { stars = 3 })
			if S.DisplayService.PlaceDisplay(player, uid, i) then
				placed += 1
			end
		end
	end
	local sent = 0
	for _ = 1, n do
		if S.CustomerService.DebugSpawn(player) then
			sent += 1
			task.wait(0.6) -- a short gap, so they do not all spawn on the same spot in the same frame
		end
	end
	return true, `{placed} item(s) on shelves, {sent} customer(s) sent`
end

-- event(player, eventId?, warningSeconds?): starts a mini event's warning NOW, whatever the game time (default "RushHour",
-- default its own warning length; e.g. 10 for a quick test). Only the owner's shop gets the rush if their level is high enough
-- (Config/Events minLevel). Run: game.ServerStorage.DevTools:Invoke("event", player, "RushHour", 10)
function commands.event(_player: Player, eventId: any, warningSeconds: any)
	local id = if type(eventId) == "string" then eventId else "RushHour"
	local seconds = tonumber(warningSeconds)
	return S.EventService.StartNow(id, if seconds then math.clamp(seconds, 1, 600) else nil)
end

-- carolers(player): sends the Pasko carolers to the player's shop NOW (ignores the hour, season and once-a-day; docs/21).
-- Run: game.ServerStorage.DevTools:Invoke("carolers", player)
function commands.carolers(player: Player)
	return S.DoorVisitorService.ForceVisit(player), workspace:GetAttribute("CarolersVisit")
end

-- bayanihan(player, points): adds Bayanihan points as if they gave to the carolers (daily cap applies). Returns points counted.
-- Run: game.ServerStorage.DevTools:Invoke("bayanihan", player, 10)
function commands.bayanihan(player: Player, points: any)
	local n = tonumber(points) or 5
	return true, S.BayanihanService.AddPoints(player, math.clamp(math.floor(n), 1, 100), "devtools")
end

-- Testing: gives 3 restored items and puts them on shelf slots 1-3, plus one on pedestal 1 (whatever slots are unlocked). Returns how many were placed.
-- Run: game.ServerStorage.DevTools:Invoke("stockShelves", player)
function commands.stockShelves(player: Player)
	local placed = 0
	local itemIds = { "RubberDuck", "Teacup", "ToyCar", "AlarmClock" }
	for i, itemId in itemIds do
		local uid = S.InventoryService.Add(player, itemId, { state = "Restored" })
		if uid then
			S.InventoryService.Update(player, uid, { stars = 3 })
			local ok
			if i <= 3 then
				ok = S.DisplayService.PlaceDisplay(player, uid, i)
			else
				ok = S.DisplayService.PlaceExhibit(player, uid, 1)
			end
			if ok then
				placed += 1
			end
		end
	end
	return true, `{placed} item(s) placed`
end

-- stockPedestals(player): fills every EMPTY enabled pedestal with a restored 3-star item (Rare .. Legendary picks), for testing Don
-- Kritiko's visit and its mutations. Run: game.ServerStorage.DevTools:Invoke("stockPedestals", game.Players:GetPlayers()[1])
function commands.stockPedestals(player: Player)
	local plot = S.PlotService.GetPlot(player)
	local slots = plot and plot:FindFirstChild("ExhibitSlots")
	if slots == nil then
		return false, "no plot"
	end
	local itemIds = { "Gramophone", "TinRobot", "CopperKettle", "MusicBox", "Jukebox", "PixelBrick", "PocketWatch", "Boombox", "InstantCamera", "Gramophone" }
	local placed, i = 0, 0
	for _, slot in slots:GetChildren() do
		local index = slot:GetAttribute("SlotIndex")
		if slot:GetAttribute("Enabled") == true and slot:GetAttribute("ItemId") == nil and type(index) == "number" then
			i += 1
			local uid = S.InventoryService.Add(player, itemIds[(i - 1) % #itemIds + 1], { state = "Restored" })
			if uid then
				S.InventoryService.Update(player, uid, { stars = 3 })
				if S.DisplayService.PlaceExhibit(player, uid, index) then
					placed += 1
				end
			end
		end
	end
	return true, `{placed} pedestal item(s) placed`
end

-- stockSlot(player, slotIndex, sendCustomer?): one restored Rubber Duck (3 stars) on display slot N (e.g. 13 = the first upstairs
-- shelf), and a customer sent in when sendCustomer is true. For testing a single shelf (upstairs paths). Returns the item uid.
function commands.stockSlot(player: Player, slotIndex: any, sendCustomer: any)
	if not Validate.isInteger(slotIndex, 1, 64) then
		return false, "slotIndex must be 1 - 64"
	end
	local uid = S.InventoryService.Add(player, "RubberDuck", { state = "Restored" })
	if uid == nil then
		return false, "inventory full"
	end
	S.InventoryService.Update(player, uid, { stars = 3 })
	if not S.DisplayService.PlaceDisplay(player, uid, slotIndex) then
		return false, "could not place on that slot (locked or taken?)"
	end
	if sendCustomer == true then
		S.CustomerService.DebugSpawn(player)
	end
	return true, uid
end

-- clearSlot(player, slotIndex): undoes stockSlot: takes the item off display slot N and deletes it (not sold, no cash).
function commands.clearSlot(player: Player, slotIndex: any)
	if not Validate.isInteger(slotIndex, 1, 64) then
		return false, "slotIndex must be 1 - 64"
	end
	local ok, reason, uid = S.DisplayService.RemoveFromSlot(player, "Display", slotIndex)
	if not ok then
		return false, reason
	end
	return S.InventoryService.Remove(player, uid), uid
end

-- WP8: sends one night robber to the player's shop right now (any time of day, any level). Needs 2+ items on shelves / pedestals to steal.
-- Run: game.ServerStorage.DevTools:Invoke("robber") from the command bar while playing (uses the first player).
function commands.robber(player: Player)
	local RobberService = require(script.Parent.RobberService)
	-- like the /robber admin command: a shop with fewer than 2 items out has nothing to steal, so put 4 on display first
	local out = 0
	for _, item in S.DataService.GetValue(player, "inventory") or {} do
		if item.state == "Displayed" or item.state == "Exhibited" then
			out += 1
		end
	end
	if out < 2 then
		for i, itemId in { "RubberDuck", "Teacup", "ToyCar", "AlarmClock" } do
			local uid = S.InventoryService.Add(player, itemId, { state = "Restored" })
			if uid then
				S.InventoryService.Update(player, uid, { stars = 3 })
				if i <= 3 then S.DisplayService.PlaceDisplay(player, uid, i) else S.DisplayService.PlaceExhibit(player, uid, 1) end
			end
		end
	end
	local visit, reason = RobberService.DebugSpawn(player)
	return visit ~= nil, reason or "a robber is on the way"
end

-- Testing: one broom bonk on the player's robber (stand within the broom's reach first): game.ServerStorage.DevTools:Invoke("bonk")
function commands.bonk(player: Player)
	local RobberService = require(script.Parent.RobberService)
	local result = RobberService.DebugBonk(player)
	return result == "hit", result or "no robber here"
end

-- Doorbell: lets the player into shop N (another player's shop) as if its owner pressed "Let them in", to test a guest alone.
-- Run (at night): game.ServerStorage.DevTools:Invoke("guest", game.Players:GetPlayers()[1], 2)
function commands.guest(player: Player, plotIndex: any)
	if type(plotIndex) ~= "number" then
		return false, "give a plot number, e.g. 2"
	end
	local DoorbellService = require(script.Parent.DoorbellService)
	local ok = DoorbellService.DebugAdmit(player, plotIndex)
	return ok, if ok then "you are a guest of Plot" .. plotIndex .. ": walk in through the door" else "no such plot / door"
end

function commands.maxUpgrades(player: Player)
	for id, def in Upgrades do
		S.DataService.Set(player, "upgrades." .. id, def.maxLevel)
	end
	S.PlotService.RefreshSlots(player)
	return true, nil
end

-- resetProfile(player): back to a brand-new player (default data, first Rubber Duck box again). Test profiles only.
function commands.resetProfile(player: Player)
	for key, value in S.DataService.GetTemplate() do
		if key ~= "version" then
			S.DataService.Set(player, key, value)
		end
	end
	S.PlotService.RefreshSlots(player)
	S.DisplayService.SyncSlots(player) -- the shelves are empty now: clear their ItemId / Golden / Stars attributes
	S.ShipmentService.GrantFirstBox(player)
	return true, nil
end

-- dump(player): a copy of all saved data
function commands.dump(player: Player)
	return true, S.DataService.Get(player)
end

local function run(command: any, player: any, ...: any)
	if type(command) ~= "string" or commands[command] == nil then
		return false, "unknown command (try 'help')"
	end
	if command ~= "help" and not Validate.isPlayer(player) then
		return false, "second argument must be a Player"
	end
	local ok, success, value = pcall(commands[command], player, ...)
	if not ok then
		return false, "command errored: " .. tostring(success)
	end
	return success, value
end

function DevTools.Init(services)
	S = services
end

function DevTools.Start()
	if not RunService:IsStudio() then
		return -- live servers get no tools at all
	end
	local fn = Instance.new("BindableFunction")
	fn.Name = "DevTools"
	fn.OnInvoke = run
	fn.Parent = ServerStorage
	log.info("Studio only: ServerStorage.DevTools ready. Try: game.ServerStorage.DevTools:Invoke('help')")
end

return DevTools
