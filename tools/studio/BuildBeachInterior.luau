-- BuildBeachInterior.luau: the Beach House indoor decor (theme interior pilot). Studio EDIT mode, Command Bar, then File > Save.
-- Builds Plot<n>.ThemeInterior.Decor_Beach: Models tagged ShowWithWall = "WallBeach" (+ NeedsRoom for the expansion rooms);
-- SeasonService shows them. Hidden when built. No collision. Re-running moves the old folder to ServerStorage.DecorArchive.
-- Coordinates are plot-local (Floor centre). Ground floor y 0.7 / ceiling 17.3; upstairs floor 18.5; walls x +-27; back room z 29..60.
-- Owner: Dev 1 (Ace). Studio-only tool, never runs in the game.

local ServerStorage = game:GetService("ServerStorage")
local plots = workspace.Plots
local base = plots.Plot1
local origin = base.Floor.CFrame
local M = Enum.Material
local C = Color3.fromRGB
local V = Vector3.new
local VERT = CFrame.Angles(0, 0, math.rad(90))
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder

local WHITE, TEAL, CORAL = C(244, 238, 224), C(40, 140, 140), C(224, 104, 84)
local DRIFT, ROPE, RATTAN = C(176, 152, 120), C(206, 178, 128), C(190, 136, 74)
local SHELL, SAND, LEAF, GLOW = C(250, 214, 200), C(222, 196, 146), C(58, 128, 70), C(255, 214, 150)

local models = {}
local function model(name, room)
	local m = { name = name, room = room, parts = {} }
	table.insert(models, m)
	return m
end

local function add(m, size, cf, color, mat, shape, light)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size, p.CFrame, p.Color, p.Material = size, origin * cf, color, mat or M.SmoothPlastic
	if light then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows, l.Enabled = GLOW, light[1], light[2], false, false
		l.Parent = p
	end
	table.insert(m.parts, p)
	return p
end

