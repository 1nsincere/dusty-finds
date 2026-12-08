-- Crates.luau (ReplicatedStorage.Shared.Config.Crates)
-- Purpose: shipment crates: price, unlock level, how many items, rarity odds (docs/02_Economy.md §3).
-- Owner: Dev 1 (Ace). Depends on: nothing (rarity names must match Rarities.luau).
-- `tier` says which item tier the crate draws from. Odds are percentages and each crate adds up to exactly 100.
-- Antique Dealer and Estate Sale (2026-11-25) draw from tier 2 for now: there are no tier 3 items yet.
-- boxModel = the model in ReplicatedStorage.Assets.Boxes (built by tools/blender/crates.py, asset 115623994024952).

-- `pool` (2026-11-30, crate partitioning): the curated item list this crate may roll. nil = every item of the crate's
-- tier and rarity (how it worked before). A pool must cover every rarity the crate's odds list above 0, plus the special
-- pulls it has chances for (Economy RelicChance / MythicChance / SecretChance). Commons and Uncommons stay shared within
-- a tier; Epics, Legendaries and Relics are the crate exclusives (ConfigCheck checks the coverage).

local Crates = {
	FreeDelivery = {
		id = "FreeDelivery",
		name = "Free Delivery",
		boxModel = "CrateFree", -- ReplicatedStorage.Assets.Boxes.CrateFree (2026-11-25; the plain "Box" stays as the fallback)
		price = 0,
		requiredLevel = 1,
		itemCount = 2, -- was 1 (2026-11-20: more items per box)
		tier = 1,
		odds = { Common = 75, Uncommon = 20, Rare = 5, Epic = 0, Legendary = 0, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "RubberDuck", "Teacup", "ToyCar", "SpinningTop", "SlimeJar", "StickerAlbum",
			"AlarmClock", "SnowGlobe", "PlushBunny", "PocketCompass", "MusicBox", "InstantCamera" },
	},
	Starter = {
		id = "Starter",
		name = "Starter Crate",
		boxModel = "CrateStarter",
		price = 50,
		requiredLevel = 1,
		itemCount = 5, -- was 3
		tier = 1,
		odds = { Common = 60, Uncommon = 25, Rare = 10, Epic = 4, Legendary = 1, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "RubberDuck", "Teacup", "ToyCar", "SpinningTop", "SlimeJar", "StickerAlbum",
			"AlarmClock", "SnowGlobe", "PlushBunny", "PocketCompass", "MusicBox", "InstantCamera",
			"TinRobot", "Gramophone" }, -- Epic TinRobot and Legendary Gramophone are Starter exclusives
	},
	-- Yard Sale (Sean, 2026-11-25): between Starter and Flea Market. Same tier 1 items as Starter, fewer Commons, so each
	-- inventory slot is worth more. Odds ladder (Sean, 2026-11-25): a pricier crate is never worse on Rare / Epic / Legendary,
	-- so Yard Sale sits between Starter and Flea Market (was 45/30/16/7/2, which beat Flea Market). ~2.4x the price.
	YardSale = {
		id = "YardSale",
		name = "Yard Sale Crate",
		boxModel = "CrateYardSale",
		price = 90,
		requiredLevel = 3,
		itemCount = 5,
		tier = 1,
		odds = { Common = 54, Uncommon = 28, Rare = 12, Epic = 4, Legendary = 2, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "RubberDuck", "Teacup", "ToyCar", "SpinningTop", "SlimeJar", "StickerAlbum",
			"AlarmClock", "SnowGlobe", "PlushBunny", "PocketCompass", "MusicBox", "InstantCamera",
			"CopperKettle", "Gramophone" }, -- Epic CopperKettle is the Yard Sale exclusive
	},
	-- Yard Sale (Sean, 2026-11-25): between Starter and Flea Market. Same tier 1 items as Starter, fewer Commons, so each
	-- inventory slot is worth more. Odds ladder (Sean, 2026-11-25): a pricier crate is never worse on Rare / Epic / Legendary,
	-- so Yard Sale sits between Starter and Flea Market (was 45/30/16/7/2, which beat Flea Market). ~2.4x the price.
	YardSale = {
		id = "YardSale",
		name = "Yard Sale Crate",
		boxModel = "CrateYardSale",
		price = 90,
		requiredLevel = 3,
		itemCount = 5,
		tier = 1,
		odds = { Common = 54, Uncommon = 28, Rare = 12, Epic = 4, Legendary = 2, Relic = 0, Mythic = 0, Secret = 0 },
	},
	FleaMarket = {
		id = "FleaMarket",
		name = "Flea Market Crate",
		boxModel = "CrateFlea",
		price = 600, -- 2026-12-02 price pass: 2-star EV ~$1,500 = ~2.5x (was 300)
		requiredLevel = 5,
		itemCount = 6, -- was 3
		tier = 2,
		odds = { Common = 53, Uncommon = 28, Rare = 12, Epic = 5, Legendary = 2, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "Boombox",
			"PixelBrick", "Jukebox", "CrystalMusicBox", "JadeDragonClock", "SunIdol", "Astrolabe", "StarlightOrrery" },
		-- Rare Boombox and Relic StarlightOrrery are the Flea Market exclusives
	},
	-- Antique Dealer + Estate Sale (Sean, 2026-11-25): tier 2 items (no tier 3 items exist yet) with better odds and more
	-- special pulls (Economy RelicChance / MythicChance / SecretChance / TimeCapsuleChance). Expected value ~$2,590 and
	-- ~$4,660 at 2 stars (~3.2x / ~3.1x). Point them at tier 3 when Dev 2 adds those items.
	AntiqueDealer = {
		id = "AntiqueDealer",
		name = "Antique Dealer Crate",
		boxModel = "CrateAntique",
		price = 1200, -- 2026-12-02 price pass: EV ~$2,750 = ~2.3x (was 800)
		requiredLevel = 10,
		itemCount = 6,
		tier = 2,
		odds = { Common = 35, Uncommon = 30, Rare = 20, Epic = 11, Legendary = 4, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch",
			"PixelBrick", "Jukebox", "CrystalMusicBox", "JadeDragonClock", "SunIdol", "Astrolabe", "GoldenCartridge" },
		-- Rare PocketWatch and Relic GoldenCartridge are the Antique Dealer exclusives
	},
	-- Insider Crate (Sean 2026-12-09): the group welcome gift's crate (x3, Config/GroupReward). groupOnly + price 0: never
	-- in the Supply shop or showroom and can't be bought (ShipmentService refuses price 0). Rare or better only, from the
	-- tier 1-2 items so any level can open it. No special pulls (not in Economy Relic / Mythic / Secret chances).
	Insider = {
		id = "Insider",
		name = "Insider Crate",
		boxModel = "CrateEstate",
		price = 0,
		requiredLevel = 1,
		itemCount = 4,
		tier = 2,
		groupOnly = true,
		odds = { Common = 0, Uncommon = 0, Rare = 60, Epic = 30, Legendary = 10, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "MusicBox", "InstantCamera", "PocketWatch", "Boombox", "CopperKettle", "TinRobot", "PixelBrick",
			"Gramophone", "Jukebox" },
	},
	EstateSale = {
		id = "EstateSale",
		name = "Estate Sale Crate",
		boxModel = "CrateEstate",
		price = 2500, -- 2026-12-02 price pass: EV ~$4,960 = ~2.0x; it was 0.45x, a guaranteed loss (was 11,000)
		requiredLevel = 13, -- Sean 2026-11-25 (was 18)
		itemCount = 6,
		tier = 2,
		odds = { Common = 20, Uncommon = 25, Rare = 27, Epic = 18, Legendary = 10, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch", "Boombox",
			"PixelBrick", "Jukebox", "CrystalMusicBox", "JadeDragonClock", "SunIdol", "Astrolabe",
			"StarlightOrrery", "GoldenCartridge" }, -- the premium crate can pull BOTH Relics
	},

	-- ===== Late-game crates (Sean, Ace OK 2026-11-29; design sheet assets/crate-designs/crate models.png) =====
	-- Unlocks for levels 18-45. comingSoon = true: shown in the Supply window as "Coming soon", NOT sold (ShipmentService refuses)
	-- until launch; the admin /box command (AdminService) rolls them straight away, so pulls can be tested now.
	-- 2026-11-30 (Phase 2): tier = 3 and wired to the 30 tier 3 items (Config/Items). The Commons / Uncommons / Rares are
	-- inherited from the Estate Sale tier 2 pool (a curated pool ignores the crate tier, ShipmentService.itemsOf); the Epics,
	-- the Legendary and the special-pull Mythic / Secret / Relic are the crate exclusives. `weights` gives per-item pull
	-- weights inside a rarity (the two Epics pull 65 / 35, matching their 4,400 / 4,600 baseValues); items without a weight
	-- count as 1. boxModel: the 3D boxes are still to be built (tools/blender/crates.py); until then the plain "Box" shows.
	RoyalAuction = {
		id = "RoyalAuction",
		name = "Royal Auction Crate",
		boxModel = "CrateRoyalAuction",
		price = 13000, -- 2026-12-02 price pass: EV ~$25,000 = ~1.9x (was 15,000)
		requiredLevel = 18,
		itemCount = 6,
		tier = 3,
		comingSoon = true,
		odds = { Common = 15, Uncommon = 22, Rare = 30, Epic = 21, Legendary = 12, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch", "Boombox",
			"CrownTopSwaggerCane", "RoyalHeraldsBugle", "CoronationChalice",
			"CrownOfTheFirstKing", "LostSignetOfTheUsurper", "ImperialFabergeCarriageEgg" },
		weights = { CrownTopSwaggerCane = 65, RoyalHeraldsBugle = 35 },
	},
	Clockwork = {
		id = "Clockwork",
		name = "Clockwork Collector Crate",
		boxModel = "CrateClockwork",
		price = 15000, -- 2026-12-02 price pass: EV ~$27,100 = ~1.8x (was 25,000)
		requiredLevel = 24,
		itemCount = 7,
		tier = 3,
		comingSoon = true,
		odds = { Common = 10, Uncommon = 20, Rare = 32, Epic = 24, Legendary = 14, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch", "Boombox",
			"BrassPocketSeismograph", "ClockworkNightingale", "GrandfatherOfTime",
			"PerpetualChronosphere", "ToymakersBrassHeart", "GrandAutomatonScribe" },
		weights = { BrassPocketSeismograph = 65, ClockworkNightingale = 35 },
	},
	PorcelainVault = {
		id = "PorcelainVault",
		name = "Porcelain & Silk Vault",
		boxModel = "CratePorcelain",
		price = 21500, -- 2026-12-02 price pass: EV ~$36,900 = ~1.7x (was 40,000)
		requiredLevel = 30,
		itemCount = 7,
		tier = 3,
		comingSoon = true,
		odds = { Common = 5, Uncommon = 18, Rare = 33, Epic = 27, Legendary = 17, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch", "Boombox",
			"CeladonIncenseCenser", "LacqueredKotoZither", "KintsugiMoonJar",
			"VaseOfAThousandKoi", "ImperialJadeCicada", "CelestialDragonClepsydra" },
		weights = { CeladonIncenseCenser = 65, LacqueredKotoZither = 35 },
	},
	GrandMuseum = {
		id = "GrandMuseum",
		name = "Grand Museum Reliquary",
		boxModel = "CrateGrandMuseum",
		price = 35500, -- 2026-12-02 price pass: EV ~$56,800 = ~1.6x (was 65,000)
		requiredLevel = 38,
		itemCount = 8,
		tier = 3,
		comingSoon = true,
		odds = { Common = 0, Uncommon = 12, Rare = 35, Epic = 32, Legendary = 21, Relic = 0, Mythic = 0, Secret = 0 },
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch", "Boombox",
			"ScarabSunDial", "AthenianOwlAmphora", "AntikytheraFragment",
			"PharaohsSingingScarabMask", "WhisperingObsidianSkull", "ArkOfTheStarKeepers" },
		weights = { ScarabSunDial = 65, AthenianOwlAmphora = 35 },
	},
	SovereignChest = {
		id = "SovereignChest",
		name = "Sovereign Legacy Chest",
		boxModel = "CrateSovereign",
		price = 45000, -- 2026-12-02 price pass: EV ~$67,200 = ~1.5x (was 100,000)
		requiredLevel = 45,
		itemCount = 8,
		tier = 3,
		comingSoon = true,
		odds = { Common = 0, Uncommon = 0, Rare = 35, Epic = 38, Legendary = 27, Relic = 0, Mythic = 0, Secret = 0 }, -- ladder rule: never below Grand Museum
		pool = { "VinylRecord", "EnamelMug", "LunchBox", "RotaryPhone", "LavaLamp", "PocketWatch", "Boombox",
			"PlatinumRubberDuck", "SirClankGildedEdition", "DiamondNeedleGramophone",
			"RestorersMiniatureShop", "HourglassOfInfiniteDust", "SovereignsCrownOrrery" },
		weights = { PlatinumRubberDuck = 65, SirClankGildedEdition = 35 },
	},
}

return Crates
