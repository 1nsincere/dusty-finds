-- SystemsCheck.luau (ServerScriptService.Server.Tests.SystemsCheck)
-- Purpose: tests EconomyService, InventoryService, CollectionBookService, UpgradeService and ShipmentService.
-- Owner: Dev 1 (Ace). Depends on: those services, Shared.Config, Shared.Formulas.
-- Safe by design: copies of the services are wired to a FAKE in-memory DataService and mock players, so it never
-- touches PlayerData_DEV or the running game. Run in the Studio command bar while Playing (Server):
--   require(game.ServerScriptService.Server.Tests.SystemsCheck).run()
-- Expected numbers are worked out by hand from docs/01 and docs/02, not read back from the code under test.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SystemsCheck = {}

-- Same shape as the template in DataService (docs/03 §10.5).
local function newData()
	return {
		version = 1, cash = 100, xp = 0, level = 1, inventory = {}, upgrades = {}, collection = {},
		likes = { received = 0, givenToday = {}, rewardedToday = 0, day = 0 },
		stats = { restored = 0, sold = 0, earned = 0, playSeconds = 0 },
		timers = { lastFreeDelivery = 0 },
		tutorial = { step = 0, done = false },
		settings = { music = true, sfx = true, reduceEffects = false, announcements = true },
	}
end

local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local c = {}
	for k, x in v do
		c[k] = deepCopy(x)
	end
	return c
end

