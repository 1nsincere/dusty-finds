-- Finishes.luau (ReplicatedStorage.Shared.Config.Finishes)
-- Purpose: the premium surface finishes of the Robux Premium tab (docs/12): neutral textures (colour + relief) that a premium paint
-- puts on the shell's TEXTURED meshes (walls, trim, accents) instead of the plain plaster / wood grain. The paint's colour still tints them.
-- Owner: Dev 1 (Ace). The KEYS are what Config.Paints (`finish = "pearl"`) points at; PlotTargets clones the ready-made SurfaceAppearance from
-- ReplicatedStorage.ShellTextures.<key> (Studio-only folder, NOT in Git: rebuild it from ShopU_Finishes.glb with the ids below, plus plaster / woodgrain /
-- shingle cloned from the shell meshes). Game scripts cannot read or write SurfaceAppearance maps, so the ids here are for building those holders.
-- Made by tools/blender/finishes.py, carried in ShopU_Finishes.glb (model asset 90201813870632 in the group; the importer turned the embedded
-- pictures into the image assets below). `color` / `normal` = rbxassetid:// of the image; "" = none: the paint then falls back to its plain colour.

local Finishes = {}

Finishes.BY_KEY = {
	pearl = { name = "Capiz Pearl", color = "rbxassetid://83814642518062", normal = "rbxassetid://96882086703188" },
	velvet = { name = "Velvet", color = "rbxassetid://109149259239874", normal = "rbxassetid://71509866101197" },
	brass = { name = "Brushed Brass", color = "rbxassetid://117557370364341", normal = "rbxassetid://72821453677544" },
	goldleaf = { name = "Gold Leaf", color = "rbxassetid://103973573824396", normal = "rbxassetid://95607204064174" },
	marblewall = { name = "Marble", color = "rbxassetid://101089368215727", normal = "rbxassetid://120654504922511" },
	-- Theme finishes (2026-12-03): made by tools/blender/finishes.py (DF_FINISH_KEYS=whitewash,banig -> ShopU_Finishes_New.glb). "" = not uploaded yet:
	-- the paint then keeps the plain tinted wall (PlotTargets). Fill in the ids after the upload, and add a ShellTextures.<key> holder in Studio.
	whitewash = { name = "Lime Whitewash", color = "rbxassetid://122440779843710", normal = "rbxassetid://75159477984689" },
	-- 2026-12-03 (Arcade / Cabin walls): made by tools/blender/finishes.py with DF_FINISH_KEYS=arcadegrid,logwall; uploaded and in ShellTextures (play-tested).
	arcadegrid = { name = "Neon Grid", color = "rbxassetid://92447930676442", normal = "rbxassetid://78903298069010" },
	logwall = { name = "Log Wall", color = "rbxassetid://74917508836900", normal = "rbxassetid://83233380367887" },
	banig = { name = "Banig Weave", color = "rbxassetid://82500883694423", normal = "rbxassetid://102310936859560" },
	-- 2026-12-05 skin-set theme walls (Config.Themes tier "skinset"): tools/blender/textures.py set_finish(), written by finishes.py with
	-- DF_FINISH_KEYS=gildedpanel,celestialstar,...; PNGs uploaded straight to Roblox (Studio MCP upload_image), holders in ShellTextures.
	gildedpanel = { name = "Gilded Panels", color = "rbxassetid://102238229959445", normal = "rbxassetid://114714492148166" },
	celestialstar = { name = "Celestial Stars", color = "rbxassetid://112449554317034", normal = "rbxassetid://115999202357321" },
	machucatile = { name = "Machuca Tiles", color = "rbxassetid://93271196533514", normal = "rbxassetid://94490514844982" },
	runestone = { name = "Rune Stone", color = "rbxassetid://105202151801841", normal = "rbxassetid://133008742526811" },
	hullplanks = { name = "Ship Hull", color = "rbxassetid://89306950594690", normal = "rbxassetid://135396705686146" },
	nebula = { name = "Nebula", color = "rbxassetid://106798500090633", normal = "rbxassetid://82171616626139" },
	sakura = { name = "Sakura Blossom", color = "rbxassetid://73817070001329", normal = "rbxassetid://88283294973260" },
	capiz = { name = "Capiz Window", color = "rbxassetid://85807858389905", normal = "rbxassetid://109650754693973" },
	dragonscale = { name = "Dragon Scale", color = "rbxassetid://121846575838762", normal = "rbxassetid://119318912816509" },
}

return Finishes
