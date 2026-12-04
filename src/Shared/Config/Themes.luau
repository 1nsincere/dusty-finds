-- Themes.luau (ReplicatedStorage.Shared.Config.Themes)
-- Purpose: one-tap shop looks for the Paint Bar (docs/12, universal shop plan). A theme is just FOUR paints (wall, floor, trim, accent)
-- that look good together, so most players never mix colours by hand. DATA + two pure rules, no game state.
-- Owner: Dev 1 (Ace). Read by: PaintService (buy / apply a theme), PaintShopController (the Themes tab).
-- looks = { Wall, Floor, Trim, Accent } paint ids from Config.Paints; "" = the original (default) look.
-- tier: "starter" = the default look, always yours; "free" = claim it at the Paint Bar for $0 (cheap basics, so new players start with a choice);
--       "cash" = buy the whole look at a small bundle discount (owned pieces are not charged again); "pass" = comes with a Robux pass
--       (Config.Monetization), Collector's Corner. Looks only, never an advantage (docs/11).

local Paints = require(script.Parent.Paints)
local Palettes = require(script.Parent.Palettes)
local Skins = require(script.Parent.Skins) -- skin-set themes count the set's pieces

local Themes = {}

Themes.BUNDLE_DISCOUNT = 0.85 -- a cash theme costs 85% of its not-yet-owned paints, rounded up to $10

Themes.LIST = {
	{ id = "CapizCream", name = "Capiz Cream", tier = "starter", note = "Warm plaster and narra wood: the default look.",
		looks = { Wall = "", Floor = "", Trim = "", Accent = "" } },
	{ id = "PandanLeaf", name = "Pandan Leaf", tier = "free", note = "Calm botanical green with golden honey.",
		looks = { Wall = "WallPandan", Floor = "FloorPine", Trim = "TrimBigas", Accent = "AccentHoney" } },
	{ id = "KalamansiMist", name = "Kalamansi Mist", tier = "free", note = "Fresh and airy, with a citrus accent.",
		looks = { Wall = "WallKalamansi", Floor = "FloorCement", Trim = "TrimCoral", Accent = "AccentKalamansi" } },
	{ id = "UbeHalaya", name = "Ube Halaya", tier = "cash", note = "Soft pastel violet with coconut-milk trim.",
		looks = { Wall = "WallUbe", Floor = "FloorPine", Trim = "TrimSampaguita", Accent = "AccentUbe" } },
	{ id = "SantanSunset", name = "Santan Sunset", tier = "cash", note = "Bold shophouse coral with deep teal.",
		looks = { Wall = "WallSantan", Floor = "FloorNarra", Trim = "TrimCapiz", Accent = "AccentTeal" } },
	{ id = "BarakoRoast", name = "Barako Roast", tier = "cash", note = "A classic antique parlour in coffee browns.",
		looks = { Wall = "WallTsokolate", Floor = "FloorNarra", Trim = "TrimBigas", Accent = "AccentBrick" } },
	{ id = "MayonAsh", name = "Mayon Ash", tier = "cash", note = "Moody volcanic slate with limestone trim.",
		looks = { Wall = "WallMayon", Floor = "FloorCement", Trim = "TrimCoral", Accent = "AccentTerracotta" } },
	{ id = "RetroArcade", name = "Retro Arcade", tier = "pass", pass = "ThemeArcade", note = "Neon pink on midnight blue.",
		looks = { Wall = "WallArcade", Floor = "FloorArcade", Trim = "TrimArcade", Accent = "AccentArcade" } },
	{ id = "CozyCabin", name = "Cozy Cabin", tier = "pass", pass = "ThemeCabin", note = "Warm logs and honey wood.",
		looks = { Wall = "WallCabin", Floor = "FloorCabin", Trim = "TrimCabin", Accent = "AccentCabin" } },
	{ id = "BeachHouse", name = "Beach House", tier = "pass", pass = "ThemeBeach", note = "Whitewash, driftwood and rope: a breezy seaside shop.",
		looks = { Wall = "WallBeach", Floor = "FloorBeach", Trim = "TrimBeach", Accent = "AccentBeach" } },
	{ id = "BanigWeave", name = "Banig Weave", tier = "pass", pass = "ThemeBanig", note = "Woven mats, bamboo and glowing capiz lanterns.",
		looks = { Wall = "WallBanig", Floor = "FloorBanig", Trim = "TrimBanig", Accent = "AccentBanig" } },
	{ id = "SpookyParlor", name = "Spooky Parlor", tier = "pass", pass = "ThemeSpooky", note = "Plum wood, gothic windows, pumpkins and candles.",
		looks = { Wall = "WallSpooky", Floor = "FloorSpooky", Trim = "TrimSpooky", Accent = "AccentSpooky" } },
	{ id = "WinterLodge", name = "Winter Lodge", tier = "pass", pass = "ThemeWinter", note = "Stacked logs, snowflake knits and snowy roofs.",
		looks = { Wall = "WallWinter", Floor = "FloorWinter", Trim = "TrimWinter", Accent = "AccentWinter" } },
	{ id = "ParolPasko", name = "Parol Pasko", tier = "pass", pass = "ThemePasko", note = "Cream, deep red and gold: a parol lit at night.",
		looks = { Wall = "WallPasko", Floor = "FloorPasko", Trim = "TrimPasko", Accent = "AccentPasko" } },
	{ id = "NocheBuena", name = "Noche Buena", tier = "pass", pass = "ThemePasko", note = "Pine green with cream trim and warm gold.",
		looks = { Wall = "WallNoche", Floor = "FloorNoche", Trim = "TrimNoche", Accent = "AccentNoche" } },
}

