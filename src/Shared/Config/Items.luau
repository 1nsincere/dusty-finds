-- Items.luau (ReplicatedStorage.Shared.Config.Items)
-- Purpose: all 60 item definitions: 30 Phase 1 (tiers 1-2) + 30 Phase 2 (tier 3; see the item-mix comment), plus the story item LastLantern (docs/24) (docs/02_Economy.md §4, shape from docs/03_Architecture.md §10.1).
-- Owner: Dev 1 (Ace). Depends on: nothing (rarity and category names must match Rarities.luau / Economy.Categories).
-- Recipe step parameters come from the "(...)" notes in docs/02, e.g. "Reassemble (wheel)" -> parts = { "Wheel" }.
-- Only TinRobot has layers / greenZone / flavor because docs/03 §10.1 gives those; Dev 2 tunes the rest.
-- The 15 part names are FINAL MVP decisions (docs/STATUS.md): one socket and one loose part per name (docs/01 §C2).

local Items = {
	-- ===== Tier 1: Starter (12 items) =====
	RubberDuck = {
		id = "RubberDuck", name = "Rubber Duck", tier = 1, rarity = "Common", category = "Toys", baseValue = 12,
		model = "RubberDuck",
		recipe = { { type = "Wipe" }, { type = "Polish" } },
	},
	Teacup = {
		id = "Teacup", name = "Floral Teacup", tier = 1, rarity = "Common", category = "Kitchen", baseValue = 14,
		model = "Teacup",
		recipe = { { type = "Wipe" }, { type = "Polish" } },
	},
	ToyCar = {
		id = "ToyCar", name = "Toy Race Car", tier = 1, rarity = "Common", category = "Toys", baseValue = 16,
		model = "ToyCar",
		recipe = { { type = "Wipe" }, { type = "Reassemble", parts = { "Wheel" } }, { type = "Polish" } },
	},
	AlarmClock = {
		id = "AlarmClock", name = "Alarm Clock", tier = 1, rarity = "Uncommon", category = "Electronics", baseValue = 32,
		model = "AlarmClock",
		recipe = { { type = "Scrape" }, { type = "Reassemble", parts = { "Bell" } }, { type = "Test", style = "Wind" } },
	},
	SnowGlobe = {
		id = "SnowGlobe", name = "Snow Globe", tier = 1, rarity = "Uncommon", category = "Decor", baseValue = 35,
		model = "SnowGlobe",
		recipe = { { type = "Wipe" }, { type = "Polish" }, { type = "Test", style = "Shake" } },
	},
	MusicBox = {
		id = "MusicBox", name = "Music Box", tier = 1, rarity = "Rare", category = "Music", baseValue = 80,
		model = "MusicBox",
		recipe = {
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Dancer" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	CopperKettle = {
		id = "CopperKettle", name = "The Brass Baron Kettle", tier = 1, rarity = "Epic", category = "Kitchen", baseValue = 170,
		model = "CopperKettle",
		recipe = {
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Lid" } },
			{ type = "Polish" },
			{ type = "Test", style = "Whistle" },
		},
	},
	TinRobot = { -- example from docs/03 §10.1 (its part is now "LeftArm")
		id = "TinRobot", name = "Sir Clank, the Tin Robot", tier = 1, rarity = "Epic", category = "Toys", baseValue = 180,
		model = "TinRobot",
		flavor = "Wind it up and watch it march!",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape", layers = 3 },
			{ type = "Reassemble", parts = { "LeftArm" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind", greenZone = 0.25 },
		},
	},
	Gramophone = {
		id = "Gramophone", name = "The Silver-Tongue Gramophone", tier = 1, rarity = "Legendary", category = "Music", baseValue = 450,
		model = "Gramophone",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Horn" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},

	-- ===== Tier 2: Flea Market (8 items) =====
	VinylRecord = {
		id = "VinylRecord", name = "Vinyl Record", tier = 2, rarity = "Common", category = "Music", baseValue = 70,
		model = "VinylRecord",
		recipe = { { type = "Wipe" }, { type = "Polish" } },
	},
	EnamelMug = {
		id = "EnamelMug", name = "Enamel Camp Mug", tier = 2, rarity = "Common", category = "Kitchen", baseValue = 75,
		model = "EnamelMug",
		recipe = { { type = "Scrape" }, { type = "Polish" } },
	},
	RotaryPhone = {
		id = "RotaryPhone", name = "Rotary Phone", tier = 2, rarity = "Uncommon", category = "Electronics", baseValue = 170,
		model = "RotaryPhone",
		recipe = { { type = "Wipe" }, { type = "Reassemble", parts = { "Handset" } }, { type = "Test", style = "Ring" } },
	},
	PocketWatch = {
		id = "PocketWatch", name = "Pocket Watch", tier = 2, rarity = "Rare", category = "Decor", baseValue = 400,
		model = "PocketWatch",
		recipe = {
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Gear" } },
			{ type = "Polish" },
			{ type = "Test", style = "Tick" },
		},
	},
	Jukebox = {
		id = "Jukebox", name = "The Midnight Neon Jukebox", tier = 2, rarity = "Legendary", category = "Music", baseValue = 2250,
		model = "Jukebox",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Record" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},

	-- ===== Mythic (2) and Secret (2), 2026-11-20: special pull only (Economy.MythicChance / SecretChance) =====
	CrystalMusicBox = {
		id = "CrystalMusicBox", name = "The Aurora Crystal Music Box", tier = 2, rarity = "Mythic", category = "Music", baseValue = 15000,
		model = "CrystalMusicBox",
		recipe = {
			{ type = "Wipe" },
			{ type = "Reassemble", parts = { "Crystal" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	JadeDragonClock = {
		id = "JadeDragonClock", name = "The Jade Dragon Clock", tier = 2, rarity = "Mythic", category = "Decor", baseValue = 18000,
		model = "JadeDragonClock",
		recipe = {
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Hand" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	SunIdol = {
		id = "SunIdol", name = "The Sunken Sun Idol", tier = 2, rarity = "Secret", category = "Decor", baseValue = 40000,
		model = "SunIdol",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Gem" } },
			{ type = "Polish" },
		},
	},
	Astrolabe = {
		id = "Astrolabe", name = "The Celestial Astrolabe", tier = 2, rarity = "Secret", category = "Decor", baseValue = 50000,
		model = "Astrolabe",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Ring" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},

	-- ===== Relics (2): the Lost Masterpieces. Special pull only (Economy.RelicChance), never in a crate's odds table =====
	StarlightOrrery = {
		id = "StarlightOrrery", name = "Starlight Orrery", tier = 2, rarity = "Relic", category = "Decor", baseValue = 6000,
		model = "StarlightOrrery",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Ring" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},

	-- ===== Story item (docs/24, Ace OK 2026-12-08): given once by IntroService, never rolled, never sold =====
	-- story = true: no tier on purpose, so crates, the Collection book tiers and the leaderboard book total skip it; every
	-- sell / display / event / achievement path checks `story == true` and skips it too.
	LastLantern = {
		id = "LastLantern", name = "The Last Lantern", rarity = "Rare", category = "Decor", baseValue = 100,
		model = "LastLantern", story = true, sellable = false,
		flavor = "It once lit the whole town.",
		recipe = { { type = "Wipe" }, { type = "Scrape" }, { type = "Polish" } },
	},

	-- ===== Item mix (Ace's decision, 2026-11-16): new items replace the hardest builds. Names for Epic and Legendary are proper names. =====
	-- Tier 1 additions
	SpinningTop = {
		id = "SpinningTop", name = "Spinning Top", tier = 1, rarity = "Common", category = "Toys", baseValue = 15,
		model = "SpinningTop",
		recipe = { { type = "Wipe" }, { type = "Polish" }, { type = "Test", style = "Wind" } },
	},
	SlimeJar = {
		id = "SlimeJar", name = "Slime Jar", tier = 1, rarity = "Common", category = "Toys", baseValue = 17,
		model = "SlimeJar",
		recipe = { { type = "Wipe" }, { type = "Polish" }, { type = "Test", style = "Shake" } },
	},
	StickerAlbum = {
		id = "StickerAlbum", name = "Sticker Album", tier = 1, rarity = "Common", category = "Decor", baseValue = 19,
		model = "StickerAlbum",
		recipe = { { type = "Wipe" }, { type = "Polish" } },
	},
	PlushBunny = {
		id = "PlushBunny", name = "Plush Bunny", tier = 1, rarity = "Uncommon", category = "Toys", baseValue = 36,
		model = "PlushBunny",
		recipe = { { type = "Wipe" }, { type = "Replace", parts = { "Eye" } }, { type = "Polish" } },
	},
	PocketCompass = {
		id = "PocketCompass", name = "Pocket Compass", tier = 1, rarity = "Uncommon", category = "Decor", baseValue = 34,
		model = "PocketCompass",
		recipe = { { type = "Wipe" }, { type = "Polish" }, { type = "Test", style = "Switch" } },
	},
	InstantCamera = {
		id = "InstantCamera", name = "Instant Camera", tier = 1, rarity = "Rare", category = "Electronics", baseValue = 85,
		model = "InstantCamera",
		recipe = { { type = "Wipe" }, { type = "Replace", parts = { "Lens" } }, { type = "Polish" }, { type = "Test", style = "Switch" } },
	},
	-- Tier 2 additions
	LunchBox = {
		id = "LunchBox", name = "Lunch Box", tier = 2, rarity = "Common", category = "Kitchen", baseValue = 72,
		model = "LunchBox",
		recipe = { { type = "Scrape" }, { type = "Polish" } },
	},
	LavaLamp = {
		id = "LavaLamp", name = "Lava Lamp", tier = 2, rarity = "Uncommon", category = "Decor", baseValue = 165,
		model = "LavaLamp",
		recipe = { { type = "Wipe" }, { type = "Replace", parts = { "Bulb" } }, { type = "Test", style = "Switch" } },
	},
	Boombox = {
		id = "Boombox", name = "Boombox", tier = 2, rarity = "Rare", category = "Music", baseValue = 410,
		model = "Boombox",
		recipe = { { type = "Scrape" }, { type = "Replace", parts = { "Dial" } }, { type = "Polish" }, { type = "Test", style = "Play" } },
	},
	PixelBrick = {
		id = "PixelBrick", name = "The Pixel Brick", tier = 2, rarity = "Epic", category = "Electronics", baseValue = 890,
		model = "PixelBrick",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Button" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},
	-- Relic (Lost Masterpiece) replacing the Clockwork Carousel
	GoldenCartridge = {
		id = "GoldenCartridge", name = "The Golden Cartridge", tier = 2, rarity = "Relic", category = "Electronics", baseValue = 9000,
		model = "GoldenCartridge",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Chip" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},

	-- ===== Tier 3: Phase 2 (30 items, 2026-11-30). One set of 6 exclusives per late-game crate (Config/Crates): two Epics,
	-- a Legendary, plus a Mythic, a Secret and a Relic on the special pulls (Economy MythicChance / SecretChance / RelicChance).
	-- The Commons, Uncommons and Rares stay shared: tier 3 crates inherit the Estate Sale tier 2 pool. baseValue keeps the
	-- tier ladder (tier 2 = 5x tier 1), so tier 3 = 5x the tier 2 items of the same rarity; the two Epics of a crate sit at
	-- 4,400 / 4,600 to match their 65 / 35 pull weights (Config/Crates weights).
	-- Clockwork Collector exclusives
	BrassPocketSeismograph = {
		id = "BrassPocketSeismograph", name = "Brass Pocket Seismograph", tier = 3, rarity = "Epic", category = "Electronics", baseValue = 4400,
		model = "BrassPocketSeismograph",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Needle" } },
			{ type = "Polish" },
			{ type = "Test", style = "Shake" },
		},
	},
	ClockworkNightingale = {
		id = "ClockworkNightingale", name = "The Clockwork Nightingale", tier = 3, rarity = "Epic", category = "Music", baseValue = 4600,
		model = "ClockworkNightingale",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Wing" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	GrandfatherOfTime = {
		id = "GrandfatherOfTime", name = "The Grandfather of Time", tier = 3, rarity = "Legendary", category = "Decor", baseValue = 11000,
		model = "GrandfatherOfTime",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Pendulum" } },
			{ type = "Polish" },
			{ type = "Test", style = "Tick" },
		},
	},
	PerpetualChronosphere = {
		id = "PerpetualChronosphere", name = "The Perpetual Chronosphere", tier = 3, rarity = "Mythic", category = "Decor", baseValue = 75000,
		model = "PerpetualChronosphere",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Ring" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	ToymakersBrassHeart = {
		id = "ToymakersBrassHeart", name = "The Toymaker's Brass Heart", tier = 3, rarity = "Secret", category = "Toys", baseValue = 200000,
		model = "ToymakersBrassHeart",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Key" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	GrandAutomatonScribe = {
		id = "GrandAutomatonScribe", name = "The Grand Automaton Scribe", tier = 3, rarity = "Relic", category = "Decor", baseValue = 30000,
		model = "GrandAutomatonScribe",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Quill" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	-- Royal Auction exclusives
	CrownTopSwaggerCane = {
		id = "CrownTopSwaggerCane", name = "The Crown-Top Swagger Cane", tier = 3, rarity = "Epic", category = "Decor", baseValue = 4400,
		model = "CrownTopSwaggerCane",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Ferrule" } },
			{ type = "Polish" },
		},
	},
	RoyalHeraldsBugle = {
		id = "RoyalHeraldsBugle", name = "The Royal Herald's Bugle", tier = 3, rarity = "Epic", category = "Music", baseValue = 4600,
		model = "RoyalHeraldsBugle",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Mouthpiece" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},
	CoronationChalice = {
		id = "CoronationChalice", name = "The Coronation Chalice", tier = 3, rarity = "Legendary", category = "Kitchen", baseValue = 11000,
		model = "CoronationChalice",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Gem" } },
			{ type = "Polish" },
		},
	},
	CrownOfTheFirstKing = {
		id = "CrownOfTheFirstKing", name = "Crown of the First King", tier = 3, rarity = "Mythic", category = "Decor", baseValue = 80000,
		model = "CrownOfTheFirstKing",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Arch" } },
			{ type = "Polish" },
		},
	},
	LostSignetOfTheUsurper = {
		id = "LostSignetOfTheUsurper", name = "The Lost Signet of the Usurper", tier = 3, rarity = "Secret", category = "Decor", baseValue = 250000,
		model = "LostSignetOfTheUsurper",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Stone" } },
			{ type = "Polish" },
		},
	},
	ImperialFabergeCarriageEgg = {
		id = "ImperialFabergeCarriageEgg", name = "The Imperial Faberge Carriage Egg", tier = 3, rarity = "Relic", category = "Decor", baseValue = 45000,
		model = "ImperialFabergeCarriageEgg",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Door" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	-- Porcelain & Silk Vault exclusives
	CeladonIncenseCenser = {
		id = "CeladonIncenseCenser", name = "The Celadon Incense Censer", tier = 3, rarity = "Epic", category = "Decor", baseValue = 4400,
		model = "CeladonIncenseCenser",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Lid" } },
			{ type = "Polish" },
			{ type = "Test", style = "Shake" },
		},
	},
	LacqueredKotoZither = {
		id = "LacqueredKotoZither", name = "The Lacquered Koto Zither", tier = 3, rarity = "Epic", category = "Music", baseValue = 4600,
		model = "LacqueredKotoZither",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "String" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},
	KintsugiMoonJar = {
		id = "KintsugiMoonJar", name = "The Kintsugi Moon Jar", tier = 3, rarity = "Legendary", category = "Kitchen", baseValue = 11000,
		model = "KintsugiMoonJar",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Shard" } },
			{ type = "Polish" },
		},
	},
	VaseOfAThousandKoi = {
		id = "VaseOfAThousandKoi", name = "The Vase of a Thousand Koi", tier = 3, rarity = "Mythic", category = "Decor", baseValue = 75000,
		model = "VaseOfAThousandKoi",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Koi" } },
			{ type = "Polish" },
		},
	},
	ImperialJadeCicada = {
		id = "ImperialJadeCicada", name = "The Imperial Jade Cicada", tier = 3, rarity = "Secret", category = "Decor", baseValue = 200000,
		model = "ImperialJadeCicada",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Wing" } },
			{ type = "Polish" },
		},
	},
	CelestialDragonClepsydra = {
		id = "CelestialDragonClepsydra", name = "The Celestial Dragon Clepsydra", tier = 3, rarity = "Relic", category = "Decor", baseValue = 30000,
		model = "CelestialDragonClepsydra",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Valve" } },
			{ type = "Polish" },
			{ type = "Test", style = "Tick" },
		},
	},
	-- Grand Museum Reliquary exclusives
	ScarabSunDial = {
		id = "ScarabSunDial", name = "The Scarab Sun Dial", tier = 3, rarity = "Epic", category = "Decor", baseValue = 4400,
		model = "ScarabSunDial",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Gnomon" } },
			{ type = "Polish" },
		},
	},
	AthenianOwlAmphora = {
		id = "AthenianOwlAmphora", name = "The Athenian Owl Amphora", tier = 3, rarity = "Epic", category = "Decor", baseValue = 4600,
		model = "AthenianOwlAmphora",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Handle" } },
			{ type = "Polish" },
		},
	},
	AntikytheraFragment = {
		id = "AntikytheraFragment", name = "The Antikythera Fragment", tier = 3, rarity = "Legendary", category = "Electronics", baseValue = 11000,
		model = "AntikytheraFragment",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Gear" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	PharaohsSingingScarabMask = {
		id = "PharaohsSingingScarabMask", name = "The Pharaoh's Singing Scarab Mask", tier = 3, rarity = "Mythic", category = "Decor", baseValue = 80000,
		model = "PharaohsSingingScarabMask",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Inlay" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	WhisperingObsidianSkull = {
		id = "WhisperingObsidianSkull", name = "The Whispering Obsidian Skull", tier = 3, rarity = "Secret", category = "Decor", baseValue = 250000,
		model = "WhisperingObsidianSkull",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Jaw" } },
			{ type = "Polish" },
		},
	},
	ArkOfTheStarKeepers = {
		id = "ArkOfTheStarKeepers", name = "The Ark of the Star Keepers", tier = 3, rarity = "Relic", category = "Decor", baseValue = 45000,
		model = "ArkOfTheStarKeepers",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Lid" } },
			{ type = "Polish" },
			{ type = "Test", style = "Switch" },
		},
	},
	-- Sovereign Legacy Chest exclusives
	PlatinumRubberDuck = {
		id = "PlatinumRubberDuck", name = "The Platinum Rubber Duck", tier = 3, rarity = "Epic", category = "Toys", baseValue = 4400,
		model = "PlatinumRubberDuck",
		recipe = { { type = "Wipe" }, { type = "Scrape" }, { type = "Polish" }, { type = "Test", style = "Shake" } },
	},
	SirClankGildedEdition = {
		id = "SirClankGildedEdition", name = "Sir Clank, Gilded Edition", tier = 3, rarity = "Epic", category = "Toys", baseValue = 4600,
		model = "SirClankGildedEdition",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Arm" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
	DiamondNeedleGramophone = {
		id = "DiamondNeedleGramophone", name = "The Diamond-Needle Gramophone", tier = 3, rarity = "Legendary", category = "Music", baseValue = 11000,
		model = "DiamondNeedleGramophone",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Needle" } },
			{ type = "Polish" },
			{ type = "Test", style = "Play" },
		},
	},
	RestorersMiniatureShop = {
		id = "RestorersMiniatureShop", name = "The Restorer's Miniature Shop", tier = 3, rarity = "Mythic", category = "Decor", baseValue = 75000,
		model = "RestorersMiniatureShop",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Sign" } },
			{ type = "Polish" },
			{ type = "Test", style = "Switch" },
		},
	},
	HourglassOfInfiniteDust = {
		id = "HourglassOfInfiniteDust", name = "The Hourglass of Infinite Dust", tier = 3, rarity = "Secret", category = "Decor", baseValue = 200000,
		model = "HourglassOfInfiniteDust",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Replace", parts = { "Sand" } },
			{ type = "Polish" },
			{ type = "Test", style = "Shake" },
		},
	},
	SovereignsCrownOrrery = {
		id = "SovereignsCrownOrrery", name = "The Sovereign's Crown Orrery", tier = 3, rarity = "Relic", category = "Decor", baseValue = 30000,
		model = "SovereignsCrownOrrery",
		recipe = {
			{ type = "Wipe" },
			{ type = "Scrape" },
			{ type = "Reassemble", parts = { "Ring" } },
			{ type = "Polish" },
			{ type = "Test", style = "Wind" },
		},
	},
}

return Items
