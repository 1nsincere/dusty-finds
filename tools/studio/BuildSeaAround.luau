-- BuildSeaAround.luau (Studio command bar / MCP, Edit mode)
-- Puts the sea all around the town (terrain water), a stone quay wall with an invisible barrier along the edge, removes the
-- grass / floor showing under the water by the pier, and builds a view to watch from the pier (islets, lighthouse, boats).
-- Re-run safe: rebuilds CanalTownWow.Sea. Undo: Ctrl+Z, or fill the ring with Air and delete that folder.

local town = workspace.CanalTownWow
local terrain = workspace.Terrain

local old = town:FindFirstChild("Sea")
if old then old:Destroy() end
local sea = Instance.new("Folder")
sea.Name = "Sea"
sea.Parent = town

local function box(parent, name, x0, x1, y0, y1, z0, z1, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
	p.Position = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	p.Color = color
	p.Material = material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function fill(x0, x1, y0, y1, z0, z1, material)
	terrain:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, y1 - y0, z1 - z0), material)
end

-- ===== 1. water ring (same depth as the lagoon: bed -20, surface 4) =====
local OUT = 900
local W, E, N, S = -332, 332, -400, 300 -- town edges (N = pier side, -Z)
local rects = {
	{ W - OUT, E + OUT, N - OUT, N }, -- pier side
	{ W - OUT, W, N, S }, -- west
	{ E, E + OUT, N, S }, -- east
	{ W - OUT, -112, S, 316 }, -- south, leaving room for the warehouse that overhangs
	{ 12, E + OUT, S, 316 },
	{ W - OUT, E + OUT, 316, 316 + OUT },
}
for _, r in rects do
	local x = r[1]
	while x < r[2] do
		local x1 = math.min(x + 256, r[2])
		fill(x, x1, -20, -16, r[3], r[4], Enum.Material.Sand)
		fill(x, x1, -16, 4, r[3], r[4], Enum.Material.Water)
		x = x1
		task.wait()
	end
end

-- ===== 2. no more grass / floor under the lagoon =====
local STONE, CAP = Color3.fromRGB(214, 203, 180), Color3.fromRGB(233, 225, 205)
local south = town.Ground.South
south.Size = Vector3.new(264, south.Size.Y, 116) -- x -212..52, z -361..-245
south.Position = Vector3.new(-80, south.Position.Y, -303)
local base = workspace.Baseplate
base.Size = Vector3.new(660, base.Size.Y, 661) -- z -361..300
base.Position = Vector3.new(0, base.Position.Y, -30.5)
for _, side in { { -330, -140 }, { 40, 330 } } do
	box(sea, "QuayBase", side[1], side[2], -14, 0, -400, -361, base.Color, base.Material)
end
for _, side in { { -212, -140 }, { 40, 52 } } do
	box(sea, "QuayGrass", side[1], side[2], 0, south.Size.Y, -400, -361, south.Color, south.Material)
end
fill(-140, 40, -20, -16, -400, -361, Enum.Material.Sand)
fill(-140, 40, -16, 4, -400, -361, Enum.Material.Water)

-- ===== 3. quay wall + invisible barrier around the edge =====
local function wall(x0, x1, z0, z1)
	box(sea, "QuayWall", x0, x1, -16, 4.6, z0, z1, STONE, Enum.Material.Limestone)
	box(sea, "QuayCap", x0 - 0.3, x1 + 0.3, 4.6, 5.1, z0 - 0.3, z1 + 0.3, CAP, Enum.Material.Limestone)
	local b = box(sea, "Barrier", x0, x1, 5.1, 32, z0, z1, CAP, Enum.Material.SmoothPlastic)
	b.Transparency, b.CanQuery, b.CastShadow = 1, false, false
end
wall(-332, -330, -400, 300) -- west
wall(330, 332, -400, 300) -- east
wall(-332, -140, -402, -400) -- pier side, left of the lagoon
wall(40, 332, -402, -400)
wall(-142, -140, -400, -361) -- lagoon sides
wall(40, 42, -400, -361)
wall(-332, -110, 300, 302) -- south
wall(10, 332, 300, 302)

-- ===== 4. the view from the pier =====
local view = Instance.new("Model")
view.Name = "PierView"
view.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- small, and must be visible from far away
view.Parent = sea

local rng = Random.new(7)
local function islet(x, z, radius, height)
	terrain:FillCylinder(CFrame.new(x, -6, z), 24, radius * 1.15, Enum.Material.Sand)
	for i = 1, 5 do
		local ox, oz = rng:NextNumber(-radius, radius) * 0.45, rng:NextNumber(-radius, radius) * 0.45
		local r = if i == 1 then radius * 0.8 else radius * rng:NextNumber(0.35, 0.55)
		terrain:FillBall(Vector3.new(x + ox, height - r, z + oz), r, if i % 3 == 0 then Enum.Material.Rock else Enum.Material.Grass)
	end
