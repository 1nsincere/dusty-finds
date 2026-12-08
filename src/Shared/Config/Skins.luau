-- Skins.luau (ReplicatedStorage.Shared.Config.Skins)
-- Purpose: every shelf and pedestal skin sold at the skins stall (docs/10_Stock_Shop_And_Skins.md). Looks only: a skin
-- never changes how many shelves / pedestals you have, prices, or rating points. Bought once, owned forever.
-- Owner: Dev 3 (Sean) for the looks; Dev 1 (Ace) for prices. Depends on: Config.Rarities (rarity names and colours).
-- Read by: Shared.Stock (what can be in stock), SkinService (server: buy, apply, draw), SkinShopController (window).
-- A look is built from what the pieces already are (no new assets): colour + material, and for the rarer ones a trim
-- band, a light and sparkles (sparkles turn off with Settings "Reduce effects").
--   look = { color, material, reflectance?, trim? = Color3, trimMaterial?, light? = Color3, sparkle? = Color3 }
-- The top of a piece never moves (items sit on it): a skin only changes how the same block looks.

local Skins = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local M = Enum.Material

Skins.LIST = {
	-- ===== Shelf skins (all display shelves in the shop) =====
	{ id = "ShelfPine", name = "Painted Pine", kind = "Shelf", rarity = "Common", price = 250,
		look = { color = rgb(236, 226, 205), material = M.WoodPlanks } },
	{ id = "ShelfMint", name = "Mint Paint", kind = "Shelf", rarity = "Common", price = 250,
		look = { color = rgb(150, 205, 180), material = M.WoodPlanks } },
	{ id = "ShelfWalnut", name = "Walnut", kind = "Shelf", rarity = "Uncommon", price = 600,
		look = { color = rgb(112, 74, 46), material = M.Wood } },
	{ id = "ShelfCoral", name = "Coral Lacquer", kind = "Shelf", rarity = "Uncommon", price = 600,
		look = { color = rgb(232, 120, 100), material = M.SmoothPlastic, reflectance = 0.05 } },
	{ id = "ShelfBrass", name = "Brass Trim", kind = "Shelf", rarity = "Rare", price = 1500,
		look = { model = "ShelfRare", color = rgb(120, 80, 50), material = M.Wood, trim = rgb(214, 168, 70), trimMaterial = M.Metal } },
	{ id = "ShelfTeal", name = "Teal Cabinet", kind = "Shelf", rarity = "Epic", price = 4000,
		look = { model = "ShelfEpic", color = rgb(31, 122, 122), material = M.SmoothPlastic, reflectance = 0.08, trim = rgb(240, 232, 214), trimMaterial = M.SmoothPlastic } },
	{ id = "ShelfGilded", name = "Gilded Showcase", kind = "Shelf", rarity = "Legendary", price = 10000,
		look = { model = "ShelfGilded", color = rgb(58, 38, 28), material = M.Wood, trim = rgb(236, 190, 80), trimMaterial = M.Metal, light = rgb(255, 214, 150),
			sparkle = rgb(255, 230, 160), starDust = rgb(255, 214, 120), pulse = true, itemStyle = "turntable",
			motif = { kind = "goldleaf", colors = { rgb(236, 190, 80), rgb(255, 214, 120), rgb(214, 160, 60) } } } },
	-- Relic and Mythic are only Sean's model skins (placeholders Relic Oak / Relic Stone / Starlight Shelf /
	-- Floating Crystal removed 2026-11-24; a save that owns or uses one just shows the classic look).
	-- Model skins (Sean's designs, built in tools/blender/skins.py): `model` = ReplicatedStorage.Assets.Skins.<model>,
	-- drawn on each screen by SkinModelController over the classic block; `color` / `material` are the fallback if the
	-- model can't be drawn. `aura` = dark glowing mist round the base (off with Reduce effects).
	{ id = "ShelfRunic", name = "Runic Antique", kind = "Shelf", rarity = "Relic", price = 60000,
		look = { premium = "runic", model = "ShelfRunic", color = rgb(74, 69, 82), material = M.Slate, light = rgb(142, 108, 239), aura = rgb(46, 16, 88),
			sparkle = rgb(190, 160, 255), pulse = true, itemStyle = "rune", itemFx = { kind = "runes", color = rgb(170, 130, 255), light = rgb(142, 108, 239) }, } },
	-- pulse = the glow breathes slowly (light brightness + neon), an "alive" feel without moving parts
	{ id = "ShelfCelestial", name = "Celestial Ascension", kind = "Shelf", rarity = "Legendary", price = 8500,
		look = { model = "ShelfCelestial", color = rgb(242, 236, 225), material = M.Marble, light = rgb(255, 222, 160),
			aura = rgb(255, 196, 92), pulse = true, sparkle = rgb(255, 240, 200), starDust = rgb(255, 222, 160), itemStyle = "ascend",
			motif = { kind = "ascension", colors = { rgb(255, 228, 170), rgb(255, 250, 230), rgb(255, 205, 120) } } } },
	-- Galaxy effects (all off with Reduce effects): sparkle = twinkles round the top rim and the glowing parts;
	-- starDust = tiny stars drifting up from the base; motif = the set's own moving companions (SkinModelController MOTIFS:
	-- constellation, pixels, embers, parols, bubbles, fireflies, wisps, snow; 2026-12-04, replaced the circling orbs);
	-- swirl = the model's Nebula / NebulaCore parts slowly shift through these colours
	-- itemStyle = how the items ON this shelf / pedestal move (DisplayController STYLES: zerog, ascend, turntable, rune, swivel, pixel, rock,
	-- ornament, buoy, weave, haunt, skate; Sakura keeps floatItems = "float"). Drawn only on each screen, off with Reduce effects.
	-- premium (Relic / Mythic only, 2026-12-05): the set's always-on PremiumFx effects (runic / cosmic / sakura): floor rune
	-- circle / galaxy / petal glow, rising light, shooting stars, falling petals, lanterns. Off with Reduce effects.
	-- itemFx (Relic / Mythic only, 2026-12-04: the "premium" tier above the Robux theme packs): every item ON the piece gets one
	-- calm signature showcase (runes = Rune Seal, stars = Event Horizon ring + comet, petals = Hanami Bloom) and a soft light.
	-- DisplayController draws it on the nearest items only. These sets dropped their motif companions and starDust (too busy).
	{ id = "ShelfCosmic", name = "Cosmic Harmony", kind = "Shelf", rarity = "Mythic", price = 105000,
		look = { premium = "cosmic", model = "ShelfCosmic", color = rgb(20, 24, 56), material = M.SmoothPlastic, light = rgb(190, 150, 255),
			sparkle = rgb(255, 242, 204), pulse = true,
			swirl = { rgb(176, 71, 159), rgb(110, 70, 200), rgb(50, 160, 210) }, itemStyle = "zerog", itemFx = { kind = "stars", color = rgb(255, 242, 204), light = rgb(190, 150, 255) } } },
	-- Sakura Starlight (Sean, 2026-11-24): gems = glowing pink cut diamonds floating round the piece with pink trails;
	-- aura = a rose-pink mist round the base (all off with Reduce effects)
	{ id = "ShelfSakura", name = "Sakura Starlight", kind = "Shelf", rarity = "Mythic", price = 105000,
		look = { premium = "sakura", model = "ShelfSakura", color = rgb(248, 232, 238), material = M.Marble, light = rgb(255, 150, 200),
			sparkle = rgb(255, 209, 230), pulse = true, floatItems = true, itemFx = { kind = "petals", color = rgb(255, 150, 200), light = rgb(255, 150, 200) },
			aura = rgb(215, 70, 150) } },

	-- ===== Pedestal skins (all exhibit pedestals in the shop) =====
	{ id = "PedestalCream", name = "Cream Paint", kind = "Pedestal", rarity = "Common", price = 250,
		look = { color = rgb(246, 236, 214), material = M.SmoothPlastic } },
	{ id = "PedestalCrate", name = "Wooden Crate", kind = "Pedestal", rarity = "Common", price = 250,
		look = { color = rgb(190, 150, 100), material = M.WoodPlanks } },
	{ id = "PedestalSandstone", name = "Sandstone", kind = "Pedestal", rarity = "Uncommon", price = 600,
		look = { color = rgb(214, 190, 150), material = M.Sandstone } },
	{ id = "PedestalWalnut", name = "Walnut & Brass", kind = "Pedestal", rarity = "Uncommon", price = 600,
		look = { color = rgb(112, 74, 46), material = M.Wood, trim = rgb(214, 168, 70), trimMaterial = M.Metal } },
	{ id = "PedestalMarble", name = "Marble", kind = "Pedestal", rarity = "Rare", price = 1500,
		look = { model = "PedestalRare", color = rgb(236, 236, 240), material = M.Marble, frame = rgb(212, 212, 220) } }, -- light frame: the Rare shape darkens `color` for its base, top and panels by default
	{ id = "PedestalVelvet", name = "Velvet Top", kind = "Pedestal", rarity = "Epic", price = 4000,
		look = { model = "PedestalEpic", color = rgb(40, 32, 30), material = M.Wood, trim = rgb(142, 31, 47), trimMaterial = M.Fabric } },
	{ id = "PedestalGilded", name = "Gilded Pillar", kind = "Pedestal", rarity = "Legendary", price = 10000,
		look = { model = "PedestalGilded", color = rgb(246, 240, 228), material = M.Marble, trim = rgb(236, 190, 80), trimMaterial = M.Metal, light = rgb(255, 220, 160),
			sparkle = rgb(255, 230, 160), starDust = rgb(255, 214, 120), pulse = true, itemStyle = "turntable",
			motif = { kind = "goldleaf", colors = { rgb(236, 190, 80), rgb(255, 214, 120), rgb(214, 160, 60) } } } },
	{ id = "PedestalRunic", name = "Runic Antique", kind = "Pedestal", rarity = "Relic", price = 63000,
		look = { premium = "runic", model = "PedestalRunic", color = rgb(74, 69, 82), material = M.Slate, light = rgb(142, 108, 239), aura = rgb(46, 16, 88),
			sparkle = rgb(190, 160, 255), pulse = true, itemStyle = "rune", itemFx = { kind = "runes", color = rgb(170, 130, 255), light = rgb(142, 108, 239) }, } },
	{ id = "PedestalCelestial", name = "Celestial Ascension", kind = "Pedestal", rarity = "Legendary", price = 9100,
		look = { model = "PedestalCelestial", color = rgb(242, 236, 225), material = M.Marble, light = rgb(255, 222, 160),
			aura = rgb(255, 196, 92), pulse = true, sparkle = rgb(255, 240, 200), starDust = rgb(255, 222, 160), itemStyle = "ascend",
			motif = { kind = "ascension", colors = { rgb(255, 228, 170), rgb(255, 250, 230), rgb(255, 205, 120) } } } },
	{ id = "PedestalCosmic", name = "Cosmic Harmony", kind = "Pedestal", rarity = "Mythic", price = 110000,
		look = { premium = "cosmic", model = "PedestalCosmic", color = rgb(20, 24, 56), material = M.SmoothPlastic, light = rgb(190, 150, 255),
			sparkle = rgb(255, 242, 204), pulse = true,
			swirl = { rgb(176, 71, 159), rgb(110, 70, 200), rgb(50, 160, 210) }, itemStyle = "zerog", itemFx = { kind = "stars", color = rgb(255, 242, 204), light = rgb(190, 150, 255) } } },
	{ id = "PedestalSakura", name = "Sakura Starlight", kind = "Pedestal", rarity = "Mythic", price = 100000,
		look = { premium = "sakura", model = "PedestalSakura", color = rgb(248, 232, 238), material = M.Marble, light = rgb(255, 150, 200),
			sparkle = rgb(255, 209, 230), pulse = true, floatItems = true, itemFx = { kind = "petals", color = rgb(255, 150, 200), light = rgb(255, 150, 200) },
			aura = rgb(215, 70, 150) } },

	-- ===== Cashier skins (the shop's cash counter; model skins only) =====
	-- Common .. Legendary use one plain counter model (CashierClassic) that SkinModelController paints: `color` /
	-- `material` = the panels, `frame` (default: `color` darkened) = the body and frames, `top` (default: frame) = the
	-- slab, `trim` / `trimMaterial` (default: frame) = the stripe and bands. The register and props keep their colours.
	{ id = "CashierPine", name = "Painted Pine", kind = "Cashier", rarity = "Common", price = 250,
		look = { model = "CashierClassic", color = rgb(236, 226, 205), material = M.WoodPlanks, frame = rgb(196, 170, 130) } },
	{ id = "CashierMint", name = "Mint Paint", kind = "Cashier", rarity = "Common", price = 250,
		look = { model = "CashierClassic", color = rgb(150, 205, 180), material = M.WoodPlanks, frame = rgb(236, 226, 205),
			top = rgb(196, 170, 130) } },
	{ id = "CashierWalnut", name = "Walnut", kind = "Cashier", rarity = "Uncommon", price = 600,
		look = { model = "CashierClassic", color = rgb(112, 74, 46), material = M.Wood } },
	{ id = "CashierCoral", name = "Coral Lacquer", kind = "Cashier", rarity = "Uncommon", price = 600,
		look = { model = "CashierClassic", color = rgb(232, 120, 100), material = M.SmoothPlastic, reflectance = 0.05,
			frame = rgb(246, 236, 214), top = rgb(176, 122, 72) } },
	{ id = "CashierBrass", name = "Brass Trim", kind = "Cashier", rarity = "Rare", price = 1500,
		look = { model = "CashierRare", color = rgb(120, 80, 50), material = M.Wood, trim = rgb(214, 168, 70), trimMaterial = M.Metal } },
	{ id = "CashierTeal", name = "Teal Cabinet", kind = "Cashier", rarity = "Epic", price = 4000,
		look = { model = "CashierEpic", color = rgb(31, 122, 122), material = M.SmoothPlastic, reflectance = 0.08,
			frame = rgb(240, 232, 214), top = rgb(240, 232, 214), trim = rgb(214, 168, 70), trimMaterial = M.Metal } },
	{ id = "CashierGilded", name = "Gilded Counter", kind = "Cashier", rarity = "Legendary", price = 10000,
		look = { model = "CashierGilded", color = rgb(58, 38, 28), material = M.Wood, trim = rgb(236, 190, 80), trimMaterial = M.Metal,
			top = rgb(246, 240, 228), topMaterial = M.Marble, light = rgb(255, 214, 150),
			sparkle = rgb(255, 230, 160), starDust = rgb(255, 214, 120), pulse = true, itemStyle = "turntable",
			motif = { kind = "goldleaf", colors = { rgb(236, 190, 80), rgb(255, 214, 120), rgb(214, 160, 60) } } } },
	-- Sean's designed counters (assets/skin-designs "Cashier skins (1-3)")
	{ id = "CashierCelestial", name = "Celestial Ascension", kind = "Cashier", rarity = "Legendary", price = 9700,
		look = { model = "CashierCelestial", color = rgb(242, 236, 225), material = M.Marble, light = rgb(255, 222, 160),
			aura = rgb(255, 196, 92), pulse = true, sparkle = rgb(255, 240, 200), starDust = rgb(255, 222, 160), itemStyle = "ascend",
			motif = { kind = "ascension", colors = { rgb(255, 228, 170), rgb(255, 250, 230), rgb(255, 205, 120) } } } },
	{ id = "CashierRunic", name = "Runic Antique", kind = "Cashier", rarity = "Relic", price = 66000,
		look = { premium = "runic", model = "CashierRunic", color = rgb(74, 69, 82), material = M.Slate, light = rgb(142, 108, 239), aura = rgb(46, 16, 88),
			sparkle = rgb(190, 160, 255), pulse = true, itemStyle = "rune", itemFx = { kind = "runes", color = rgb(170, 130, 255), light = rgb(142, 108, 239) }, } },
	{ id = "CashierCosmic", name = "Cosmic Harmony", kind = "Cashier", rarity = "Mythic", price = 115000,
		look = { premium = "cosmic", model = "CashierCosmic", color = rgb(20, 24, 56), material = M.SmoothPlastic, light = rgb(190, 150, 255),
			sparkle = rgb(255, 242, 204), pulse = true,
			swirl = { rgb(176, 71, 159), rgb(110, 70, 200), rgb(50, 160, 210) }, itemStyle = "zerog", itemFx = { kind = "stars", color = rgb(255, 242, 204), light = rgb(190, 150, 255) } } },
	{ id = "CashierSakura", name = "Sakura Starlight", kind = "Cashier", rarity = "Mythic", price = 150000,
		look = { premium = "sakura", model = "CashierSakura", color = rgb(248, 232, 238), material = M.Marble, light = rgb(255, 150, 200),
			sparkle = rgb(255, 209, 230), pulse = true, floatItems = true, itemFx = { kind = "petals", color = rgb(255, 150, 200), light = rgb(255, 150, 200) },
			aura = rgb(215, 70, 150) } },

	-- ===== Luxury sets (Ace + Claude, 2026-12-04): one Relic, two Secret. Blender models in Skins_Luxury.glb =====
	-- Secret skins only ever come from the stall stock (Stock.RarityChance.Secret, very rare) and have no Robux voucher.
	-- secret = SecretFx kind (Client/SecretFx: spirit serpent / god-rays etc., Secret skins only).
	-- itemStyle: ship = afloat (pitch + roll), pearl = rises out of the shell and turns, eclipse = hangs before the blood moon.
	-- Galleon Trade (Relic): polished mahogany, navy leather, gold compass roses and anchor, amber portholes.
	{ id = "ShelfGalleon", name = "Galleon Trade", kind = "Shelf", rarity = "Relic", price = 90000,
		look = { model = "ShelfGalleon", color = rgb(90, 36, 24), material = M.Wood, light = rgb(255, 180, 90), aura = rgb(120, 70, 20),
			sparkle = rgb(255, 220, 140), pulse = true, itemStyle = "ship", itemFx = { kind = "compass", color = rgb(240, 196, 92), light = rgb(255, 180, 90) } } },
	{ id = "PedestalGalleon", name = "Galleon Trade", kind = "Pedestal", rarity = "Relic", price = 95000,
		look = { model = "PedestalGalleon", color = rgb(90, 36, 24), material = M.Wood, light = rgb(255, 180, 90), aura = rgb(120, 70, 20),
			sparkle = rgb(255, 220, 140), pulse = true, itemStyle = "ship", itemFx = { kind = "compass", color = rgb(240, 196, 92), light = rgb(255, 180, 90) } } },
	{ id = "CashierGalleon", name = "Galleon Trade", kind = "Cashier", rarity = "Relic", price = 100000,
		look = { model = "CashierGalleon", color = rgb(90, 36, 24), material = M.Wood, light = rgb(255, 180, 90), aura = rgb(120, 70, 20),
			sparkle = rgb(255, 220, 140), pulse = true, itemStyle = "ship", itemFx = { kind = "compass", color = rgb(240, 196, 92), light = rgb(255, 180, 90) } } },
	-- Perlas ng Silangan (Secret): mother-of-pearl, rose gold, scallop shells, strings of pearls, glowing pearls.
	{ id = "ShelfPerlas", name = "Perlas ng Silangan", kind = "Shelf", rarity = "Secret", price = 250000,
		look = { model = "ShelfPerlas", secret = "perlas", color = rgb(241, 230, 226), material = M.Marble, light = rgb(223, 243, 255), aura = rgb(140, 207, 214),
			sparkle = rgb(255, 255, 255), pulse = true, itemStyle = "pearl", itemFx = { kind = "pearl", color = rgb(252, 250, 255), light = rgb(223, 243, 255) } } },
	{ id = "PedestalPerlas", name = "Perlas ng Silangan", kind = "Pedestal", rarity = "Secret", price = 240000,
		look = { model = "PedestalPerlas", secret = "perlas", color = rgb(241, 230, 226), material = M.Marble, light = rgb(223, 243, 255), aura = rgb(140, 207, 214),
			sparkle = rgb(255, 255, 255), pulse = true, itemStyle = "pearl", itemFx = { kind = "pearl", color = rgb(252, 250, 255), light = rgb(223, 243, 255) } } },
	{ id = "CashierPerlas", name = "Perlas ng Silangan", kind = "Cashier", rarity = "Secret", price = 300000,
		look = { model = "CashierPerlas", secret = "perlas", color = rgb(241, 230, 226), material = M.Marble, light = rgb(223, 243, 255), aura = rgb(140, 207, 214),
			sparkle = rgb(255, 255, 255), pulse = true, itemStyle = "pearl", itemFx = { kind = "pearl", color = rgb(252, 250, 255), light = rgb(223, 243, 255) } } },
	-- Bakunawa Eclipse (Secret): black lacquer, gold dragon scales, crimson, the eclipse, a gold serpent winding round.
	{ id = "ShelfBakunawa", name = "Bakunawa Eclipse", kind = "Shelf", rarity = "Secret", price = 250000,
		look = { model = "ShelfBakunawa", secret = "bakunawa", color = rgb(20, 18, 24), material = M.SmoothPlastic, light = rgb(255, 70, 50), aura = rgb(110, 10, 20),
			sparkle = rgb(255, 200, 120), pulse = true, itemStyle = "eclipse", itemFx = { kind = "eclipse", color = rgb(255, 60, 40), light = rgb(255, 70, 50) } } },
	{ id = "PedestalBakunawa", name = "Bakunawa Eclipse", kind = "Pedestal", rarity = "Secret", price = 240000,
		look = { model = "PedestalBakunawa", secret = "bakunawa", color = rgb(20, 18, 24), material = M.SmoothPlastic, light = rgb(255, 70, 50), aura = rgb(110, 10, 20),
			sparkle = rgb(255, 200, 120), pulse = true, itemStyle = "eclipse", itemFx = { kind = "eclipse", color = rgb(255, 60, 40), light = rgb(255, 70, 50) } } },
	{ id = "CashierBakunawa", name = "Bakunawa Eclipse", kind = "Cashier", rarity = "Secret", price = 300000,
		look = { model = "CashierBakunawa", secret = "bakunawa", color = rgb(20, 18, 24), material = M.SmoothPlastic, light = rgb(255, 70, 50), aura = rgb(110, 10, 20),
			sparkle = rgb(255, 200, 120), pulse = true, itemStyle = "eclipse", itemFx = { kind = "eclipse", color = rgb(255, 60, 40), light = rgb(255, 70, 50) } } },
	-- Kitsune Shrine (Secret, Sean 2026-12-05, v2): a night shrine: white plaster, vermilion posts, black lacquer, gold, blue fox fire.
	-- Every piece has a white kyubi statue (nine tails, blue flame tips) before a torii; SecretFx "kitsune" grows the nine-tails aura.
	-- Priced above the other Secrets on purpose (Sean 2026-12-05: "the best of the best"): 300k / 280k / 350k.
	{ id = "ShelfKitsune", name = "Kitsune Shrine", kind = "Shelf", rarity = "Secret", price = 300000,
		look = { model = "ShelfKitsune", secret = "kitsune", color = rgb(246, 240, 230), material = M.Marble, light = rgb(150, 190, 255), aura = rgb(80, 120, 220),
			sparkle = rgb(200, 220, 255), pulse = true, itemStyle = "pounce", itemFx = { kind = "kyubi", color = rgb(255, 60, 40), light = rgb(255, 110, 70) } } },
	{ id = "PedestalKitsune", name = "Kitsune Shrine", kind = "Pedestal", rarity = "Secret", price = 280000,
		look = { model = "PedestalKitsune", secret = "kitsune", color = rgb(246, 240, 230), material = M.Marble, light = rgb(150, 190, 255), aura = rgb(80, 120, 220),
			sparkle = rgb(200, 220, 255), pulse = true, itemStyle = "pounce", itemFx = { kind = "kyubi", color = rgb(255, 60, 40), light = rgb(255, 110, 70) } } },
	{ id = "CashierKitsune", name = "Kitsune Shrine", kind = "Cashier", rarity = "Secret", price = 350000,
		look = { model = "CashierKitsune", secret = "kitsune", color = rgb(246, 240, 230), material = M.Marble, light = rgb(150, 190, 255), aura = rgb(80, 120, 220),
			sparkle = rgb(200, 220, 255), pulse = true, itemStyle = "pounce", itemFx = { kind = "kyubi", color = rgb(255, 60, 40), light = rgb(255, 110, 70) } } },
}

