--!strict
-- BuildPaskoParkKit.luau: turns the imported Blender park kit (tools/blender/pasko_park.py -> Open Cloud asset 75699883307955,
-- inserted as ServerStorage.PaskoParkKit_Raw) into clean templates in ServerStorage.BayanParkKit.<Piece>.
-- Run in the Studio Command Bar (Edit mode) or through the Studio MCP. Safe to re-run: it rebuilds BayanParkKit from the raw kit.
-- Owner: Dev 1 (Ace) with Claude. docs/21_NPC_Life_v2.md section 2 + 8 (performance contract).
--
-- What it does
--   1. Straightens the kit: Blender +X (bench -> tree) becomes Roblox +X, the Blender front (-Y, where Kiosk_Sign hangs) becomes -Z.
--   2. Splits MeshParts by the name prefix before the first "_" (Tree_Needles -> Tree) into one Model per piece.
--   3. Colours / materials by the group name (MATERIALS below), anchors everything, turns off collision / query / touch for
--      decor, CollisionFidelity Box, RenderFidelity Automatic.
--   4. Gives every Model an invisible "Root" PrimaryPart at its bottom centre, facing -Z (front), so builders can PivotTo it.

local ServerStorage = game:GetService("ServerStorage")

local RAW = ServerStorage:FindFirstChild("PaskoParkKit_Raw")
assert(RAW, "insert asset 75699883307955 into ServerStorage as PaskoParkKit_Raw first")

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

-- group suffix (after the prefix) -> { colour, material }
local MATERIALS: { [string]: { Color3 | Enum.Material } } = {
	Wood = { hex("8A5A36"), Enum.Material.Wood }, Counter = { hex("7A4C2C"), Enum.Material.Wood }, Top = { hex("C99A62"), Enum.Material.Wood },
	Ledge = { hex("C99A62"), Enum.Material.Wood },
	Iron = { hex("2A2E35"), Enum.Material.Metal }, Gold = { hex("E3B23C"), Enum.Material.Metal }, Trim = { hex("E3B23C"), Enum.Material.Metal },
	Frame = { hex("E3B23C"), Enum.Material.Metal }, Brass = { hex("C89A3C"), Enum.Material.Metal }, Tassel = { hex("E3B23C"), Enum.Material.Metal },
	Centre = { hex("E3B23C"), Enum.Material.Metal }, Hook = { hex("E3B23C"), Enum.Material.Metal }, Slot = { hex("2A2E35"), Enum.Material.Metal },
	Glow = { hex("FFE3A0"), Enum.Material.Neon }, Stone = { hex("E6DCC6"), Enum.Material.Limestone }, Planter = { hex("EFE6D2"), Enum.Material.Marble },
	Roof = { hex("B5523B"), Enum.Material.SmoothPlastic }, Valance = { hex("F4EBD6"), Enum.Material.SmoothPlastic },
	Sign = { hex("F4EBD6"), Enum.Material.SmoothPlastic }, Face = { hex("EFE3C8"), Enum.Material.SmoothPlastic },
	Needles = { hex("1F5A3A"), Enum.Material.Grass }, Needles2 = { hex("2C7048"), Enum.Material.Grass }, Trunk = { hex("5A3B24"), Enum.Material.Wood },
	Bark = { hex("6B4A2E"), Enum.Material.Wood }, Leaf = { hex("3F7F3A"), Enum.Material.Grass }, Leaf2 = { hex("5E9C46"), Enum.Material.Grass },
	BaubleRed = { hex("C8323C"), Enum.Material.Glass }, BaubleGold = { hex("E3B23C"), Enum.Material.Metal }, BaubleWhite = { hex("F4F0E8"), Enum.Material.Glass },
	Core = { hex("C8323C"), Enum.Material.Neon }, Tail = { hex("C8323C"), Enum.Material.Fabric }, Bow = { hex("C8323C"), Enum.Material.Fabric },
	Berry = { hex("D23A3A"), Enum.Material.SmoothPlastic }, Wire = { hex("2A2E35"), Enum.Material.SmoothPlastic },
	PaperRed = { hex("C8323C"), Enum.Material.SmoothPlastic }, PaperGreen = { hex("2E7D4F"), Enum.Material.SmoothPlastic },
	PaperGold = { hex("E3B23C"), Enum.Material.SmoothPlastic }, PaperWhite = { hex("F4F0E8"), Enum.Material.SmoothPlastic },
	PaperBlue = { hex("3A6EA5"), Enum.Material.SmoothPlastic }, RibbonGold = { hex("E3B23C"), Enum.Material.Metal }, RibbonRed = { hex("B0242E"), Enum.Material.Fabric },
	Pot = { hex("8A3A2A"), Enum.Material.Slate }, Bract = { hex("D0283A"), Enum.Material.SmoothPlastic },
	Clay = { hex("A85A3A"), Enum.Material.Slate }, Cake = { hex("E8C27A"), Enum.Material.SmoothPlastic }, Bamboo = { hex("B89A5A"), Enum.Material.Wood },
	Purple = { hex("6B3A8A"), Enum.Material.SmoothPlastic }, Cup = { hex("FBF7EC"), Enum.Material.SmoothPlastic }, Choco = { hex("5A3322"), Enum.Material.SmoothPlastic },
}

