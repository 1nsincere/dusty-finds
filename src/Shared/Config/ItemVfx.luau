-- ItemVfx.luau (ReplicatedStorage.Shared.Config.ItemVfx)
-- Purpose: DATA for the ambient glow on restored items shown on shelves and pedestals: what each rarity gets, and each item's own
-- accent colour (and optional special style). Common and Uncommon items stay plain on purpose; the grander the rarity, the more it shows.
-- Owner: Dev 2 (Dwayne, items) with Claude. Used by: Client/ItemVfx.luau. Add a new item here by id; a missing id just uses its
-- rarity's default colour. Looks only: no gameplay or price effect.

local ItemVfx = {}

-- Rates are particles per second at full quality. light = PointLight brightness (0 = none). aura = a big slow glow behind the item.
-- Styles: sparkle = twinkles, motes = rising soft dots, embers = warm drifting sparks, wisps = curling smoke, stars = star glints.
ItemVfx.Rarity = {
	Rare = { sparkle = 1.2 },
	Epic = { sparkle = 2.5 },
	Legendary = { sparkle = 4, motes = 3, light = 0.5 },
	Mythic = { sparkle = 5, motes = 6, aura = 0.35, light = 0.8 },
	Secret = { sparkle = 3, wisps = 5, stars = 3, aura = 0.4, light = 1.0 },
	Relic = { stars = 5, embers = 7, aura = 0.5, light = 1.3 },
}

ItemVfx.DefaultAccent = Color3.fromRGB(255, 232, 170)
ItemVfx.MaxLights = 8 -- across everything on screen; extra items just skip the light

-- accent = main colour; accent2 = colour the particles fade into (nil = a lighter accent); fx = extra effect styles layered on the
-- rarity look (see STYLES in Client/ItemVfx.luau): pulse (expanding ring), orbit (glints circling the item), zap (electric flicks),
-- drip, flame, beam (light rising from the top), fireflies (wandering lights), notes (music glints), bubbles, steam, sand.
local function item(accent: string, accent2: string?, fx: { string }?)
	return { accent = Color3.fromHex(accent), accent2 = if accent2 then Color3.fromHex(accent2) else nil, fx = fx or {} }
end

ItemVfx.Items = {
	-- Rare
	PocketWatch = item("FFE9B0"), InstantCamera = item("BFD3F2"), Boombox = item("FF8AC0"), MusicBox = item("E8C4FF"),
	-- Epic
	AthenianOwlAmphora = item("F0A060"), CeladonIncenseCenser = item("9FE0C0", nil, { "steam" }), CrownTopSwaggerCane = item("9AB8FF"),
	ScarabSunDial = item("5CE0D0"), BrassPocketSeismograph = item("FFD79A"), PixelBrick = item("7CFF9A"),
	CopperKettle = item("FFB070", nil, { "steam" }), ClockworkNightingale = item("9FE8E0"), LacqueredKotoZither = item("FF9AB0"),
	RoyalHeraldsBugle = item("FFE08A"), PlatinumRubberDuck = item("E8F0FF"), SirClankGildedEdition = item("FFD27A"),
	TinRobot = item("BFD0E0"),
	-- Legendary
	GrandfatherOfTime = item("FFCF8A", nil, { "pulse", "orbit" }), AntikytheraFragment = item("6FE0C0", "FFD27A", { "orbit", "zap" }),
	CoronationChalice = item("FF9FD0", "FFE6A8", { "drip", "beam" }), KintsugiMoonJar = item("FFE6A8", "BFD3F2", { "fireflies", "drip" }),
	DiamondNeedleGramophone = item("B8E8FF", nil, { "notes", "pulse" }), Gramophone = item("FFD08A", nil, { "notes" }),
	Jukebox = item("FF7AC8", "7AD0FF", { "notes", "zap" }),
	-- Mythic
	CrownOfTheFirstKing = item("FFD27A", "FFF2C8", { "beam", "flame" }), JadeDragonClock = item("6FE0A0", "FFE9A0", { "orbit", "pulse" }),
	PerpetualChronosphere = item("7AD0FF", "C8F0FF", { "orbit", "zap", "pulse" }), PharaohsSingingScarabMask = item("40E0D0", "FFE09A", { "beam", "fireflies" }),
	RestorersMiniatureShop = item("FFB46A", nil, { "fireflies", "steam" }), VaseOfAThousandKoi = item("FF8A5C", "9AD8FF", { "bubbles", "drip" }),
	CrystalMusicBox = item("C8A8FF", "FFFFFF", { "notes", "orbit" }),
	-- Secret
	Astrolabe = item("9AA8FF", "FFE9B0", { "orbit", "pulse" }), HourglassOfInfiniteDust = item("FFE0A0", nil, { "sand" }),
	ImperialJadeCicada = item("5CFFB0", nil, { "fireflies", "zap" }), LostSignetOfTheUsurper = item("58E0C8", "B07CFF", { "orbit", "pulse" }),
	SunIdol = item("FFC060", "FF7A3A", { "flame", "beam" }), WhisperingObsidianSkull = item("35E0D0", "8C6CFF", { "flame", "fireflies" }),
	ToymakersBrassHeart = item("FF6A7A", "FFD0A0", { "pulse", "steam" }),
	-- Relic
	ArkOfTheStarKeepers = item("7FF0E8", "FFFFFF", { "beam", "orbit" }), CelestialDragonClepsydra = item("7FD8FF", "C8FFE8", { "drip", "bubbles", "orbit" }),
	GrandAutomatonScribe = item("FFC878", "FFF0C8", { "drip", "pulse" }), ImperialFabergeCarriageEgg = item("FF9AB8", "FFE0A0", { "orbit", "fireflies" }),
	SovereignsCrownOrrery = item("9AC8FF", "FFFFFF", { "orbit", "beam" }), StarlightOrrery = item("C0B0FF", "FFFFFF", { "orbit", "fireflies" }),
	GoldenCartridge = item("FFD060", "FFF2C8", { "zap", "pulse" }),
}

return ItemVfx