-- ===== Filipino-inspired families (Ace + Claude, 2026-11-25; docs/12 Stage 2) =====
-- Subtle: the material and the colour are the culture (rattan weave, narra hardwood, capiz shell, machuca cement tile).
-- One definition becomes a shelf, a pedestal AND a cashier skin, so a player can match the whole shop. Looks only.
-- `colorways` (Legendary and above): one skin per colour, all sharing `family`. Shared.Stock rolls ONE skin per kind and
-- rarity from the pool, so only one colourway of a family is in stock at a time: you wait for the colour you want.
-- Cashier looks need a model: `shape = "Rare" | "Epic"` uses the painted Rare / Epic shapes for all three kinds, otherwise the
-- cashier falls back to `model = "CashierClassic"` (see the Cashier note above); `frame` (default: `color` darkened) is the body.
local FAMILIES = {
	{ family = "Rattan", name = "Rattan Weave", rarity = "Common", price = 250,
		look = { color = rgb(222, 190, 130), material = M.WoodPlanks }, frame = rgb(186, 146, 90) },
	{ family = "Narra", name = "Narra Wood", rarity = "Rare", price = 1500, shape = "Rare",
		look = { color = rgb(122, 52, 38), material = M.Wood, trim = rgb(44, 24, 18), trimMaterial = M.Wood } },
	{ family = "Capiz", name = "Capiz Pearl", rarity = "Epic", price = 4000, shape = "Epic",
		look = { color = rgb(244, 240, 230), material = M.SmoothPlastic, reflectance = 0.18, trim = rgb(212, 196, 160),
			trimMaterial = M.Metal, light = rgb(255, 238, 205) }, frame = rgb(226, 214, 190) },
	-- Machuca (Legendary): the painted Epic shape (it was a plain block), and every colourway gets the premium effects: sparkle in its
	-- light colour, a breathing glow, flipping mosaic tiles in its own colours and a swivel showcase for items (set in the loop below)
	{ family = "Machuca", name = "Machuca Tiles", rarity = "Legendary", price = 9000, shape = "Epic", premium = true, colorways = {
		{ colorway = "Terracotta", look = { color = rgb(196, 98, 66), material = M.Concrete, reflectance = 0.08,
			trim = rgb(240, 228, 200), trimMaterial = M.SmoothPlastic, light = rgb(255, 206, 150) } },
		{ colorway = "Teal", look = { color = rgb(35, 120, 128), material = M.Concrete, reflectance = 0.08,
			trim = rgb(240, 228, 200), trimMaterial = M.SmoothPlastic, light = rgb(170, 240, 235) } },
		{ colorway = "Navy", look = { color = rgb(36, 56, 110), material = M.Concrete, reflectance = 0.08,
			trim = rgb(236, 190, 80), trimMaterial = M.Metal, light = rgb(170, 190, 255) } },
	} },
}

