-- PlaytimeRules.luau (ReplicatedStorage.Shared.PlaytimeRules)
-- Purpose: the playtime reward + potion rules in one place, so the server (PlaytimeService, PotionService) and the
-- windows (PlaytimeController, PotionController) always agree: which day it is, which rewards you reached, how much cash a
-- reward pays at your level, and how much time a potion adds. Pure functions, no state.
-- Owner: Dev 3 (Sean). Depends on: nothing (callers pass Config.Playtime / Config.Potions in).
-- Saved data shape: playtime = { day = <UTC day number>, seconds = <played that day>, claimed = { ["<index>"] = true } }.

local PlaytimeRules = {}

-- The UTC day a time falls in (whole days since 1970), the same day numbers as Shared.Daily.
function PlaytimeRules.dayNumber(now: number, daySeconds: number): number
	return math.floor(now / daySeconds)
end

-- Today's seconds and claimed set from saved data: a save from another day counts as a fresh day (0 seconds, nothing claimed).
function PlaytimeRules.today(saved: any, now: number, config: { [string]: any }): (number, number, { [string]: boolean })
	local day = PlaytimeRules.dayNumber(now, config.DaySeconds)
	if type(saved) ~= "table" or saved.day ~= day then
		return day, 0, {}
	end
	local seconds = tonumber(saved.seconds) or 0
	local claimed = if type(saved.claimed) == "table" then saved.claimed else {}
	return day, math.max(0, math.floor(seconds)), claimed
end

-- Cash a reward pays at a level (0 = no cash).
function PlaytimeRules.cashFor(reward: { [string]: any }, level: number): number
	local cash = reward.cash
	if type(cash) ~= "table" then
		return 0
	end
	return math.max(0, math.floor((cash.base or 0) + (cash.perLevel or 0) * math.max(1, math.floor(level))))
end

-- Can reward `index` be claimed with `seconds` played today and `claimed` already taken?
-- Returns ok, reason ("badIndex" | "notYet" | "alreadyClaimed").
function PlaytimeRules.canClaim(index: any, seconds: number, claimed: { [string]: boolean }, config: { [string]: any }): (boolean, string?)
	if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #config.Rewards then
		return false, "badIndex"
	end
	if claimed[tostring(index)] == true then
		return false, "alreadyClaimed"
	end
	if seconds < config.Rewards[index].minutes * 60 then
		return false, "notYet"
	end
	return true, nil
end

-- How many rewards are waiting to be claimed (reached, not taken).
function PlaytimeRules.readyCount(seconds: number, claimed: { [string]: boolean }, config: { [string]: any }): number
	local n = 0
	for i in config.Rewards do
		if PlaytimeRules.canClaim(i, seconds, claimed, config) then
			n += 1
		end
	end
	return n
end

-- A boost timer after drinking: seconds left now + the potion's seconds, capped. Returns the new seconds left.
function PlaytimeRules.stack(left: number, add: number, cap: number): number
	return math.min(cap, math.max(0, left) + math.max(0, add))
end

return PlaytimeRules