-- a straight bar (rope, pole, plank) between two points
local function bar(m, a, b, thick, color, mat)
	add(m, V(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
end

local function swag(m, a, b, sag, thick, color, mat)
	local last = a
	for i = 1, 6 do
		local t = i / 6
		local pt = a:Lerp(b, t) - V(0, sag * (1 - (2 * t - 1) ^ 2), 0)
		bar(m, last, pt, thick, color, mat)
		last = pt
	end
end

-- a diamond-mesh fishing net on a wall. at(u, v) turns wall coordinates into plot-local points
local function net(m, at, width, height)
	local step = 1.4
	for k = -height, width, step do
		local u0, v0 = math.max(k, 0), math.max(-k, 0)
		local len = math.min(width - u0, height - v0)
		if len > 0.2 then
			bar(m, at(u0, v0), at(u0 + len, v0 + len), 0.09, ROPE, M.Fabric)
			bar(m, at(width - u0, v0), at(width - u0 - len, v0 + len), 0.09, ROPE, M.Fabric)
		end
	end
	bar(m, at(-0.4, height), at(width + 0.4, height), 0.35, DRIFT, M.Wood)
end

local function starfish(m, at, u, v, r, color)
	for k = 0, 4 do
		local a = math.rad(90 + k * 72)
		bar(m, at(u, v), at(u + math.cos(a) * r, v + math.sin(a) * r), r * 0.32, color)
	end
end

-- a lifebuoy flat on a wall: a ring of short bars in alternating colours
local function buoy(m, at, u, v, r)
	for k = 0, 11 do
		local a, b = k * math.pi / 6, (k + 1) * math.pi / 6
		bar(m, at(u + math.cos(a) * r, v + math.sin(a) * r), at(u + math.cos(b) * r, v + math.sin(b) * r), 0.55, if k % 6 < 3 then CORAL else WHITE)
	end
	bar(m, at(u, v + r), at(u, v + r + 1), 0.12, ROPE, M.Fabric) -- the loop it hangs by
end

-- a rattan pendant lamp on a cord from the ceiling
local function pendant(m, x, z, ceiling, bottom)
	add(m, V(ceiling - bottom - 1.7, 0.12, 0.12), CFrame.new(x, (ceiling + bottom + 1.7) / 2, z) * VERT, ROPE, M.Fabric, CYL)
	for i, d in { 1.0, 1.7, 2.3, 2.7 } do
		add(m, V(0.28, d, d), CFrame.new(x, bottom + 1.7 - (i - 1) * 0.45, z) * VERT, RATTAN, M.Wood, CYL)
	end
	add(m, V(0.8, 0.8, 0.8), CFrame.new(x, bottom + 0.15, z), GLOW, M.Neon, BALL, { 14, 0.7 })
end

local function palm(m, x, y, z)
	add(m, V(2, 2.4, 2.4), CFrame.new(x, y + 1, z) * VERT, RATTAN, M.WoodPlanks, CYL)
	add(m, V(4, 0.5, 0.5), CFrame.new(x, y + 4, z) * VERT, DRIFT, M.Wood, CYL)
	for k = 0, 6 do
		local cf = CFrame.new(x, y + 6, z) * CFrame.Angles(0, k * math.pi * 2 / 7, 0)
		add(m, V(0.8, 0.12, 2.8), cf * CFrame.new(0, -0.2, -1.2) * CFrame.Angles(math.rad(-22), 0, 0), LEAF, M.Grass)
	end
end

local function surfboard(m, x, y, z, lean, color, stripe)
	local cf = CFrame.new(x, y + 4.4, z) * CFrame.Angles(math.rad(lean), 0, 0)
	add(m, V(2, 6.8, 0.3), cf, color)
	add(m, V(0.3, 2, 2), cf * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, math.rad(90), 0), color, nil, CYL)
	add(m, V(0.3, 2, 2), cf * CFrame.new(0, -3.4, 0) * CFrame.Angles(0, math.rad(90), 0), color, nil, CYL)
	add(m, V(0.35, 7.6, 0.36), cf, stripe)
end

local function runner(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), SAND, M.Fabric)
	for i, offset in { -0.36, -0.18, 0, 0.18, 0.36 } do
		add(m, V(w - 0.6, 0.1, d * 0.09), CFrame.new(x, y + 0.05, z + offset * d), if i % 2 == 1 then TEAL else WHITE, M.Fabric)
	end
end

-- ===== main shop =====
local function leftWall(z0, y0)
	return function(u, v)
		return V(-26.4, y0 + v, z0 + u)
	end
end
local function rightWall(z0, y0)
	return function(u, v)
		return V(26.4, y0 + v, z0 + u)
	end
end

local frieze = model("Frieze")
for _, wall in { leftWall(-26, 15.6), rightWall(-26, 15.6) } do
	bar(frieze, wall(0, 0.8), wall(50, 0.8), 0.35, DRIFT, M.Wood)
	for i = 0, 4 do
		swag(frieze, wall(i * 10, 0.7), wall(i * 10 + 10, 0.7), 1.3, 0.2, ROPE, M.Fabric)
		starfish(frieze, wall, i * 10 + 5, 0, 0.8, if i % 2 == 0 then CORAL else SHELL)
	end
end

local lamps = model("RattanLamps")
for _, p in { { -15, -15 }, { -15, 6 }, { 2, -6 }, { 2, 14 } } do
	pendant(lamps, p[1], p[2], 17.35, 12.6)
end

local rug = model("BeachRunner")
runner(rug, 0, 0.72, -17, 9, 12)

local corner = model("SurfCorner")
-- Front corners: walls step in to x ±22.4 and the right side is the counter queue,
-- so everything stays in the free front-left box (x -22.2..-14.2, z -26.4..-22.6).
surfboard(corner, -20.8, 0.7, -25.8, -7, TEAL, WHITE)
surfboard(corner, -18.3, 0.7, -25.8, -7, CORAL, SAND)
palm(corner, -15.8, 0.7, -24.4)