local function copyLook(look: { [string]: any }): { [string]: any }
	local out = {}
	for key, value in look do
		out[key] = value
	end
	return out
end

for _, fam in FAMILIES do
	local variants = fam.colorways or { { look = fam.look } }
	for _, variant in variants do
		for _, kind in { "Shelf", "Pedestal", "Cashier" } do
			local look = copyLook(variant.look)
			if fam.premium then
				look.sparkle = look.light
				look.pulse = true
				look.itemStyle = "swivel"
				look.motif = { kind = "tiles", colors = { look.color, look.trim, look.light } }
			end
			if fam.shape then
				-- the painted Rare / Epic shapes (ShelfRare, PedestalEpic, ...): same model as the single skins of that rarity
				look.model = kind .. fam.shape
			end
			if kind == "Cashier" then
				look.model = look.model or "CashierClassic"
				look.frame = fam.frame or look.trim or look.color
				look.top = look.top or look.trim
			end
			local suffix = variant.colorway or ""
			table.insert(Skins.LIST, {
				id = kind .. fam.family .. suffix,
				name = fam.name .. (if variant.colorway then " (" .. variant.colorway .. ")" else ""),
				kind = kind,
				rarity = fam.rarity,
				price = fam.price,
				family = fam.family,
				colorway = variant.colorway,
				shape = fam.shape,
				look = look,
			})
		end
	end
