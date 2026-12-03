-- Palettes.luau (ReplicatedStorage.Shared.Config.Palettes)
-- Purpose: the ROYGBIV colour families of the Paint Bar (2026-12-03). ONE table of hues x shades; Config.Paints turns it into real paints
-- (every kind: Wall / Floor / Trim / Accent) and Config.Themes turns it into 3 ready-made themes per family (Soft / Classic / Bold).
-- Tuning a shade or a price here restyles every paint and theme made from it. Looks only, never an advantage.
-- Owner: Dev 1 (Ace). Depends on: nothing (pure data + pure builders, no requires, so Paints and Themes can both use it).
-- Tiers (docs: the 2026-12-03 palette pitch): Everyday = Light / Classic / Deep (cheap cash), Deluxe = Pastel / Dark (dearer cash).
-- Signature (Robux, matched sets) and Luxe (Robux, textured) are NOT here yet: they are separate premium paints.

local Palettes = {}

-- name: Filipino-flavoured family names. hue 0-1 (HSV). satMul / valMul bend a family (neutrals are pale or grey).
Palettes.HUES = {
	{ key = "Gumamela", name = "Gumamela", color = "Red", hue = 0.00 },
	{ key = "Dalandan", name = "Dalandan", color = "Orange", hue = 0.07 },
	{ key = "Langka", name = "Langka", color = "Yellow", hue = 0.13 },
	{ key = "Pandan", name = "Pandan", color = "Green", hue = 0.33 },
	{ key = "Dagat", name = "Dagat", color = "Blue", hue = 0.57 },
	{ key = "Anyil", name = "Anyil", color = "Indigo", hue = 0.67 },
	{ key = "Ube", name = "Ube", color = "Violet", hue = 0.77 },
	-- neutrals: balance the bold families (trim in particular)
	{ key = "Bigas", name = "Bigas", color = "Cream", hue = 0.11, satMul = 0.4 },
	{ key = "Bato", name = "Bato", color = "Stone", hue = 0.60, satMul = 0.07 },
	{ key = "Kape", name = "Kape", color = "Coffee", hue = 0.07, satMul = 0.8, valMul = 0.82 },
}
Palettes.NEUTRALS = { Bigas = true, Bato = true, Kape = true }

-- s / v are HSV; tier is who can have it
Palettes.SHADES = {
	{ key = "Pastel", s = 0.20, v = 0.97, tier = "Deluxe" },
	{ key = "Light", s = 0.40, v = 0.95, tier = "Everyday" },
	{ key = "Classic", s = 0.62, v = 0.86, tier = "Everyday" },
	{ key = "Deep", s = 0.72, v = 0.62, tier = "Everyday" },
	{ key = "Dark", s = 0.68, v = 0.36, tier = "Deluxe" },
}

-- per kind: how the colour bends (walls softer, accents bolder, floors a touch darker) and the cash price per tier
Palettes.KINDS = {
	Wall = { sat = 0.85, val = 1.0, price = { Everyday = 600, Deluxe = 1300 } },
	Floor = { sat = 0.8, val = 0.85, price = { Everyday = 800, Deluxe = 1700 } },
	Trim = { sat = 0.75, val = 1.0, price = { Everyday = 500, Deluxe = 1100 } },
	Accent = { sat = 1.0, val = 1.0, price = { Everyday = 600, Deluxe = 1300 } },
}
-- floors: the shade picks the material (the tint shows through it). Polished marble when light, stained planks in the middle, slate when dark.
Palettes.FLOOR_MATERIAL = { Pastel = "Marble", Light = "Marble", Classic = "WoodPlanks", Deep = "WoodPlanks", Dark = "Slate" }

Palettes.KIND_ORDER = { "Wall", "Floor", "Trim", "Accent" }

function Palettes.id(kind: string, hueKey: string, shadeKey: string): string
	return "Pal" .. kind .. hueKey .. shadeKey
end

function Palettes.color(hue: any, shade: any, kind: any): Color3
	local s = math.clamp(shade.s * (hue.satMul or 1) * kind.sat, 0, 1)
	local v = math.clamp(shade.v * (hue.valMul or 1) * kind.val, 0, 1)
	return Color3.fromHSV(hue.hue, s, v)
end

