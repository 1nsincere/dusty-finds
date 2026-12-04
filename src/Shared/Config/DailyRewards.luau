-- DailyRewards.luau (ReplicatedStorage.Shared.Config.DailyRewards)
-- Purpose: the 7-day daily login rewards. One claim per reward day; miss a day and the streak starts again at Day 1;
-- after Day 7 it goes back to Day 1. Free rewards only: no Robux, and crates roll with their normal odds.
-- Owner: Dev 3 (Sean). Depends on: Config/Crates (crate ids). Read by Shared/Daily, DailyRewardService, DailyRewardController.
-- Config is data: tune the numbers here, never in the service.

local DailyRewards = {
	-- One reward day. Days flip at 00:00 UTC for everyone (08:00 in the Philippines).
	DaySeconds = 86400,

	-- Simbang Gabi (2026-12-03): the nine dawn masses before Christmas, Dec 16-24 (UTC). Every daily claim in that window also pays a small
	-- cash gift, on top of the streak reward. Free, never Robux.
	SimbangGabi = { fromMonth = 12, fromDay = 16, toMonth = 12, toDay = 24, cash = 150 },

	-- Day n of the streak. cash / xp are added; crate = one free box of that crate. A crate above the player's level is
	-- swapped for the best crate they have unlocked (Shared/Daily.crateFor), so a reward never skips progression.
	-- big = the Day 7 payoff (gold card + a bigger toast).
	Days = {
		{ cash = 100, xp = 50 },
		{ crate = "YardSale" },
		{ cash = 250, xp = 100 },
		{ crate = "FleaMarket" },
		{ cash = 500 },
		{ crate = "AntiqueDealer" },
		{ cash = 1000, crate = "AntiqueDealer", big = true },
	},
}

return DailyRewards
