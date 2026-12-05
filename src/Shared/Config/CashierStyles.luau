-- CashierStyles.luau (ReplicatedStorage.Shared.Config.CashierStyles)
-- Purpose: the look of the cash register window (CashierController) for each cashier skin the player has on: a palette
-- (wood, edge, slot, accent) and a flair tier that grows with rarity, so a Mythic counter feels special at the till too.
-- Owner: Dev 1 (Ace), approved 2026-12-03. DATA + one pure function, no game state. Cosmetic only: it never changes layout,
-- buttons or what the server decides. Read by: CashierController.
--
-- Tiers (flair on top of the recolour):
--   plain  (Common, Uncommon)  recolour only
--   trim   (Rare, Epic)        + a thin accent line under the title
--   theme  (theme pack skins)  + gold-style corner diamonds in the theme's accent
--   shine  (Legendary)         + corner diamonds and a slow shimmer along the border
--   rune   (Relic)             + corner diamonds and a slow pulsing border
--   mythic (Mythic)            + corner diamonds, the shimmer and a few drifting sparkles
--   secret (Secret, 2026-12-04) its own league: gold filigree corners, the set's crest on a medallion over the top edge with
--                              a SECRET sash, a light running round the border, an outer glow, the set's pattern drifting behind,
--                              a gold serpent (Bakunawa) / a string of pearls (Perlas) travelling round the frame, embers /
--                              bubbles rising, and a burst of glints on every sale. `secret` = the set ("bakunawa" | "perlas" | "kitsune").
-- Reduce effects (Settings) turns every moving part off; the recolour and the diamonds stay.

local CashierStyles = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- The default register (a skin that has no entry below and no look to derive from).
CashierStyles.DEFAULT = {
	wood = rgb(46, 34, 26),
	edge = rgb(92, 68, 48),
	slot = rgb(28, 21, 16),
	tile = rgb(58, 44, 33),
	tileEdge = rgb(110, 84, 60),
	accent = rgb(240, 184, 64),
	tier = "plain",
}

-- Hand-made palettes: the Mythic / Relic / Legendary showcase counters and the theme packs. wood, edge, accent (+ tier, sparkle).
local HAND = {
	CashierBakunawa = { wood = rgb(24, 10, 14), edge = rgb(226, 176, 74), accent = rgb(255, 196, 92), tier = "secret", secret = "bakunawa", sparkle = rgb(255, 70, 50), glow = rgb(255, 50, 36) },
	CashierKitsune = { wood = rgb(24, 20, 30), edge = rgb(226, 176, 74), accent = rgb(240, 110, 80), tier = "secret", secret = "kitsune", sparkle = rgb(190, 215, 255), glow = rgb(110, 165, 255) },
	CashierPerlas = { wood = rgb(12, 40, 50), edge = rgb(232, 168, 130), accent = rgb(255, 222, 236), tier = "secret", secret = "perlas", sparkle = rgb(230, 252, 255), glow = rgb(120, 230, 240) },
	CashierSakura = { wood = rgb(58, 28, 46), edge = rgb(255, 150, 200), accent = rgb(255, 205, 228), tier = "mythic", sparkle = rgb(255, 209, 230) },
	CashierCosmic = { wood = rgb(16, 18, 46), edge = rgb(140, 110, 230), accent = rgb(190, 150, 255), tier = "mythic", sparkle = rgb(255, 242, 204) },
	CashierRunic = { wood = rgb(36, 32, 44), edge = rgb(142, 108, 239), accent = rgb(176, 146, 255), tier = "rune" },
	CashierCelestial = { wood = rgb(62, 50, 36), edge = rgb(255, 214, 150), accent = rgb(255, 224, 164), tier = "shine" },
	CashierGilded = { wood = rgb(42, 28, 20), edge = rgb(236, 190, 80), accent = rgb(246, 204, 96), tier = "shine" },
	-- theme packs
	CashierArcade = { wood = rgb(22, 16, 46), edge = rgb(61, 230, 255), accent = rgb(255, 79, 163), tier = "theme" },
	CashierCabin = { wood = rgb(60, 38, 24), edge = rgb(184, 58, 46), accent = rgb(255, 190, 120), tier = "theme" },
	CashierPasko = { wood = rgb(96, 28, 28), edge = rgb(217, 164, 65), accent = rgb(255, 194, 90), tier = "theme" },
	CashierBeach = { wood = rgb(22, 48, 70), edge = rgb(120, 214, 200), accent = rgb(255, 140, 110), tier = "theme" },
	CashierBanig = { wood = rgb(70, 50, 28), edge = rgb(214, 184, 110), accent = rgb(230, 150, 70), tier = "theme" },
	CashierSpooky = { wood = rgb(30, 18, 40), edge = rgb(150, 90, 200), accent = rgb(255, 140, 40), tier = "theme" },
	CashierWinter = { wood = rgb(30, 44, 60), edge = rgb(170, 210, 235), accent = rgb(255, 200, 120), tier = "theme" },
}

local TIER_BY_RARITY = {
	Common = "plain",
	Uncommon = "plain",
	Rare = "trim",
	Epic = "trim",
	Legendary = "shine",
	Relic = "rune",
	Mythic = "mythic",
	Secret = "secret",
}

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

-- Builds a full style from a few colours: slot / tile are the wood darker / lighter, the tile edge is the edge a little darker.
local function fill(base: { [string]: any }): { [string]: any }
	local wood, edge = base.wood, base.edge
	return {
		wood = wood,
		edge = edge,
		slot = mix(wood, Color3.new(0, 0, 0), 0.4),
		tile = mix(wood, Color3.new(1, 1, 1), 0.07),
		tileEdge = mix(edge, Color3.new(0, 0, 0), 0.25),
		accent = base.accent,
		tier = base.tier,
		sparkle = base.sparkle or base.accent,
		secret = base.secret,
		glow = base.glow or base.edge,
	}
end

-- A style for any skin from Config.Skins (`skin` = its table), or the default register when nil / not a cashier skin.
-- Not a hand-made one? Derived from the skin's own look: the body colour (frame) darkened, the trim / light as the edge and accent.
function CashierStyles.resolve(skin: { [string]: any }?): { [string]: any }
	if skin == nil or skin.kind ~= "Cashier" then
		return fill(CashierStyles.DEFAULT)
	end
	local hand = HAND[skin.id]
	if hand then
		return fill(hand)
	end
	local look = skin.look or {}
	local body = look.frame or look.color
	if typeof(body) ~= "Color3" then
		return fill(CashierStyles.DEFAULT)
	end
	local edge = if typeof(look.trim) == "Color3" then look.trim elseif typeof(look.light) == "Color3" then look.light else mix(body, Color3.new(1, 1, 1), 0.3)
	local accent = if typeof(look.light) == "Color3" then look.light elseif typeof(look.trim) == "Color3" then look.trim else CashierStyles.DEFAULT.accent
	local tier = TIER_BY_RARITY[skin.rarity] or "plain"
	if skin.pass ~= nil and tier ~= "mythic" then
		tier = "theme"
	end
	return fill({ wood = mix(body, Color3.new(0, 0, 0), 0.72), edge = edge, accent = accent, tier = tier })
end

return CashierStyles
