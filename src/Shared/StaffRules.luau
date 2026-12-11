-- StaffRules.luau (ReplicatedStorage.Shared.StaffRules)
-- Purpose: the pure rules for temporary staff (docs/17): today's Hiring Board, who may do what, the accuracy roll.
-- The server decides everything; the client may call board() only to DRAW the same board the server will check.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: Config.Staff, Config.Rarities. No Instances, so it can be unit-tested.

local Staff = require(script.Parent.Config.Staff)
local Rarities = require(script.Parent.Config.Rarities)

local StaffRules = {}

export type Candidate = { slot: number, role: string, rarity: string, price: number }

-- Whole UTC days since 1970 (same clock as favors / daily rewards).
function StaffRules.today(now: number?): number
	return math.floor((now or os.time()) / 86400)
end

local function unlocked(rarity: string, level: number): boolean
	return level >= (Staff.UnlockLevel[rarity] or math.huge)
end

-- Today's candidates for a player of `level`: the same `Staff.BoardSize` slots for everyone on one day, each with a role,
-- a rarity and the price. A rarity the player has not unlocked is replaced by the best one they have (so slot 1 is never empty).
-- The day alone seeds the roll, so a refresh cannot change it and there is nothing to re-roll.
function StaffRules.board(day: number, level: number): { Candidate }
	local rng = Random.new(day * 7919 + 13)
	local list: { Candidate } = {}
	for slot = 1, Staff.BoardSize do
		-- slot 1 is always a Restorer and slot 2 a Merchandiser, so both roles are always on offer; the rest are random roles
		local role = if slot == 1 then "Restorer" elseif slot == 2 then "Merchandiser" else Staff.Roles[rng:NextInteger(1, #Staff.Roles)]
		local total = 0
		for _, rarity in Staff.Rarities do
			total += Staff.BoardWeight[rarity]
		end
		local pick = rng:NextNumber() * total
		local chosen = Staff.Rarities[1]
		for _, rarity in Staff.Rarities do
			pick -= Staff.BoardWeight[rarity]
			if pick <= 0 then
				chosen = rarity
				break
			end
		end
		if not unlocked(chosen, level) then
			-- the best rarity this player has unlocked
			for i = #Staff.Rarities, 1, -1 do
				if unlocked(Staff.Rarities[i], level) then
					chosen = Staff.Rarities[i]
					break
				end
			end
		end
		table.insert(list, { slot = slot, role = role, rarity = chosen, price = Staff.Price[chosen] })
	end
	return list
end

-- The accuracy range a Restorer of `staffRarity` has on an item of `itemRarity`, or nil if they refuse it.
function StaffRules.accuracyRange(staffRarity: string, itemRarity: string): { number }?
	local row = Staff.Restorer.Accuracy[staffRarity]
	return row and row[itemRarity]
end

function StaffRules.canRestore(staffRarity: string, itemRarity: string): boolean
	return StaffRules.accuracyRange(staffRarity, itemRarity) ~= nil
end

-- One restore score (0-100, whole number) for this staff and item rarity, or nil if they refuse. `rng` comes from the server.
function StaffRules.rollScore(staffRarity: string, itemRarity: string, rng: Random): number?
	local range = StaffRules.accuracyRange(staffRarity, itemRarity)
	if range == nil then
		return nil
	end
	return rng:NextInteger(range[1], range[2])
end

-- May a Merchandiser of `staffRarity` put an item of `itemRarity` on a shelf?
function StaffRules.canList(staffRarity: string, itemRarity: string): boolean
	local def = Staff.Merchandiser[staffRarity]
	local item, max = Rarities[itemRarity], def and Rarities[def.maxRarity]
	return item ~= nil and max ~= nil and item.index <= max.index
end

-- The extra share of every sale price the Merchandiser gives (0 if none hired).
function StaffRules.saleBonus(staffRarity: string?): number
	local def = if staffRarity then Staff.Merchandiser[staffRarity] else nil
	return if def then def.saleBonus else 0
end

return StaffRules