-- The paints (same shape as the hand-written ones in Config.Paints.LIST).
function Palettes.paints(): { any }
	local list = {}
	for _, hue in Palettes.HUES do
		for _, shade in Palettes.SHADES do
			for _, kindName in Palettes.KIND_ORDER do
				local kind = Palettes.KINDS[kindName]
				table.insert(list, {
					id = Palettes.id(kindName, hue.key, shade.key),
					name = `{hue.name} {shade.key} {kindName}`,
					kind = kindName,
					price = kind.price[shade.tier],
					color = Palettes.color(hue, shade, kind),
					material = if kindName == "Floor" then Enum.Material[Palettes.FLOOR_MATERIAL[shade.key]] else nil,
					palette = hue.key, tier = shade.tier,
				})
			end
		end
	end
	return list
end

-- ===== Signature sets (Robux): four matched paints, a designer look. Each part may carry a finish (Config.Finishes) or a material.
-- Sold one by one or as a set (Config.Monetization), cosmetic only. `color` = {r, g, b}. Paint ids: <Kind>Prem<Key>, product ids: Paint<paintId>. =====
Palettes.SIGNATURE_PART_PRICE = 39
Palettes.SIGNATURE = {
	{ key = "RoseGold", name = "Rose Gold", price = 149, blurb = "Blush pearl walls, a cream marble floor, gold-leaf trim and a rose brass accent.",
		Wall = { { 232, 178, 170 }, finish = "pearl" }, Floor = { { 246, 234, 228 }, material = "Marble" },
		Trim = { { 238, 200, 154 }, finish = "goldleaf" }, Accent = { { 206, 138, 118 }, finish = "brass" } },
	{ key = "MidnightJade", name = "Midnight Jade", price = 169, blurb = "Deep jade velvet walls, a dark granite floor, brass trim and a gold-leaf accent.",
		Wall = { { 28, 78, 72 }, finish = "velvet" }, Floor = { { 46, 58, 60 }, material = "Granite" },
		Trim = { { 204, 170, 98 }, finish = "brass" }, Accent = { { 228, 192, 104 }, finish = "goldleaf" } },
	{ key = "RoyalPlum", name = "Royal Plum", price = 169, blurb = "Plum velvet walls, a dark marble floor, gold-leaf trim and a pearl accent.",
		Wall = { { 96, 50, 112 }, finish = "velvet" }, Floor = { { 74, 56, 86 }, material = "Marble" },
		Trim = { { 236, 200, 120 }, finish = "goldleaf" }, Accent = { { 226, 208, 240 }, finish = "pearl" } },
}

function Palettes.signaturePaints(): { any }
	local list = {}
	for _, set in Palettes.SIGNATURE do
		for _, kindName in Palettes.KIND_ORDER do
			local part = set[kindName]
			table.insert(list, {
				id = `{kindName}Prem{set.key}`, name = `{set.name} {kindName}`, kind = kindName, price = 1,
				color = Color3.fromRGB(part[1][1], part[1][2], part[1][3]),
				finish = part.finish, material = if part.material then Enum.Material[part.material] else nil,
				premium = true, product = `Paint{kindName}Prem{set.key}`, signature = set.key,
			})
		end
	end
	return list
end

-- Three themes per colour family (neutrals get none: they are the trims): Soft = airy, Classic = balanced, Bold = rich.
-- looks = { kind -> { hue key, shade key } }. Trim is always a cream shade so the edges read (the contrast guard also helps).
local VARIANTS = {
	{ key = "Soft", note = "airy and light", Wall = "Pastel", Floor = "Light", Trim = "Pastel", Accent = "Classic" },
	{ key = "Classic", note = "balanced and warm", Wall = "Light", Floor = "Deep", Trim = "Light", Accent = "Deep" },
	{ key = "Bold", note = "rich and dramatic", Wall = "Classic", Floor = "Dark", Trim = "Pastel", Accent = "Pastel" },
}

function Palettes.themes(): { any }
	local list = {}
	for _, hue in Palettes.HUES do
		if not Palettes.NEUTRALS[hue.key] then
			for _, v in VARIANTS do
				table.insert(list, {
					id = `{hue.key}{v.key}`,
					name = `{hue.name} {v.key}`,
					tier = "cash",
					note = `{hue.color}, {v.note}.`,
					palette = hue.key,
					looks = {
						Wall = Palettes.id("Wall", hue.key, v.Wall),
						Floor = Palettes.id("Floor", hue.key, v.Floor),
						Trim = Palettes.id("Trim", "Bigas", v.Trim),
						Accent = Palettes.id("Accent", hue.key, v.Accent),
					},
				})
			end
		end
	end
	return list
end

return Palettes