end
islet(-190, -610, 46, 22) -- lighthouse islet
islet(70, -700, 70, 40)
islet(260, -640, 38, 18)
islet(-420, -820, 120, 75) -- far hills
islet(-60, -960, 150, 95)
islet(380, -900, 130, 70)

local function cyl(name, pos, radius, h, color, material)
	local p = box(view, name, 0, h, 0, radius * 2, 0, radius * 2, color, material)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	return p
end
local WHITE, RED = Color3.fromRGB(244, 239, 228), Color3.fromRGB(196, 74, 58)
local foot = Vector3.new(-190, 18, -610)
for i = 0, 4 do
	cyl("Tower", foot + Vector3.new(0, i * 9, 0), 7 - i * 0.7, 9, if i % 2 == 0 then WHITE else RED, Enum.Material.SmoothPlastic)
end
cyl("Balcony", foot + Vector3.new(0, 45, 0), 5.5, 1, Color3.fromRGB(60, 56, 52), Enum.Material.Metal)
local lamp = cyl("Lamp", foot + Vector3.new(0, 46, 0), 3, 4, Color3.fromRGB(255, 226, 150), Enum.Material.Neon)
local light = Instance.new("PointLight")
light.Color, light.Range, light.Brightness, light.Shadows = lamp.Color, 40, 2, false
light.Parent = lamp
cyl("Roof", foot + Vector3.new(0, 50, 0), 4, 1.5, RED, Enum.Material.SmoothPlastic)
cyl("Tip", foot + Vector3.new(0, 51.5, 0), 1.5, 3, RED, Enum.Material.SmoothPlastic)

local SAILS = { WHITE, Color3.fromRGB(235, 138, 90), Color3.fromRGB(240, 205, 110), WHITE, Color3.fromRGB(120, 180, 190) }
local spots = { { -120, -470, 25 }, { -10, -520, -40 }, { 90, -465, 70 }, { -260, -540, 110 }, { 170, -560, -15 } }
for i, s in spots do
	local at = CFrame.new(s[1], 4, s[2]) * CFrame.Angles(0, math.rad(s[3]), 0)
	local function piece(class, name, size, offset, color, material)
		local p = Instance.new(class)
		p.Name, p.Size, p.Anchored, p.Color, p.Material = name, size, true, color, material
		p.CFrame = at * offset
		p.CanCollide, p.CastShadow = false, false
		p.Parent = view
		return p
	end
	local wood = Color3.fromRGB(120, 78, 52)
	piece("Part", "Hull", Vector3.new(5, 2.2, 11), CFrame.new(0, 0.6, 0), wood, Enum.Material.WoodPlanks)
	piece("WedgePart", "Bow", Vector3.new(5, 2.2, 4), CFrame.new(0, 0.6, -7.5) * CFrame.Angles(0, 0, math.rad(180)), wood, Enum.Material.WoodPlanks)
	piece("Part", "Mast", Vector3.new(0.5, 15, 0.5), CFrame.new(0, 9, -0.5), wood, Enum.Material.Wood)
	piece("WedgePart", "MainSail", Vector3.new(0.2, 12, 6), CFrame.new(0, 9.5, 2.8), SAILS[i], Enum.Material.Fabric)
	piece("WedgePart", "FrontSail", Vector3.new(0.2, 9, 4), CFrame.new(0, 8, -2.8) * CFrame.Angles(0, math.rad(180), 0), SAILS[i], Enum.Material.Fabric)
end

-- ===== 5. a bench at the end of each pier, facing the sea =====
for _, x in { -120, -80, -10 } do
	local wood = Color3.fromRGB(140, 94, 60)
	local seat = Instance.new("Seat")
	seat.Name, seat.Size, seat.Anchored, seat.Color, seat.Material = "ViewSeat", Vector3.new(5, 0.4, 1.8), true, wood, Enum.Material.WoodPlanks
	seat.CFrame = CFrame.new(x, 6.5, -389) -- LookVector -Z = out to sea
	seat.Parent = sea
	box(sea, "ViewBack", x - 2.5, x + 2.5, 7.1, 8.7, -388.1, -387.7, wood, Enum.Material.WoodPlanks)
	for _, dx in { -2.1, 2.1 } do
		box(sea, "ViewLeg", x + dx - 0.2, x + dx + 0.2, 5.1, 6.3, -389.7, -388.3, Color3.fromRGB(54, 50, 46), Enum.Material.Metal)
	end
end

-- water look (global: canals too)
terrain.WaterColor = Color3.fromRGB(24, 104, 128)
terrain.WaterTransparency, terrain.WaterReflectance = 0.25, 0.45
terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.18, 12

game:GetService("ChangeHistoryService"):SetWaypoint("Sea around town")
return "sea built: " .. #sea:GetDescendants() .. " instances"
