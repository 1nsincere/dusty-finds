-- WrapImportedCrates.luau (paste into Studio: View > Command Bar, in EDIT mode, then Enter)
-- Purpose: turns the imported late-game crates (assets/models/CratesLateGame.glb, built by tools/blender/crates.py) into box
-- templates in ReplicatedStorage.Assets.Boxes, like the six older crates: one Model per crate named by its boxModel
-- (Config/Crates), its coloured MeshParts named by part (the Blender "Body" part becomes "Shell"), materials by part
-- (Glow = Neon, metals = Metal, Glass = see-through Glass), all anchored, no collision, plus the invisible "Body" Part
-- (PrimaryPart) sized like Blender's BODY table: DiscoveryController stands boxes at the door by it.
-- Owner: Dev 3 (Sean), 2026-11-29. Safe to run twice: an existing template with the same name is replaced.
--
-- Steps: 1) Home > Import 3D > assets/models/CratesLateGame.glb > Import (a Model appears in Workspace).
--        2) Paste this whole file into the Command Bar and press Enter. 3) File > Save (or Publish).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- W, D, H of the body box per crate (tools/blender/crates.py BODY): Studio X = W, Y = H, Z = D
local BODY = {
	CrateRoyalAuction = Vector3.new(2.8, 1.6, 2.1),
	CrateClockwork = Vector3.new(2.6, 1.75, 2.2),
	CratePorcelain = Vector3.new(2.8, 1.45, 2.1),
	CrateGrandMuseum = Vector3.new(2.7, 1.7, 2.2),
	CrateSovereign = Vector3.new(3.0, 1.55, 2.2),
}

-- part colours (the Blender hexes) and materials
local COLORS = {
	CrateRoyalAuction = { Body = "6B1E2A", Grain = "571722", Gold = "D4A64A", Velvet = "8E1B2C", Paddle = "EBD9B0", Wood = "7A4A2A", Ink = "3A2418" },
	CrateClockwork = { Body = "6E4A2A", Plank = "4E3220", Brass = "C89B4A", Face = "F4ECD8", Ink = "2B1A12", Glass = "D8EEF2" },
	CratePorcelain = { Body = "F6F6F2", Blue = "2F4FA8", Silver = "C9CCD2", Jade = "3E8F6A", Silk = "A8285A" },
	CrateGrandMuseum = { Body = "EDE6DA", Vein = "BFB4A6", Rose = "D9A08A", Gold = "F2C14E", Velvet = "3A2050", Jewel = "C8324A", Ink = "4A2E22", Glass = "D8EEF2" },
	CrateSovereign = { Body = "1E2747", Gold = "F2C14E", GoldDark = "C99A2E", Strap = "5A3A22", Jewel = "1F7A4F", Glow = "FFF2CC" },
}
local METAL = { Gold = true, GoldDark = true, Brass = true, Silver = true, Rose = true }

local assets = ReplicatedStorage:FindFirstChild("Assets")
local boxes = assets and assets:FindFirstChild("Boxes")
assert(boxes, "ReplicatedStorage.Assets.Boxes is missing")

local done = {}
for crateId, size in BODY do
	-- the imported crate: a Model (or Folder) named crateId anywhere in Workspace
	local source = workspace:FindFirstChild(crateId, true)
	if source == nil then
		warn("[WrapImportedCrates] not found in Workspace (import CratesLateGame.glb first): " .. crateId)
		continue
	end
	local parts = {}
	for _, d in source:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	-- where the crate stands: under the body part (Blender "Body" = "<crateId>_Body"), centred on it
	-- the importer names parts "<crateId>_<Part>_mesh" (inside a "<crateId>_<Part>" model); older imports "<crateId>_<Part>"
	local function partName(p: BasePart): string
		local n = string.gsub(p.Name, "^" .. crateId .. "_", "")
		n = string.gsub(n, "_mesh$", "")
		n = string.gsub(n, "_%d+$", "")
		return n
	end
	local shell
	for _, p in parts do
		if partName(p) == "Body" then
			shell = p
		end
	end
	assert(shell, crateId .. ": no Body part in the import")
	local bottom = shell.Position - Vector3.new(0, shell.Size.Y / 2, 0)

	local old = boxes:FindFirstChild(crateId)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = crateId
	for _, p in parts do
		local kind = partName(p)
		p.Name = if kind == "Body" then "Shell" else kind
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = true
		local hex = COLORS[crateId][kind]
		if hex then
			p.Color = Color3.fromHex(hex)
		end
		p.Material = if kind == "Glow" then Enum.Material.Neon
			elseif kind == "Glass" then Enum.Material.Glass
			elseif METAL[kind] then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		p.Transparency = if kind == "Glass" then 0.6 else 0
		p.Parent = model
	end
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = size
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = false
	body.CFrame = CFrame.new(bottom + Vector3.new(0, size.Y / 2, 0)) * shell.CFrame.Rotation
	body.Parent = model
	model.PrimaryPart = body
	-- move the template to the origin with NO rotation, standing on y = 0, like the other crates: the importer turns the
	-- model by some angle, but in the body's own frame the front (Blender -Y) is -Z, which is how CrateEstate faces
	model:PivotTo(CFrame.new(0, size.Y / 2, 0))
	model.Parent = boxes
	table.insert(done, crateId)
end
-- the leftover imported model (only empty folders and the package link remain once every crate is moved out)
for _, name in { "CratesLateGameImport", "CratesLateGame", "Scene" } do
	local leftover = workspace:FindFirstChild(name)
	if leftover then
		local hasParts = false
		for _, d in leftover:GetDescendants() do
			if d:IsA("BasePart") then
				hasParts = true
			end
		end
		if not hasParts then
			leftover:Destroy()
		end
	end
end
game:GetService("ChangeHistoryService"):SetWaypoint("Wrap late-game crates into Assets.Boxes")
print("[WrapImportedCrates] made " .. #done .. " box templates: " .. table.concat(done, ", "))
print("[WrapImportedCrates] the empty imported model can be deleted from Workspace by hand; then File > Save")