-- Premium skin-set themes (2026-12-05, approved by Ace): tier "skinset". One per Legendary / Relic / Mythic / Secret skin set (Config.Skins),
-- in the set's own colours (the paints are in Config.Paints, `skinset = <set>`). How you get one:
--   own ALL 3 pieces of the set (any shelf, pedestal AND cashier of it) = claim the theme free at the Paint Bar (PaintService.BuyTheme);
--   own at least 1 piece = a Robux shortcut, the `pass` (Config.Monetization; MonetizationService.PromptPass refuses with 0 pieces);
--   own none = locked ("own any <set> piece").
-- `skinset` = the skin id stem: the pieces are the skins whose id starts with Shelf<set>, Pedestal<set> or Cashier<set> (so all three
-- Machuca colourways count). Looks only, never an advantage (docs/11).
local function skinsetTheme(set: string, name: string, rarity: string, note: string)
	return {
		id = "Set" .. set, name = name, tier = "skinset", skinset = set, pass = "ThemeSet" .. set, rarity = rarity, note = note,
		looks = { Wall = "WallSet" .. set, Floor = "FloorSet" .. set, Trim = "TrimSet" .. set, Accent = "AccentSet" .. set },
	}
end
for _, theme in {
	skinsetTheme("Gilded", "Gilded Showcase", "Legendary", "Dark umber with gold leaf and walnut floors."),
	skinsetTheme("Celestial", "Celestial Ascension", "Legendary", "White marble halls touched with dawn gold."),
	skinsetTheme("Machuca", "Machuca Tiles", "Legendary", "Terracotta tile floors, cream walls, teal and navy."),
	skinsetTheme("Runic", "Runic Antique", "Relic", "Old slate and flagstone glowing with violet runes."),
	skinsetTheme("Galleon", "Galleon Trade", "Relic", "A trading ship's hull, deck planks and brass."),
	skinsetTheme("Cosmic", "Cosmic Harmony", "Mythic", "Deep night sky with violet and aurora blue."),
	skinsetTheme("Sakura", "Sakura Starlight", "Mythic", "Blush pearl walls, cherrywood and rose."),
	skinsetTheme("Perlas", "Perlas ng Silangan", "Secret", "Nacre walls, a shore of marble, lagoon and champagne."),
	skinsetTheme("Bakunawa", "Bakunawa Eclipse", "Secret", "A swallowed moon: void black, blood red and ember."),
} do
	table.insert(Themes.LIST, theme)
