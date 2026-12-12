-- Mutations.luau (ReplicatedStorage.Shared.Config.Mutations)
-- Purpose: item mutations, given by Don Kritiko's visit (CriticService) to items on the shop's PEDESTALS, depending on the
-- stars he gives the shop (Sean, Ace OK 2026-11-29). Always GOOD: an item is never damaged or lost. One mutation per item;
-- a better one (higher `tier`) can replace a lower one, never the other way. Saved on the item as `mutation` (an id below).
-- A mutation multiplies the item's sale price (InventoryService.SalePrice) and shows on the item (name prefix, effect).
-- Free random luck, never sold for Robux. Config is data: tune names, multipliers and odds here.
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by CriticService, InventoryService, DisplayService/Controller, InventoryController.

local Mutations = {}

-- tier: higher is better (only an upgrade replaces). mult: sale price x. color: the effect / name colour.
-- effect: what the pedestal shows (DisplayController): "shine" a soft glint, "tint" a warm glow, "sparkle" sparkles, "aura" a gold aura.
Mutations.LIST = {
	{ id = "Gleam", name = "Polished Gleam", prefix = "Gleaming", icon = "✨", tier = 1, mult = 1.25, color = Color3.fromRGB(255, 244, 200), effect = "shine" },
	{ id = "Patina", name = "Antique Patina", prefix = "Patina", icon = "🟫", tier = 2, mult = 1.5, color = Color3.fromRGB(205, 140, 80), effect = "tint" },
	{ id = "Starlit", name = "Starlit", prefix = "Starlit", icon = "🌟", tier = 3, mult = 2, color = Color3.fromRGB(150, 200, 255), effect = "sparkle" },
	-- Disco: only from the Disco Fever admin event (docs/39), never from Don Kritiko (not in ROLLS). It is saved on items: never remove it.
	{ id = "Disco", name = "Disco Fever", prefix = "Disco", icon = "🕺", tier = 3.5, mult = 2.25, color = Color3.fromRGB(255, 110, 210), effect = "disco" },
	{ id = "Masterpiece", name = "Critic's Masterpiece", prefix = "Masterpiece", icon = "👑", tier = 4, mult = 3, color = Color3.fromRGB(255, 205, 90), effect = "aura" },
}

-- What each verdict (1-5 stars) gives the shop's pedestal items: up to `items` different pedestal items each get a `chance`
-- to mutate; the kind is picked by `weights` (only kinds listed can come). Masterpiece only at 5 stars.
Mutations.ROLLS = {
	[1] = { items = 1, chance = 0.25, weights = { Gleam = 1 } },
	[2] = { items = 1, chance = 0.5, weights = { Gleam = 3, Patina = 1 } },
	[3] = { items = 2, chance = 0.6, weights = { Gleam = 4, Patina = 3, Starlit = 1 } },
	[4] = { items = 3, chance = 0.7, weights = { Gleam = 3, Patina = 3, Starlit = 2 } },
	[5] = { items = 3, chance = 0.85, weights = { Gleam = 2, Patina = 3, Starlit = 3, Masterpiece = 1 } },
}

Mutations.BY_ID = {}
for _, def in Mutations.LIST do
	Mutations.BY_ID[def.id] = def
end

-- The sale price multiplier of a mutation id (1 for none / unknown).
function Mutations.Mult(id: any): number
	local def = type(id) == "string" and Mutations.BY_ID[id] or nil
	return if def then def.mult else 1
end

-- "Starlit Tin Robot" (or the plain name).
function Mutations.Name(id: any, itemName: string): string
	local def = type(id) == "string" and Mutations.BY_ID[id] or nil
	return if def then `{def.prefix} {itemName}` else itemName
end

return Mutations
