-- Conditions.luau (ReplicatedStorage.Shared.Config.Conditions)
-- Purpose: the crate CONDITION axis, rolled when a crate's items are rolled (ShipmentService), separate from Don
-- Kritiko's Mutations (Config/Mutations). A condition is saved on the item as `condition` (an id below) and never changes.
-- It multiplies the sale price (InventoryService.SalePrice) TOGETHER with any mutation, and may add extra restoration
-- steps (RestorationService serves the recipe with them). Value multipliers stay below the critic's Masterpiece (x3)
-- so the two axes never compete. Extra steps only use the six allowed step types (Economy.StepTypes) and generic ones
-- (no item-specific parts), so they work on every item.
-- Free random luck, never sold for Robux. Config is data: tune names, multipliers and odds here.
-- Owner: Dev 1 (Ace). Depends on nothing. Read by ShipmentService, InventoryService, RestorationService, InventoryController.

local Conditions = {}

-- CHANCE: chance any normally-rolled crate item has a condition (special pulls -- Relic, Mythic, Secret -- never do).
Conditions.CHANCE = 0.1

-- mult: sale price x (always < Mutations' Masterpiece x3). weight: relative chance within a condition roll.
-- extraSteps: appended recipe steps ({} = a pure bonus condition). icon shows in the item name (InventoryController).
Conditions.LIST = {
	{ id = "Pristine", name = "Pristine", suffix = "Pristine", icon = "🌿", mult = 1.25, weight = 10,
		desc = "Barely a scratch on it.", extraSteps = {} },
	{ id = "Gilded", name = "Gilded", suffix = "Gilded", icon = "🥇", mult = 1.5, weight = 15,
		desc = "Flecked with real gold leaf.", extraSteps = {} },
	{ id = "SeaBarnacled", name = "Sea-Barnacled", suffix = "Sea-Barnacled", icon = "🐚", mult = 1.3, weight = 30,
		desc = "Hauled up from a shipwreck.", extraSteps = { { type = "Scrape", layers = 2 } } },
	{ id = "TimeLocked", name = "Time-Locked", suffix = "Time-Locked", icon = "⏳", mult = 1.4, weight = 30,
		desc = "Sealed away for decades.", extraSteps = { { type = "Wipe" }, { type = "Polish" } } },
	{ id = "Cursed", name = "Cursed", suffix = "Cursed", icon = "🕯️", mult = 1.75, weight = 15,
		desc = "Something about it isn't right... but collectors pay well.",
		extraSteps = { { type = "Scrape", layers = 3 }, { type = "Polish" } } },
}

Conditions.BY_ID = {}
local totalWeight = 0
for _, def in Conditions.LIST do
	Conditions.BY_ID[def.id] = def
	totalWeight += def.weight
end

-- Rolls a condition id with `random` (the server's crate Random), or nil for no condition.
function Conditions.Roll(random: Random): string?
	if random:NextNumber() >= Conditions.CHANCE then
		return nil
	end
	local pick = random:NextNumber() * totalWeight
	local running = 0
	for _, def in Conditions.LIST do
		running += def.weight
		if pick < running then
			return def.id
		end
	end
	return Conditions.LIST[#Conditions.LIST].id
end

-- The sale price multiplier of a condition id (1 for none / unknown).
function Conditions.Mult(id: any): number
	local def = type(id) == "string" and Conditions.BY_ID[id] or nil
	return if def then def.mult else 1
end

-- "Rubber Duck · Sea-Barnacled" (or the plain name): a suffix, so it never collides with a mutation's prefix.
function Conditions.Name(id: any, itemName: string): string
	local def = type(id) == "string" and Conditions.BY_ID[id] or nil
	return if def then `{itemName} · {def.name}` else itemName
end

-- The item's recipe with the condition's extra steps: inserted before the last step when it is a Test (so the story still
-- ends with Test), otherwise appended. Deterministic, so the served recipe is always the same for the same item.
function Conditions.RecipeFor(def: any, condition: any): { any }
	local recipe = def and def.recipe
	if type(recipe) ~= "table" or #recipe == 0 then
		return recipe
	end
	local c = type(condition) == "string" and Conditions.BY_ID[condition] or nil
	if c == nil or #c.extraSteps == 0 then
		return recipe
	end
	local out = table.clone(recipe)
	local at = if out[#out].type == "Test" then #out else #out + 1
	for i, step in c.extraSteps do
			table.insert(out, at + i - 1, step)
	end
	return out
end

return Conditions
