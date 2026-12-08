-- BuildPaskoInterior.luau: the Parol Pasko / Noche Buena indoor decor (theme interior #3; docs/22).
-- Studio EDIT mode, Command Bar, then File > Save. Builds Plot<n>.ThemeInterior.Decor_Pasko. Pasko is a SEASON (Dec 1 - Jan 6,
-- Config.Seasons), so this shows only in the Christmas season, like the Pasko shop front. The pass has two looks, so every model is
-- built twice: ShowWithWall = "WallPasko" and a copy "<name>_Noche" with ShowWithWall = "WallNoche". Hidden when built, no collision.
-- Re-running moves the old folder to ServerStorage.DecorArchive (nothing is deleted).
-- Coordinates are plot-local (Floor centre). Ground floor y 0.7 / ceiling 17.3; upstairs floor 18.5; walls x +-27; back room z 29..60.
-- Same rules as the Beach builder: on a floor / wall / real ceiling, never over shelves, pedestals, windows or customer paths.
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

local RED, GOLD, CREAM, GREEN = C(176, 40, 40), C(222, 170, 64), C(246, 236, 214), C(46, 104, 70)
local WOOD, STRAW, BLUE, BROWN = C(110, 74, 48), C(226, 196, 120), C(70, 110, 180), C(120, 84, 56)
local GLOW, WARM = C(255, 220, 140), C(255, 190, 110)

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
		l.Color, l.Range, l.Brightness, l.Shadows, l.Enabled = light[3] or GLOW, light[1], light[2], false, false
		l.Parent = p
	end
	table.insert(m.parts, p)
	return p
end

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

-- a parol: a five-point star outline (two colours), a glowing heart and two paper tails. at(u, v) = points in the star's plane
local function parol(m, at, u, v, r, light)
	local pts = {}
	for k = 0, 9 do
		local a = math.rad(90 + k * 36)
		local rr = if k % 2 == 0 then r else r * 0.45
		table.insert(pts, at(u + math.cos(a) * rr, v + math.sin(a) * rr))
	end
	for k = 1, 10 do
		bar(m, pts[k], pts[k % 10 + 1], r * 0.14, if k % 2 == 0 then RED else GOLD)
	end
	add(m, V(r * 0.55, r * 0.55, r * 0.55), CFrame.new(at(u, v)), GLOW, M.Neon, BALL, light)
	for _, s in { -1, 1 } do
		bar(m, at(u + s * r * 0.25, v - r * 0.5), at(u + s * r * 0.45, v - r * 1.6), r * 0.1, if s < 0 then RED else GOLD, M.Fabric)
	end
end

-- a parol hanging on a cord from the ceiling, facing the shop door (the -z side)
local function hangingParol(m, x, z, ceiling, y, r, light)
	bar(m, V(x, ceiling, z), V(x, y + r, z), 0.1, GOLD, M.Fabric)
	parol(m, function(u, v)
		return V(x + u, y + v, z)
	end, 0, 0, r, light)
end

local function runner(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), RED, M.Fabric)
	add(m, V(w - 0.8, 0.1, d - 0.8), CFrame.new(x, y + 0.05, z), GOLD, M.Fabric)
	add(m, V(w - 1.4, 0.12, d - 1.4), CFrame.new(x, y + 0.06, z), RED, M.Fabric)
	for _, f in { -0.25, 0.25 } do
		add(m, V(w - 1.4, 0.13, 0.25), CFrame.new(x, y + 0.07, z + f * d), CREAM, M.Fabric)
	end
end

-- a wrapped gift with a ribbon cross and a bow
local function gift(m, x, y, z, s, color, ribbon)
	add(m, V(s, s, s), CFrame.new(x, y + s / 2, z), color, M.SmoothPlastic)
	add(m, V(s + 0.04, s + 0.04, s * 0.18), CFrame.new(x, y + s / 2, z), ribbon, M.Fabric)
	add(m, V(s * 0.18, s + 0.04, s + 0.04), CFrame.new(x, y + s / 2, z), ribbon, M.Fabric)
	add(m, V(s * 0.35, s * 0.35, s * 0.35), CFrame.new(x, y + s + 0.1, z), ribbon, M.Fabric, BALL)
end

