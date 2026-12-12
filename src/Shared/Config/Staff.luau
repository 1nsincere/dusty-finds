-- Staff.luau (ReplicatedStorage.Shared.Config.Staff)
-- Purpose: every number for temporary staff (docs/17): shifts, prices, unlock levels, the Restorer's accuracy table, the
-- Merchandiser's refill speed and sale bonus. Services read these; nothing is hardcoded in StaffService.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: nothing.
-- Balance note: a hire should earn a little more than it costs over its 3 shifts (docs/17 section 4). Retune after testing.

local Staff = {
	Enabled = true,

	-- 1 shift = ShiftSeconds spent ONLINE (time offline never counts, so nobody loses a paid hire by leaving).
	ShiftSeconds = 1800,
	ShiftsPerHire = 3,
	SaveEverySeconds = 30, -- how often the shift clock is written to the save (also saved on every shift change and on leaving)

	-- Night stock (Sean, 2026-12-12): on SOME nights new staff sit on the bench of one jeepney stop (the same people for everyone)
	-- and wait there until the next new stock. Price and what they do are shown before buying. StaffRules.stock works it out.
	StockMin = 2, -- how many are on the bench
	StockMax = 3,
	StockHour = 19, -- game hour the new stock arrives (shops close, Shared.Hours)
	StockChance = 0.4, -- chance that a night brings new staff...
	StockMaxQuietNights = 3, -- ...but never more quiet nights in a row than this
	Stops = { "Tulay", "Timog", "Depot" }, -- TownT2.Transit.JeepStops.Shed_<name>.BenchSeat
	BuyReach = 18, -- studs from the bench (server check)
	MaxOwned = 6, -- staff a player can have at once, the working ones included
	Rarities = { "Common", "Rare", "Epic", "Legendary" }, -- staff rarities (no Uncommon staff, docs/17 section 2)
	Price = { Common = 250, Rare = 1200, Epic = 5000, Legendary = 20000 }, -- cash only, never Robux
	UnlockLevel = { Common = 1, Rare = 5, Epic = 10, Legendary = 20 }, -- player level that can buy that rarity (others still see them on the bench)
	-- how likely each rarity is for one place on the bench (weights, not percentages)
	BoardWeight = { Common = 60, Rare = 28, Epic = 10, Legendary = 2 },
	Roles = { "Restorer", "Merchandiser" },

	Restorer = {
		JobSeconds = 150, -- one item takes this long
		NightJobSeconds = 75, -- night rush (shops closed, Shared.Hours): they work twice as fast
		PickSeconds = 5, -- walking to the "To restore" shelf before the item leaves it (part of the job time)
		CarrySeconds = 6, -- after finishing: carrying the item to the "Ready to sell" shelf, then the next job can start
		XpShare = 0.5, -- the player gets this share of the normal restore XP
		-- Accuracy[staffRarity][itemRarity] = { min, max } restore score (0-100). A missing item rarity = the staff refuses that item.
		-- Relic, Mythic and Secret items are never in any table: those reveals stay hands-on.
		Accuracy = {
			Common = { Common = { 80, 90 }, Uncommon = { 70, 80 }, Rare = { 60, 70 } },
			Rare = { Common = { 90, 95 }, Uncommon = { 85, 90 }, Rare = { 80, 90 }, Epic = { 65, 75 } },
			Epic = { Common = { 95, 98 }, Uncommon = { 90, 95 }, Rare = { 88, 93 }, Epic = { 80, 90 }, Legendary = { 65, 75 } },
			Legendary = { Common = { 95, 100 }, Uncommon = { 95, 100 }, Rare = { 92, 96 }, Epic = { 88, 94 }, Legendary = { 80, 90 } },
		},
	},

	-- delay = seconds from "a shelf spot is empty" to the refill; saleBonus = extra share of every sale price while hired
	-- (added inside InventoryService.SalePrice, so the cashier sees the same price); maxRarity = the best item they will put
	-- on a shelf (the player's best finds stay with the player). Golden and mutated items are never listed by staff.
	-- order: "any" = oldest first, "value" = highest sale price first.
	-- trip = seconds of that delay spent walking: storage room, pick the item up, shelf. The item goes on the shelf when the trip
	-- ends, whatever the NPC looks like on screen. delay can never be shorter than trip.
	NightDelayMult = 0.25, -- night rush (shops closed): the delay is multiplied by this, so the shelves are full for opening
	UpstairsExtraSeconds = 8, -- extra trip time for a spot on the second floor (the walk is longer)
	Merchandiser = {
		Common = { trip = 14, delay = 60, saleBonus = 0.02, maxRarity = "Rare", order = "any" },
		Rare = { trip = 12, delay = 30, saleBonus = 0.04, maxRarity = "Epic", order = "value" },
		Epic = { trip = 10, delay = 15, saleBonus = 0.06, maxRarity = "Epic", order = "value" },
		-- wishMatch: first looks for an item in the category a customer in the shop is wishing for (docs/17 section 3)
		Legendary = { trip = 8, delay = 8, saleBonus = 0.08, maxRarity = "Legendary", order = "value", wishMatch = true },
	},

	-- how often the server looks at each player's staff jobs (seconds)
	TickSeconds = 1,
}

return Staff
