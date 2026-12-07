-- Playtime.luau (ReplicatedStorage.Shared.Config.Playtime)
-- Purpose: the playtime reward ladder (Sean 2026-12-08, Ace OK): rewards for minutes played TODAY. Minutes are counted by
-- the server while you're in the game and saved, so leaving and rejoining keeps them; a new UTC day (same time as Daily
-- Rewards, 00:00 UTC = 8 AM PH) starts the ladder again. Rewards you reached stay claimable until then.
-- Owner: Dev 3 (Sean). Depends on: Config.Crates ids, Config.Potions ids. Used by Shared.Playtime, PlaytimeService,
-- PlaytimeController.

local Playtime = {}

Playtime.DaySeconds = 86400 -- one day; must match Config.DailyRewards.DaySeconds (both reset at 00:00 UTC)

-- In order. A reward gives any of: cash = { base, perLevel } (paid base + perLevel x your level), crate = a Config.Crates id
-- (you get the best one your level has unlocked, Shared.Daily.crateFor), potion = a Config.Potions.Kinds id.
-- big = the gold card at the end.
Playtime.Rewards = {
	{ minutes = 5, cash = { base = 150, perLevel = 60 } },
	{ minutes = 10, potion = "Xp" },
	{ minutes = 20, crate = "FleaMarket" },
	{ minutes = 30, potion = "Money" },
	{ minutes = 45, cash = { base = 300, perLevel = 120 }, crate = "AntiqueDealer" },
	{ minutes = 60, potion = "Super", big = true },
}

Playtime.SaveEverySeconds = 30 -- the server writes today's seconds to the save this often (and when you leave)
Playtime.AttributeEverySeconds = 5 -- and tells the client (Player attribute DF_PlaytimeSeconds) this often

return Playtime
