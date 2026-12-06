-- Achievements.luau (ReplicatedStorage.Shared.Config.Achievements)
-- Purpose: the achievement list (Sean, 2026-12-05, from Ace's ServerStorage.Docs.AchievementTitlesProposal, part 1). Every one is
-- worked out from numbers the game ALREADY saves and that never go down (stats.restored / sold / earned / cratesBought, the
-- collection book's found + golden), so nothing new is saved: Shared/Achievements works out progress, the server checks it before
-- you can wear a title. Each achievement unlocks the title `title` (Shared/Titles lists them after the special titles).
-- Config is data: add / retune achievements here. NEVER rename an `id`: a worn title is saved by it (titleChoice).
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by Shared/Achievements, Shared/Titles, AchievementsController, tests.
--
-- `kind`:
--   "stat"   = a number in data.stats (`stat` = restored | sold | earned | cratesBought) reaching `target`
--   "found"  = items found in the collection book; optional `rarity` / `category` filter; `target` nil = ALL items that match
--   "golden" = items found golden at least once (`target`)
-- `hidden` = shows as ??? (name, goal and title) until you earn it.
-- Ideas that need new saved counters (perfect restorations, big single sale, five-star shop, critic / robber ones, hidden event
-- ones) wait for part 2 (they need a data-template change, team OK).

local Achievements = {}

-- The groups, in the order the window shows them.
Achievements.Groups = {
	{ id = "Restoration", name = "Restoration", icon = "🧽" },
	{ id = "Commerce", name = "Commerce", icon = "💰" },
	{ id = "Collection", name = "Collection", icon = "📖" },
	{ id = "Categories", name = "Categories", icon = "🗂️" },
	{ id = "Crates", name = "Crates", icon = "📦" },
}

Achievements.List = {
	-- Restoration
	{ id = "Restore10", group = "Restoration", name = "First Shine", desc = "Restore 10 items", kind = "stat", stat = "restored", target = 10, title = "Dust Buster" },
	{ id = "Restore250", group = "Restoration", name = "Busy Bench", desc = "Restore 250 items", kind = "stat", stat = "restored", target = 250, title = "Elbow Grease" },
	{ id = "Restore1000", group = "Restoration", name = "Thousand Shines", desc = "Restore 1,000 items", kind = "stat", stat = "restored", target = 1000, title = "Thousand Hands" },

	-- Commerce
	{ id = "Earn10K", group = "Commerce", name = "First Profits", desc = "Earn $10,000 in total", kind = "stat", stat = "earned", target = 10000, title = "Pocket Change" },
	{ id = "Earn1M", group = "Commerce", name = "Seven Figures", desc = "Earn $1,000,000 in total", kind = "stat", stat = "earned", target = 1000000, title = "Millionaire Merchant" },
	{ id = "Earn100M", group = "Commerce", name = "Empire", desc = "Earn $100,000,000 in total", kind = "stat", stat = "earned", target = 100000000, title = "Antique Tycoon" },
	{ id = "Sell100", group = "Commerce", name = "Open for Business", desc = "Sell 100 items", kind = "stat", stat = "sold", target = 100, title = "Regular Seller" },
	{ id = "Sell1000", group = "Commerce", name = "Town Favourite", desc = "Sell 1,000 items", kind = "stat", stat = "sold", target = 1000, title = "Market Mainstay" },

	-- Collection
	{ id = "Find10", group = "Collection", name = "Curious", desc = "Find 10 different items", kind = "found", target = 10, title = "Curious Collector" },
	{ id = "Find40", group = "Collection", name = "Well Read", desc = "Find 40 different items", kind = "found", target = 40, title = "Seasoned Collector" },
	{ id = "FindAll", group = "Collection", name = "Every Page", desc = "Find every item in the collection book", kind = "found", title = "Completionist" },
	{ id = "FirstGolden", group = "Collection", name = "Touch of Gold", desc = "Find a golden item", kind = "golden", target = 1, title = "Midas Find" },
	{ id = "AllLegendary", group = "Collection", name = "Legends", desc = "Find every Legendary item", kind = "found", rarity = "Legendary", title = "Legend Hunter" },
	{ id = "AllRelic", group = "Collection", name = "Relics", desc = "Find every Relic item", kind = "found", rarity = "Relic", title = "Relic Keeper" },
	{ id = "AllMythic", group = "Collection", name = "Myths", desc = "Find every Mythic item", kind = "found", rarity = "Mythic", title = "Myth Keeper" },
	{ id = "AllSecret", group = "Collection", name = "Secrets", desc = "Find every Secret item", kind = "found", rarity = "Secret", title = "Secret Keeper", hidden = true },

	-- Categories (find every item of one category)
	{ id = "AllToys", group = "Categories", name = "Toy Box", desc = "Find every Toys item", kind = "found", category = "Toys", title = "Toy Doctor" },
	{ id = "AllKitchen", group = "Categories", name = "Full Cupboard", desc = "Find every Kitchen item", kind = "found", category = "Kitchen", title = "Kitchen Whisperer" },
	{ id = "AllDecor", group = "Categories", name = "Interior Design", desc = "Find every Decor item", kind = "found", category = "Decor", title = "Decor Savant" },
	{ id = "AllMusic", group = "Categories", name = "Full Orchestra", desc = "Find every Music item", kind = "found", category = "Music", title = "Melody Mender" },
	{ id = "AllElectronics", group = "Categories", name = "Wired Up", desc = "Find every Electronics item", kind = "found", category = "Electronics", title = "Circuit Healer" },

	-- Crates (bought with cash)
	{ id = "Crates50", group = "Crates", name = "Unboxer", desc = "Buy 50 crates", kind = "stat", stat = "cratesBought", target = 50, title = "Box Breaker" },
	{ id = "Crates500", group = "Crates", name = "Crate Expert", desc = "Buy 500 crates", kind = "stat", stat = "cratesBought", target = 500, title = "Crate Addict" },
}

return Achievements
