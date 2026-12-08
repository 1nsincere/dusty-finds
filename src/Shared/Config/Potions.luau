-- Potions.luau (ReplicatedStorage.Shared.Config.Potions)
-- Purpose: the boost potions (Sean 2026-12-08, Ace OK): what each potion does and for how long. Potions are earned (playtime
-- rewards) and also sold for Robux (Config.Monetization potion products, docs/05 K3).
-- Owner: Dev 3 (Sean). Depends on: nothing. Used by PotionService (server), PlaytimeController + PotionController (client).

local Potions = {}

-- The two boosts a potion can switch on. Each runs on its own timer (seconds left, only counting while you're online).
Potions.Boosts = {
	Money = {
		id = "Money",
		cashBonus = 0.5, -- +50% of each customer sale's price, added like the friend boost (InventoryService.CompleteSale)
		label = "+50% sales",
		icon = "💰",
		art = "Cash",
		color = Color3.fromRGB(255, 196, 61),
	},
	Xp = {
		id = "Xp",
		xpMult = 2, -- all XP x2 (EconomyService.AddXp; admin / DevTools XP is never boosted)
		label = "2x XP",
		icon = "⚡",
		art = "Star",
		color = Color3.fromRGB(63, 167, 255),
	},
	-- Sean 2026-12-09: the Super Potion has its own timer, so it works ON TOP of a Money / XP potion (bonuses add up:
	-- Money + Super = +100% sales, XP + Super = 3x XP).
	Super = {
		id = "Super",
		cashBonus = 0.5,
		xpMult = 2,
		label = "+50% sales & 2x XP",
		icon = "🌟",
		art = "Sparkles",
		color = Color3.fromRGB(196, 120, 255),
	},
}

-- The potions you can hold. `boosts` = which boost timer drinking one starts. One of each at a time (Sean 2026-12-09): a
-- potion can't be drunk while its own boost runs; a different potion can.
Potions.Kinds = {
	Money = {
		id = "Money",
		name = "Money Potion",
		icon = "💰",
		color = Color3.fromRGB(255, 196, 61),
		boosts = { "Money" },
		seconds = 600, -- 10 min
		text = "+50% cash from every customer sale for 10 min",
	},
	Xp = {
		id = "Xp",
		name = "XP Potion",
		icon = "⚡",
		color = Color3.fromRGB(63, 167, 255),
		boosts = { "Xp" },
		seconds = 600,
		text = "2x XP for 10 min",
	},
	Super = {
		id = "Super",
		name = "Super Potion",
		icon = "🌟",
		color = Color3.fromRGB(196, 120, 255),
		boosts = { "Super" },
		seconds = 900, -- 15 min
		text = "+50% sales AND 2x XP for 15 min",
	},
}

-- Display order (windows, chips).
Potions.ORDER = { "Money", "Xp", "Super" }
Potions.BOOST_ORDER = { "Money", "Xp", "Super" }

Potions.MaxHeld = 20 -- per kind: a reward that would go past this is refused ("drink some first")
Potions.MaxBoostSeconds = 3600 -- the most a saved timer can hold when it loads (x2 with Longer Potions); drinks no longer add up
Potions.SaveEverySeconds = 30 -- the server writes the timers to the save this often (and when you leave)

return Potions
