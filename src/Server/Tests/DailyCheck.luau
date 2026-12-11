-- DailyCheck.luau (ServerScriptService.Server.Tests.DailyCheck)
-- Purpose: tests the daily login rules (Shared.Daily) and DailyRewardService.Claim against a COPY of the service with
-- FAKE DataService / EconomyService / ShipmentService. Never touches a real profile; times are made up (no waiting a day).
-- Owner: Dev 3 (Sean). Depends on: DailyRewardService, Shared.Daily, Shared.Config (DailyRewards, Crates), Lib.
-- Run: game.ServerStorage.DevTools:Invoke("testAll", game.Players:GetPlayers()[1]) while Playing, or
-- require(game.ServerScriptService.Server.Tests.DailyCheck).run() from the Server command bar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DailyCheck = {}

function DailyCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0
	local function check(name: string, cond: boolean, detail: any?)
		if cond then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, `FAIL {name}{if detail ~= nil then " -> " .. tostring(detail) else ""}`)
		end
	end

	local Daily = require(ReplicatedStorage.Shared.Daily)
	local DailyRewards = require(ReplicatedStorage.Shared.Config.DailyRewards)
	local Crates = require(ReplicatedStorage.Shared.Config.Crates)
	local DAY = DailyRewards.DaySeconds
	local T0 = 20000 * DAY + 3600 -- 01:00 on some reward day
	local dayCount = #DailyRewards.Days

	-- ===== Config =====
	check("config: 7 reward days", dayCount == 7, dayCount)
	local configOk = true
	for i, reward in DailyRewards.Days do
		local hasSomething = (reward.cash or 0) > 0 or (reward.xp or 0) > 0 or reward.crate ~= nil
		if not hasSomething or (reward.crate and Crates[reward.crate] == nil) or (reward.cash and reward.cash % 1 ~= 0) then
			configOk = false
			table.insert(lines, `  bad reward on day {i}`)
		end
	end
	check("config: every day gives something and every crate id exists", configOk)

	-- ===== Shared.Daily.status =====
	local can, idx = Daily.status({ lastDay = 0, streak = 0 }, T0, DailyRewards)
	check("status: a new player can claim Day 1", can and idx == 1, idx)
	local today = Daily.dayNumber(T0, DAY)
	can, idx = Daily.status({ lastDay = today, streak = 3 }, T0, DailyRewards)
	check("status: already claimed today -> refused, shows that day", not can and idx == 3, idx)
	can, idx = Daily.status({ lastDay = today - 1, streak = 3 }, T0, DailyRewards)
	check("status: claimed yesterday -> next day of the streak", can and idx == 4, idx)
	can, idx = Daily.status({ lastDay = today - 2, streak = 5 }, T0, DailyRewards)
	check("status: missed a day -> back to Day 1", can and idx == 1, idx)
	can, idx = Daily.status({ lastDay = today - 1, streak = 7 }, T0, DailyRewards)
	check("status: after Day 7 the week starts again at Day 1", can and idx == 1, idx)
	can = Daily.status({ lastDay = today + 3, streak = 2 }, T0, DailyRewards)
	check("status: a last claim in the future is never paid again", not can)
	can, idx = Daily.status("garbage", T0, DailyRewards)
	check("status: garbage data does not error and means Day 1", can and idx == 1)
	check("status: late on the same day is still the same day", Daily.dayNumber(T0 + 22 * 3600, DAY) == today)

	-- ===== Shared.Daily.crateFor =====
	check("crateFor: an unlocked crate is given as is", Daily.crateFor("YardSale", Crates.YardSale.requiredLevel, Crates) == "YardSale")
	local swapped = Daily.crateFor("AntiqueDealer", 1, Crates)
	check("crateFor: a locked crate becomes a cheaper unlocked one", swapped ~= nil and swapped ~= "AntiqueDealer" and Crates[swapped].requiredLevel <= 1 and Crates[swapped].price > 0, swapped)
	check("crateFor: an unknown crate gives nothing", Daily.crateFor("Nope", 50, Crates) == nil)

	-- ===== DailyRewardService.Claim on a copy with fakes =====
	local kit = Instance.new("Folder")
	kit.Name = "DailyCheckKit"
	ServerScriptService.Server.Lib:Clone().Parent = kit
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	ServerScriptService.Server.Services.DailyRewardService:Clone().Parent = services
	kit.Parent = ServerScriptService

	local ok, err = pcall(function()
		local store: { [string]: any } = {}
		local cash: { [string]: number } = {}
		local xp: { [string]: number } = {}
		local crates: { [string]: { string } } = {}
		local boxLimitHit: { [string]: boolean } = {}
		local fakeData = {}
		-- the real DataService's reward-commit API (reward durability); a fake has no draft to roll back, so run the step straight through
		function fakeData.AfterRewardCommit(_p, effect)
			effect()
		end
		function fakeData.CommitReward(_p, prepare)
			local accepted, reason, result = prepare()
			if accepted ~= true then
				return false, reason, result
			end
			return true, reason, result
		end
		function fakeData.GetValue(p, path)
			local d = store[p]
			if d == nil then
				return nil
			end
			if path == "daily" then
				return { lastDay = d.daily.lastDay, streak = d.daily.streak }
			end
			return d[path]
		end
		function fakeData.Set(p, path, value)
			store[p][path] = value
			return true
		end
		local fakeEconomy = {}
		function fakeEconomy.AddCash(p, amount)
			cash[p] = (cash[p] or 0) + amount
			return true
		end
		function fakeEconomy.AddXp(p, amount)
			xp[p] = (xp[p] or 0) + amount
			return true, 0
		end
		local fakeShipment = {}
		function fakeShipment.GrantCrate(p, crateId)
			if boxLimitHit[p] then
				return false, "tooManyBoxes"
			end
			crates[p] = crates[p] or {}
			table.insert(crates[p], crateId)
			return true
		end
		local Service = require(services.DailyRewardService)
		Service.Init({ DataService = fakeData, EconomyService = fakeEconomy, ShipmentService = fakeShipment })

		store.p = { level = 20, daily = { lastDay = 0, streak = 0 } }
		local claimed, reason, day = Service.Claim("p", T0)
		local day1 = DailyRewards.Days[1]
		check("Claim: Day 1 pays its cash + xp and saves the day", claimed and day == 1 and (cash.p or 0) == (day1.cash or 0) and (xp.p or 0) == (day1.xp or 0)
			and store.p.daily.streak == 1 and store.p.daily.lastDay == today, reason)
		local cashBefore = cash.p or 0
		claimed, reason = Service.Claim("p", T0 + 60)
		check("Claim: a second claim the same day is refused and pays nothing", not claimed and reason == "alreadyClaimed" and (cash.p or 0) == cashBefore, reason)
		claimed, reason, day = Service.Claim("p", T0 + DAY)
		check("Claim: the next day is Day 2 and gives its crate", claimed and day == 2 and crates.p ~= nil and crates.p[1] == DailyRewards.Days[2].crate, reason)

		-- box pile full: refused, nothing saved, still claimable once a box is opened
		store.p.daily = { lastDay = today + 2, streak = 3 } -- as if Day 3 was claimed yesterday: next is Day 4 (a crate day)
		boxLimitHit.p = true
		local savedBefore = store.p.daily.streak
		claimed, reason = Service.Claim("p", T0 + 3 * DAY)
		check("Claim: a full box pile refuses the crate day and saves nothing", not claimed and reason == "tooManyBoxes" and store.p.daily.streak == savedBefore, reason)
		boxLimitHit.p = false
		claimed, reason, day = Service.Claim("p", T0 + 3 * DAY + 600)
		check("Claim: after opening a box the same day it works (Day 4)", claimed and day == 4, reason)

		claimed, reason, day = Service.Claim("p", T0 + 6 * DAY)
		check("Claim: missing days resets to Day 1", claimed and day == 1 and store.p.daily.streak == 1, day)

		-- a low-level player gets a crate they have unlocked
		store.low = { level = 1, daily = { lastDay = today - 1, streak = 5 } } -- Day 6 = Antique Dealer
		claimed, reason, day = Service.Claim("low", T0)
		local got = crates.low and crates.low[1]
		check("Claim: a level-1 player gets an unlocked crate instead of a locked one", claimed and day == 6 and got ~= nil and Crates[got].requiredLevel <= 1, got)

		check("Claim: a player with no data is refused (notLoaded)", select(2, Service.Claim("nobody", T0)) == "notLoaded")
	end)

	kit:Destroy()
	if not ok then
		failCount += 1
		table.insert(lines, "FAIL test runner crashed: " .. tostring(err))
	end
	for _, line in lines do
		print(line)
	end
	print(`[DailyCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return DailyCheck