end

-- 3 ready-made themes per ROYGBIV family (Config.Palettes): Soft / Classic / Bold. Each is four ordinary paints, so you can recolour any slot after.
for _, theme in Palettes.themes() do
	table.insert(Themes.LIST, theme)
end

Themes.BY_ID = {}
for _, theme in Themes.LIST do
	Themes.BY_ID[theme.id] = theme
end

Themes.SLOTS = { "Wall", "Floor", "Trim", "Accent" }

-- The paint ids of a theme that are real paints (not the "" default look), as a list.
function Themes.paintIds(theme: any): { string }
	local ids = {}
	for _, slot in Themes.SLOTS do
		local id = theme.looks[slot]
		if id ~= "" and id ~= nil then
			table.insert(ids, id)
		end
	end
	return ids
end

-- What it costs to buy this theme now: the not-yet-owned paints at the bundle discount, rounded up to $10. owned = { [paintId] = true }.
-- free and starter themes cost 0; a pass theme has no cash price (returns nil).
function Themes.price(theme: any, owned: { [string]: boolean }): number?
	if theme.tier == "pass" or theme.tier == "skinset" then
		return nil
	end
	if theme.tier == "free" or theme.tier == "starter" then
		return 0
	end
	local sum = 0
	for _, id in Themes.paintIds(theme) do
		local paint = Paints.BY_ID[id]
		if paint and not owned[id] then
			sum += paint.price
		end
	end
	return math.ceil(sum * Themes.BUNDLE_DISCOUNT / 10) * 10
end

-- Does the player own every paint of the theme?
function Themes.ownsAll(theme: any, owned: { [string]: boolean }): boolean
	for _, id in Themes.paintIds(theme) do
		if not owned[id] then
			return false
		end
	end
	return true
end

-- ===== Skin sets (tier "skinset") =====
Themes.SET_KINDS = { "Shelf", "Pedestal", "Cashier" }
Themes.SET_PIECES_NEEDED = 3 -- one of each kind = the theme is free

local piecesCache: { [string]: { [string]: { string } } } = {}
-- The skin ids that count as each kind of piece for this set: { Shelf = { ids }, Pedestal = { ids }, Cashier = { ids } }.
function Themes.setPieces(theme: any): { [string]: { string } }
	local set = theme.skinset
	if type(set) ~= "string" then
		return {}
	end
	if piecesCache[set] == nil then
		local out = {}
		for _, kind in Themes.SET_KINDS do
			out[kind] = {}
			local stem = kind .. set
			for _, skin in Skins.LIST do
				if skin.kind == kind and string.sub(skin.id, 1, #stem) == stem then
					table.insert(out[kind], skin.id)
				end
			end
		end
		piecesCache[set] = out
	end
	return piecesCache[set]
end

-- How many KINDS of the set the player owns (0..3; owning two Machuca shelves still counts as 1), and which ones.
-- skinsOwned = data.skins.owned ({ [skinId] = true }). Pure: used by the server (the rules) and the Paint Bar (what it shows).
function Themes.setProgress(theme: any, skinsOwned: { [string]: boolean }?): (number, { [string]: boolean })
	local have, count = {}, 0
	local owned = skinsOwned or {}
	for kind, ids in Themes.setPieces(theme) do
		for _, id in ids do
			if owned[id] == true then
				have[kind] = true
				count += 1
				break
			end
		end
	end
	return count, have
end

-- The skin-set theme a Robux pass belongs to (nil for every other pass).
function Themes.bySetPass(passId: string): any?
	for _, theme in Themes.LIST do
		if theme.tier == "skinset" and theme.pass == passId then
			return theme
		end
	end
	return nil
end

-- Is this theme the look in use? current = { wall = "", floor = "", trim = "", accent = "" } (the saved paints table).
function Themes.isInUse(theme: any, current: any): boolean
	return (current.wall or "") == theme.looks.Wall and (current.floor or "") == theme.looks.Floor
		and (current.trim or "") == theme.looks.Trim and (current.accent or "") == theme.looks.Accent
end

return Themes