end

-- ===== Theme skins (Robux passes, docs/12 Stage 5) =====
-- `pass` = the pass id in Config.Monetization that grants the skin. They are NEVER in the stock roll (Shared.Stock skips them) and
-- never sold for cash: owning the pass puts them in your Owned tab. The price field is unused (kept so every skin has one).
local THEME_SKINS = {
	{ pass = "ThemeArcade", name = "Retro Arcade", shelf = { color = rgb(30, 26, 56), material = M.SmoothPlastic, reflectance = 0.1,
			trim = rgb(255, 70, 160), trimMaterial = M.Neon, light = rgb(255, 90, 170),
			-- full pack (2026-12-03): pixel-art cabinet models + neon effects (all off with Reduce effects)
			sparkle = rgb(255, 120, 200), starDust = rgb(120, 230, 255), pulse = true,
			itemStyle = "pixel", motif = { kind = "pixels", colors = { rgb(255, 90, 170), rgb(90, 230, 255), rgb(255, 225, 90) } }, aura = rgb(120, 70, 220) },
		frame = rgb(54, 40, 96), id = "Arcade", models = { Shelf = "ShelfArcade", Pedestal = "PedestalArcade", Cashier = "CashierArcade" } },
	{ pass = "ThemeCabin", name = "Cozy Cabin", shelf = { color = rgb(150, 100, 62), material = M.Wood,
			trim = rgb(86, 54, 32), trimMaterial = M.Wood, light = rgb(255, 190, 120),
			-- full pack (2026-12-03): log, stone and buffalo-plaid models + a hearth glow with rising embers
			sparkle = rgb(255, 190, 110), starDust = rgb(255, 150, 70), pulse = true,
			itemStyle = "rock", motif = { kind = "embers", colors = { rgb(255, 170, 80), rgb(255, 120, 60), rgb(255, 225, 160) } }, aura = rgb(190, 110, 60) },
		frame = rgb(112, 72, 44), id = "Cabin", models = { Shelf = "ShelfCabin", Pedestal = "PedestalCabin", Cashier = "CashierCabin" } },
	-- Pasko (2026-12-03): the Pasko pass had NO skins; now model skins (capiz lattice, parols, poinsettias) that fit both looks (Parol Pasko and Noche Buena).
	{ pass = "ThemePasko", name = "Pasko", shelf = { color = rgb(155, 43, 43), material = M.SmoothPlastic,
			trim = rgb(217, 164, 65), trimMaterial = M.Metal, light = rgb(255, 190, 90),
			sparkle = rgb(255, 215, 120), starDust = rgb(255, 235, 170), pulse = true,
			itemStyle = "ornament", motif = { kind = "parols", colors = { rgb(255, 200, 90), rgb(235, 70, 60), rgb(250, 240, 210) } }, aura = rgb(200, 120, 50) },
		frame = rgb(75, 52, 39), id = "Pasko", models = { Shelf = "ShelfPasko", Pedestal = "PedestalPasko", Cashier = "CashierPasko" } },
	-- Beach House (2026-12-03 pilot): MODEL skins, `models` = ReplicatedStorage.Assets.Skins.<name> per kind (Blender, tools/blender/skins.py).
	-- Until a model exists the plain block shows with these colours. Models are in tools/blender/skins.py (ShelfBeach / PedestalBeach / CashierBeach).
	{ pass = "ThemeBeach", name = "Beach House", shelf = { color = rgb(194, 165, 124), material = M.WoodPlanks,
			trim = rgb(227, 176, 75), trimMaterial = M.Metal, light = rgb(176, 124, 84), -- a dim warm glow (the first try, rgb(255, 184, 107), was too bright with 26 pieces on screen)
			-- effects (all off with Reduce effects): a warm sunset glow that breathes, sand-gold sparkle and drifting embers, three glowing
			-- glassy bubbles wobbling up the front, and a faint sea-mist at the base
			sparkle = rgb(255, 226, 170), starDust = rgb(255, 205, 140), pulse = true,
			itemStyle = "buoy", motif = { kind = "bubbles", colors = { rgb(200, 240, 245), rgb(235, 250, 255), rgb(160, 225, 230) } }, aura = rgb(40, 150, 150) },
		frame = rgb(94, 74, 56), id = "Beach", models = { Shelf = "ShelfBeach", Pedestal = "PedestalBeach", Cashier = "CashierBeach" } },
	-- Banig Weave (2026-12-03, theme pack #2): model skins ShelfBanig / PedestalBanig / CashierBanig (tools/blender/skins.py). Effects (all off with
	-- Reduce effects): a soft warm glow, golden sparkle and drifting dust, blinking fireflies wandering round the piece and a pandan-green mist.
	{ pass = "ThemeBanig", name = "Banig Weave", shelf = { color = rgb(217, 185, 122), material = M.WoodPlanks,
			trim = rgb(217, 169, 74), trimMaterial = M.Metal, light = rgb(170, 130, 80),
			sparkle = rgb(255, 224, 150), starDust = rgb(255, 210, 130), pulse = true,
			itemStyle = "weave", motif = { kind = "fireflies", colors = { rgb(190, 255, 120), rgb(255, 215, 110), rgb(160, 235, 120) } }, aura = rgb(70, 150, 100) },
		frame = rgb(92, 65, 38), id = "Banig", models = { Shelf = "ShelfBanig", Pedestal = "PedestalBanig", Cashier = "CashierBanig" } },
	-- Spooky Parlor (2026-12-03, theme pack #3): model skins ShelfSpooky / PedestalSpooky / CashierSpooky. Effects: candle-orange glow, orange sparkle, drifting
	-- embers, ghost wisps looping figure-eights and a violet mist.
	{ pass = "ThemeSpooky", name = "Spooky Parlor", shelf = { color = rgb(74, 47, 94), material = M.WoodPlanks,
			trim = rgb(226, 218, 196), trimMaterial = M.SmoothPlastic, light = rgb(190, 110, 50),
			sparkle = rgb(255, 170, 80), starDust = rgb(255, 140, 60), pulse = true,
			itemStyle = "haunt", motif = { kind = "wisps", colors = { rgb(235, 235, 255), rgb(150, 240, 170), rgb(200, 170, 255) } }, aura = rgb(130, 70, 190) },
		frame = rgb(30, 20, 40), id = "Spooky", models = { Shelf = "ShelfSpooky", Pedestal = "PedestalSpooky", Cashier = "CashierSpooky" } },
	-- Winter Lodge (2026-12-03, theme pack #4): model skins ShelfWinter / PedestalWinter / CashierWinter. Effects: warm lantern glow, ice-blue sparkle,
	-- drifting snow, snowflakes spinning down and a pale blue mist.
	{ pass = "ThemeWinter", name = "Winter Lodge", shelf = { color = rgb(138, 90, 52), material = M.WoodPlanks,
			trim = rgb(191, 227, 245), trimMaterial = M.Glass, light = rgb(200, 150, 100),
			sparkle = rgb(200, 232, 255), starDust = rgb(235, 245, 255), pulse = true,
			itemStyle = "skate", motif = { kind = "snow", colors = { rgb(250, 252, 255), rgb(220, 238, 255), rgb(195, 225, 250) } }, aura = rgb(120, 170, 220) },
		frame = rgb(70, 44, 26), id = "Winter", models = { Shelf = "ShelfWinter", Pedestal = "PedestalWinter", Cashier = "CashierWinter" } },
}
for _, theme in THEME_SKINS do
	for _, kind in { "Shelf", "Pedestal", "Cashier" } do
		local look = copyLook(theme.shelf)
		if theme.models and theme.models[kind] then
			look.model = theme.models[kind]
		end
		if kind == "Cashier" then
			look.model = (theme.models and theme.models.Cashier) or "CashierClassic"
			look.frame = theme.frame
			look.top = theme.shelf.trim
		end
		table.insert(Skins.LIST, {
			id = kind .. theme.id,
			name = theme.name,
			kind = kind,
			rarity = "Epic",
			price = 1,
			pass = theme.pass,
			look = look,
		})
	end
end

-- ===== Group-only skin (Sean, 2026-11-28) =====
-- `group = true`: given once by GroupRewardService to community group members (Config.GroupReward). Never in the stock roll
-- (Shared.Stock skips it), never sold, not a voucher tier (Rare). The price field is unused (kept so every skin has one).
table.insert(Skins.LIST, {
	id = "PedestalInsider",
	name = "Insider's Plinth",
	kind = "Pedestal",
	rarity = "Rare",
	price = 1500,
	group = true,
	look = { model = "PedestalRare", color = rgb(52, 40, 66), material = M.Marble, trim = rgb(255, 150, 190), trimMaterial = M.SmoothPlastic, light = rgb(255, 170, 205) },
})

-- ===== Emerald Vault set (Sean, 2026-12-09): the group welcome gift (Config/GroupReward.SkinIds) =====
-- The Gilded models recoloured: deep emerald + platinum trim, a cool museum glow, emerald-and-silver leaf. `group = true`:
-- never in the stall, never sold, never a voucher pick (MonetizationService.RedeemVoucher refuses group skins).
local EMERALD, DEEP, PLATINUM = rgb(18, 92, 62), rgb(10, 52, 38), rgb(226, 232, 236)
local VAULT_FX = {
	light = rgb(150, 255, 205), sparkle = rgb(200, 255, 225), starDust = rgb(120, 240, 180), pulse = true, itemStyle = "turntable",
	motif = { kind = "goldleaf", colors = { PLATINUM, rgb(120, 240, 180), rgb(40, 170, 110) } },
	-- the Gilded models' parts in the vault colours (SkinModelController recolor): gold -> platinum, wood and marble ->
	-- emerald marble, red velvet -> deep green velvet, warm glow -> museum mint
	recolor = {
		Gold = { PLATINUM, M.Metal },
		Wood = { EMERALD, M.Marble },
		WoodDark = { DEEP, M.Marble },
		Velvet = { rgb(14, 70, 48), M.Fabric },
		Marble = { rgb(26, 118, 80), M.Marble },
		Glow = { rgb(170, 255, 215), M.Neon },
	},
}
local function vaultLook(look)
	for k, v in VAULT_FX do
		look[k] = v
	end
	return look
end
for _, skin in {
	{ id = "PedestalVault", name = "Emerald Vault Plinth", kind = "Pedestal",
		look = vaultLook({ model = "PedestalGilded", color = EMERALD, material = M.Marble, trim = PLATINUM, trimMaterial = M.Metal }) },
	{ id = "CashierVault", name = "Emerald Vault Counter", kind = "Cashier",
		look = vaultLook({ model = "CashierGilded", color = DEEP, material = M.Wood, trim = PLATINUM, trimMaterial = M.Metal, top = EMERALD, topMaterial = M.Marble }) },
	{ id = "ShelfVault", name = "Emerald Vault Showcase", kind = "Shelf",
		look = vaultLook({ model = "ShelfGilded", color = DEEP, material = M.Wood, trim = PLATINUM, trimMaterial = M.Metal }) },
} do
	skin.rarity = "Legendary"
	skin.price = 10000 -- unused (never sold); kept so every skin has one
	skin.group = true
	table.insert(Skins.LIST, skin)
end

Skins.BY_ID = {}
for _, skin in Skins.LIST do
	Skins.BY_ID[skin.id] = skin
end

-- Cashier = the shop's cash counter (Plots.PlotN.ShopProps.CashCounter); added 2026-11-24 (Ace OK). Its skins are
-- model skins from Sean's designs (Runic first), drawn over the counter by SkinModelController.
-- KINDS order matters: Shared.Stock rolls kinds in this order, so a new kind goes at the END (the shelf / pedestal
-- stock stays the same as before).
Skins.KINDS = { "Shelf", "Pedestal", "Cashier" }

-- the save field (data.skins.<field>) that holds the skin in use for each kind
Skins.FIELD = { Shelf = "shelf", Pedestal = "pedestal", Cashier = "cashier" }

return Skins