-- A minimal stand-in for DataService (same function names, same refusals that matter to these services).
local function makeFakeDataService()
	local store: { [any]: any } = {}
	local fake = {}
	-- the real DataService's reward-commit API (reward durability); a fake has no draft to roll back, so run the step straight through
	function fake.AfterRewardCommit(_p, effect)
		effect()
	end
	function fake.CommitReward(_p, prepare)
		local accepted, reason, result = prepare()
		if accepted ~= true then
			return false, reason, result
		end
		return true, reason, result
	end
	-- the real DataService.CommitItemPayout (a sale / disposal: check the items are unchanged, remove them, pay, count the sale)
	function fake.CommitItemPayout(p, expected, amount, sale)
		local data = store[p]
		if data == nil or next(expected) == nil then
			return nil
		end
		for uid, previous in expected do
			local item = data.inventory[uid]
			if item == nil or item.state ~= previous.state or item.itemId ~= previous.itemId or item.stars ~= previous.stars
				or item.golden ~= previous.golden or item.mutation ~= previous.mutation or item.slot ~= previous.slot then
				return nil
			end
		end
		for uid in expected do
			data.inventory[uid] = nil
		end
		data.cash += amount
		if sale then
			data.stats.sold = (data.stats.sold or 0) + 1
			data.stats.earned = (data.stats.earned or 0) + amount
		end
		return data.cash
	end
	function fake.Get(p)
		return store[p] and deepCopy(store[p])
	end
	function fake.GetValue(p, path)
		local node = store[p]
		if node == nil or type(path) ~= "string" then
			return nil
		end
		for _, part in string.split(path, ".") do
			if type(node) ~= "table" then
				return nil
			end
			node = node[part]
		end
		return deepCopy(node)
	end
	function fake.Set(p, path, value)
		local node = store[p]
		if node == nil then
			return false
		end
		local parts = string.split(path, ".")
		if store[p][parts[1]] == nil then
			return false
		end
		if value == nil and #parts == 1 then
			return false
		end
		for i = 1, #parts - 1 do
			node = node[parts[i]]
			if type(node) ~= "table" then
				return false
			end
		end
		local old = node[parts[#parts]]
		if old ~= nil and value ~= nil and type(old) ~= type(value) then
			return false
		end
		node[parts[#parts]] = deepCopy(value)
		return true
	end
	fake.pushes = {} -- what the real DataService.Push would send to the client
	function fake.Push(p, path, value)
		table.insert(fake.pushes, { path = path, value = value })
	end
	function fake.AddSnapshotExtra() end
	function fake.OnPlayerLoaded() end
	function fake.OnPlayerReleasing() end
	fake._store = store
	return fake
end

function SystemsCheck.run()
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

	-- Fresh copies of the services (a required module is cached, so we clone to get untouched instances).
	local kit = Instance.new("Folder")
	kit.Name = "SystemsCheckKit"
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	ServerScriptService.Server.Lib:Clone().Parent = kit
	for _, name in { "EconomyService", "InventoryService", "CollectionBookService", "UpgradeService", "ShipmentService" } do
		ServerScriptService.Server.Services[name]:Clone().Parent = services
	end
	kit.Parent = ServerScriptService

	-- Decor is switched off in Config until the decor shop (Economy.ClosedUpgradeTabs). The upgrade checks below still
	-- test decor purchases (the rules the decor shop will reuse), so they run with every tab open; the switch is checked too.
	local EconomyConfig = require(ReplicatedStorage.Shared.Config.Economy)
	local savedClosedTabs = EconomyConfig.ClosedUpgradeTabs
	EconomyConfig.ClosedUpgradeTabs = {}
	-- same for the decor shop switch (closed 2026-11-28): open it for the decor purchase checks, checked closed below
	local DecorRoomsConfig = require(ReplicatedStorage.Shared.Config.DecorRooms)
	local savedShopOpen = DecorRoomsConfig.SHOP_OPEN
	DecorRoomsConfig.SHOP_OPEN = true

	local ok, err = pcall(function()
		local Config = ReplicatedStorage.Shared.Config
		local Crates = require(Config.Crates)
		local Items = require(Config.Items)

		local fakeDS = makeFakeDataService()
		local refreshCalls = 0
		local plotStub = {
			RefreshSlots = function()
				refreshCalls += 1
			end,
			GetPlot = function()
				return nil
			end,
		}
		local passOwned: { [any]: { [string]: boolean } } = {} -- fake MonetizationService: the 2x Cash / 2x XP passes (Sean 2026-12-08)
		local monetizationStub = { Has = function(p, id) return passOwned[p] ~= nil and passOwned[p][id] == true end }
		local S: { [string]: any } = { DataService = fakeDS, PlotService = plotStub, MonetizationService = monetizationStub }
		for _, name in { "EconomyService", "InventoryService", "CollectionBookService", "UpgradeService", "ShipmentService" } do
			S[name] = require(services[name])
		end
		for _, name in { "EconomyService", "InventoryService", "CollectionBookService", "UpgradeService", "ShipmentService" } do
			S[name].Init(S)
		end
		local Economy, Inventory, Collection, Upgrade, Shipment =
			S.EconomyService, S.InventoryService, S.CollectionBookService, S.UpgradeService, S.ShipmentService

		local nextId = 0
		local function newPlayer(): any
			nextId += 1
			local p = { UserId = 9000 + nextId, Name = "Mock" .. nextId, DisplayName = "Mock" .. nextId }
			fakeDS._store[p] = newData()
			return p
		end
		local function cash(p): number
			return fakeDS.GetValue(p, "cash")
		end

		-- ===== EconomyService =====
		local p = newPlayer()
		check("Economy: AddCash 50 -> 150", Economy.AddCash(p, 50) and cash(p) == 150)
		local before = cash(p)
		for label, bad in { negative = -5, fraction = 1.5, nan = 0 / 0, inf = math.huge, text = "9", missing = nil } do
			check("Economy: AddCash rejects " .. label, Economy.AddCash(p, bad) == false and cash(p) == before)
		end
		check("Economy: Spend 30 -> 120", Economy.Spend(p, 30) and cash(p) == 120)
		check("Economy: Spend more than owned refused, cash unchanged", Economy.Spend(p, 121) == false and cash(p) == 120)
		check("Economy: Spend 0 is allowed", Economy.Spend(p, 0) and cash(p) == 120)
		check("Economy: Spend rejects negative and fraction", Economy.Spend(p, -1) == false and Economy.Spend(p, 0.5) == false and cash(p) == 120)
		check("Economy: CanAfford", Economy.CanAfford(p, 120) and not Economy.CanAfford(p, 121) and not Economy.CanAfford(p, -1))
		Economy.AddCash(p, 40, "Sale")
		check("Economy: reason Sale counts into stats.earned", fakeDS.GetValue(p, "stats.earned") == 40)
		Economy.AddCash(p, 10, "Bonus")
		check("Economy: other reasons don't count as earned", fakeDS.GetValue(p, "stats.earned") == 40)

		local q = newPlayer() -- cash 100, level 1, xp 0
		check("Economy: 39 XP stays level 1", select(2, Economy.AddXp(q, 39)) == 0 and fakeDS.GetValue(q, "level") == 1 and fakeDS.GetValue(q, "xp") == 39)
		local _, gained = Economy.AddXp(q, 1)
		check("Economy: 40 XP total reaches level 2, xp resets", gained == 1 and fakeDS.GetValue(q, "level") == 2 and fakeDS.GetValue(q, "xp") == 0)
		check("Economy: level-up pays $50 x new level (100 + 100)", cash(q) == 200, cash(q))
		_, gained = Economy.AddXp(q, 121 + 232) -- exactly Lv 2->3 and 3->4
		check("Economy: one big gain passes two levels", gained == 2 and fakeDS.GetValue(q, "level") == 4 and fakeDS.GetValue(q, "xp") == 0)
		check("Economy: rewards for both levels (150 + 200)", cash(q) == 200 + 150 + 200, cash(q))
		check("Economy: AddXp rejects bad amounts", Economy.AddXp(q, -1) == false and Economy.AddXp(q, 2.5) == false and Economy.AddXp(q, 0 / 0) == false)
		local r = newPlayer()
		-- the cap and the level-up reward come from the config (MaxLevel was 15, now 50), so these checks follow it
		local maxLevel = EconomyConfig.MaxLevel
		local allRewards = 100 + EconomyConfig.LevelUpRewardPerLevel * (maxLevel * (maxLevel + 1) / 2 - 1)
		Economy.AddXp(r, 1e12) -- far more than every level together
		check(`Economy: huge XP stops at the cap (level {maxLevel}, xp 0)`, fakeDS.GetValue(r, "level") == maxLevel and fakeDS.GetValue(r, "xp") == 0)
		check(`Economy: all rewards paid (100 + {EconomyConfig.LevelUpRewardPerLevel} x (2+...+{maxLevel}) = {allRewards})`, cash(r) == allRewards, cash(r))
		check("Economy: XP at the cap changes nothing", select(2, Economy.AddXp(r, 500)) == 0 and fakeDS.GetValue(r, "level") == maxLevel and fakeDS.GetValue(r, "xp") == 0)

		-- ===== InventoryService =====
		local i = newPlayer()
		check("Inventory: default capacity 8", Inventory.GetCapacity(i) == 8)
		fakeDS.Set(i, "upgrades.StorageRacks", 2)
		check("Inventory: Storage Racks L2 -> capacity 24", Inventory.GetCapacity(i) == 24)
		fakeDS.Set(i, "upgrades.StorageRacks", nil)
		local uids = {}
		for n = 1, 8 do
			local uid = Inventory.Add(i, "RubberDuck", { state = "Dirty" })
			table.insert(uids, uid)
		end
		check("Inventory: 8 Dirty items fill the inventory", #uids == 8 and Inventory.CountUsed(i) == 8 and not Inventory.HasRoom(i))
		local uid9, reason9 = Inventory.Add(i, "RubberDuck", { state = "Dirty" })
		check("Inventory: 9th counted item refused (full)", uid9 == nil and reason9 == "full")
		local boxUid = Inventory.Add(i, "Teacup")
		check("Inventory: Unopened items are allowed when full and not counted", boxUid ~= nil and Inventory.CountUsed(i) == 8)
		local okOpen, reasonOpen = Inventory.Update(i, boxUid, { state = "Dirty" })
		check("Inventory: opening (Unopened -> Dirty) refused when full", okOpen == false and reasonOpen == "full")
		check("Inventory: item stays Unopened after refusal", Inventory.Get(i, boxUid).state == "Unopened")
		check("Inventory: unknown item refused", select(2, Inventory.Add(i, "NoSuchItem")) == "unknownItem")
		check("Inventory: bad state refused", select(2, Inventory.Add(i, "Teacup", { state = "Broken" })) == "badState")
		check("Inventory: new item has the right fields", (function()
			local item = Inventory.Get(i, boxUid)
			return item.itemId == "Teacup" and item.golden == false and item.stepIndex == 1 and type(item.stepScores) == "table"
				and type(item.acquiredAt) == "number" and item.uid == boxUid
		end)())
		check("Inventory: Update state ok", Inventory.Update(i, uids[1], { state = "InProgress", stepIndex = 2, stepScores = { 80 } }) and Inventory.Get(i, uids[1]).stepIndex == 2)
		check("Inventory: Update stars/slot ok", Inventory.Update(i, uids[1], { state = "Restored", stars = 3 }) and Inventory.Get(i, uids[1]).stars == 3)
		local good = Inventory.Get(i, uids[2]).state
		local okBad = Inventory.Update(i, uids[2], { state = "Restored", stars = 9 })
		check("Inventory: Update is all-or-nothing (bad stars rejects the state change too)", okBad == false and Inventory.Get(i, uids[2]).state == good)
		check("Inventory: can't change itemId/golden/uid", Inventory.Update(i, uids[2], { itemId = "Jukebox" }) == false and Inventory.Update(i, uids[2], { golden = true }) == false and Inventory.Get(i, uids[2]).itemId == "RubberDuck")
		check("Inventory: bad field values rejected", Inventory.Update(i, uids[2], { stepIndex = 0 }) == false and Inventory.Update(i, uids[2], { stepScores = { 101 } }) == false and Inventory.Update(i, uids[2], { slot = 1.5 }) == false and Inventory.Update(i, uids[2], { state = 5 }) == false)
		check("Inventory: ClearField removes stars", Inventory.ClearField(i, uids[1], "stars") and Inventory.Get(i, uids[1]).stars == nil)
		check("Inventory: uid with a dot is refused everywhere", Inventory.Get(i, "a.b") == nil and Inventory.Remove(i, "a.b") == false and Inventory.Update(i, "a.b", { state = "Dirty" }) == false)
		check("Inventory: Get of unknown uid is nil", Inventory.Get(i, "00000000-0000-0000-0000-000000000000") == nil)
		check("Inventory: Remove works once", Inventory.Remove(i, uids[3]) and Inventory.Get(i, uids[3]) == nil and Inventory.Remove(i, uids[3]) == false)
		check("Inventory: capacity frees up after Remove", Inventory.HasRoom(i))

		-- waiting boxes: one box of 3 items + one free box = 2 boxes, 1 free
		local w = newPlayer()
		for _ = 1, 3 do
			Inventory.Add(w, "RubberDuck", { crateId = "Starter", boxId = "box-A" })
		end
		Inventory.Add(w, "RubberDuck", { crateId = "FreeDelivery", boxId = "box-B" })
		local boxes, free = Inventory.CountWaitingBoxes(w)
		check("Inventory: 3 items of one box + a free box = 2 boxes, 1 free", boxes == 2 and free == 1, `{boxes},{free}`)

		-- Quick sell: values from FormulasCheck (RubberDuck 2 stars = $8, Golden 2 stars = $25)
		local s = newPlayer()
		local duck = Inventory.Add(s, "RubberDuck", { state = "Restored" })
		Inventory.Update(s, duck, { stars = 2 })
		local sellOk, _, amount = Inventory.QuickSell(s, duck)
		check("QuickSell: Rubber Duck 2 stars pays $8", sellOk and amount == 8 and cash(s) == 108, cash(s))
		check("QuickSell: item is gone, sold +1, earned +8", Inventory.Get(s, duck) == nil and fakeDS.GetValue(s, "stats.sold") == 1 and fakeDS.GetValue(s, "stats.earned") == 8)
		local goldDuck = Inventory.Add(s, "RubberDuck", { state = "Restored", golden = true })
		Inventory.Update(s, goldDuck, { stars = 2 })
		check("QuickSell: Golden Rubber Duck 2 stars pays $25", select(3, Inventory.QuickSell(s, goldDuck)) == 25)
		local dirty = Inventory.Add(s, "RubberDuck", { state = "Dirty" })
		check("QuickSell: a Dirty item can't be sold", Inventory.QuickSell(s, dirty) == false and Inventory.Get(s, dirty) ~= nil)
		check("QuickSell: unknown uid refused", Inventory.QuickSell(s, "nope") == false)
		local displayed = Inventory.Add(s, "RubberDuck", { state = "Displayed" })
		check("QuickSell: a Displayed item can't be quick sold", Inventory.QuickSell(s, displayed) == false)

		-- Customer sale (CompleteSale). A stub Random gives exact rolls: NextNumber() = tip roll, NextNumber(a, b) = tip fraction.
		local function fixedRandom(roll: number, fraction: number): any
			return {
				NextNumber = function(_, a, b)
					if a ~= nil and b ~= nil then
						return fraction
					end
					return roll
				end,
			}
		end
		local function displayedDuck(pl, golden: boolean?): string
			local id = Inventory.Add(pl, "RubberDuck", { state = "Displayed", golden = golden })
			Inventory.Update(pl, id, { stars = 2 })
			return id
		end
		local cs = newPlayer() -- cash 100, shop rating 1 star (tip chance 10%)
		local d1 = displayedDuck(cs)
		local saleOk, _, sale = Inventory.CompleteSale(cs, d1, { random = fixedRandom(0.99, 0.2) })
		check("Sale: Rubber Duck 2 stars, no wish, no tip = $12", saleOk and sale.price == 12 and sale.tip == 0 and sale.total == 12 and cash(cs) == 112, cash(cs))
		check("Sale: item removed, sold +1, earned +12", Inventory.Get(cs, d1) == nil and fakeDS.GetValue(cs, "stats.sold") == 1 and fakeDS.GetValue(cs, "stats.earned") == 12)
		local _, _, saleWish = Inventory.CompleteSale(cs, displayedDuck(cs), { wishMatched = true, random = fixedRandom(0.99, 0.2) })
		check("Sale: wish match x1.25 = $15", saleWish.price == 15 and saleWish.total == 15)
		local _, _, saleCheckout = Inventory.CompleteSale(cs, displayedDuck(cs), { checkout = true, random = fixedRandom(0.99, 0.2) })
		check("Sale: Checkout bonus 10% of $12 = $1 more", saleCheckout.bonus == 1 and saleCheckout.total == 13)
		local _, _, saleTip = Inventory.CompleteSale(cs, displayedDuck(cs), { random = fixedRandom(0.05, 0.25) })
		check("Sale: tip roll 5% < 10% chance tips 25% of $12 = $3", saleTip.tip == 3 and saleTip.total == 15)
		local _, _, saleNoTip = Inventory.CompleteSale(cs, displayedDuck(cs), { random = fixedRandom(0.12, 0.25) })
		check("Sale: roll 12% does not tip at 1 star (chance 10%)", saleNoTip.tip == 0)
		local _, _, saleBonus = Inventory.CompleteSale(cs, displayedDuck(cs), { tipBonus = 0.05, random = fixedRandom(0.12, 0.25) })
		check("Sale: Collector tipBonus 0.05 makes the same roll tip (chance 15%)", saleBonus.tip == 3)
		local _, _, saleGolden = Inventory.CompleteSale(cs, displayedDuck(cs, true), { wishMatched = true, random = fixedRandom(0.99, 0.2) })
		check("Sale: Golden + wish Rubber Duck 2 stars = $45", saleGolden.total == 45)
		local rated = newPlayer() -- 3-star shop: Back Room 3 + Showroom 8 + Neon Sign 5 + Pendant Lamps 3 + Rug 2 = 21 points
		for _, id in { "BackRoom", "Showroom", "NeonSign", "PendantLamps", "Rug" } do
			fakeDS.Set(rated, "upgrades." .. id, 1)
		end
		local _, _, saleRated = Inventory.CompleteSale(rated, displayedDuck(rated), { random = fixedRandom(0.15, 0.25) })
		check("Sale: a 3-star shop tips more (chance 20%, roll 15% tips)", Collection.GetRatingStars(rated) == 3 and saleRated.tip == 3)
		local notDisplayed = Inventory.Add(cs, "RubberDuck", { state = "Dirty" })
		local restoredOnly = Inventory.Add(cs, "RubberDuck", { state = "Restored" })
		Inventory.Update(cs, restoredOnly, { stars = 2 })
		local cashBefore = cash(cs)
		check("Sale: Dirty and Restored (not on a shelf) items can't be bought by customers", select(2, Inventory.CompleteSale(cs, notDisplayed)) == "notDisplayed" and select(2, Inventory.CompleteSale(cs, restoredOnly)) == "notDisplayed" and Inventory.Get(cs, restoredOnly) ~= nil and cash(cs) == cashBefore)
		check("Sale: unknown uid refused", select(2, Inventory.CompleteSale(cs, "nope")) == "noItem")
		-- the 2x Cash pass: + the price once more (adds, never multiplies the other boosts)
		local doubler = newPlayer()
		passOwned[doubler] = { DoubleCash = true }
		local _, _, saleDouble = Inventory.CompleteSale(doubler, displayedDuck(doubler), { random = fixedRandom(0.99, 0.2) })
		check("Sale: with the 2x Cash pass a $12 sale pays $24 (pass = +$12)", saleDouble and saleDouble.pass == 12 and saleDouble.total == 24, saleDouble and saleDouble.total)
		check("Sale: without the pass there is no pass bonus", sale.pass == 0)
		-- the 2x XP pass: AddXp doubles (noBoost = admin XP stays exact)
		local xpPlayer = newPlayer()
		passOwned[xpPlayer] = { DoubleXp = true }
		Economy.AddXp(xpPlayer, 5)
		local xpAfter = fakeDS.GetValue(xpPlayer, "xp")
		Economy.AddXp(xpPlayer, 5, true)
		check("XP: with the 2x XP pass 5 XP becomes 10; admin XP (noBoost) stays 5", xpAfter == 10 and fakeDS.GetValue(xpPlayer, "xp") == 15, xpAfter)

		-- ===== CollectionBookService =====
		local c = newPlayer()
		check("Collection: first find returns true", Collection.RecordFound(c, "TinRobot", false) == true)
		check("Collection: entry saved", fakeDS.GetValue(c, "collection.TinRobot.found") == true and fakeDS.GetValue(c, "collection.TinRobot.bestStars") == 0)
		check("Collection: second find returns false", Collection.RecordFound(c, "TinRobot", false) == false)
		check("Collection: finding a Golden later marks golden", Collection.RecordFound(c, "TinRobot", true) == false and fakeDS.GetValue(c, "collection.TinRobot.golden") == true)
		check("Collection: unknown item returns nil", Collection.RecordFound(c, "Nope", false) == nil)
		check("Collection: RecordRestored keeps the best stars", Collection.RecordRestored(c, "TinRobot", 2) and Collection.RecordRestored(c, "TinRobot", 1) and fakeDS.GetValue(c, "collection.TinRobot.bestStars") == 2)
		check("Collection: RecordRestored raises stars", Collection.RecordRestored(c, "TinRobot", 3) and fakeDS.GetValue(c, "collection.TinRobot.bestStars") == 3)
		check("Collection: RecordRestored creates an entry for a new item", Collection.RecordRestored(c, "Teacup", 1) and fakeDS.GetValue(c, "collection.Teacup.bestStars") == 1)
		check("Collection: RecordRestored rejects bad stars", Collection.RecordRestored(c, "Teacup", 4) == false and Collection.RecordRestored(c, "Teacup", 0) == false)

		-- rating points (docs/02 §6): Back Room 3 + Showroom 8 = 11; plants L2 = 2; exhibits: Epic 4, Golden Legendary 8 x 2 = 16
		local g = newPlayer()
		check("Rating: no upgrades = 0 points, 1 star", Collection.GetRatingPoints(g) == 0 and Collection.GetRatingStars(g) == 1)
		fakeDS.Set(g, "upgrades.BackRoom", 1)
		fakeDS.Set(g, "upgrades.Showroom", 1)
		check("Rating: Back Room + Showroom = 11 points", Collection.GetRatingPoints(g) == 11, Collection.GetRatingPoints(g))
		fakeDS.Set(g, "upgrades.PottedPlants", 2)
		check("Rating: Potted Plants L2 adds 2 (total owned, not 1+2)", Collection.GetRatingPoints(g) == 13, Collection.GetRatingPoints(g))
		Inventory.Add(g, "TinRobot", { state = "Exhibited" })
		check("Rating: exhibited Epic adds 4", Collection.GetRatingPoints(g) == 17, Collection.GetRatingPoints(g))
		Inventory.Add(g, "Gramophone", { state = "Exhibited", golden = true })
		check("Rating: exhibited Golden Legendary adds 16", Collection.GetRatingPoints(g) == 33, Collection.GetRatingPoints(g))
		Inventory.Add(g, "ToyCar", { state = "Displayed" })
		check("Rating: displayed (for sale) items add nothing", Collection.GetRatingPoints(g) == 33)
		check("Rating: 33 points = 3 stars", Collection.GetRatingStars(g) == 3)

		-- ===== UpgradeService =====
		local u = newPlayer()
		fakeDS.Set(u, "cash", 100000)
		check("Upgrade: unknown id refused", select(2, Upgrade.BuyUpgrade(u, "Nope")) == "unknown" and select(2, Upgrade.BuyUpgrade(u, 5)) == "unknown")
		fakeDS.pushes = {} -- earlier sections also push ratings
		local bought, _, lvl = Upgrade.BuyUpgrade(u, "CleaningBrush")
		check("Upgrade: Brush L1 costs $150", bought and lvl == 1 and cash(u) == 100000 - 150 and fakeDS.GetValue(u, "upgrades.CleaningBrush") == 1)
		check("Upgrade: purchase refreshes plot slots", refreshCalls == 1)
		check("Upgrade: rating is pushed to the client once (1 star)", #fakeDS.pushes == 1 and fakeDS.pushes[1].path == "rating" and fakeDS.pushes[1].value == 1)
		fakeDS.pushes = {}
		check("Upgrade: Brush L2 needs player level 5", select(2, Upgrade.BuyUpgrade(u, "CleaningBrush")) == "level" and cash(u) == 100000 - 150)
		fakeDS.Set(u, "level", 5)
		check("Upgrade: Brush L2 at level 5 costs $1500", Upgrade.BuyUpgrade(u, "CleaningBrush") and cash(u) == 100000 - 150 - 1500)
		fakeDS.Set(u, "level", 10)
		Upgrade.BuyUpgrade(u, "CleaningBrush")
		-- Brush got levels 4-5 on 2026-11-29 (Sean, Ace OK): L4 needs player level 22
		check("Upgrade: Brush L4 needs player level 22", select(2, Upgrade.BuyUpgrade(u, "CleaningBrush")) == "level")
		check("Upgrade: Fish Tank refused without the Back Room (even at level 10)", select(2, Upgrade.BuyUpgrade(u, "FishTank")) == "requires" and fakeDS.GetValue(u, "upgrades.FishTank") == nil)
		check("Upgrade: Fountain refused without the Showroom", select(2, Upgrade.BuyUpgrade(u, "Fountain")) == "requires")
		-- Display Shelves 4-5 are the upstairs shelves (2026-11-28): level 4 needs the Showroom (levelRequires), not just player level 11
		check("Upgrade: Display Shelves L4 refused without the Showroom, allowed with it ($12000)", (function()
			local p = newPlayer()
			fakeDS.Set(p, "cash", 100000)
			fakeDS.Set(p, "level", 14)
			fakeDS.Set(p, "upgrades.DisplayShelves", 3)
			local refused = select(2, Upgrade.BuyUpgrade(p, "DisplayShelves")) == "requires" and cash(p) == 100000
			fakeDS.Set(p, "upgrades.Showroom", 1)
			local bought, _, level = Upgrade.BuyUpgrade(p, "DisplayShelves")
			return refused and bought and level == 4 and cash(p) == 100000 - 12000
		end)())
		-- 2026-11-28 upgrades: Repair Toolkit removed (refunded on join), Tester Kit / Delivery Van / Waiting Bench / Display Lights added
		check("Removed Repair Toolkit L2 is refunded once ($250 + $2000) and cleared", (function()
			local p = newPlayer()
			fakeDS.Set(p, "cash", 0)
			fakeDS.Set(p, "upgrades.RepairToolkit", 2)
			local first = Upgrade.RefundRemovedUpgrades(p)
			local second = Upgrade.RefundRemovedUpgrades(p)
			return first == 2250 and second == 0 and cash(p) == 2250 and fakeDS.GetValue(p, "upgrades.RepairToolkit") == nil
		end)())
		local F = require(ReplicatedStorage.Shared.Formulas)
		check("Delivery Van: boxes 3 -> 4 -> 5, free box 180 -> 150 -> 120 s", F.maxWaitingBoxes(0) == 3 and F.maxWaitingBoxes(1) == 4 and F.maxWaitingBoxes(2) == 5
			and F.freeDeliverySeconds(0) == 180 and F.freeDeliverySeconds(2) == 120)
		check("Waiting Bench x1.5 / Display Lights x1.15 / Tester Kit +0.12 at max", F.patienceMult(2) == 1.5 and math.abs(F.displayLightsMult(3) - 1.15) < 1e-9
			and math.abs(F.testGreenBonus(3) - 0.12) < 1e-9 and F.patienceMult(0) == 1 and F.displayLightsMult(0) == 1)
		check("Shop Sign L3: +1 customer inside (3 -> 4, Showroom 5 -> 6)", F.maxCustomers(false, 2) == 3 and F.maxCustomers(false, 3) == 4 and F.maxCustomers(true, 3) == 6)
		check("Display Lights L3: a $12 Rubber Duck (2 stars) sells for $14", (function()
			local p = newPlayer()
			local before = Inventory.SalePrice(p, { itemId = "RubberDuck", stars = 2, golden = false }, false)
			fakeDS.Set(p, "upgrades.DisplayLights", 3)
			return before == 12 and Inventory.SalePrice(p, { itemId = "RubberDuck", stars = 2, golden = false }, false) == 14
		end)())
		check("Storage Racks L5 = 80 slots", F.inventoryCapacity(5) == 80 and F.inventoryCapacity(3) == 40)
		check("Upgrade: Back Room (first expansion) needs level 4 (ok at 10), $6500", (function()
			local before2 = cash(u)
			return Upgrade.BuyUpgrade(u, "BackRoom") and cash(u) == before2 - 6500
		end)())
		check("Upgrade: Showroom (second floor) needs level 10 and costs $20000", (function()
			local low = newPlayer()
			fakeDS.Set(low, "cash", 50000)
			fakeDS.Set(low, "level", 9)
			local refused = select(2, Upgrade.BuyUpgrade(low, "Showroom")) == "level"
			fakeDS.Set(low, "level", 10)
			return refused and Upgrade.BuyUpgrade(low, "Showroom") and cash(low) == 50000 - 20000
		end)())
		check("Upgrade: Fish Tank allowed once the Back Room is owned ($3000)", (function()
			local before2 = cash(u)
			return Upgrade.BuyUpgrade(u, "FishTank") and cash(u) == before2 - 3000
		end)())
		local poor = newPlayer() -- $100, level 1
		check("Upgrade: not enough cash refused, cash unchanged", select(2, Upgrade.BuyUpgrade(poor, "CozyPlant")) == "cash" and cash(poor) == 100 and fakeDS.GetValue(poor, "upgrades.CozyPlant") == nil)
		fakeDS.Set(poor, "cash", 300)
		check("Upgrade: affordable decor works ($300 Common plant, always in stock)", Upgrade.BuyUpgrade(poor, "CozyPlant") and cash(poor) == 0 and fakeDS.GetValue(poor, "upgrades.CozyPlant") == 1)
		check("Upgrade: no data refused", select(2, Upgrade.BuyUpgrade({ UserId = 1, Name = "ghost" }, "CozyPlant")) == "noData")
		-- the Upper Back Room is on sale again (Sean 2026-11-29: it holds Display Shelves 8-9): never refused as "closed"
		fakeDS.Set(u, "level", 50)
		fakeDS.Set(u, "cash", 1000000)
		check("Upgrade: Upper Back Room is on sale (not refused as closed)", select(2, Upgrade.BuyUpgrade(u, "UpperBackRoom")) ~= "closed")
		-- decor stock (Shared/DecorStock): Common always in stock; nicer = rarer
		do
			local DS = require(game:GetService("ReplicatedStorage").Shared.DecorStock)
			local counts = { CozyPlant = 0, CozyLamp = 0, CozyChair = 0, CozyLoveseat = 0 }
			local N = 600
			for index = 1, N do
				for id in counts do
					if DS.inStock(index, id) then
						counts[id] += 1
					end
				end
			end
			check("Decor stock: a Common piece is always in stock", counts.CozyPlant == N, counts.CozyPlant)
			check("Decor stock: the nicer the piece, the lower its chance (Common > Uncommon > Rare > Epic)", counts.CozyPlant > counts.CozyLamp and counts.CozyLamp > counts.CozyChair and counts.CozyChair > counts.CozyLoveseat, `{counts.CozyLamp}/{counts.CozyChair}/{counts.CozyLoveseat}`)
			check("Decor stock: an Epic piece is in stock about 18% of restocks (10-27%)", counts.CozyLoveseat > N * 0.10 and counts.CozyLoveseat < N * 0.27, counts.CozyLoveseat)
			check("Decor stock: the roll is the same every time (pure function of the restock number)", DS.inStock(777, "CozyChair") == DS.inStock(777, "CozyChair"))
		end
		-- the decor switch (2026-11-24): a closed tab is refused by the server even if a client asks for it
		EconomyConfig.ClosedUpgradeTabs = { Decor = true }
		check("Upgrade: Decor tab closed -> Rug refused, cash unchanged", (function()
			local before2 = cash(u)
			return select(2, Upgrade.BuyUpgrade(u, "Rug")) == "closed" and cash(u) == before2 and fakeDS.GetValue(u, "upgrades.Rug") == nil
		end)())
		check("Upgrade: Decor tab closed -> other tabs still sell (Shop Sign)", Upgrade.BuyUpgrade(u, "ShopSign") == true)
		EconomyConfig.ClosedUpgradeTabs = {}
		-- the decor shop switch (2026-11-28): closed -> decor refused, cash unchanged
		DecorRoomsConfig.SHOP_OPEN = false
		check("Upgrade: decor shop closed -> CozyLamp refused, cash unchanged", (function()
			local before3 = cash(u)
			return select(2, Upgrade.BuyUpgrade(u, "CozyLamp")) == "closed" and cash(u) == before3 and fakeDS.GetValue(u, "upgrades.CozyLamp") == nil
		end)())
		DecorRoomsConfig.SHOP_OPEN = true

		-- ===== ShipmentService: rolls =====
		local seeded = Random.new(12345)
		local counts = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0 }
		local goldenCount, total, valueSum = 0, 200000, 0
		for _ = 1, total do
			local itemId, golden = Shipment.RollItem("Starter", seeded)
			local def = Items[itemId]
			counts[def.rarity] += 1
			valueSum += def.baseValue
			if golden then
				goldenCount += 1
			end
			if def.tier ~= 1 then
				check("Shipment: Starter only drops tier 1", false, itemId)
				break
			end
		end
		local function near(actual: number, expected: number, tolerance: number): boolean
			return math.abs(actual - expected) <= tolerance
		end
		check("Shipment: Starter Common ~60%", near(counts.Common / total * 100, 60, 1), counts.Common / total * 100)
		check("Shipment: Starter Uncommon ~25%", near(counts.Uncommon / total * 100, 25, 1))
		check("Shipment: Starter Rare ~10%", near(counts.Rare / total * 100, 10, 1))
		check("Shipment: Starter Epic ~4%", near(counts.Epic / total * 100, 4, 0.5))
		check("Shipment: Starter Legendary ~1%", near(counts.Legendary / total * 100, 1, 0.4))
		check("Shipment: Golden ~2%", near(goldenCount / total * 100, 2, 0.4), goldenCount / total * 100)
		check("Shipment: Starter average item value ~ $37.50 (docs/02 §3)", near(valueSum / total, 37.5, 1.5), valueSum / total)
		seeded = Random.new(999)
		local fleaSum, fleaTier2 = 0, true
		for _ = 1, total do
			local itemId = Shipment.RollItem("FleaMarket", seeded)
			fleaSum += Items[itemId].baseValue
			fleaTier2 = fleaTier2 and Items[itemId].tier == 2
		end
		check("Shipment: Flea Market only drops tier 2", fleaTier2)
		check("Shipment: Flea Market average ~ $256 ($227 from the 53/28/12/5/2 odds + Relic + Mythic/Secret chances, docs/02 §3b)", near(fleaSum / total, 256, 14), fleaSum / total)
		local freeCommonOnlyUpTo = true
		seeded = Random.new(7)
		for _ = 1, 20000 do
			local itemId = Shipment.RollItem("FreeDelivery", seeded)
			local rarity = Items[itemId].rarity
			if rarity == "Epic" or rarity == "Legendary" then
				freeCommonOnlyUpTo = false
			end
		end
		check("Shipment: Free Delivery never drops Epic or Legendary", freeCommonOnlyUpTo)
		check("Shipment: unknown crate rolls nothing", Shipment.RollItem("Nope") == nil)
		local a1, a2 = Shipment.RollItem("Starter", Random.new(5)), Shipment.RollItem("Starter", Random.new(5))
		check("Shipment: same seed gives the same item", a1 == a2)

		-- ===== Special pulls: Lost Masterpiece (Relic) and Time Capsule =====
		seeded = Random.new(31337)
		local relicCount, relicTierOk, relicGolden = 0, true, false
		for _ = 1, total do
			local itemId, golden = Shipment.RollItem("FleaMarket", seeded)
			if Items[itemId].rarity == "Relic" then
				relicCount += 1
				relicTierOk = relicTierOk and Items[itemId].tier == 2
				relicGolden = relicGolden or golden
			end
		end
		check("Relic: Flea Market rolls a Relic ~0.2% of items", near(relicCount / total * 100, 0.2, 0.08), relicCount / total * 100)
		check("Relic: only tier 2 Relics, never Golden", relicTierOk and not relicGolden)
		local relicLeak = false
		for _, crateId in { "FreeDelivery", "Starter" } do
			seeded = Random.new(77)
			for _ = 1, 50000 do
				local itemId = Shipment.RollItem(crateId, seeded)
				if Items[itemId].rarity == "Relic" then
					relicLeak = true
				end
			end
		end
		check("Relic: Free Delivery and Starter never drop a Relic", not relicLeak)
		local alwaysLow = { NextNumber = function() return 0 end, NextInteger = function(_, a) return a end }
		-- Secret is checked first (rarest), so a forced low roll gives a Secret; then Mythic, then Relic.
		check("Special pull: a forced low roll in Flea Market gives a Secret, not Golden", (function()
			local itemId, golden = Shipment.RollItem("FleaMarket", alwaysLow)
			return Items[itemId].rarity == "Secret" and golden == false
		end)())
		Shipment.SetRandom(Random.new(2024)) -- the buying tests below must not hit a random Time Capsule
		local capPlayer = newPlayer()
		fakeDS.Set(capPlayer, "cash", 5000)
		local capBox = select(3, Shipment.BuyCrate(capPlayer, "Starter"))
		local before = #capBox
		local addedCap = Shipment.MaybeAddTimeCapsule(capPlayer, "Starter", capBox, alwaysLow)
		check("Time Capsule: a forced roll adds the bonus items to the same box", addedCap == require(Config.Economy).TimeCapsuleBonusItems and #capBox == before + addedCap, `added {addedCap}`)
		check("Time Capsule: bonus items are Unopened and share the box id", (function()
			local first, last = Inventory.Get(capPlayer, capBox[1]), Inventory.Get(capPlayer, capBox[#capBox])
			return last ~= nil and last.state == "Unopened" and last.boxId == first.boxId
		end)())
		check("Time Capsule: Free Delivery never has one", Shipment.MaybeAddTimeCapsule(capPlayer, "FreeDelivery", capBox, alwaysLow) == 0)
		check("Time Capsule: a normal roll (high) adds nothing", Shipment.MaybeAddTimeCapsule(capPlayer, "Starter", { capBox[1] }, { NextNumber = function() return 0.99 end, NextInteger = function(_, a) return a end }) == 0)

		-- ===== ShipmentService: buying =====
		local b = newPlayer()
		fakeDS.Set(b, "cash", 1000)
		local okBuy, _, boughtUids = Shipment.BuyCrate(b, "Starter")
		local starterItems = Crates.Starter.itemCount -- 5 now (was 3)
		check(`Shipment: Starter crate costs $50 and adds {starterItems} Unopened items`, okBuy and #boughtUids == starterItems and cash(b) == 950)
		check(`Shipment: the {starterItems} items share one box and are Unopened`, (function()
			local first = Inventory.Get(b, boughtUids[1])
			local boxCount = Inventory.CountWaitingBoxes(b)
			return first.state == "Unopened" and first.crateId == "Starter" and boxCount == 1
				and Inventory.Get(b, boughtUids[starterItems]).boxId == first.boxId
		end)())
		check("Shipment: Flea Market needs level 5", select(2, Shipment.BuyCrate(b, "FleaMarket")) == "level" and cash(b) == 950)
		check("Shipment: Free Delivery can't be bought", select(2, Shipment.BuyCrate(b, "FreeDelivery")) == "free")
		-- late-game crates (2026-11-29) are shown as "Coming soon" and not sold yet. Studio (where this test runs) sells them for
		-- testing (2026-12-04), so here they are refused by level instead; either way no money is taken
		local soonCount = 0
		local expected = if game:GetService("RunService"):IsStudio() then "level" else "comingSoon"
		for id, crate in Crates do
			if crate.comingSoon then
				soonCount += 1
				if select(2, Shipment.BuyCrate(b, id)) ~= expected then
					soonCount = -100
				end
			end
		end
		check("Shipment: the 5 coming-soon crates are refused, no money taken", soonCount == 5 and cash(b) == 950, soonCount)
		check("Shipment: unknown / bad crate id refused", select(2, Shipment.BuyCrate(b, "Nope")) == "unknown" and select(2, Shipment.BuyCrate(b, 5)) == "unknown")
		Shipment.BuyCrate(b, "Starter")
		Shipment.BuyCrate(b, "Starter")
		check("Shipment: 3 waiting boxes now", Inventory.CountWaitingBoxes(b) == 3 and cash(b) == 850)
		check("Shipment: 4th box refused (max 3 waiting), no money taken", select(2, Shipment.BuyCrate(b, "Starter")) == "tooManyBoxes" and cash(b) == 850)
		local broke = newPlayer()
		fakeDS.Set(broke, "cash", 49)
		check("Shipment: $49 can't buy a $50 crate, no items added", select(2, Shipment.BuyCrate(broke, "Starter")) == "cash" and select(1, Inventory.CountWaitingBoxes(broke)) == 0)
		fakeDS.Set(b, "level", 5)
		Inventory.Remove(b, boughtUids[1])
		-- (removing one item doesn't clear the box; box still waiting)
		check("Shipment: removing one item doesn't free a box slot", Inventory.CountWaitingBoxes(b) == 3)
		-- "clear the delivery spot" rule (Sean, 2026-11-29): a full pile stays locked until EVERY box is gone
		for _, uid in boughtUids do
			Inventory.Remove(b, uid)
		end
		check("Shipment: a full pile with one box cleared still refuses (locked until clear), no money taken",
			Inventory.CountWaitingBoxes(b) == 2 and select(2, Shipment.BuyCrate(b, "Starter")) == "tooManyBoxes" and cash(b) == 850)
		check("Shipment: the free delivery and reward crates wait for a clear spot too", select(2, Shipment.GrantCrate(b, "Starter")) == "tooManyBoxes")
		local leftover = {}
		for uid in fakeDS.GetValue(b, "inventory") or {} do
			table.insert(leftover, uid)
		end
		for _, uid in leftover do
			Inventory.Remove(b, uid)
		end
		check("Shipment: once the spot is clear, ordering works again", Shipment.BuyCrate(b, "Starter") == true and cash(b) == 800)
		check("Shipment: ...and keeps working until the pile is full again", Shipment.BuyCrate(b, "Starter") == true and Shipment.DeliveriesLocked(b) == false)

		-- ===== ShipmentService: first box and free delivery =====
		local f = newPlayer()
		check("Shipment: new player gets the first box (RubberDuck)", Shipment.GrantFirstBox(f))
		local firstUid = next(fakeDS.GetValue(f, "inventory"))
		check("Shipment: first box is an Unopened, non-golden Rubber Duck", (function()
			local item = Inventory.Get(f, firstUid)
			return item.itemId == "RubberDuck" and item.state == "Unopened" and item.golden == false and item.crateId == "FreeDelivery"
		end)())
		check("Shipment: first box starts the free delivery timer", fakeDS.GetValue(f, "timers.lastFreeDelivery") > 0)
		check("Shipment: first box is granted only once", Shipment.GrantFirstBox(f) == false and Inventory.CountWaitingBoxes(f) == 1)
		local t0 = fakeDS.GetValue(f, "timers.lastFreeDelivery")
		check("Shipment: free delivery refused before 180 s", select(2, Shipment.ClaimFreeDelivery(f, t0 + 179)) == "tooSoon")
		check("Shipment: free delivery refused while the first free box still waits", select(2, Shipment.ClaimFreeDelivery(f, t0 + 180)) == "alreadyWaiting")
		Inventory.Remove(f, firstUid)
		local claimed, _, claimUids = Shipment.ClaimFreeDelivery(f, t0 + 180)
		check("Shipment: free delivery after 180 s adds the crate's items (2 since 2026-11-20), Unopened", claimed and claimUids ~= nil and #claimUids == Crates.FreeDelivery.itemCount and fakeDS.GetValue(f, "timers.lastFreeDelivery") == t0 + 180)
		check("Shipment: second claim right after is refused", select(2, Shipment.ClaimFreeDelivery(f, t0 + 181)) == "tooSoon")
		check("Shipment: GrantFirstBox needs loaded data", Shipment.GrantFirstBox({ UserId = 2, Name = "ghost" }) == false)

		-- ===== ShipmentService: opening =====
		local o = newPlayer()
		local oUid = Inventory.Add(o, "TinRobot") -- Epic, tier 1: first-find bonus $120 (docs/02 §2)
		local opened, _, info = Shipment.OpenBox(o, oUid)
		check("Open: Unopened -> Dirty", opened and Inventory.Get(o, oUid).state == "Dirty")
		check("Open: first find is NEW and pays $120 (Epic, tier 1)", info.isNew == true and info.bonus == 120 and cash(o) == 220, cash(o))
		check("Open: collection now has TinRobot", fakeDS.GetValue(o, "collection.TinRobot.found") == true)
		check("Open: opening the same item again refused", select(2, Shipment.OpenBox(o, oUid)) == "notUnopened")
		local oUid2 = Inventory.Add(o, "TinRobot")
		local _, _, info2 = Shipment.OpenBox(o, oUid2)
		check("Open: second TinRobot is not NEW and pays no bonus", info2.isNew == false and info2.bonus == 0 and cash(o) == 220)
		local tier2Uid = Inventory.Add(o, "Jukebox") -- Legendary; check which tier
		local _, _, info3 = Shipment.OpenBox(o, tier2Uid)
		local jukebox = Items.Jukebox
		check("Open: Legendary first find pays the tier-correct bonus", info3.bonus == require(Config.Rarities).Legendary.firstFindBonus[jukebox.tier], info3.bonus)
		check("Open: unknown uid refused", select(2, Shipment.OpenBox(o, "zzz")) == "noItem")
		local fullPlayer = newPlayer()
		for _ = 1, 8 do
			Inventory.Add(fullPlayer, "RubberDuck", { state = "Dirty" })
		end
		local fullBox = Inventory.Add(fullPlayer, "Teacup")
		check("Open: refused when the inventory is full, box stays closed, no bonus", select(2, Shipment.OpenBox(fullPlayer, fullBox)) == "full" and Inventory.Get(fullPlayer, fullBox).state == "Unopened" and cash(fullPlayer) == 100)

		-- ===== Auto sell (2026-11-25): switched-on rarities are sold at the Dispose price when the box opens =====
		local teacupRarity = Items.Teacup.rarity
		fakeDS.Set(fullPlayer, "settings.autoSell" .. teacupRarity, true)
		local cashBefore = cash(fullPlayer)
		local sold, _, soldInfo = Shipment.OpenBox(fullPlayer, fullBox)
		local expected = require(ReplicatedStorage.Shared.Formulas).disposePrice("Teacup", false)
		check("AutoSell: a full inventory still opens a switched-on rarity, item gone, paid the Dispose price",
			sold and Inventory.Get(fullPlayer, fullBox) == nil and soldInfo.autoSold == expected and cash(fullPlayer) >= cashBefore + expected, soldInfo and soldInfo.autoSold)
		check("AutoSell: the find is still recorded in the collection", fakeDS.GetValue(fullPlayer, "collection.Teacup.found") == true)
		fakeDS.Set(fullPlayer, "settings.autoSell" .. teacupRarity, false)
		local keptBox = Inventory.Add(fullPlayer, "Teacup")
		check("AutoSell: switched off again -> the full inventory refuses as before", select(2, Shipment.OpenBox(fullPlayer, keptBox)) == "full")
		local juke = newPlayer()
		fakeDS.Set(juke, "settings.autoSellLegendary", true) -- not a real setting: must never sell a Legendary
		local jukeUid = Inventory.Add(juke, "Jukebox")
		local _, _, jukeInfo = Shipment.OpenBox(juke, jukeUid)
		check("AutoSell: Legendary is never auto-sold", jukeInfo.autoSold == 0 and Inventory.Get(juke, jukeUid).state == "Dirty")
		local goldPlayer = newPlayer()
		fakeDS.Set(goldPlayer, "settings.autoSell" .. teacupRarity, true)
		local goldUid = Inventory.Add(goldPlayer, "Teacup", { golden = true })
		local _, _, goldInfo = Shipment.OpenBox(goldPlayer, goldUid)
		check("AutoSell: Golden items are never auto-sold", goldInfo.autoSold == 0 and Inventory.Get(goldPlayer, goldUid).state == "Dirty")

		-- Crate data sanity: every crate item count matches Config
		check("Config: Starter crate gives 5 items (was 3, raised 2026-11-20)", Crates.Starter.itemCount == 5)
	end)
	EconomyConfig.ClosedUpgradeTabs = savedClosedTabs
	DecorRoomsConfig.SHOP_OPEN = savedShopOpen

	kit:Destroy()
	if not ok then
		failCount += 1
		table.insert(lines, "FAIL test runner crashed: " .. tostring(err))
	end

	for _, line in lines do
		print(line)
	end
	print(`[SystemsCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return SystemsCheck
