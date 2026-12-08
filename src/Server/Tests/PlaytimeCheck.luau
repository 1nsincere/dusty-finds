-- PlaytimeCheck.luau (ServerScriptService.Server.Tests.PlaytimeCheck)
-- Purpose: tests the playtime + potion rules (Shared.PlaytimeRules) and PlaytimeService / PotionService against COPIES of
-- the services with FAKE DataService / EconomyService / ShipmentService. Never touches a real profile; times are made up.
-- Owner: Dev 3 (Sean). Depends on: PlaytimeService, PotionService, Shared.PlaytimeRules, Config (Playtime, Potions, Crates), Lib.
-- Run: game.ServerStorage.DevTools:Invoke("testAll", game.Players:GetPlayers()[1]) while Playing, or
-- require(game.ServerScriptService.Server.Tests.PlaytimeCheck).run() from the Server command bar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlaytimeCheck = {}

function PlaytimeCheck.run()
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

	local Rules = require(ReplicatedStorage.Shared.PlaytimeRules)
	local Playtime = require(ReplicatedStorage.Shared.Config.Playtime)
	local Potions = require(ReplicatedStorage.Shared.Config.Potions)
	local Crates = require(ReplicatedStorage.Shared.Config.Crates)
	local DailyRewards = require(ReplicatedStorage.Shared.Config.DailyRewards)
	local DAY = Playtime.DaySeconds
	local T0 = 20000 * DAY + 3600 -- 01:00 on some UTC day
	local today = Rules.dayNumber(T0, DAY)

	-- ===== Config =====
	check("config: same day length as Daily Rewards", Playtime.DaySeconds == DailyRewards.DaySeconds)
	local okConfig, lastMinutes = true, 0
	for i, r in Playtime.Rewards do
		local gives = r.cash ~= nil or r.crate ~= nil or r.potion ~= nil
		if not gives or r.minutes <= lastMinutes or (r.crate and Crates[r.crate] == nil) or (r.potion and Potions.Kinds[r.potion] == nil) then
			okConfig = false
			table.insert(lines, `  bad reward {i}`)
		end
		lastMinutes = r.minutes
	end
	check("config: every reward gives something, minutes go up, ids exist", okConfig)
	local okPotions = true
	for id, p in Potions.Kinds do
		for _, b in p.boosts do
			if Potions.Boosts[b] == nil then
				okPotions = false
			end
		end
		if p.id ~= id or p.seconds <= 0 or p.seconds > Potions.MaxBoostSeconds then
			okPotions = false
		end
	end
	check("config: every potion has known boosts and a sane time", okPotions)

	-- ===== Shared.PlaytimeRules =====
	local _, s0 = Rules.today({ day = today - 1, seconds = 5000, claimed = { ["1"] = true } }, T0, Playtime)
	check("rules: a save from yesterday counts as 0 today", s0 == 0)
	local _, s1, c1 = Rules.today({ day = today, seconds = 900, claimed = { ["1"] = true } }, T0, Playtime)
	check("rules: a save from today keeps its seconds and claims", s1 == 900 and c1["1"] == true)
	check("rules: cash scales with level", Rules.cashFor(Playtime.Rewards[1], 15) == 150 + 60 * 15, Rules.cashFor(Playtime.Rewards[1], 15))
	check("rules: claim before the minutes is refused", select(2, Rules.canClaim(1, 299, {}, Playtime)) == "notYet")
	check("rules: claim at the minutes is fine", Rules.canClaim(1, 300, {}, Playtime) == true)
	check("rules: a claimed reward can't be claimed again", select(2, Rules.canClaim(1, 9999, { ["1"] = true }, Playtime)) == "alreadyClaimed")
	check("rules: bad indexes are refused", select(2, Rules.canClaim(0, 9999, {}, Playtime)) == "badIndex" and select(2, Rules.canClaim(1.5, 9999, {}, Playtime)) == "badIndex"
		and select(2, Rules.canClaim(#Playtime.Rewards + 1, 1e9, {}, Playtime)) == "badIndex" and select(2, Rules.canClaim("1", 9999, {}, Playtime)) == "badIndex")
	check("rules: stacking adds time and stops at the cap", Rules.stack(100, 600, 3600) == 700 and Rules.stack(3500, 600, 3600) == 3600 and Rules.stack(-5, 600, 3600) == 600)

	-- ===== the services on copies with fakes =====
	local kit = Instance.new("Folder")
	kit.Name = "PlaytimeCheckKit"
	ServerScriptService.Server.Lib:Clone().Parent = kit
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	ServerScriptService.Server.Services.PlaytimeService:Clone().Parent = services
	ServerScriptService.Server.Services.PotionService:Clone().Parent = services
	kit.Parent = ServerScriptService

	local ok, err = pcall(function()
		local store: { [string]: any } = {}
		local cash: { [string]: number } = {}
		local crates: { [string]: { string } } = {}
		local boxLimitHit: { [string]: boolean } = {}
		local function walk(p, path, create)
			local node = store[p]
			if node == nil then
				return nil, nil
			end
			local parts = string.split(path, ".")
			for i = 1, #parts - 1 do
				if type(node[parts[i]]) ~= "table" then
					if not create then
						return nil, nil
					end
					node[parts[i]] = {}
				end
				node = node[parts[i]]
			end
			return node, parts[#parts]
		end
		local function copy(v)
			if type(v) ~= "table" then
				return v
			end
			local t = {}
			for k, x in v do
				t[k] = copy(x)
			end
			return t
		end
		local fakeData = {}
		function fakeData.AfterRewardCommit(_p, effect)
			effect()
		end
		-- a fake draft: snapshot the store, roll back if the step refuses (like the real CommitReward)
		function fakeData.CommitReward(p, prepare)
			local before = copy(store[p])
			local accepted, reason, result = prepare()
			if accepted ~= true then
				store[p] = before
				return false, reason, result
			end
			return true, reason, result
		end
		function fakeData.GetValue(p, path)
			local node, key = walk(p, path, false)
			return if node then copy(node[key]) else nil
		end
		function fakeData.Set(p, path, value)
			local node, key = walk(p, path, true)
			if node == nil then
				return false
			end
			node[key] = copy(value)
			return true
		end
		local fakeEconomy = {}
		function fakeEconomy.AddCash(p, amount)
			cash[p] = (cash[p] or 0) + amount
			return true
		end
		function fakeEconomy.GetLevel(p)
			return store[p] and store[p].level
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
		local Potion = require(services.PotionService)
		local Play = require(services.PlaytimeService)
		local passes: { [any]: { [string]: boolean } } = {} -- the fake MonetizationService: which passes each test player owns
		local fakeMonetization = { Has = function(p, id) return passes[p] ~= nil and passes[p][id] == true end }
		local all = { DataService = fakeData, EconomyService = fakeEconomy, ShipmentService = fakeShipment, PotionService = Potion, PlaytimeService = Play,
			MonetizationService = fakeMonetization }
		Potion.Init(all)
		Play.Init(all)

		local function fresh(level)
			return { level = level, playtime = { day = 0, seconds = 0, claimed = {} }, potions = { Money = 0, Xp = 0, Super = 0 }, boosts = { Money = 0, Xp = 0, Super = 0 } }
		end

		-- ----- playtime -----
		store.p = fresh(15)
		check("Playtime: an old save starts today at 0", Play.Seconds("p", T0) == 0 and store.p.playtime.day == today)
		check("Playtime: a reward before its minutes is refused", select(2, Play.Claim("p", 1, T0)) == "notYet" and (cash.p or 0) == 0)
		Play.AddSeconds("p", 5 * 60, T0)
		local claimed, reason = Play.Claim("p", 1, T0)
		check("Playtime: at 5 min reward 1 pays its level cash and is saved", claimed and cash.p == 150 + 60 * 15 and store.p.playtime.claimed["1"] == true, reason)
		check("Playtime: a second claim is refused", select(2, Play.Claim("p", 1, T0)) == "alreadyClaimed" and cash.p == 150 + 60 * 15)
		check("Playtime: a bad index is refused", select(2, Play.Claim("p", 99, T0)) == "badIndex" and select(2, Play.Claim("p", "1", T0)) == "badIndex")
		Play.AddSeconds("p", 5 * 60, T0)
		claimed = Play.Claim("p", 2, T0)
		check("Playtime: reward 2 puts an XP Potion in the bag", claimed and store.p.potions.Xp == 1, store.p.potions.Xp)
		Play.AddSeconds("p", 10 * 60, T0)
		boxLimitHit.p = true
		claimed, reason = Play.Claim("p", 3, T0)
		check("Playtime: a full box pile refuses the crate reward and saves nothing", not claimed and reason == "tooManyBoxes" and store.p.playtime.claimed["3"] == nil, reason)
		boxLimitHit.p = false
		claimed = Play.Claim("p", 3, T0)
		check("Playtime: after opening boxes the crate comes (an unlocked one)", claimed and crates.p ~= nil and Crates[crates.p[1]].requiredLevel <= 15, crates.p and crates.p[1])
		store.p.potions.Money = Potions.MaxHeld
		Play.AddSeconds("p", 10 * 60, T0)
		claimed, reason = Play.Claim("p", 4, T0)
		check("Playtime: a full potion bag refuses the potion reward", not claimed and reason == "bagFull" and store.p.playtime.claimed["4"] == nil, reason)
		store.p.potions.Money = 0
		check("Playtime: time is saved and a new day starts again at 0", Play.Seconds("p", T0) == 30 * 60 and Play.Seconds("p", T0 + DAY) == 0
			and next(store.p.playtime.claimed) == nil)
		check("Playtime: a player with no data is refused (notLoaded)", select(2, Play.Claim("nobody", 1, T0)) == "notLoaded")

		-- a low-level player gets an unlocked crate for reward 5
		store.low = fresh(1)
		Play.AddSeconds("low", 45 * 60, T0)
		claimed = Play.Claim("low", 5, T0)
		local got = crates.low and crates.low[1]
		check("Playtime: a level-1 player gets an unlocked crate + level cash", claimed and got ~= nil and Crates[got].requiredLevel <= 1 and cash.low == 300 + 120, got)

		-- ----- potions -----
		store.q = fresh(10)
		check("Potion: drinking with none is refused", select(2, Potion.Drink("q", "Money", T0)) == "noPotion")
		check("Potion: an unknown kind is refused", select(2, Potion.Drink("q", "Gold", T0)) == "unknown" and select(2, Potion.Drink("q", 5, T0)) == "unknown")
		check("Potion: no boost = no extra cash, XP x1", Potion.CashFraction("q", T0) == 0 and Potion.XpMult("q", T0) == 1)
		Potion.Give("q", "Money", 3)
		local drank = Potion.Drink("q", "Money", T0)
		check("Potion: drinking a Money Potion gives +50% for 10 min", drank and Potion.CashFraction("q", T0 + 10) == 0.5 and Potion.SecondsLeft("q", "Money", T0) == 600
			and store.q.potions.Money == 2 and Potion.XpMult("q", T0) == 1)
		-- one of each at a time (2026-12-09)
		check("Potion: the same potion is refused while it runs, and kept", select(2, Potion.Drink("q", "Money", T0 + 100)) == "running"
			and store.q.potions.Money == 2 and Potion.SecondsLeft("q", "Money", T0 + 100) == 500)
		Potion.Give("q", "Xp", 2)
		check("Potion: a different potion works alongside", Potion.Drink("q", "Xp", T0 + 100) == true and Potion.XpMult("q", T0 + 200) == 2
			and Potion.CashFraction("q", T0 + 200) == 0.5)
		Potion.Give("q", "Super", 2)
		check("Potion: a Super Potion stacks on top (Money + Super = +100%, XP + Super = 3x)", Potion.Drink("q", "Super", T0 + 100) == true
			and Potion.CashFraction("q", T0 + 200) == 1 and Potion.XpMult("q", T0 + 200) == 3 and Potion.SecondsLeft("q", "Super", T0 + 100) == 900)
		check("Potion: a second Super is refused while one runs", select(2, Potion.Drink("q", "Super", T0 + 300)) == "running" and store.q.potions.Super == 1)
		check("Potion: after Money ends, Super alone gives +50% / 2x", Potion.CashFraction("q", T0 + 800) == 0.5 and Potion.XpMult("q", T0 + 800) == 2)
		check("Potion: the boost ends on time and can be drunk again", Potion.CashFraction("q", T0 + 1200) == 0 and Potion.Drink("q", "Money", T0 + 1200) == true)
		store.q.potions.Xp = 0
		check("Potion: Give refuses past the bag limit", select(2, Potion.Give("q", "Xp", Potions.MaxHeld + 1)) == "bagFull")
		check("Potion: a BOUGHT potion (paid) goes past the bag limit", Potion.Give("q", "Xp", Potions.MaxHeld + 1, true) == true and store.q.potions.Xp == Potions.MaxHeld + 1)
		store.q.potions.Xp = 0
		-- the Longer Potions pass: each drink lasts 2x, and the cap is 2x
		store.lp = fresh(5)
		passes.lp = { LongerPotions = true }
		Potion.Give("lp", "Money", 20)
		Potion.Drink("lp", "Money", T0)
		check("Potion: with Longer Potions a Money Potion lasts 20 min", Potion.SecondsLeft("lp", "Money", T0) == 1200, Potion.SecondsLeft("lp", "Money", T0))
		Potion.Unload("lp", T0 + 100)
		Potion.Give("lp", "Xp", 1)
		Potion.Drink("lp", "Xp", T0 + DAY)
		check("Potion: a Longer Potions boost keeps its time when it loads again", Potion.SecondsLeft("lp", "Money", T0 + DAY) == 1100, Potion.SecondsLeft("lp", "Money", T0 + DAY))
		-- offline: leaving saves the seconds left; coming back a day later they are all still there
		Potion.Unload("q", T0 + 200)
		local savedLeft = store.q.boosts.Money
		-- at T0+200: Money was drunk again at T0+1200 (ends T0+1800) and Super ends T0+1000
		check("Potion: leaving saves the seconds left", savedLeft == 1600 and store.q.boosts.Super == 800, `{savedLeft} / {store.q.boosts.Super}`)
		Potion.Give("q", "Xp", 1)
		Potion.Drink("q", "Xp", T0 + DAY) -- loads the timers on rejoin
		check("Potion: after rejoining the Money boost has its saved time", Potion.SecondsLeft("q", "Money", T0 + DAY) == savedLeft, Potion.SecondsLeft("q", "Money", T0 + DAY))
	end)

	kit:Destroy()
	if not ok then
		failCount += 1
		table.insert(lines, "FAIL test runner crashed: " .. tostring(err))
	end
	for _, line in lines do
		print(line)
	end
	print(`[PlaytimeCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return PlaytimeCheck