local function tree(m, x, y, z, s)
	add(m, V(1.6 * s, 1 * s, 1 * s), CFrame.new(x, y + 0.8 * s, z) * VERT, WOOD, M.Wood, CYL)
	for i, r in { 6, 4.8, 3.4, 2 } do
		add(m, V(1.6 * s, r * s, r * s), CFrame.new(x, y + (1.4 + i * 1.5) * s, z) * VERT, GREEN, M.Grass, CYL)
	end
	local colors = { RED, GOLD, CREAM, BLUE }
	for k = 0, 11 do
		local tier = k % 3
		local r = ({ 2.7, 2.1, 1.4 })[tier + 1] * s
		local a = k * 2.4
		add(m, V(0.45 * s, 0.45 * s, 0.45 * s), CFrame.new(x + math.cos(a) * r, y + (2.6 + tier * 1.5) * s, z + math.sin(a) * r), colors[k % 4 + 1], M.Neon, BALL)
	end
	parol(m, function(u, v)
		return V(x + u, y + v, z)
	end, 0, 8.4 * s, 0.9 * s, { 12, 0.8, WARM })
end

-- ===== main shop =====
local function leftWall(z0, y0)
	return function(u, v)
		return V(-26.3, y0 + v, z0 + u)
	end
end
local function rightWall(z0, y0)
	return function(u, v)
		return V(26.3, y0 + v, z0 + u)
	end
end

-- red and gold garlands along the top of both side walls, with small parols between the swags
local garland = model("ParolGarland")
for _, wall in { leftWall(-26, 15.6), rightWall(-26, 15.6) } do
	for i = 0, 4 do
		swag(garland, wall(i * 10, 0.9), wall(i * 10 + 10, 0.9), 1.4, 0.3, GREEN, M.Grass)
		swag(garland, wall(i * 10, 0.7), wall(i * 10 + 10, 0.7), 1.2, 0.12, GOLD, M.Fabric)
		parol(garland, wall, i * 10 + 5, -0.6, 0.8)
	end
end

local lamps = model("ParolLanterns")
for i, p in { { -15, -15 }, { -15, 6 }, { 2, -6 }, { 2, 14 } } do
	hangingParol(lamps, p[1], p[2], 17.35, 13.4, 1.3, if i % 2 == 1 then { 16, 0.8, WARM } else nil)
end

local rug = model("PaskoRunner")
runner(rug, 0, 0.72, -17, 9, 12)

-- a small belen (nativity) in the front-left corner. Measured 2026-12-08: the walls step in to x -22.4 near the front (corner pillar),
-- Shelf1 starts at z -22.4 and the delivery keep-clear starts at x -14, so the free box is x -22.2..-14.2, z -26.4..-22.6.
-- The front-right corner is the counter + queue keep-clear zone: nothing goes there. Back wall against the front wall, open to the shop.
local belen = model("BelenCorner")
local bx, bz = -18.4, -24.5
add(belen, V(6, 0.3, 3.4), CFrame.new(bx, 0.85, bz), WOOD, M.Wood) -- base
for _, s in { -1, 1 } do
	add(belen, V(0.3, 3.4, 0.3), CFrame.new(bx + s * 2.7, 2.7, bz + 1.4), WOOD, M.Wood) -- front posts
	add(belen, V(3.4, 0.25, 3.6), CFrame.new(bx + s * 1.5, 4.7, bz) * CFrame.Angles(0, 0, math.rad(-s * 25)), STRAW, M.Grass) -- roof
