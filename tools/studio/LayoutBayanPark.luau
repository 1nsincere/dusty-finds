-- LayoutBayanPark.luau: places the Bayan Life park on the canal-town island from ServerStorage.BayanParkKit (BuildPaskoParkKit.luau).
-- Run in Studio (Edit) via the Command Bar or the Studio MCP. Re-runnable: it clears what it built before and builds again.
-- Owner: Dev 1 (Ace) with Claude. docs/21_NPC_Life_v2.md section 2 (park) + 8 (performance).
--
-- Result in Workspace.CanalTownWow:
--   BayanPark            (Folder, all year)  Benches, Kiosks, Arches, Lamps, ShadeTrees, ChismisBoard, Poinsettias(base colours)
--   BayanPark.Pasko      (Folder, attribute Season = "Pasko")  arch parols, lamp wreaths, tree lights, kiosk goods, gift pile stages
--   ChristmasTree        (Model, attribute Season = "Pasko")   the hero tree + twinkle bulbs (ChristmasController finds it by name)
--   ChristmasParol       (Model, attribute Season = "Pasko")   the parol on top of the tree
-- Slots carry attributes the game code reads: Kiosk Stall = "Bibingka"..., GiftPile Stage = 1..3, Bench Seat parts for sitting NPCs,
-- TownPoint attributes are NOT set here (Config/TownPoints is the source of truth for NPC stops).
-- Removes (all backed up in ServerStorage.ParkBackup_20261208): the old ChristmasTree, Park.Lamp/Bulb posts, ParkDecor Bed/Bloom balls.

local ServerStorage = game:GetService("ServerStorage")
local KIT = ServerStorage:WaitForChild("BayanParkKit")
local town = workspace:WaitForChild("CanalTownWow")
local park = town:WaitForChild("Park")
assert(ServerStorage:FindFirstChild("ParkBackup_20261208"), "back up the park first")

local C = Vector3.new(-80, 0, 0) -- island centre (x, z)
local WARM = { Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 244, 214), Color3.fromRGB(120, 210, 140) }
local TREE_TIERS = { -- same table as tools/blender/pasko_park.py (z of the rim, rim radius, height)
	{ 3.2, 9.0 }, { 7.4, 7.9 }, { 11.3, 6.8 }, { 15.0, 5.7 }, { 18.5, 4.6 }, { 21.8, 3.5 }, { 24.8, 2.4 },
}
local TIPS = 14

-- clear an earlier run + the old pieces
for _, n in { "BayanPark", "ChristmasTree", "ChristmasParol" } do
	local old = town:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end
for _, p in park:GetChildren() do
	if p.Name == "Lamp" or p.Name == "Bulb" then
		p:Destroy()
	end
end
local decor = town:FindFirstChild("ParkDecor")
if decor then
	for _, p in decor:GetChildren() do
		if p.Name == "Bed" or p.Name == "Bloom" then
			p:Destroy()
		end
	end
end

local root = Instance.new("Folder")
root.Name = "BayanPark"
local pasko = Instance.new("Folder")
pasko.Name = "Pasko"
pasko:SetAttribute("Season", "Pasko")
pasko.Parent = root

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { park }
local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -120, 0), params)
	return if hit then hit.Position.Y else 18.3
end

-- a point at (radius, angle in degrees) round the centre, standing on the ground
local function polar(r: number, deg: number): Vector3
	local a = math.rad(deg)
	local x, z = C.X + math.cos(a) * r, C.Z + math.sin(a) * r
	return Vector3.new(x, groundY(x, z), z)
end