-- ===== back room =====
local backNet = model("NetWall", "BackRoom")
local function backWall(x0, y0)
	return function(u, v)
		return V(x0 + u, y0 + v, 59.5)
	end
end
net(backNet, backWall(-10, 15.2), 20, 2) -- a valance: the back window (y 6..15) stays clear
starfish(backNet, backWall(0, 0), 11.5, 10, 1.2, CORAL)
buoy(backNet, backWall(0, 0), -11.5, 10, 1.6)
for _, s in { -1, 1 } do
	local a, b = V(s * 14, 5, 59.4), V(s * 20, 15, 59.4)
	bar(backNet, a, b, 0.4, DRIFT, M.Wood)
	add(backNet, V(1.4, 3, 0.25), CFrame.lookAt(a:Lerp(b, 0.12), b) * CFrame.Angles(math.rad(90), 0, 0), TEAL)
end

local cargo = model("BeachCargo", "BackRoom")
for _, c in { { -24, 56, 0 }, { -21, 56.5, 0 }, { -23, 56.2, 2.6 } } do
	add(cargo, V(2.6, 2.6, 2.6), CFrame.new(c[1], 2 + c[3], c[2]), DRIFT, M.WoodPlanks)
end
for _, x in { 21, 24 } do
	add(cargo, V(3, 2.4, 2.4), CFrame.new(x, 2.2, 56.5) * VERT, WHITE, M.WoodPlanks, CYL)
	add(cargo, V(0.4, 2.5, 2.5), CFrame.new(x, 2.2, 56.5) * VERT, TEAL, nil, CYL)
end
local backLamps = model("BackLamps", "BackRoom")
pendant(backLamps, -10, 50, 17.4, 12.6)
pendant(backLamps, 10, 50, 17.4, 12.6)

-- ===== showroom (upstairs) =====
-- centrepiece: a ship's wheel chandelier on three ropes
local wheel = model("WheelChandelier", "Showroom")
local hub = V(-3, 29, -16)
local function flat(u, v)
	return hub + V(u, 0, v)
end
for k = 0, 11 do
	local a, b = k * math.pi / 6, (k + 1) * math.pi / 6
	bar(wheel, flat(math.cos(a) * 3.6, math.sin(a) * 3.6), flat(math.cos(b) * 3.6, math.sin(b) * 3.6), 0.5, DRIFT, M.Wood)
end
for k = 0, 7 do
	local a = k * math.pi / 4
	bar(wheel, hub, flat(math.cos(a) * 4.5, math.sin(a) * 4.5), 0.25, DRIFT, M.Wood)
end
for k = 0, 3 do
	local a = k * math.pi / 2 + math.pi / 4
	add(wheel, V(0.8, 0.8, 0.8), CFrame.new(flat(math.cos(a) * 3.6, math.sin(a) * 3.6) + V(0, 0.6, 0)), GLOW, M.Neon, BALL, if k % 2 == 0 then { 20, 0.8 } else nil)
end
wheel.hang = {} -- ropes are added once the real roof height is known
for k = 0, 2 do
	local a = k * math.pi * 2 / 3
	table.insert(wheel.hang, flat(math.cos(a) * 3.6, math.sin(a) * 3.6))
end

