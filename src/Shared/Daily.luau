-- Daily.luau (ReplicatedStorage.Shared.Daily)
-- Purpose: the daily login rules in one place, so the server (DailyRewardService) and the window (DailyRewardController)
-- always agree: which day the player is on, whether they can claim now, and which crate they really get.
-- Owner: Dev 3 (Sean). Depends on: nothing (callers pass Config.DailyRewards and Config.Crates in). Pure functions, no state.
-- Saved data shape: daily = { lastDay = <reward day number of the last claim, 0 = never>, streak = <1..7, 0 = never> }.

local Daily = {}

-- The reward day a time falls in (whole days since 1970, UTC).
function Daily.dayNumber(now: number, daySeconds: number): number
	return math.floor(now / daySeconds)
end

-- Returns canClaim, dayIndex, today.
-- canClaim true: dayIndex is the reward you get if you claim now.
-- canClaim false: you already claimed today; dayIndex is the reward you claimed.
-- Claimed yesterday = the next day of the streak (Day 7 wraps to Day 1). Anything else (never claimed, or missed a day)
-- = back to Day 1 (Sean, 2026-11-28: a missed day resets the streak).
function Daily.status(daily: any, now: number, rewards: { [string]: any }): (boolean, number, number)
	local dayCount = #rewards.Days
	local today = Daily.dayNumber(now, rewards.DaySeconds)
	local lastDay = if type(daily) == "table" then tonumber(daily.lastDay) or 0 else 0
	local streak = if type(daily) == "table" then tonumber(daily.streak) or 0 else 0
	streak = math.clamp(math.floor(streak), 0, dayCount)
	if streak >= 1 and lastDay >= today then
		-- claimed today (or the clock went backwards: never pay twice for one day)
		return false, streak, today
	end
	if streak >= 1 and lastDay == today - 1 then
		return true, streak % dayCount + 1, today
	end
	return true, 1, today
end

-- The crate a player of `level` really gets for a reward crate: the crate itself if unlocked, otherwise the dearest
-- unlocked crate that is cheaper than it (never a free one). nil = nothing fits (unknown crate id).
function Daily.crateFor(crateId: string, level: number, crates: { [string]: any }): string?
	local wanted = crates[crateId]
	if wanted == nil then
		return nil
	end
	if level >= wanted.requiredLevel then
		return crateId
	end
	local best, bestPrice = nil, -1
	for id, crate in crates do
		if crate.price > 0 and crate.price < wanted.price and level >= crate.requiredLevel and crate.price > bestPrice then
			best, bestPrice = id, crate.price
		end
	end
	return best
end

return Daily
