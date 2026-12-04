-- CashierCheck.luau (ServerScriptService.Server.Tests.CashierCheck)
-- Purpose: tests the till rules: CashierService.Judge (fast bonus, normal bonus, upset after a mistake, angry penalty)
-- and the Config numbers behind them. Pure: no data, no players, never touches a profile.
-- Owner: Dev 3 (Sean). Depends on: Services.CashierService (Judge), Shared.Config.Economy.
-- Run in the Studio command bar while Playing (Server): require(game.ServerScriptService.Server.Tests.CashierCheck).run()
-- Also part of DevTools testAll.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CashierCheck = {}

function CashierCheck.run()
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

	local Economy = require(ReplicatedStorage.Shared.Config.Economy)
	local CashierService = require(script.Parent.Parent.Services.CashierService)
	local Judge = CashierService.Judge

	-- ===== Config sanity =====
	check("bills are 1, 5, 10, 20, 50", table.concat(Economy.CashierBills, ",") == "1,5,10,20,50")
	check("fast bonus (+25%) is bigger than the normal checkout bonus (+10%)", Economy.CashierFastBonusFraction > Economy.CheckoutBonusFraction)
	check("fast window is a few seconds", Economy.CashierFastSeconds >= 3 and Economy.CashierFastSeconds <= 20)
	check("angry penalty is negative and small", Economy.CashierAngryPenaltyFraction < 0 and Economy.CashierAngryPenaltyFraction >= -0.5)
	check("at least 2 mistakes before angry", Economy.CashierMaxMistakes >= 2)

	-- ===== Right change =====
	local fast = Judge(true, 0, Economy.CashierFastSeconds - 1)
	check("right + fast, first try = done, fast bonus, Delighted", fast.done and fast.fraction == Economy.CashierFastBonusFraction and fast.mood == "Delighted", fast.mood)
	local edge = Judge(true, 0, Economy.CashierFastSeconds)
	check("right at exactly the fast limit still counts as fast", edge.mood == "Delighted")
	local slow = Judge(true, 0, Economy.CashierFastSeconds + 0.5)
	check("right but slow, first try = done, +10%, Happy", slow.done and slow.fraction == Economy.CheckoutBonusFraction and slow.mood == "Happy", slow.fraction)
	local late = Judge(true, 1, 1)
	check("right after a mistake (even fast) = done, no bonus, Upset", late.done and late.fraction == 0 and late.mood == "Upset" and late.attempts == 1)

	-- ===== Wrong change =====
	local wrong1 = Judge(false, 0, 2)
	check("first wrong = not done, Upset, 1 mistake, no fraction", not wrong1.done and wrong1.mood == "Upset" and wrong1.attempts == 1 and wrong1.fraction == nil)
	local wrongLast = Judge(false, Economy.CashierMaxMistakes - 1, 5)
	check("the last allowed wrong = done, penalty, Angry", wrongLast.done and wrongLast.fraction == Economy.CashierAngryPenaltyFraction and wrongLast.mood == "Angry" and wrongLast.attempts == Economy.CashierMaxMistakes)
	local wrongSlow = Judge(false, 0, 999)
	check("being slow never makes a wrong answer right", not wrongSlow.done or wrongSlow.mood == "Angry")

	-- ===== What a sale pays with each result (price $40, the same rounding InventoryService.CompleteSale uses) =====
	local function bonusOn(price: number, fraction: number): number
		return math.floor(price * math.clamp(fraction, -0.5, 0.5) + 0.5)
	end
	check("$40 fast = +$10", bonusOn(40, fast.fraction) == 10, bonusOn(40, fast.fraction))
	check("$40 right = +$4", bonusOn(40, slow.fraction) == 4, bonusOn(40, slow.fraction))
	check("$40 upset = +$0", bonusOn(40, late.fraction) == 0)
	check("$40 angry = -$4 (pays $36)", bonusOn(40, wrongLast.fraction) == -4, bonusOn(40, wrongLast.fraction))

	-- ===== Themed register look (Config.CashierStyles, 2026-12-03): cosmetic only, but every cashier skin must resolve to a full style =====
	local CashierStyles = require(ReplicatedStorage.Shared.Config.CashierStyles)
	local SkinsConfig = require(ReplicatedStorage.Shared.Config.Skins)
	local TIERS = { plain = true, trim = true, theme = true, shine = true, rune = true, mythic = true, secret = true } -- secret: 2026-12-04
	local def = CashierStyles.resolve(nil)
	check("style: no skin gives the default register (plain)", def.tier == "plain" and typeof(def.wood) == "Color3")
	check("style: a non-cashier skin gives the default register", CashierStyles.resolve(SkinsConfig.BY_ID.ShelfWinter).tier == "plain")
	local allFull, allTiers, cashiers = true, true, 0
	local badId
	for _, skin in SkinsConfig.LIST do
		if skin.kind == "Cashier" then
			cashiers += 1
			local st = CashierStyles.resolve(skin)
			for _, key in { "wood", "edge", "slot", "tile", "tileEdge", "accent", "sparkle" } do
				if typeof(st[key]) ~= "Color3" then
					allFull = false
					badId = skin.id .. "." .. key
				end
			end
			if not TIERS[st.tier] then
				allTiers = false
				badId = skin.id
			end
		end
	end
	check(`style: all {cashiers} cashier skins resolve to a full palette`, allFull and cashiers > 10, badId)
	check("style: every tier is a known one", allTiers, badId)
	check("style: Mythic counters get the mythic tier", CashierStyles.resolve(SkinsConfig.BY_ID.CashierSakura).tier == "mythic" and CashierStyles.resolve(SkinsConfig.BY_ID.CashierCosmic).tier == "mythic")
	check("style: the Relic counter gets the rune tier", CashierStyles.resolve(SkinsConfig.BY_ID.CashierRunic).tier == "rune")
	check("style: a Legendary counter gets at least shine", CashierStyles.resolve(SkinsConfig.BY_ID.CashierGilded).tier == "shine")
	check("style: every theme pack counter has the theme tier", (function()
		for _, id in { "CashierArcade", "CashierCabin", "CashierPasko", "CashierBeach", "CashierBanig", "CashierSpooky", "CashierWinter" } do
			if not SkinsConfig.BY_ID[id] or CashierStyles.resolve(SkinsConfig.BY_ID[id]).tier ~= "theme" then
				return false
			end
		end
		return true
	end)())
	check("style: a Common counter stays plain", CashierStyles.resolve(SkinsConfig.BY_ID.CashierPine).tier == "plain")

	for _, line in lines do
		if string.sub(line, 1, 4) == "FAIL" then
			warn("[CashierCheck]", line)
		end
	end
	print(`[CashierCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return CashierCheck
