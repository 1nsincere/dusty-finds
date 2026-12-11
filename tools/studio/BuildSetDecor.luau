-- BuildSetDecor.luau: the shop-front decor of the premium skin-set themes (2026-12-05, Config.Themes tier "skinset").
-- Builds Facade.Decor_Set<Set> on Plot1 from plain Parts (merged per colour with UnionAsync, like Decor_Arcade / Decor_Beach),
-- then copies it to the other plots. Each Model gets ShowWithWall = "WallSet<Set>": SeasonService shows it only while the shop's
-- owner has that theme's wall on (which needs the theme owned, free claim or Robux; so no RequiresPass).
-- HOW TO USE (Studio, EDIT mode): set WHICH below, paste the whole file into View > Command Bar, Enter, then File > Save.
-- Re-running is safe: an existing Decor_Set<Set> folder is MOVED to ServerStorage.DecorArchive (never deleted).
-- Owner: Dev 1 (Ace). Studio-only tool, never runs in the game. Coordinates are plot-local: the shop front faces -Z, the
-- ground is y = -0.7, the door is at x = 0 (steps z -34..-36), side windows at x = +-15 (wall z = -28), sign over the door.

local WHICH = { "Gilded", "Celestial", "Machuca", "Runic", "Galleon", "Cosmic", "Sakura", "Perlas", "Bakunawa" }

local ServerStorage = game:GetService("ServerStorage")
local plots = workspace.Plots
local base = plots.Plot1
local pv0 = base:GetPivot()
local G = -0.7
local M = Enum.Material
local C = Color3.fromRGB
local VERT = CFrame.Angles(0, 0, math.rad(90)) -- cylinder standing up
local FACE = CFrame.Angles(0, math.rad(90), 0) -- cylinder axis towards the street (a disc on the wall)
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder

local function newModel(name)
	return { name = name, parts = {}, lights = {}, done = {} }
end

