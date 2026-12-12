-- FavorRules.luau (ReplicatedStorage.Shared.FavorRules)
-- Purpose: the pure rules for neighbour favors: does an item fit a request, and which one would be given. FavorService decides
-- with these; the favor board window uses the same ones only to SHOW "you have one", so the two can never disagree.
-- Owner: Dev 1 (Ace) / Dev 3 (Sean). Depends on: Config.Items, Shared.Formulas. No Instances, so it can be unit-tested.

local Items = require(script.Parent.Config.Items)
local Formulas = require(script.Parent.Formulas)

local FavorRules = {}

function FavorRules.matches(def: any, item: any): boolean
	local info = Items[item.itemId]
	if not info or item.state ~= "Restored" or (item.stars or 0) < def.minStars or info.sellable == false then
		return false -- sellable = false: the story lantern (docs/24) is a keepsake, never handed over
	end
	if def.category and info.category ~= def.category then
		return false
	end
	return def.rarities == nil or table.find(def.rarities, info.rarity) ~= nil
end

-- The CHEAPEST matching item, so a favor never takes a treasure by accident. blocked(uid) = true skips an item.
function FavorRules.cheapest(def: any, inventory: any, blocked: ((string) -> boolean)?): (string?, any, number)
	local bestUid, bestItem, bestPrice = nil, nil, math.huge
	for uid, item in inventory or {} do
		if FavorRules.matches(def, item) and not (blocked and blocked(uid)) then
			local price = Formulas.sellPrice(item.itemId, item.stars, item.golden)
			if price < bestPrice then
				bestUid, bestItem, bestPrice = uid, item, price
			end
		end
	end
	return bestUid, bestItem, bestPrice
end

-- A two-word version of the request for the small sign ("Kitchen 2★", "Rare or better").
function FavorRules.short(def: any): string
	local what = def.category or (def.rarities and `{def.rarities[1]}+`) or "Any item"
	return if def.minStars > 1 then `{what} {def.minStars}★` else what
end

return FavorRules