end
add(belen, V(6, 3.4, 0.25), CFrame.new(bx, 2.7, bz - 1.6), WOOD, M.WoodPlanks) -- back wall (against the shop's front wall)
add(belen, V(1.4, 0.6, 0.8), CFrame.new(bx, 1.3, bz + 0.2), WOOD, M.Wood) -- manger
add(belen, V(1.2, 0.2, 0.6), CFrame.new(bx, 1.65, bz + 0.2), STRAW, M.Grass)
add(belen, V(0.5, 0.5, 0.5), CFrame.new(bx, 1.85, bz + 0.2), CREAM, M.SmoothPlastic, BALL)
for _, f in { { -1.6, BLUE }, { 1.6, BROWN } } do -- Mary and Joseph
	add(belen, V(0.9, 1.8, 0.9), CFrame.new(bx + f[1], 1.9, bz + 0.1), f[2], M.Fabric)
	add(belen, V(0.6, 0.6, 0.6), CFrame.new(bx + f[1], 3.1, bz + 0.1), C(206, 160, 120), M.SmoothPlastic, BALL)
end
parol(belen, function(u, v)
	return V(bx + u, v, bz - 1.4)
end, 0, 6.2, 0.7, { 10, 0.7, WARM })

-- ===== back room =====
local backWallDecor = model("ParolWall", "BackRoom")
local function backWall(u, v)
	return V(u, v, 59.4)
end
parol(backWallDecor, backWall, -11.5, 10, 1.8, { 14, 0.7, WARM }) -- beside the back window (y 6..15), never over it
parol(backWallDecor, backWall, 11.5, 10, 1.8, { 14, 0.7, WARM })
swag(backWallDecor, backWall(-10, 16), backWall(0, 16), 0.8, 0.3, GREEN, M.Grass) -- a garland above the window
swag(backWallDecor, backWall(0, 16), backWall(10, 16), 0.8, 0.3, GREEN, M.Grass)

local crates = model("GiftCrates", "BackRoom")
for _, c in { { -24, 56, 0 }, { -21, 56.5, 0 }, { -23, 56.2, 2.6 } } do
	add(crates, V(2.6, 2.6, 2.6), CFrame.new(c[1], 2 + c[3], c[2]), WOOD, M.WoodPlanks)
end
gift(crates, 21, 0.7, 56.5, 2, RED, GOLD)
gift(crates, 24, 0.7, 56.2, 1.6, GREEN, GOLD)
gift(crates, 23.6, 2.3, 56.2, 1.1, GOLD, RED)

local backLamps = model("BackLamps", "BackRoom")
hangingParol(backLamps, -10, 50, 17.4, 13.4, 1.3, { 14, 0.7, WARM })
hangingParol(backLamps, 10, 50, 17.4, 13.4, 1.3, nil)

-- ===== showroom (upstairs) =====
-- centrepiece: one big parol on three gold cords, facing the stairs
local big = model("GiantParol", "Showroom")
local hub = V(-3, 29, -16)
parol(big, function(u, v)
	return hub + V(u, v, 0)
end, 0, 0, 4, { 24, 1, WARM })
-- a ring of small lights around it (a lit parol has bulbs on its rim)
for k = 0, 9 do
	local a = math.rad(90 + k * 36)
	local rr = if k % 2 == 0 then 4 else 1.8
	add(big, V(0.35, 0.35, 0.35), CFrame.new(hub + V(math.cos(a) * rr, math.sin(a) * rr, -0.2)), if k % 2 == 0 then CREAM else RED, M.Neon, BALL)
end

local banners = model("PaskoBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		bar(banners, V(x, 31, z - 3), V(x, 31, z + 3), 0.3, GOLD, M.Metal)
		for i = 0, 4 do
			add(banners, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then RED else CREAM, M.Fabric)
		end
		add(banners, V(0.18, 0.25, 5), CFrame.new(x, 25.5, z), GOLD, M.Fabric)
	end
end
local showRug = model("ShowRug", "Showroom")
runner(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room: the Christmas tree corner =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46: the tree and gifts use only the right side (x 16..26) and corners.
local treeCorner = model("ChristmasTree", "UpperBackRoom")
tree(treeCorner, 22, 18.5, 53.5, 1.1)
gift(treeCorner, 18.8, 18.5, 51.5, 1.6, RED, GOLD)
gift(treeCorner, 18.6, 18.5, 55.6, 1.4, GREEN, GOLD)
gift(treeCorner, 19.6, 18.5, 57.8, 1.1, GOLD, RED)
gift(treeCorner, 20.2, 18.5, 49.2, 1.2, CREAM, RED)
local lounge = model("Lounge", "UpperBackRoom")
runner(lounge, 20.5, 18.5, 53.5, 7, 12)
tree(lounge, -24, 18.5, 57, 0.6)
tree(lounge, 23.5, 18.5, 31.5, 0.6)

-- the pitched roof's underside over the showroom (measured for the Beach build, 2026-12-08)
local roofY = 37
for _, d in { V(-2.6, 2.4, 0), V(2.6, 2.4, 0), V(0, 4, 0) } do
	bar(big, hub + d, V(hub.X + d.X * 0.3, roofY, hub.Z), 0.12, GOLD, M.Fabric)
end

-- ===== merge per colour, place, copy (same as the Beach builder; plus a Noche Buena copy of every model) =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Pasko"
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
				warn("[BuildPaskoInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallPasko")
	out:SetAttribute("NeedsRoom", m.room)
	out.Parent = built
	local noche = out:Clone()
	noche.Name = m.name .. "_Noche"
	noche:SetAttribute("ShowWithWall", "WallNoche")
	noche.Parent = built
	task.wait()
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Pasko")
	if old then
		old.Name = plot.Name .. "_Interior_Pasko_" .. os.time()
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
	task.wait()
end

local count = 0
for _, d in built:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
built:Destroy()
return string.format("Pasko interior: %d parts per plot (Pasko + Noche copies), cords to y=%.1f", count, roofY)
