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
}

return Finishes