local function meshParts(root: Instance): { MeshPart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("MeshPart") then
			table.insert(list, d)
		end
	end
	return list
end

-- names arrive as "<Group>" or "<Group>_mesh": strip the _mesh tail
local function groupName(p: MeshPart): string
	return (p.Name:gsub("_mesh$", ""))
end

local work = RAW:Clone()
for _, pkg in work:GetDescendants() do
	if pkg:IsA("PackageLink") then
		pkg:Destroy()
	end
end
local parts = meshParts(work)
local byGroup: { [string]: MeshPart } = {}
for _, p in parts do
	byGroup[groupName(p)] = p
end

-- 1. straighten. The importer MIRRORS Blender X, so a frame built from "bench -> tree" would be left-handed and leave every
-- part with an improper rotation (seen 2026-12-08: 88/88). Build a right-handed frame from the front only: -Z = the Kiosk_Sign side.
local kioskSign, kioskRoof, bench = byGroup.Kiosk_Sign, byGroup.Kiosk_Roof, byGroup.Bench_Wood
assert(kioskSign and kioskRoof and bench, "kit is missing Kiosk_Sign / Kiosk_Roof / Bench_Wood")
local front = Vector3.new(kioskSign.Position.X - kioskRoof.Position.X, 0, kioskSign.Position.Z - kioskRoof.Position.Z).Unit
local zAxis = -front
local xAxis = Vector3.yAxis:Cross(zAxis)
local kitFrame = CFrame.fromMatrix(bench.Position, xAxis, Vector3.yAxis, zAxis)
for _, p in parts do
	p.CFrame = kitFrame:ToObjectSpace(p.CFrame)
end
local mirrored = false

-- 2. split by prefix
local out = ServerStorage:FindFirstChild("BayanParkKit")
if out then
	out:Destroy()
end
local kit = Instance.new("Folder")
kit.Name = "BayanParkKit"
local models: { [string]: Model } = {}
for _, p in parts do
	local name = groupName(p)
	local prefix, suffix = name:match("^([^_]+)_(.+)$")
	assert(prefix and suffix, "bad part name " .. name)
	local m = models[prefix]
	if not m then
		m = Instance.new("Model")
		m.Name = prefix
		models[prefix] = m
	end
	p.Name = suffix
	local look = MATERIALS[suffix]
	if look then
		p.Color = look[1] :: Color3
		p.Material = look[2] :: Enum.Material
	else
		warn("[BuildPaskoParkKit] no material for", name)
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = suffix ~= "Glow"
	p.CollisionFidelity = Enum.CollisionFidelity.Box
	p.RenderFidelity = Enum.RenderFidelity.Automatic
	p.Parent = m
end

-- 3. a Root at each model's bottom centre (identity rotation: front = -Z)
for prefix, m in models do
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, s in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1),
				Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
				local w = p.CFrame:PointToWorldSpace(h * s)
				lo = lo:Min(w)
				hi = hi:Max(w)
			end
		end
	end
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	root.Parent = m
	m.PrimaryPart = root
	m:PivotTo(CFrame.new())
	m:SetAttribute("SizeStuds", hi - lo)
	m.Parent = kit
end
kit.Parent = ServerStorage
work:Destroy()
game:GetService("ChangeHistoryService"):SetWaypoint("Build BayanParkKit")
local names = {}
for n in models do
	table.insert(names, n)
end
table.sort(names)
return "BayanParkKit: " .. #names .. " pieces: " .. table.concat(names, ", ") .. (if mirrored then "  (MIRRORED: check)" else "")
