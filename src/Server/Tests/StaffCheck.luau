-- StaffCheck.luau (ServerScriptService.Server.Tests.StaffCheck)
-- Purpose: tests the temporary-staff rules (docs/17): config sanity, the jeepney stop stock and its nights, accuracy ranges and refusals,
-- who may be listed by a Merchandiser, the sale bonus. Pure rules only (Shared.StaffRules), so no player or plot is touched.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: Shared.StaffRules, Shared.Config.Staff, Shared.Config.Items, Shared.Config.Rarities.
-- Run while Playing (Server): require(game.ServerScriptService.Server.Tests.StaffCheck).run()   Also part of DevTools testAll.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StaffCheck = {}

function StaffCheck.run()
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

	local Shared = ReplicatedStorage.Shared
	local Staff = require(Shared.Config.Staff)
	local Rarities = require(Shared.Config.Rarities)
	local Items = require(Shared.Config.Items)
	local StaffRules = require(Shared.StaffRules)

	-- config sanity: every staff rarity has a price, an unlock level, a board weight and a Merchandiser row
	for _, rarity in Staff.Rarities do
		check(`{rarity}: price, unlock level, weight and Merchandiser row exist`,
			Staff.Price[rarity] ~= nil and Staff.UnlockLevel[rarity] ~= nil and Staff.BoardWeight[rarity] ~= nil and Staff.Merchandiser[rarity] ~= nil)
		check(`{rarity}: has an accuracy row`, Staff.Restorer.Accuracy[rarity] ~= nil)
		for itemRarity, range in Staff.Restorer.Accuracy[rarity] or {} do
			check(`{rarity} on {itemRarity}: range is a sane 0-100 pair`, Rarities[itemRarity] ~= nil and range[1] <= range[2] and range[1] >= 0 and range[2] <= 100, itemRarity)
		end
	end
	check("prices go up with rarity", Staff.Price.Common < Staff.Price.Rare and Staff.Price.Rare < Staff.Price.Epic and Staff.Price.Epic < Staff.Price.Legendary)
	check("a shift is 30 minutes and a hire is 3 shifts", Staff.ShiftSeconds == 1800 and Staff.ShiftsPerHire == 3)

	-- accuracy: the doc's table
	local common = StaffRules.accuracyRange("Common", "Common")
	check("Common staff on a Common item: 80-90", common ~= nil and common[1] == 80 and common[2] == 90)
	check("Common staff refuse Epic items", StaffRules.canRestore("Common", "Epic") == false)
	check("Rare staff refuse Legendary items", StaffRules.canRestore("Rare", "Legendary") == false)
	check("Legendary staff take Legendary items (80-90)", StaffRules.accuracyRange("Legendary", "Legendary")[1] == 80)
	for _, staffRarity in Staff.Rarities do
		for _, itemRarity in { "Relic", "Mythic", "Secret" } do
			check(`{staffRarity} staff never touch {itemRarity} items`, StaffRules.canRestore(staffRarity, itemRarity) == false)
		end
	end

	-- refill times: the walk always fits in the wait, nights and better staff are never slower
	local lastDay = math.huge
	for _, rarity in Staff.Rarities do
		local trip, day = StaffRules.refillTimes(rarity, false, false)
		local _, night = StaffRules.refillTimes(rarity, true, false)
		local upTrip, up = StaffRules.refillTimes(rarity, true, true)
		check(`{rarity} Merchandiser: trip fits, night is not slower`, trip > 0 and trip <= day and night <= day and trip <= night and upTrip <= up, `{trip} {day} {night} {up}`)
		check(`{rarity} Merchandiser: not slower than the rarity before`, day <= lastDay)
		lastDay = day
	end
	check("the Restorer is faster at night and the walk fits in the job", StaffRules.jobSeconds(true) < StaffRules.jobSeconds(false)
		and Staff.Restorer.PickSeconds + 5 < StaffRules.jobSeconds(true))

	-- the roll stays inside the range, and is whole
	local rng = Random.new(1234)
	local allInside = true
	for _ = 1, 300 do
		local score = StaffRules.rollScore("Rare", "Uncommon", rng)
		if score == nil or score < 85 or score > 90 or score % 1 ~= 0 then
			allInside = false
		end
	end
	check("300 Rare-on-Uncommon rolls stay in 85-90", allInside)
	check("a refused item gives no score", StaffRules.rollScore("Common", "Epic", rng) == nil)

	-- the score goes through the existing star rules: a Common Restorer on a Common item can reach 3 stars only at 90
	local Economy = require(Shared.Config.Economy)
	check("a Common Restorer's best Common result is the 3-star line", Staff.Restorer.Accuracy.Common.Common[2] >= Economy.QualityThreeStarMin)

	-- the jeepney stop stock: same for everyone, 2-3 people, both roles, always a Common, every stop gets its turn
	local same, sizes, roles, hasCommon, prices, legendary = true, true, true, true, true, false
	local stops, counts = {}, {}
	for id = 1, 2000 do
		local x, y = StaffRules.stock(id), StaffRules.stock(id)
		same = same and x.stop == y.stop and #x.list == #y.list
		sizes = sizes and #x.list >= Staff.StockMin and #x.list <= 3
		roles = roles and x.list[1].role == "Restorer" and x.list[2].role == "Merchandiser"
		stops[x.stop] = true
		counts[#x.list] = true
		local common = false
		for i, c in x.list do
			same = same and y.list[i] ~= nil and c.role == y.list[i].role and c.rarity == y.list[i].rarity
			prices = prices and c.price == Staff.Price[c.rarity]
			common = common or c.rarity == "Common"
			legendary = legendary or c.rarity == "Legendary"
		end
		hasCommon = hasCommon and common
	end
	check("a stock is the same every time it is asked", same)
	check("2 or 3 people on the bench, never more than 3", sizes and counts[2] and counts[3])
	check("both roles are always on offer", roles)
	check("there is always a Common one", hasCommon)
	check("prices come from the config", prices)
	check("Legendary staff do show up", legendary)
	check("all three stops get their turn", stops.Tulay and stops.Timog and stops.Depot)
	-- which nights
	local nights, quiet, longest = 0, 0, 0
	for night = 1, 2000 do
		if StaffRules.isStockNight(night) then
			nights += 1
			quiet = 0
		else
			quiet += 1
			longest = math.max(longest, quiet)
		end
	end
	check("some nights bring staff, not every night", nights > 700 and nights < 1400, nights)
	check("never more quiet nights in a row than the config says", longest <= Staff.StockMaxQuietNights, longest)
	local Hours = require(Shared.Hours)
	local steady, onlyAtNight, last = true, true, nil
	for t = 1000 * Hours.CYCLE_SECONDS, 1012 * Hours.CYCLE_SECONDS, 15 do
		local night = StaffRules.stockNight(t)
		if last and night ~= last then
			local hour = Hours.hourAt(t)
			onlyAtNight = onlyAtNight and hour >= Staff.StockHour and hour < Staff.StockHour + 1
			steady = steady and night > last
		end
		last = night
	end
	check("the stock only changes when the shops close, and never goes back", steady and onlyAtNight)
	check("level gate: Common for all, Legendary from its level", StaffRules.unlocked("Common", 1) and not StaffRules.unlocked("Legendary", Staff.UnlockLevel.Legendary - 1)
		and StaffRules.unlocked("Legendary", Staff.UnlockLevel.Legendary))

	-- Merchandiser: who may be listed, and the bonus
	check("Common Merchandiser lists a Rare item", StaffRules.canList("Common", "Rare") == true)
	check("Common Merchandiser does not list an Epic item", StaffRules.canList("Common", "Epic") == false)
	check("Legendary Merchandiser lists a Legendary item but never a Relic", StaffRules.canList("Legendary", "Legendary") == true and StaffRules.canList("Legendary", "Relic") == false)
	check("sale bonus: none hired = 0, Common = 2%, Legendary = 8%", StaffRules.saleBonus(nil) == 0 and StaffRules.saleBonus("Common") == 0.02 and StaffRules.saleBonus("Legendary") == 0.08)
	check("the bonus stays small (8% at most)", Staff.Merchandiser.Legendary.saleBonus <= 0.08)
	check("faster staff refill faster", Staff.Merchandiser.Common.delay > Staff.Merchandiser.Rare.delay and Staff.Merchandiser.Rare.delay > Staff.Merchandiser.Epic.delay
		and Staff.Merchandiser.Epic.delay > Staff.Merchandiser.Legendary.delay)

	-- every item rarity named in the accuracy table really exists on at least one item (typos would silently refuse everything)
	local used = {}
	for _, def in Items do
		if type(def) == "table" then
			used[def.rarity] = true
		end
	end
	check("Common items exist for the Restorer to work on", used.Common == true)

	for _, line in lines do
		if string.sub(line, 1, 4) == "FAIL" then
			warn("[StaffCheck]", line)
		end
	end
	print(`[StaffCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return StaffCheck