local function mk(size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size, p.CFrame, p.Color, p.Material = size, pv0 * cf, color, mat or M.SmoothPlastic
	return p
end

-- light = { color, range, brightness }: those parts stay single so the PointLight survives
local function add(m, size, cf, color, mat, shape, light)
	local p = mk(size, cf, color, mat, shape)
	if light then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = light[1], light[2], light[3], false
		l.Parent = p
		table.insert(m.lights, p)
	else
		table.insert(m.parts, p)
	end
	return p
end

-- an 8-point star facing the street: two square plates, one turned 45 degrees
local function star(m, cf, s, color, mat)
	add(m, Vector3.new(s, s, 0.12), cf, color, mat)
	add(m, Vector3.new(s, s, 0.12), cf * CFrame.Angles(0, 0, math.rad(45)), color, mat)
end

-- a crescent moon: a disc with an offset disc cut out of it
local function crescent(m, cf, d, color, mat, side)
	local disc = mk(Vector3.new(0.3, d, d), cf * FACE, color, mat, CYL)
	local cut = mk(Vector3.new(0.6, d * 0.85, d * 0.85), cf * CFrame.new(side * d * 0.28, d * 0.08, 0) * FACE, color, mat, CYL)
	disc.Parent, cut.Parent = workspace, workspace
	local ok, u = pcall(function()
		return disc:SubtractAsync({ cut })
	end)
	cut:Destroy()
	if ok and u then
		disc:Destroy()
		u.UsePartColor = true
		table.insert(m.done, u)
	else
		table.insert(m.done, disc)
	end
end

-- ===== the sets =====
local BUILD = {}

BUILD.Gilded = function()
	local gold, red, cream, green, glow = C(236, 190, 80), C(120, 24, 30), C(240, 232, 214), C(46, 86, 50), C(255, 214, 150)
	local urns, val, sconce, carpet = newModel("GiltUrns"), newModel("VelvetValances"), newModel("Sconces"), newModel("RedCarpet")
	for _, s in { -1, 1 } do
		local x, z = 9 * s, -32.5
		add(urns, Vector3.new(2.2, 1.2, 2.2), CFrame.new(x, G + 0.6, z), cream, M.Marble)
		add(urns, Vector3.new(2.4, 0.2, 2.4), CFrame.new(x, G + 1.25, z), gold, M.Metal)
		add(urns, Vector3.new(0.5, 1.2, 1.2), CFrame.new(x, G + 1.6, z) * VERT, gold, M.Metal, CYL)
		add(urns, Vector3.new(1.9, 1.9, 1.9), CFrame.new(x, G + 2.6, z), gold, M.Metal, BALL)
		add(urns, Vector3.new(0.3, 2.0, 2.0), CFrame.new(x, G + 3.4, z) * VERT, gold, M.Metal, CYL)
		add(urns, Vector3.new(2.6, 2.6, 2.6), CFrame.new(x, G + 4.6, z), green, M.Grass, BALL)
		add(urns, Vector3.new(0.5, 0.5, 0.5), CFrame.new(x, G + 6.05, z), gold, M.Metal, BALL)
		-- velvet pelmet with gold trim and tassels over each side window, drapes tied back at the sides
		local wx = 15 * s
		add(val, Vector3.new(11, 1.4, 0.5), CFrame.new(wx, 11.3, -28.5), red, M.Fabric)
		add(val, Vector3.new(11.2, 0.3, 0.6), CFrame.new(wx, 10.55, -28.5), gold, M.Metal)
		add(val, Vector3.new(11.4, 0.3, 0.7), CFrame.new(wx, 12.05, -28.5), gold, M.Metal)
		for i = -2, 2 do
			add(val, Vector3.new(0.45, 0.45, 0.45), CFrame.new(wx + i * 2.4, 10.1, -28.7), gold, M.Metal, BALL)
		end
		for _, side in { -1, 1 } do
			add(val, Vector3.new(1.3, 7.2, 0.45), CFrame.new(wx + side * 5.0, 7.0, -28.55), red, M.Fabric)
			add(val, Vector3.new(1.45, 0.3, 0.55), CFrame.new(wx + side * 5.0, 6.0, -28.55), gold, M.Metal)
		end
		-- gilt wall sconces either side of the door
		local sx = 6.2 * s
		add(sconce, Vector3.new(0.7, 1.8, 0.2), CFrame.new(sx, 7.5, -28.5), gold, M.Metal)
		add(sconce, Vector3.new(0.25, 0.25, 0.7), CFrame.new(sx, 7.3, -28.85), gold, M.Metal)
		add(sconce, Vector3.new(0.8, 0.8, 0.8), CFrame.new(sx, 7.75, -29.2), glow, M.Neon, BALL, { glow, 14, 1.3 })
		-- velvet-rope stanchions along the red carpet
		for _, zz in { -37.5, -42.5 } do
			add(carpet, Vector3.new(2.6, 0.25, 0.25), CFrame.new(3.2 * s, G + 1.3, zz) * VERT, gold, M.Metal, CYL)
			add(carpet, Vector3.new(0.15, 0.9, 0.9), CFrame.new(3.2 * s, G + 0.08, zz) * VERT, gold, M.Metal, CYL)
			add(carpet, Vector3.new(0.45, 0.45, 0.45), CFrame.new(3.2 * s, G + 2.7, zz), gold, M.Metal, BALL)
		end
		add(carpet, Vector3.new(5, 0.22, 0.22), CFrame.new(3.2 * s, G + 2.25, -40) * FACE, red, M.Fabric, CYL)
		add(carpet, Vector3.new(0.25, 0.07, 8), CFrame.new(2.2 * s, G + 0.04, -40), gold, M.Metal)
	end
	add(carpet, Vector3.new(4.2, 0.06, 8), CFrame.new(0, G + 0.03, -40), red, M.Fabric)
	return { urns, val, sconce, carpet }
end

BUILD.Celestial = function()
	local marble, gold, orb, starC, cloud, dawn = C(242, 236, 225), C(214, 176, 96), C(255, 228, 170), C(255, 240, 200), C(250, 248, 244), C(255, 205, 120)
	local pillars, garland, moons, clouds = newModel("OrbPillars"), newModel("StarGarland"), newModel("Crescents"), newModel("Clouds")
	for _, s in { -1, 1 } do
		local x, z = 9 * s, -32.5
		add(pillars, Vector3.new(2, 0.5, 2), CFrame.new(x, G + 0.25, z), marble, M.Marble)
		add(pillars, Vector3.new(5, 1.3, 1.3), CFrame.new(x, G + 3.0, z) * VERT, marble, M.Marble, CYL)
		add(pillars, Vector3.new(1.9, 0.5, 1.9), CFrame.new(x, G + 5.75, z), marble, M.Marble)
		add(pillars, Vector3.new(2.0, 0.15, 2.0), CFrame.new(x, G + 5.45, z), gold, M.Metal)
		add(pillars, Vector3.new(1.6, 1.6, 1.6), CFrame.new(x, G + 6.8, z), orb, M.Neon, BALL, { C(255, 222, 160), 16, 1.4 })
		-- a gold cable over each window with hanging stars of different drops
		add(garland, Vector3.new(12, 0.08, 0.08), CFrame.new(15 * s, 12.3, -29.4), gold, M.Metal)
		for i = 0, 4 do
			local xx = s * (9.6 + i * 2.7)
			local drop = if i % 2 == 0 then 1.2 else 2.0
			add(garland, Vector3.new(drop, 0.05, 0.05), CFrame.new(xx, 12.3 - drop / 2, -29.4) * VERT, gold, M.Metal, CYL)
			if i == 2 then
				add(garland, Vector3.new(0.5, 0.5, 0.5), CFrame.new(xx, 12.3 - drop - 0.55, -29.5), starC, M.Neon, BALL, { starC, 10, 0.8 })
			end
			star(garland, CFrame.new(xx, 12.3 - drop - 0.55, -29.4), 1.0, starC, M.Neon)
		end
		-- a crescent moon on each corner column, opening outwards
		crescent(moons, CFrame.new(24 * s, 13.2, -30.0), 2.8, dawn, M.Neon, s)
		star(moons, CFrame.new(24 * s - 1.7 * s, 14.4, -30.0), 0.6, starC, M.Neon)
		-- soft clouds along the foot of each window
		for _, c in { { -3, 1.8 }, { -1.5, 2.4 }, { 0.3, 2.1 }, { 2, 1.8 }, { 3.3, 1.3 } } do
			add(clouds, Vector3.new(c[2], c[2], c[2]), CFrame.new(15 * s + c[1], G + c[2] * 0.4, -29.9), cloud, M.SmoothPlastic, BALL)
		end
	end
	return { pillars, garland, moons, clouds }
end

BUILD.Machuca = function()
	local cream, terra, teal, navy = C(240, 228, 200), C(196, 98, 66), C(35, 120, 128), C(36, 56, 110)
	local green, trunk, soil, glow = C(52, 110, 60), C(110, 80, 50), C(70, 50, 36), C(255, 206, 150)
	local rug, pots, val, lamps = newModel("TileRug"), newModel("PalmPots"), newModel("TileValances"), newModel("Lanterns")
	-- an encaustic tile mat in front of the steps: checker of cream / terracotta tiles, each with a diamond, navy border
	add(rug, Vector3.new(10.6, 0.06, 8.6), CFrame.new(0, G + 0.03, -40.4), navy)
	for col = 0, 5 do
		for row = 0, 4 do
			local x, z = -4 + col * 1.6, -37.2 - row * 1.6
			local light = (col + row) % 2 == 0
			add(rug, Vector3.new(1.5, 0.04, 1.5), CFrame.new(x, G + 0.08, z), if light then cream else terra)
			add(rug, Vector3.new(0.75, 0.04, 0.75), CFrame.new(x, G + 0.12, z) * CFrame.Angles(0, math.rad(45), 0), if light then navy else teal)
		end
	end
	for _, s in { -1, 1 } do
		-- big painted terracotta pots with fan palms either side of the door
		local x, z = 9 * s, -32.5
		add(pots, Vector3.new(1.8, 2.2, 2.2), CFrame.new(x, G + 0.9, z) * VERT, terra, M.SmoothPlastic, CYL)
		add(pots, Vector3.new(0.35, 2.6, 2.6), CFrame.new(x, G + 1.85, z) * VERT, terra, M.SmoothPlastic, CYL)
		add(pots, Vector3.new(0.3, 2.25, 2.25), CFrame.new(x, G + 1.0, z) * VERT, teal, M.SmoothPlastic, CYL)
		add(pots, Vector3.new(0.15, 2.27, 2.27), CFrame.new(x, G + 1.35, z) * VERT, navy, M.SmoothPlastic, CYL)
		add(pots, Vector3.new(0.1, 2.3, 2.3), CFrame.new(x, G + 2.0, z) * VERT, soil, M.Ground, CYL)
		add(pots, Vector3.new(2.2, 0.35, 0.35), CFrame.new(x, G + 3.0, z) * VERT, trunk, M.Wood, CYL)
		for k = 0, 6 do
			local a = k * math.pi * 2 / 7
			add(pots, Vector3.new(0.7, 0.1, 2.6), CFrame.new(x, G + 4.1, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -1.2) * CFrame.Angles(math.rad(25), 0, 0), green, M.Grass)
		end
		-- a teal band with a scalloped tile edge over each window
		local wx = 15 * s
		add(val, Vector3.new(11, 0.8, 0.5), CFrame.new(wx, 11.4, -28.55), teal)
		add(val, Vector3.new(11, 0.15, 0.55), CFrame.new(wx, 11.85, -28.55), cream)
		for i = 0, 10 do
			add(val, Vector3.new(0.4, 1.0, 1.0), CFrame.new(wx - 5 + i, 10.95, -28.55) * FACE, if i % 2 == 0 then teal else navy, M.SmoothPlastic, CYL)
		end
		-- wrought lanterns either side of the door
		local lx = 6.2 * s
		add(lamps, Vector3.new(0.25, 0.25, 0.8), CFrame.new(lx, 8.6, -28.8), navy, M.Metal)
		add(lamps, Vector3.new(1.0, 0.25, 1.0), CFrame.new(lx, 8.55, -29.2), navy, M.Metal)
		add(lamps, Vector3.new(0.9, 0.2, 0.9), CFrame.new(lx, 7.25, -29.2), navy, M.Metal)
		add(lamps, Vector3.new(0.65, 1.05, 0.65), CFrame.new(lx, 7.9, -29.2), glow, M.Neon, nil, { glow, 12, 1.1 })
	end
	return { rug, pots, val, lamps }
end

-- a disc with a hole: a ring (ship's wheel rim) or, with an offset hole, a crescent
local function ring(m, cf, d, inner, color, mat)
	local disc = mk(Vector3.new(0.25, d, d), cf * FACE, color, mat, CYL)
	local cut = mk(Vector3.new(0.6, inner, inner), cf * FACE, color, mat, CYL)
	disc.Parent, cut.Parent = workspace, workspace
	local ok, u = pcall(function()
		return disc:SubtractAsync({ cut })
	end)
	cut:Destroy()
	if ok and u then
		disc:Destroy()
		u.UsePartColor = true
		table.insert(m.done, u)
	else
		table.insert(m.done, disc)
	end
end

-- a hanging banner with a glowing emblem: rod, cloth, emblem
local function banner(m, x, y, cloth, rod, emblem, glow)
	add(m, Vector3.new(2.8, 0.15, 0.15), CFrame.new(x, y + 2.6, -28.6), rod, M.Metal)
	add(m, Vector3.new(2.2, 5, 0.15), CFrame.new(x, y, -28.65), cloth, M.Fabric)
	add(m, Vector3.new(2.4, 0.2, 0.18), CFrame.new(x, y - 2.5, -28.65), rod, M.Metal) -- a weighted bottom hem
	add(m, Vector3.new(0.9, 0.9, 0.06), CFrame.new(x, y + 0.6, -28.75) * CFrame.Angles(0, 0, math.rad(45)), emblem, M.Neon, nil, glow)
end

BUILD.Runic = function()
	local slate, dark, iron, violet, pale, cloth = C(74, 69, 82), C(58, 54, 66), C(40, 40, 46), C(142, 108, 239), C(190, 160, 255), C(60, 30, 90)
	local stones, braziers, banners = newModel("RuneStones"), newModel("RuneBraziers"), newModel("RuneBanners")
	for _, s in { -1, 1 } do
		-- a leaning standing stone either side of the door with a glowing rune carved on its face
		local x, z = 9 * s, -32.5
		local tilt = CFrame.new(x, G + 2.2, z) * CFrame.Angles(0, math.rad(8 * s), math.rad(-4 * s))
		add(stones, Vector3.new(1.8, 0.4, 1.4), CFrame.new(x, G + 0.2, z), dark, M.Slate)
		add(stones, Vector3.new(1.6, 4.4, 0.9), tilt, slate, M.Slate)
		add(stones, Vector3.new(1.2, 0.5, 0.75), tilt * CFrame.new(0, 2.35, 0), slate, M.Slate)
		add(stones, Vector3.new(0.14, 2.4, 0.05), tilt * CFrame.new(0, 0.1, -0.47), pale, M.Neon, nil, { violet, 12, 1.2 })
		add(stones, Vector3.new(0.14, 1.0, 0.05), tilt * CFrame.new(0.3, 0.7, -0.47) * CFrame.Angles(0, 0, math.rad(-40)), pale, M.Neon)
		add(stones, Vector3.new(0.14, 1.0, 0.05), tilt * CFrame.new(-0.3, -0.4, -0.47) * CFrame.Angles(0, 0, math.rad(40)), pale, M.Neon)
		-- an iron tripod brazier with violet fire in front of each window
		local bx, bz = 15 * s, -31.5
		for k = 0, 2 do
			local a = k * math.pi * 2 / 3
			add(braziers, Vector3.new(0.18, 2.6, 0.18), CFrame.new(bx + math.cos(a) * 0.55, G + 1.25, bz + math.sin(a) * 0.55) * CFrame.Angles(math.sin(a) * 0.25, 0, -math.cos(a) * 0.25), iron, M.Metal)
		end
		add(braziers, Vector3.new(0.5, 1.6, 1.6), CFrame.new(bx, G + 2.6, bz) * VERT, iron, M.Metal, CYL)
		add(braziers, Vector3.new(0.9, 0.9, 0.9), CFrame.new(bx, G + 3.1, bz), pale, M.Neon, BALL, { violet, 14, 1.5 })
		-- dark banners with a glowing rune either side of each window
		banner(banners, 15 * s - 6.8, 7.5, cloth, iron, pale, nil)
		banner(banners, 15 * s + 6.8, 7.5, cloth, iron, pale, nil)
	end
	return { stones, braziers, banners }
end

BUILD.Galleon = function()
	local wood, deck, brass, rope, iron, glow = C(90, 36, 24), C(110, 72, 42), C(240, 196, 92), C(200, 170, 120), C(50, 50, 55), C(255, 180, 90)
	local anchor, cargo, wheels, lamps, ropes = newModel("Anchor"), newModel("Cargo"), newModel("ShipWheels"), newModel("ShipLanterns"), newModel("RopeSwags")
	-- a big iron anchor leaning by the door (left)
	local ax, az = -9, -32.5
	local lean = CFrame.new(ax, G + 2.0, az) * CFrame.Angles(math.rad(-12), 0, 0)
	add(anchor, Vector3.new(0.4, 3.8, 0.4), lean, iron, M.Metal)
	add(anchor, Vector3.new(2.8, 0.35, 0.35), lean * CFrame.new(0, 1.5, 0), deck, M.Wood)
	add(anchor, Vector3.new(0.2, 0.9, 0.9), lean * CFrame.new(0, 2.15, 0) * FACE, iron, M.Metal, CYL)
	for _, side in { -1, 1 } do
		add(anchor, Vector3.new(1.7, 0.35, 0.35), lean * CFrame.new(side * 0.65, -1.55, 0) * CFrame.Angles(0, 0, math.rad(side * 35)), iron, M.Metal)
		add(anchor, Vector3.new(0.5, 0.5, 0.35), lean * CFrame.new(side * 1.3, -1.05, 0) * CFrame.Angles(0, 0, math.rad(side * 45)), iron, M.Metal)
	end
	add(anchor, Vector3.new(1.2, 0.25, 1.2), CFrame.new(ax, G + 0.12, az), rope, M.Fabric)
	-- barrels and a crate (right)
	for _, b in { { 8.2, -32.2, 0 }, { 10, -32.8, 0 }, { 9.1, -32.5, 1.85 } } do
		local cf = CFrame.new(b[1], G + 0.9 + b[3], b[2])
		add(cargo, Vector3.new(1.8, 1.5, 1.5), cf * VERT, wood, M.Wood, CYL)
		add(cargo, Vector3.new(0.12, 1.56, 1.56), cf * CFrame.new(0, 0.55, 0) * VERT, iron, M.Metal, CYL)
		add(cargo, Vector3.new(0.12, 1.56, 1.56), cf * CFrame.new(0, -0.55, 0) * VERT, iron, M.Metal, CYL)
	end
	add(cargo, Vector3.new(1.6, 1.6, 1.6), CFrame.new(11.6, G + 0.8, -31.6) * CFrame.Angles(0, math.rad(15), 0), deck, M.WoodPlanks)
	-- ship's wheels on the corner columns
	for _, s in { -1, 1 } do
		local cf = CFrame.new(24 * s, 9.5, -30.3)
		ring(wheels, cf, 2.8, 2.3, wood, M.Wood)
		for k = 0, 3 do
			add(wheels, Vector3.new(0.18, 3.6, 0.18), cf * CFrame.Angles(0, 0, k * math.pi / 4), wood, M.Wood)
		end
		add(wheels, Vector3.new(0.6, 0.6, 0.6), cf, brass, M.Metal, BALL)
		-- brass ship lanterns either side of the door
		local lx = 6.2 * s
		add(lamps, Vector3.new(0.25, 0.25, 0.8), CFrame.new(lx, 8.6, -28.8), brass, M.Metal)
		add(lamps, Vector3.new(1.0, 0.25, 1.0), CFrame.new(lx, 8.55, -29.2), brass, M.Metal)
		add(lamps, Vector3.new(0.9, 0.2, 0.9), CFrame.new(lx, 7.25, -29.2), brass, M.Metal)
		add(lamps, Vector3.new(0.65, 1.05, 0.65), CFrame.new(lx, 7.9, -29.2), glow, M.Neon, nil, { glow, 12, 1.1 })
		-- rope swags over each window, knotted at the ends and the middle
		local wx = 15 * s
		for i = 0, 11 do
			local t = i / 11
			local xx = wx - 5.5 + t * 11
			local yy = 12.2 - 0.9 * (1 - (t * 2 - 1) ^ 2)
			add(ropes, Vector3.new(0.35, 0.35, 0.35), CFrame.new(xx, yy, -28.75), rope, M.Fabric, BALL)
		end
		for _, kx in { -5.5, 0, 5.5 } do
			add(ropes, Vector3.new(0.6, 0.6, 0.6), CFrame.new(wx + kx, if kx == 0 then 11.3 else 12.2, -28.8), rope, M.Fabric, BALL)
		end
	end
	return { anchor, cargo, wheels, lamps, ropes }
end

BUILD.Cosmic = function()
	local night, violet, aurora, magenta, starC, gold = C(20, 24, 56), C(150, 110, 230), C(50, 160, 210), C(176, 71, 159), C(255, 242, 204), C(230, 200, 140)
	local planets, arch, comets = newModel("Planets"), newModel("StarArch"), newModel("Comets")
	-- a ringed planet (left) and a planet with its moon (right) on dark plinths
	for _, s in { -1, 1 } do
		local x, z = 9 * s, -32.5
		add(planets, Vector3.new(1.6, 0.6, 1.6), CFrame.new(x, G + 0.3, z), night, M.SmoothPlastic)
		add(planets, Vector3.new(1.6, 0.15, 0.15), CFrame.new(x, G + 1.35, z) * VERT, violet, M.Metal, CYL)
		add(planets, Vector3.new(2.3, 2.3, 2.3), CFrame.new(x, G + 3.3, z), if s < 0 then magenta else aurora, M.SmoothPlastic, BALL)
		if s < 0 then
			add(planets, Vector3.new(0.12, 3.8, 3.8), CFrame.new(x, G + 3.3, z) * CFrame.Angles(math.rad(20), 0, math.rad(90)) * CFrame.Angles(0, 0, 0), gold, M.Neon, CYL)
		else
			add(planets, Vector3.new(0.7, 0.7, 0.7), CFrame.new(x + 1.5, G + 4.3, z - 0.4), starC, M.Neon, BALL)
		end
		add(planets, Vector3.new(0.4, 0.4, 0.4), CFrame.new(x, G + 3.3, z - 1.25), starC, M.Neon, BALL, { violet, 12, 1.2 })
		-- comets streaking over each window: a bright head and a fading tail
		local wx = 15 * s
		local head = CFrame.new(wx + 3 * s, 11.6, -28.7) * CFrame.Angles(0, 0, math.rad(-12 * s))
		star(comets, head, 0.9, starC, M.Neon)
		for k, c in { { 1.6, 0.5, aurora }, { 1.8, 0.38, violet }, { 2.0, 0.26, magenta } } do
			add(comets, Vector3.new(c[1], c[2], 0.08), head * CFrame.new(-s * (0.6 + (k - 0.5) * 1.6), 0, 0.02), c[3], M.Neon)
		end
	end
	-- a constellation arch around the door: stars joined by thin glowing lines
	local pts = {}
	for i = 0, 6 do
		local a = math.rad(15 + i * 25)
		table.insert(pts, Vector3.new(math.cos(a) * 5.6, 5.4 + math.sin(a) * 5.6 + (if i % 2 == 0 then 0 else 0.4), -33.4))
	end
	for i, p in pts do
		star(arch, CFrame.new(p), if i == 4 then 0.95 else 0.6, starC, M.Neon)
		if i < #pts then
			local q = pts[i + 1]
			local mid, len = (p + q) / 2, (q - p).Magnitude
			add(arch, Vector3.new(len, 0.06, 0.06), CFrame.lookAt(mid, q) * CFrame.Angles(0, math.rad(90), 0), violet, M.Neon)
		end
	end
	add(arch, Vector3.new(0.5, 0.5, 0.5), CFrame.new(pts[4]) * CFrame.new(0, 0, -0.1), starC, M.Neon, BALL, { starC, 14, 1 })
	return { planets, arch, comets }
end

BUILD.Sakura = function()
	local pink, light, rose, trunk, white, red, paper = C(255, 183, 213), C(255, 214, 230), C(215, 70, 150), C(90, 60, 50), C(248, 240, 244), C(200, 40, 50), C(255, 236, 228)
	local trees, lanterns, garland, petals = newModel("BlossomTrees"), newModel("PaperLanterns"), newModel("BlossomGarland"), newModel("PetalPath")
	for _, s in { -1, 1 } do
		-- a little cherry tree in a white pot either side of the door
		local x, z = 9 * s, -32.5
		add(trees, Vector3.new(1.4, 1.8, 1.8), CFrame.new(x, G + 0.7, z) * VERT, white, M.Marble, CYL)
		add(trees, Vector3.new(2.4, 0.35, 0.35), CFrame.new(x, G + 2.4, z) * CFrame.Angles(0, 0, math.rad(90 - 10 * s)), trunk, M.Wood, CYL)
		add(trees, Vector3.new(1.6, 0.25, 0.25), CFrame.new(x + 0.45 * s, G + 3.7, z) * CFrame.Angles(0, 0, math.rad(90 + 30 * s)), trunk, M.Wood, CYL)
		for _, b in { { 0, 4.6, 0, 2.4, pink }, { 0.9, 4.2, 0.4, 1.8, light }, { -0.9, 4.3, -0.3, 1.9, pink }, { 0.3, 5.3, -0.4, 1.6, light }, { -0.4, 4.9, 0.6, 1.5, rose } } do
			add(trees, Vector3.new(b[4], b[4], b[4]), CFrame.new(x + b[1] * s, G + b[2], z + b[3]), b[5], M.SmoothPlastic, BALL)
		end
		-- round paper lanterns hanging across each window
		for i, lx in { 10.5, 14, 17.5, 21 } do
			local xx, drop = s * lx, if i % 2 == 0 then 1.4 else 0.8
			add(lanterns, Vector3.new(drop, 0.05, 0.05), CFrame.new(xx, 12.4 - drop / 2, -29.3) * VERT, trunk, M.SmoothPlastic, CYL)
			add(lanterns, Vector3.new(1.15, 1.15, 1.15), CFrame.new(xx, 12.4 - drop - 0.6, -29.3), paper, M.Neon, BALL, if i == 2 then { C(255, 170, 190), 12, 1 } else nil)
			add(lanterns, Vector3.new(0.18, 0.6, 0.6), CFrame.new(xx, 12.4 - drop - 0.02, -29.3) * VERT, red, M.SmoothPlastic, CYL)
			add(lanterns, Vector3.new(0.18, 0.6, 0.6), CFrame.new(xx, 12.4 - drop - 1.18, -29.3) * VERT, red, M.SmoothPlastic, CYL)
		end
		-- a blossom garland along the top of each window
		for i = 0, 14 do
			local t = i / 14
			add(garland, Vector3.new(0.5, 0.5, 0.5), CFrame.new(15 * s - 5.5 + t * 11, 12.2 - 0.5 * (1 - (t * 2 - 1) ^ 2), -28.75), if i % 2 == 0 then pink else white, M.SmoothPlastic, BALL)
		end
	end
	-- fallen petals on the way in
	local rnd = Random.new(42)
	for _ = 1, 34 do
		local px, pz = rnd:NextNumber(-5, 5), rnd:NextNumber(-44, -36.5)
		add(petals, Vector3.new(0.04, 0.45, 0.3), CFrame.new(px, G + 0.03, pz) * CFrame.Angles(0, rnd:NextNumber(0, 6.28), 0) * VERT, if rnd:NextNumber() < 0.5 then pink else light, M.SmoothPlastic, CYL)
	end
	return { trees, lanterns, garland, petals }
end

BUILD.Perlas = function()
	local nacre, pearl, lagoon, champ, capiz = C(241, 230, 226), C(252, 250, 255), C(110, 180, 190), C(214, 184, 120), C(223, 243, 255)
	local clams, lamps, strands = newModel("PearlClams"), newModel("CapizLanterns"), newModel("PearlStrands")
	for _, s in { -1, 1 } do
		-- an open giant clam with a glowing pearl on a lagoon-blue plinth either side of the door
		local x, z = 9 * s, -32.5
		add(clams, Vector3.new(1.9, 1.1, 1.9), CFrame.new(x, G + 0.55, z), lagoon, M.Marble)
		add(clams, Vector3.new(2.1, 0.15, 2.1), CFrame.new(x, G + 1.15, z), champ, M.Metal)
		add(clams, Vector3.new(0.3, 2.4, 2.4), CFrame.new(x, G + 1.4, z) * VERT, nacre, M.Marble, CYL)
		add(clams, Vector3.new(0.3, 2.4, 2.4), CFrame.new(x, G + 1.25, z + 0.9) * CFrame.new(0, 0.95, 0.1) * CFrame.Angles(math.rad(-60), 0, 0) * CFrame.new(0, 0, -0.0) * CFrame.Angles(0, 0, math.rad(90)), nacre, M.Marble, CYL)
		add(clams, Vector3.new(0.9, 0.9, 0.9), CFrame.new(x, G + 2.0, z - 0.1), pearl, M.Neon, BALL, { capiz, 14, 1.3 })
		-- square capiz lanterns either side of the door
		local lx = 6.2 * s
		add(lamps, Vector3.new(0.25, 0.25, 0.8), CFrame.new(lx, 8.6, -28.8), champ, M.Metal)
		add(lamps, Vector3.new(1.1, 0.2, 1.1), CFrame.new(lx, 8.55, -29.2), champ, M.Metal)
		add(lamps, Vector3.new(1.1, 0.2, 1.1), CFrame.new(lx, 7.25, -29.2), champ, M.Metal)
		add(lamps, Vector3.new(0.9, 1.1, 0.9), CFrame.new(lx, 7.9, -29.2), capiz, M.Neon, nil, { capiz, 12, 1.1 })
		-- two swags of pearls over each window
		local wx = 15 * s
		for strand, sag in { 1.3, 0.7 } do
			for i = 0, 20 do
				local t = i / 20
				add(strands, Vector3.new(0.34, 0.34, 0.34) * (if strand == 1 then 1 else 0.8), CFrame.new(wx - 5.5 + t * 11, 12.3 - sag * (1 - (t * 2 - 1) ^ 2), -28.75 - strand * 0.05), pearl, M.SmoothPlastic, BALL)
			end
		end
		add(strands, Vector3.new(0.7, 0.7, 0.7), CFrame.new(wx, 12.3 - 1.3 - 0.4, -28.8), champ, M.Metal, BALL)
	end
	return { clams, lamps, strands }
end

BUILD.Bakunawa = function()
	local void, blood, ember, iron, scale = C(24, 20, 28), C(130, 16, 26), C(255, 80, 50), C(40, 34, 38), C(150, 22, 34)
	local serpents, eclipses, braziers, banners = newModel("SerpentPosts"), newModel("Eclipses"), newModel("EmberBraziers"), newModel("BloodBanners")
	for _, s in { -1, 1 } do
		-- a dark post with a red serpent coiling up it, glowing eyes at the top
		local x, z = 9 * s, -32.5
		add(serpents, Vector3.new(1.6, 0.5, 1.6), CFrame.new(x, G + 0.25, z), iron, M.Slate)
		add(serpents, Vector3.new(5, 0.6, 0.6), CFrame.new(x, G + 3, z) * VERT, void, M.Slate, CYL)
		for i = 0, 20 do
			local t = i / 20
			local a = t * 3 * math.pi * 2 * s
			local d = 0.75 - 0.35 * t
			add(serpents, Vector3.new(d, d, d), CFrame.new(x + math.cos(a) * 0.55, G + 0.8 + t * 4.4, z + math.sin(a) * 0.55), scale, M.SmoothPlastic, BALL)
		end
		add(serpents, Vector3.new(0.85, 0.65, 1.1), CFrame.new(x, G + 5.75, z - 0.35), blood, M.SmoothPlastic)
		for _, e in { -0.22, 0.22 } do
			add(serpents, Vector3.new(0.18, 0.18, 0.18), CFrame.new(x + e, G + 5.9, z - 0.9), ember, M.Neon, BALL, if e < 0 then { ember, 8, 1 } else nil)
		end
		-- an eclipse on each corner column: a black moon over a burning red ring
		local cf = CFrame.new(24 * s, 12.6, -30.4)
		add(eclipses, Vector3.new(0.3, 2.8, 2.8), cf * FACE, void, M.SmoothPlastic, CYL)
		add(eclipses, Vector3.new(0.2, 3.4, 3.4), cf * CFrame.new(0, 0, 0.12) * FACE, ember, M.Neon, CYL, { ember, 12, 1.2 })
		-- iron braziers with embers in front of each window
		local bx, bz = 15 * s, -31.5
		add(braziers, Vector3.new(2.2, 0.5, 0.5), CFrame.new(bx, G + 1.1, bz) * VERT, iron, M.Metal, CYL)
		add(braziers, Vector3.new(0.6, 1.7, 1.7), CFrame.new(bx, G + 2.4, bz) * VERT, iron, M.Metal, CYL)
		add(braziers, Vector3.new(1.0, 1.0, 1.0), CFrame.new(bx, G + 2.9, bz), ember, M.Neon, BALL, { ember, 14, 1.4 })
		-- blood-red banners with a glowing ember moon
		banner(banners, 15 * s - 6.8, 7.5, blood, iron, ember, nil)
		banner(banners, 15 * s + 6.8, 7.5, blood, iron, ember, nil)
	end
	return { serpents, eclipses, braziers, banners }
end

-- ===== merge, place, copy =====
local function finish(m, folder, wall)
	local model = Instance.new("Model")
	model.Name = m.name
	model.Parent = workspace -- unions need the parts in the world
	local groups, order = {}, {}
	for _, p in m.parts do
		p.Parent = model
		local key = p.Color:ToHex() .. p.Material.Name
		if groups[key] == nil then
			groups[key] = {}
			table.insert(order, key)
		end
		table.insert(groups[key], p)
	end
	for _, key in order do
		local g = groups[key]
		if #g > 1 then
			local first = table.remove(g, 1)
			local ok, u = pcall(function()
				return first:UnionAsync(g)
			end)
			if ok and u then
				u.UsePartColor = true
				u.Color, u.Material = first.Color, first.Material
				u.Anchored, u.CanCollide, u.CanTouch, u.CanQuery = true, false, false, false
				u.Name = m.name .. "_" .. first.Material.Name
				u.Parent = model
				first:Destroy()
				for _, p in g do
					p:Destroy()
				end
			else
				warn("[BuildSetDecor] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in m.done do
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Parent = model
	end
	for _, p in m.lights do
		p.Parent = model
	end
	model:SetAttribute("ShowWithWall", wall)
	model.Parent = folder
	return model
end

local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage
local report = {}
for _, set in WHICH do
	local folderName = "Decor_Set" .. set
	for _, plot in plots:GetChildren() do
		local old = plot:FindFirstChild("Facade") and plot.Facade:FindFirstChild(folderName)
		if old then
			old.Name = plot.Name .. "_" .. folderName .. "_" .. os.time()
			old.Parent = archive
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = base.Facade
	local count = 0
	for _, m in BUILD[set]() do
		local model = finish(m, folder, "WallSet" .. set)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				count += 1
			end
		end
	end
	for _, plot in plots:GetChildren() do
		if plot ~= base and plot:FindFirstChild("Facade") then
			local copy = folder:Clone()
			local delta = plot:GetPivot() * pv0:Inverse()
			for _, model in copy:GetChildren() do
				model:PivotTo(delta * model:GetPivot())
			end
			copy.Parent = plot.Facade
		end
	end
	table.insert(report, string.format("%s: %d parts per plot", folderName, count))
end
print("[BuildSetDecor] done\n" .. table.concat(report, "\n") .. "\nSave the place.")
return table.concat(report, "\n")