local function place(piece: string, cf: CFrame, parent: Instance, name: string?): Model
	local m = (KIT:FindFirstChild(piece) :: Model):Clone()
	m.Name = name or piece
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- face the front (-Z) toward a point
local function facing(pos: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(pos, Vector3.new(target.X, pos.Y, target.Z))
end

local function light(part: BasePart, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = part
end

local function sign(part: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.6
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.fromRGB(120, 44, 32)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = t
	t.Parent = gui
	gui.Parent = part
end

local centre = polar(0, 0)

-- ===== the hero tree (Pasko) =====
local tree = place("Tree", CFrame.new(centre), town, "ChristmasTree")
tree:SetAttribute("Season", "Pasko")
for i, tier in TREE_TIERS do
	local z, R = tier[1], tier[2]
	local phase = (i - 1) * 0.7
	for s = 0, TIPS - 1 do
		if (s + (i - 1)) % 2 == 1 then -- the tips without a bauble get a twinkle bulb
			local th = (2 * math.pi * s - phase) / TIPS
			local rr = R * 1.12
			local b = Instance.new("Part")
			b.Name = "Bulb"
			b.Shape = Enum.PartType.Ball
			b.Size = Vector3.new(0.55, 0.55, 0.55)
			b.Material = Enum.Material.Neon
			b.Color = WARM[(s + i) % #WARM + 1]
			b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
			b.CFrame = CFrame.new(centre + Vector3.new(-math.cos(th) * rr, z - 0.7, math.sin(th) * rr))
			b.Parent = tree
		end
	end
end
tree:ScaleTo(1.25) -- the landmark: bigger than the kit size, scaled round its bottom centre (bulbs included)
local treeTop = centre.Y + 31 * 1.25
local parol = place("Parol", CFrame.new(centre.X, treeTop - 3.6, centre.Z), town, "ChristmasParol")
parol:SetAttribute("Season", "Pasko")

-- ===== benches round the plaza, facing the tree =====
local benches = Instance.new("Folder")
benches.Name = "Benches"
benches.Parent = root
-- 2026-12-08: not an even ring of 8 any more. Pairs angled at each other (chatting), singles, two facing OUT to the water.
-- { degrees, radius, turn away from "face the tree" in degrees }
local BENCHES = {
	{ 38, 22, 16 }, { 53, 22.5, -16 }, -- a pair by the Bibingka kiosk
	{ 106, 21, 22 }, { 129, 21.5, -20 }, -- a pair by the Chismis Board
	{ 161, 26.5, 180 }, -- alone, looking at the water
	{ 226, 20.5, 6 }, -- facing the tree
	{ 317, 22, -8 },
	{ 337, 27, 172 }, -- looking out over the canal
}
for k, spec in BENCHES do
	local pos = polar(spec[2], spec[1])
	local b = place("Bench", facing(pos, centre) * CFrame.Angles(0, math.rad(spec[3]), 0), benches, "Bench" .. k)
	-- a real Seat so players (and the NPC sit activity) can sit; invisible, on the slats
	local seat = Instance.new("Seat")
	seat.Name = "Seat"
	seat.Size = Vector3.new(5.6, 0.3, 1.6)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CFrame = b:GetPivot() * CFrame.new(0, 1.65, 0.05)
	seat.Parent = b
end

-- ===== plaza lamps on the diagonals (one PointLight each: docs/21 section 8) + Pasko wreaths =====
local lamps = Instance.new("Folder")
lamps.Name = "Lamps"
lamps.Parent = root
for k = 0, 3 do
	local deg = 45 + k * 90
	local pos = polar(23, deg)
	local lamp = place("Lamp", facing(pos, centre) * CFrame.Angles(0, math.rad(90), 0), lamps, "Lamp" .. (k + 1))
	light(lamp:FindFirstChild("Glow") :: BasePart, 18, 0.9, Color3.fromRGB(255, 214, 150))
	-- wreath on the post, facing the plaza
	place("Wreath", facing(pos, centre) * CFrame.new(0, 2.6, -0.3), pasko, "LampWreath" .. (k + 1))
end

-- ===== bridge gateways + a small parol under each (Pasko) =====
local arches = Instance.new("Folder")
arches.Name = "Arches"
arches.Parent = root
for k = 0, 3 do
	local deg = k * 90
	local pos = polar(33.5, deg)
	local arch = place("Arch", facing(pos, centre) * CFrame.Angles(0, 0, 0), arches, "Arch" .. (k + 1))
	local hook = arch:FindFirstChild("Hook") :: BasePart
	local p = place("ParolSmall", CFrame.new(hook.Position - Vector3.new(0, 3.2, 0)) * (facing(pos, centre) - facing(pos, centre).Position), pasko, "ArchParol" .. (k + 1))
	light(p:FindFirstChild("Glow") :: BasePart, 14, 0.8, Color3.fromRGB(255, 200, 140))
end

-- ===== kiosks (all year) + their Pasko goods =====
local kiosks = Instance.new("Folder")
kiosks.Name = "Kiosks"
kiosks.Parent = root
local STALLS = {
	{ deg = 30, turn = 12, stall = "Bibingka", label = "BIBINGKA", goods = { "Bibingka" } },
	{ deg = 210, turn = -10, stall = "PutoTsokolate", label = "PUTO & TSOKOLATE", goods = { "PutoBumbong", "Tsokolate" } },
	{ deg = 300, turn = 7, stall = "Pamasko", label = "PAMASKO", goods = { "Pamasko" } },
}
for _, s in STALLS do
	local pos = polar(31, s.deg)
	local k = place("Kiosk", facing(pos, centre) * CFrame.Angles(0, math.rad(s.turn or 0), 0), kiosks, "Kiosk_" .. s.stall)
	k:SetAttribute("Stall", s.stall)
	sign(k:FindFirstChild("Sign") :: BasePart, s.label)
	local n = #s.goods
	for i, g in s.goods do
		local off = (i - (n + 1) / 2) * 3
		place(g, k:GetPivot() * CFrame.new(off, 3.2, -1.7), pasko, g .. "Goods")
	end
end

-- ===== shade trees (all year) + their fairy lights (Pasko) =====
local trees = Instance.new("Folder")
trees.Name = "ShadeTrees"
trees.Parent = root
-- 2026-12-08: different sizes and spacing so they read as grown, not stamped. { degrees, radius, scale }
for i, spec in { { 66, 33, 1.12 }, { 146, 30.5, 0.88 }, { 236, 33.5, 1.18 }, { 326, 31, 0.95 } } do
	local deg = spec[1]
	local pos = polar(spec[2], deg)
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(deg * 7 % 360), 0)
	local tree = place("ShadeTree", cf, trees, "ShadeTree" .. i)
	tree:ScaleTo(spec[3])
	-- the strands' kit root is their bottom, 9.25 up the tree (scaled with it)
	local strands = place("TreeLights", cf * CFrame.new(0, 9.25 * spec[3], 0), pasko, "ShadeTreeLights" .. i)
	strands:ScaleTo(spec[3])
end

-- ===== the Chismis Board (all year): the SurfaceGui is filled by the game code later =====
local board = place("Board", facing(polar(31, 118), centre), root, "ChismisBoard")
board:SetAttribute("Slot", "ChismisBoard")

-- ===== poinsettias framing the four plaza entrances (Pasko) =====
for k = 0, 3 do
	for _, side in { -9, 9 } do
		local pos = polar(24.5, k * 90 + side)
		place("Poinsettia", CFrame.new(pos), pasko, "Poinsettia")
	end
end

-- ===== the gift pile round the planter, three stages (Bayanihan Drive shows 2 and 3 later) =====
for stage, deg in { 250, 20, 130 } do
	local pos = polar(16.5, deg) -- just outside the scaled planter (radius ~13.3)
	local g = place("GiftS" .. stage, facing(pos, centre), pasko, "GiftPile" .. stage)
	g:SetAttribute("Stage", stage)
	if stage > 1 then
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Root" then
				d:SetAttribute("ShownTransparency", d.Transparency)
				d.Transparency = 1
			end
		end
	end
end

root:SetAttribute("BayanPark", true)
root.Parent = town
park:SetAttribute("BayanPark", true)
game:GetService("ChangeHistoryService"):SetWaypoint("Layout Bayan park")

local n = 0
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "Bayan park laid out: " .. n .. " parts (+ tree " .. #tree:GetChildren() .. ")"