local sails = model("SailBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		bar(sails, V(x, 31, z - 3), V(x, 31, z + 3), 0.35, DRIFT, M.Wood)
		for i = 0, 4 do
			add(sails, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then WHITE else TEAL, M.Fabric)
		end
	end
end
local showRug = model("ShowRunner", "Showroom")
runner(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room: the lounge =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46, so the lounge uses only the right side and corners.
-- The hammock is built on the x axis, then shrunk to 0.7 and turned along the right side (see after the merge).
local hammock = model("Hammock", "UpperBackRoom")
for _, x in { -8, 8 } do
	add(hammock, V(6, 0.7, 0.7), CFrame.new(x, 21.5, 55) * VERT, DRIFT, M.Wood, CYL)
	add(hammock, V(0.5, 2.6, 2.6), CFrame.new(x, 18.75, 55) * VERT, DRIFT, M.Wood, CYL)
end
for i = -1, 1 do
	swag(hammock, V(-8, 23.6, 55 + i * 0.2), V(8, 23.6, 55 + i * 1.1), 2.8, 0.15, ROPE, M.Fabric)
	swag(hammock, V(-5, 22.4, 55 + i * 1.1), V(5, 22.4, 55 + i * 1.1), 1.4, 1.1, if i == 0 then WHITE else CORAL, M.Fabric)
end
local lounge = model("Lounge", "UpperBackRoom")
runner(lounge, 21, 18.5, 53.5, 8, 12)
palm(lounge, -24, 18.5, 57)
palm(lounge, 23.5, 18.5, 31.5)
for i, z in { 48, 50.8 } do -- two boards leaning on the left wall
	local cf = CFrame.new(-26.6, 22.9, z) * CFrame.Angles(0, 0, math.rad(7)) * CFrame.Angles(0, math.rad(90), 0)
	local color, stripe = if i == 1 then TEAL else CORAL, if i == 1 then WHITE else SAND
	add(lounge, V(2, 6.8, 0.3), cf, color)
	add(lounge, V(0.3, 2, 2), cf * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, math.rad(90), 0), color, nil, CYL)
	add(lounge, V(0.3, 2, 2), cf * CFrame.new(0, -3.4, 0) * CFrame.Angles(0, math.rad(90), 0), color, nil, CYL)
	add(lounge, V(0.35, 7.6, 0.36), cf, stripe)
end

-- the pitched roof's underside here (measured from the mesh, 2026-12-08)
local roofY = 37
for _, pt in wheel.hang do
	bar(wheel, pt, V(hub.X, roofY, hub.Z), 0.14, ROPE, M.Fabric)
end

-- ===== merge per colour, place, copy =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Beach"
for _, m in models do
	local out = Instance.new("Model")
	out.Name = m.name
	out.Parent = workspace
	local groups = {}
	for _, p in m.parts do
		p.Parent = out
		if p:FindFirstChildWhichIsA("Light") == nil then
			local key = p.Color:ToHex() .. p.Material.Name
			groups[key] = groups[key] or {}
			table.insert(groups[key], p)
		end
	end
	for _, g in groups do
		if #g > 1 then
			local first = table.remove(g, 1)
			local ok, u = pcall(function()
				return first:UnionAsync(g)
			end)
			if ok and u then
				u.UsePartColor, u.Color, u.Material = true, first.Color, first.Material
				u.Anchored, u.CanCollide, u.CanTouch, u.CanQuery = true, false, false, false
				u.Name = m.name .. "_" .. first.Material.Name
				u.Parent = out
				first:Destroy()
				for _, p in g do
					p:Destroy()
				end
			else
				warn("[BuildBeachInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallBeach")
	out:SetAttribute("NeedsRoom", m.room)
	if m.name == "Hammock" then
		out.WorldPivot = origin * CFrame.new(0, 18.5, 55)
		out:ScaleTo(0.7)
		out:PivotTo(origin * CFrame.new(21, 18.5, 53.5) * CFrame.Angles(0, math.rad(90), 0))
	end
	out.Parent = built
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Beach")
	if old then
		old.Name = plot.Name .. "_Interior_Beach_" .. os.time()
		old.Parent = archive
	end
	local copy = built:Clone()
	local delta = plot.Floor.CFrame * origin:Inverse()
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
		end
	end
	copy.Parent = root
end

local count = 0
for _, d in built:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
built:Destroy()
return string.format("Beach interior: %d parts per plot, chandelier ropes to y=%.1f", count, roofY)
