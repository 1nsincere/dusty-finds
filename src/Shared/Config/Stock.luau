-- Stock.luau (ReplicatedStorage.Shared.Config.Stock)
-- Purpose: the restock rules of the skins stall (docs/10_Stock_Shop_And_Skins.md): how often new stock arrives and how
-- likely each rarity is to be in it. Data only; the rolling is done by Shared.Stock.
-- Owner: Dev 1 (Ace) for the numbers (tune freely); Dev 3 (Sean) wrote the first version. Depends on: nothing.

local Stock = {
	RestockSeconds = 300, -- new stock every 5 minutes, the same moment on every server
	Seed = 20261124, -- changing it reshuffles every future restock

	-- Chance (0..1) that ONE skin of this rarity is in stock, rolled separately for each kind (shelf, pedestal, cashier).
	-- About how often (5-minute restocks, per kind): Rare ~every 12 min, Epic ~23 min, Legendary ~55 min,
	-- Relic ~2.1 h, Mythic ~4.2 h, Secret ~56 h (any Secret piece ~every 18 h across the three kinds).
	-- 2026-12-04 (Ace: "not kinda fair"): Epic .18 -> .22, Legendary .07 -> .09, Relic .03 -> .04, Mythic .015 -> .02, because the
	-- top skins now cost ~3x and a stock lasts only 5 minutes; Secret added (.0015, VERY rare, no Robux option). Common stays 1.0
	-- (an affordable shelf is always there). Adding Secret shifts the roll once (it is rolled after Mythic in every kind).
	-- Also read by Shared.DecorStock for the decor counters' chances.
	RarityChance = {
		Common = 1.0,
		Uncommon = 0.7,
		Rare = 0.4,
		Epic = 0.22,
		Legendary = 0.09,
		Relic = 0.04,
		Mythic = 0.02,
		Secret = 0.0015,
	},

	-- Rarities that get a server-wide "in stock!" message when they show up.
	AnnounceRarities = { Legendary = true, Relic = true, Mythic = true, Secret = true },

	-- How close (studs) a player must be to the stall to buy (the window can be opened from the stall only).
	BuyMaxStuds = 20,

	-- The centre "Shelves & Pedestals" stall in the Warehouse (Workspace.ShelfStall) on / off (Sean, 2026-11-28: closed, "Coming soon").
	-- Off = its prompt says Coming soon and the server only sells skins at the Skins Booth (which still has every tab).
	ShelfStallOpen = false,
}

return Stock
