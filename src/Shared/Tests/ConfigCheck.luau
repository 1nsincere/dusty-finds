-- ConfigCheck.luau (ReplicatedStorage.Shared.Tests.ConfigCheck)
-- Purpose: checks the Config data is complete and consistent. Prints one PASS or FAIL line per check.
-- Owner: Dev 1 (Ace). Depends on: all Config/* modules.
-- Run in the Studio command bar (Edit mode): require(game.ReplicatedStorage.Shared.Tests.ConfigCheck).run()
-- Never edit a check just to make it pass: fix the Config if it's wrong, and note a wrong doc in docs/WHILE_AWAY.md.

local Config = script.Parent.Parent:WaitForChild("Config")
local Economy = require(Config:WaitForChild("Economy"))
local Rarities = require(Config:WaitForChild("Rarities"))
local Crates = require(Config:WaitForChild("Crates"))
local Items = require(Config:WaitForChild("Items"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Customers = require(Config:WaitForChild("Customers"))

local ConfigCheck = {}

local function sortedKeys(t: { [string]: any }): { string }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys)
	return keys
end

local function contains(list: { any }, value: any): boolean
	return table.find(list, value) ~= nil
end

function ConfigCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0

	local function check(name: string, ok: boolean, detail: string?)
		if ok then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, "FAIL " .. name .. (if detail then "  -> " .. detail else ""))
		end
	end

	-- 1. Crate odds add up to exactly 100, and only name real rarities
	for _, crateId in sortedKeys(Crates) do
		local crate = Crates[crateId]
		local sum, unknown = 0, {}
		for rarity, pct in crate.odds do
			sum += pct
			if Rarities[rarity] == nil then
				table.insert(unknown, rarity)
			end
		end
		check(`crate {crateId}: odds add up to 100`, sum == 100, `sum is {sum}`)
		check(`crate {crateId}: odds only use known rarities`, #unknown == 0, table.concat(unknown, ", "))
		check(`crate {crateId}: odds list every rarity`, (function()
			for rarity in Rarities do
				if crate.odds[rarity] == nil then
					return false
				end
			end
			return true
		end)())
	end

	-- 2 and 3. Every item has its fields, a valid recipe, and a known rarity and category
	local requiredFields = { "id", "name", "tier", "rarity", "category", "baseValue", "recipe" }
	for _, itemId in sortedKeys(Items) do
		local item = Items[itemId]
		local missing = {}
		for _, field in requiredFields do
			if item[field] == nil and not (field == "tier" and item.story == true) then -- story items have no tier on purpose
				table.insert(missing, field)
			end
		end
		check(`item {itemId}: has all required fields`, #missing == 0, "missing " .. table.concat(missing, ", "))
		check(`item {itemId}: id matches its key`, item.id == itemId)
		check(`item {itemId}: baseValue is a positive number`, type(item.baseValue) == "number" and item.baseValue > 0)
		if item.story == true then
			-- the intro lantern (docs/24): no tier on purpose, so no crate or book tier ever picks it up
			check(`story item {itemId}: no tier and not sellable`, item.tier == nil and item.sellable == false)
		else
			check(`item {itemId}: tier is 1, 2 or 3`, item.tier == 1 or item.tier == 2 or item.tier == 3)
		end

		local badStep = nil
		if type(item.recipe) ~= "table" or #item.recipe == 0 then
			badStep = "recipe is empty or missing"
		else
			for i, step in item.recipe do
				if type(step) ~= "table" or not contains(Economy.StepTypes, step.type) then
					badStep = `step {i} has type {tostring(type(step) == "table" and step.type or step)}`
					break
				end
			end
		end
		check(`item {itemId}: recipe has steps and all use the six allowed types`, badStep == nil, badStep)

		check(`item {itemId}: rarity {tostring(item.rarity)} exists`, Rarities[item.rarity] ~= nil)
		check(`item {itemId}: category {tostring(item.category)} exists`, contains(Economy.Categories, item.category))
	end

	-- 4. Every crate has at least one item of each rarity it can roll (odds above 0): from its curated pool if it has
	-- one, otherwise from its tier (Phase 2, 2026-11-30: the tier 3 pools inherit the tier 2 Commons / Uncommons / Rares)
	for _, crateId in sortedKeys(Crates) do
		local crate = Crates[crateId]
		local missing = {}
		for rarity, pct in crate.odds do
			if pct > 0 then
				local found = false
				if crate.pool ~= nil then
					for _, itemId in crate.pool do
						local def = Items[itemId]
						if def ~= nil and def.rarity == rarity then
							found = true
							break
						end
					end
				else
					for _, item in Items do
						if item.tier == crate.tier and item.rarity == rarity then
							found = true
							break
						end
					end
				end
				if not found then
					table.insert(missing, rarity)
				end
			end
		end
		table.sort(missing)
		check(
			`crate {crateId}: has an item for every rarity it can roll`,
			#missing == 0,
			"no item for " .. table.concat(missing, ", ")
		)
	end

	-- 4b. Curated pools (2026-11-30 crate partitioning): every pool id is a real item (any tier: pools are cross-tier
	-- since Phase 2), and the pool covers every rarity the crate can roll plus the special pulls it has chances for
	for _, crateId in sortedKeys(Crates) do
		local crate = Crates[crateId]
		if crate.pool ~= nil then
			local bad = {}
			for _, itemId in crate.pool do
				if Items[itemId] == nil then
					table.insert(bad, itemId)
				end
			end
			check(
				`crate {crateId}: pool ids are real items`,
				#bad == 0,
				table.concat(bad, ", ")
			)
			check(`crate {crateId}: pool is not empty`, #crate.pool > 0)
			local needRarities = {}
			for rarity, pct in crate.odds do
				if pct > 0 then
					needRarities[rarity] = true
				end
			end
			if Economy.RelicChance[crateId] ~= nil then
				needRarities.Relic = true
			end
			if Economy.MythicChance ~= nil and Economy.MythicChance[crateId] ~= nil then
				needRarities.Mythic = true
			end
			if Economy.SecretChance ~= nil and Economy.SecretChance[crateId] ~= nil then
				needRarities.Secret = true
			end
			local missingCov = {}
			for rarity in needRarities do
				local found = false
				for _, itemId in crate.pool do
					local def = Items[itemId]
					if def ~= nil and def.rarity == rarity then
						found = true
						break
					end
				end
				if not found then
					table.insert(missingCov, rarity)
				end
			end
			table.sort(missingCov)
			check(
				`crate {crateId}: pool covers every rarity it can roll and its special pulls`,
				#missingCov == 0,
				"no item for " .. table.concat(missingCov, ", ")
			)
		end
	end

	-- 5. Upgrade costs and requiredLevel lists are as long as maxLevel
	for _, upgradeId in sortedKeys(Upgrades) do
		local up = Upgrades[upgradeId]
		check(`upgrade {upgradeId}: id matches its key`, up.id == upgradeId)
		check(
			`upgrade {upgradeId}: costs has {up.maxLevel} entries`,
			type(up.costs) == "table" and #up.costs == up.maxLevel,
			`costs has {type(up.costs) == "table" and #up.costs or "none"}`
		)
		check(
			`upgrade {upgradeId}: requiredLevel has {up.maxLevel} entries`,
			type(up.requiredLevel) == "table" and #up.requiredLevel == up.maxLevel,
			`requiredLevel has {type(up.requiredLevel) == "table" and #up.requiredLevel or "none"}`
		)
		check(`upgrade {upgradeId}: required levels never go down`, (function()
			for i = 2, #up.requiredLevel do
				if up.requiredLevel[i] < up.requiredLevel[i - 1] then
					return false
				end
			end
			return true
		end)())
		-- `requires` = another upgrade that must be owned first (UpgradeService must check it, not just the level)
		if up.requires ~= nil then
			check(`upgrade {upgradeId}: requires "{up.requires}", which is an existing upgrade`, Upgrades[up.requires] ~= nil)
		end
		-- `levelRequires` = { [level] = upgrade id } that must be owned to buy that one level (Display Shelves 4-5 need the Showroom)
		if up.levelRequires ~= nil then
			check(`upgrade {upgradeId}: levelRequires names real levels and existing upgrades`, (function()
				for level, needed in up.levelRequires do
					if type(level) ~= "number" or level < 1 or level > up.maxLevel or Upgrades[needed] == nil then
						return false
					end
				end
				return true
			end)())
		end
		-- `decorSlots` = plot DecorSlots models this upgrade shows (one per level, names unique across all upgrades)
		if up.decorSlots ~= nil then
			check(`upgrade {upgradeId}: decorSlots has {up.maxLevel} entries`, type(up.decorSlots) == "table" and #up.decorSlots == up.maxLevel)
			check(`upgrade {upgradeId}: decorSlots names are not used by another upgrade`, (function()
				for otherId, other in Upgrades do
					if otherId ~= upgradeId and other.decorSlots ~= nil then
						for _, name in other.decorSlots do
							if table.find(up.decorSlots, name) then
								return false
							end
						end
					end
				end
				return true
			end)())
		end
		-- Ace's decision: all decor unlocks at level 1
		if up.tab == "Decor" then
			check(`upgrade {upgradeId}: decor unlocks at level 1`, (function()
				for _, level in up.requiredLevel do
					if level ~= 1 then
						return false
					end
				end
				return true
			end)())
		end
	end
	check(
		"Fish Tank requires the Back Room and Fountain requires the Showroom (docs/02 §6)",
		Upgrades.FishTank ~= nil
			and Upgrades.Fountain ~= nil
			and Upgrades.FishTank.requires == "BackRoom"
			and Upgrades.Fountain.requires == "Showroom"
	)

	-- 6. Item counts (Phase 2, 2026-11-30): 60 total = 30 Phase 1 (tiers 1-2) + 30 Phase 2 (tier 3, 6 exclusives per crate)
	local total, tier1, tier2, tier3 = 0, 0, 0, 0
	for _, item in Items do
		if item.story == true then
			continue -- the intro lantern (docs/24) is not part of the 60
		end
		total += 1
		if item.tier == 1 then
			tier1 += 1
		elseif item.tier == 2 then
			tier2 += 1
		elseif item.tier == 3 then
			tier3 += 1
		end
	end
	check("item count is 60 (30 Phase 1 + 30 Phase 2)", total == 60, `found {total}`)
	check("tier 1 has 15 items", tier1 == 15, `found {tier1}`)
	check("tier 2 has 15 items (9 + 2 Relics + 4 Mythic/Secret)", tier2 == 15, `found {tier2}`)
	check("tier 3 has 30 items (6 exclusives x 5 late-game crates)", tier3 == 30, `found {tier3}`)

	-- 6b. Special pulls (Relics + Time Capsule): Relic never in a crate's odds, chances are sane, relics exist for the tiers that roll them
	check("no crate lists Relic in its odds above 0", (function()
		for _, crate in Crates do
			if (crate.odds.Relic or 0) ~= 0 then
				return false
			end
		end
		return true
	end)())
	check("Relic chances are between 0 and 5% and name real crates", (function()
		for crateId, chance in Economy.RelicChance do
			if Crates[crateId] == nil or Crates[crateId].price <= 0 or chance <= 0 or chance > 0.05 then
				return false
			end
		end
		return true
	end)())
	check("every crate with a Relic chance has a Relic item in its tier", (function()
		for crateId in Economy.RelicChance do
			local found = false
			for _, item in Items do
				if item.rarity == "Relic" and item.tier == Crates[crateId].tier then
					found = true
				end
			end
			if not found then
				return false
			end
		end
		return true
	end)())
	check("Time Capsule chances name real bought crates, odds add up to 100", (function()
		local sum = 0
		for _, pct in Economy.TimeCapsuleOdds do
			sum += pct
		end
		for crateId, chance in Economy.TimeCapsuleChance do
			if Crates[crateId] == nil or Crates[crateId].price <= 0 or chance <= 0 or chance > 0.2 then
				return false
			end
		end
		return sum == 100 and Economy.TimeCapsuleBonusItems >= 1
	end)())
	check("Free Delivery never rolls a Relic or a capsule", Economy.RelicChance.FreeDelivery == nil and Economy.TimeCapsuleChance.FreeDelivery == nil)

	-- Extra: conditions (Config/Conditions, the crate condition axis) are consistent
	local Conditions = require(Config:WaitForChild("Conditions"))
	for _, cond in Conditions.LIST do
		check(`condition {cond.id}: has all required fields`, cond.id ~= nil and cond.name ~= nil and cond.icon ~= nil and cond.mult ~= nil and cond.weight ~= nil)
		check(`condition {cond.id}: mult is between 1 and 3 (never beats the critic's Masterpiece)`, type(cond.mult) == "number" and cond.mult >= 1 and cond.mult < 3)
		check(`condition {cond.id}: weight is positive`, type(cond.weight) == "number" and cond.weight > 0)
		local badStep = nil
		for i, step in cond.extraSteps do
			if type(step) ~= "table" or not contains(Economy.StepTypes, step.type) then
					badStep = `extra step {i} has type {tostring(type(step) == "table" and step.type or step)}`
					break
				end
		end
		check(`condition {cond.id}: extra steps only use the six allowed types`, badStep == nil, badStep)
	end
	local condIds = {}
	for _, cond in Conditions.LIST do
		table.insert(condIds, cond.id)
	end
	check("condition ids are unique", (function()
		for i, id in condIds do
				if table.find(condIds, id, i + 1) then
					return false
				end
			end
			return true
		end)())
	check("condition chance is between 0 and 1", type(Conditions.CHANCE) == "number" and Conditions.CHANCE > 0 and Conditions.CHANCE < 1)

	-- Extra: rarities and customers are consistent
	local seenIndexes, dupIndex = {}, false
	for _, rarity in Rarities do
		if seenIndexes[rarity.index] then
			dupIndex = true
		end
		seenIndexes[rarity.index] = true
	end
	check("rarities have 8 different index values (Mythic + Secret added 2026-11-20)", not dupIndex and #sortedKeys(Rarities) == 8)
	for _, customerId in sortedKeys(Customers) do
		local c = Customers[customerId]
		check(
			`customer {customerId}: id matches key, positive weight and speed, known preferred rarity`,
			c.id == customerId
				and c.weight > 0
				and c.walkSpeed > 0
				and (c.prefersMinRarity == nil or Rarities[c.prefersMinRarity] ~= nil)
		)
	end
	check("there are 4 customer types", #sortedKeys(Customers) == 4)

	for _, line in lines do
		print(line)
	end
	print(`[ConfigCheck] {passCount} passed, {failCount} failed`)
	return passCount, failCount, table.concat(lines, "\n") .. `\n[ConfigCheck] {passCount} passed, {failCount} failed`
end

return ConfigCheck
