-- StaffRules.luau (ReplicatedStorage.Shared.StaffRules)
-- Purpose: the pure rules for temporary staff (docs/17): the night stock at the jeepney stops, who may do what, the accuracy roll.
-- The server decides everything; the client may call stock() only to DRAW the same people the server will check.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: Config.Staff, Config.Rarities, Config.DayNight. No Instances, so it can be unit-tested.

local Staff = require(script.Parent.Config.Staff)
local Rarities = require(script.Parent.Config.Rarities)
local DayNight = require(script.Parent.Config.DayNight)

local StaffRules = {}

export type Candidate = { slot: number, role: string, rarity: string, price: number }

-- May a player of `level` buy this rarity?
function StaffRules.unlocked(rarity: string, level: number): boolean
	return level >= (Staff.UnlockLevel[rarity] or math.huge)
end

-- Seconds into the game day at which `Staff.StockHour` comes.
local function stockOffset(): number
	local t = 0
	for _, seg in DayNight.SEGMENTS do
		if Staff.StockHour >= seg.from and Staff.StockHour < seg.to then
			return t + seg.seconds * (Staff.StockHour - seg.from) / (seg.to - seg.from)
		end
		t += seg.seconds
	end
	return 0
end

local function cycleSeconds(): number
	local t = 0
	for _, seg in DayNight.SEGMENTS do
		t += seg.seconds
	end
	return t
end

local function lucky(night: number): boolean
	return Random.new(night * 6353 + 101):NextNumber() < Staff.StockChance
end

-- Does this night bring new staff? Random, but after StockMaxQuietNights quiet ones it always does.
function StaffRules.isStockNight(night: number): boolean
	if lucky(night) then
		return true
	end
	for back = 1, Staff.StockMaxQuietNights do
		if lucky(night - back) then
			return false
		end
	end
	return true
end

-- The latest night (a whole number) that brought new staff, for a server time in seconds. The same on every server.
function StaffRules.stockNight(serverSeconds: number): number
	local night = math.floor((serverSeconds - stockOffset()) / cycleSeconds())
	while not StaffRules.isStockNight(night) do
		night -= 1
	end
	return night
end

-- The stock with this id: which stop, and who sits there. The id alone seeds the roll, so every player sees the same people and
-- there is nothing to re-roll. One of them is always Common, so a new player has someone to buy.
function StaffRules.stock(id: number): { stop: string, list: { Candidate } }
	local rng = Random.new(id * 7919 + 13)
	local stop = Staff.Stops[rng:NextInteger(1, #Staff.Stops)]
	local count = rng:NextInteger(Staff.StockMin, Staff.StockMax)
	local total = 0
	for _, rarity in Staff.Rarities do
		total += Staff.BoardWeight[rarity]
	end
	local list: { Candidate } = {}
	local hasCommon = false
	for slot = 1, count do
		-- 1 is always a Restorer and 2 a Merchandiser, so both roles are always on offer; the third is random
		local role = if slot == 1 then "Restorer" elseif slot == 2 then "Merchandiser" else Staff.Roles[rng:NextInteger(1, #Staff.Roles)]
		local pick = rng:NextNumber() * total
		local chosen = Staff.Rarities[1]
		for _, rarity in Staff.Rarities do
			pick -= Staff.BoardWeight[rarity]
			if pick <= 0 then
				chosen = rarity
				break
			end
		end
		hasCommon = hasCommon or chosen == "Common"
		table.insert(list, { slot = slot, role = role, rarity = chosen, price = Staff.Price[chosen] })
	end
	if not hasCommon then
		local c = list[rng:NextInteger(1, 2)]
		c.rarity, c.price = "Common", Staff.Price.Common
	end
	return { stop = stop, list = list }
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

-- How long a Merchandiser's walk takes and how long an empty spot waits in total (the walk is part of it).
-- night = shops are closed; upstairs = the spot is on the second floor. Returns trip, delay (seconds).
function StaffRules.refillTimes(staffRarity: string, night: boolean, upstairs: boolean): (number, number)
	local def = Staff.Merchandiser[staffRarity]
	local trip = def.trip + (if upstairs then Staff.UpstairsExtraSeconds else 0)
	local delay = def.delay * (if night then Staff.NightDelayMult else 1)
	return trip, math.max(trip, delay)
end

-- How long a Restorer needs for one item (seconds).
function StaffRules.jobSeconds(night: boolean): number
	return if night then Staff.Restorer.NightJobSeconds else Staff.Restorer.JobSeconds
end

-- The extra share of every sale price the Merchandiser gives (0 if none hired).
function StaffRules.saleBonus(staffRarity: string?): number
	local def = if staffRarity then Staff.Merchandiser[staffRarity] else nil
	return if def then def.saleBonus else 0
end

return StaffRules
