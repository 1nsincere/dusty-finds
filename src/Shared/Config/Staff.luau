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

	-- Hiring Board: this many candidates per real day (same for everyone, like the skin stock). The price is shown before hiring.
	BoardSize = 3,
	Rarities = { "Common", "Rare", "Epic", "Legendary" }, -- staff rarities (no Uncommon staff, docs/17 section 2)
	Price = { Common = 250, Rare = 1200, Epic = 5000, Legendary = 20000 }, -- cash only, never Robux
	UnlockLevel = { Common = 1, Rare = 5, Epic = 10, Legendary = 20 }, -- player level that lets that rarity appear on the board
	-- how likely each rarity is for one board slot, before the level filter (weights, not percentages)
	BoardWeight = { Common = 60, Rare = 28, Epic = 10, Legendary = 2 },
	Roles = { "Restorer", "Merchandiser" },

	Restorer = {
		JobSeconds = 150, -- one item takes this long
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
	Merchandiser = {
		Common = { delay = 60, saleBonus = 0.02, maxRarity = "Rare", order = "any" },
		Rare = { delay = 30, saleBonus = 0.04, maxRarity = "Epic", order = "value" },
		Epic = { delay = 15, saleBonus = 0.06, maxRarity = "Epic", order = "value" },
		-- wishMatch: first looks for an item in the category a customer in the shop is wishing for (docs/17 section 3)
		Legendary = { delay = 5, saleBonus = 0.08, maxRarity = "Legendary", order = "value", wishMatch = true },
	},

	-- how often the server looks at each player's staff jobs (seconds)
	TickSeconds = 1,
}

return Staff
