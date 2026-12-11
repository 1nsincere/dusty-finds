-- BuildWinterInterior.luau: the Winter Lodge indoor decor (theme interior #7; docs/22). Frosted slate, pine, ember red, snowflakes.
-- Studio EDIT mode, Command Bar, then File > Save. Builds Plot<n>.ThemeInterior.Decor_Winter (ShowWithWall = "WallWinter").
-- Winter is a permanent paid theme (Config.Seasons), so this shows all year when the owner uses the Frosted Slate wall.
-- Hidden when built, no collision. Re-running moves the old folder to ServerStorage.DecorArchive (nothing is deleted).
-- Coordinates are plot-local (Floor centre). Ground floor y 0.7 / ceiling 17.3; upstairs floor 18.5; walls x +-27; back room z 29..60.
-- Side walls: display shelves and wall slots reach y ~11, so wall snowflakes live at y 11.6..14.4.
-- The upper back room is an OPEN roof deck (no ceiling): nothing hangs there, everything stands on the floor.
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

local SNOW, ICE, PINE, EMBER = C(248, 250, 255), C(170, 215, 245), C(46, 96, 70), C(194, 59, 59)
local LOG, STONE, IRON, FLAME = C(108, 68, 40), C(140, 146, 156), C(52, 52, 58), C(255, 150, 60)
local CREAM, CARROT, GLOW = C(240, 228, 206), C(240, 130, 40), C(255, 196, 130)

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
	local pts, last = { a }, a
	for i = 1, 6 do
		local t = i / 6
		local pt = a:Lerp(b, t) - V(0, sag * (1 - (2 * t - 1) ^ 2), 0)
		bar(m, last, pt, thick, color, mat)
		table.insert(pts, pt)
		last = pt
	end
	return pts
end

-- a six-armed snowflake. cf = centre, its LookVector points out of the flake (into the room for wall flakes)
local function snowflake(m, cf, r, color, mat)
	for k = 0, 5 do
		local a = math.rad(k * 60)
		local dir = V(math.cos(a), math.sin(a), 0)
		local tip = dir * r
		local o = cf.Position
		local rot = cf - o
		bar(m, o, o + rot * tip, r * 0.12, color, mat)
		for _, s in { -1, 1 } do -- two little branches per arm
			local mid = dir * r * 0.6
			local side = V(math.cos(a + s * math.rad(45)), math.sin(a + s * math.rad(45)), 0) * r * 0.3
			bar(m, o + rot * mid, o + rot * (mid + side), r * 0.08, color, mat)
		end
	end
	add(m, V(r * 0.3, r * 0.3, r * 0.3), cf, color, mat, BALL)
end

-- an iron lantern hanging on a chain, warm flame inside
local function lantern(m, x, z, ceiling, y, s, light)
	bar(m, V(x, ceiling, z), V(x, y + s * 0.9, z), 0.08, IRON, M.Metal)
	add(m, V(s * 0.9, s * 0.15, s * 0.9), CFrame.new(x, y + s * 0.75, z), IRON, M.Metal)
	add(m, V(s, s * 0.15, s), CFrame.new(x, y - s * 0.6, z), IRON, M.Metal)
	for _, d in { V(-1, 0, -1), V(1, 0, -1), V(-1, 0, 1), V(1, 0, 1) } do
		add(m, V(0.1, s * 1.35, 0.1), CFrame.new(V(x, y + 0.07, z) + d * s * 0.42), IRON, M.Metal)
	end
	add(m, V(s * 0.75, s * 1.2, s * 0.75), CFrame.new(x, y + 0.07, z), ICE, M.Glass)
	add(m, V(s * 0.3, s * 0.45, s * 0.3), CFrame.new(x, y, z), FLAME, M.Neon, BALL, light)
end

local function snowman(m, x, y, z, s, dir)
	local cf = CFrame.lookAt(V(x, y, z), V(x, y, z) + dir)
	add(m, V(s * 1.6, s * 1.5, s * 1.6), cf * CFrame.new(0, s * 0.75, 0), SNOW, M.Snow, BALL)
	add(m, V(s * 1.15, s * 1.1, s * 1.15), cf * CFrame.new(0, s * 1.95, 0), SNOW, M.Snow, BALL)
	add(m, V(s * 0.8, s * 0.8, s * 0.8), cf * CFrame.new(0, s * 2.8, 0), SNOW, M.Snow, BALL)
	add(m, V(s * 0.35, s * 0.12, s * 0.12), cf * CFrame.new(0, s * 2.8, -s * 0.5) * CFrame.Angles(0, math.rad(90), 0), CARROT, M.SmoothPlastic, CYL)
	for _, sx in { -1, 1 } do
		add(m, V(s * 0.12, s * 0.12, s * 0.12), cf * CFrame.new(sx * s * 0.15, s * 2.95, -s * 0.36), IRON, M.SmoothPlastic, BALL)
		bar(m, (cf * CFrame.new(sx * s * 0.5, s * 2, 0)).Position, (cf * CFrame.new(sx * s * 1.2, s * 2.5, 0)).Position, s * 0.08, LOG, M.Wood)
	end
	add(m, V(s * 1, s * 0.22, s * 1), cf * CFrame.new(0, s * 2.42, 0), EMBER, M.Fabric) -- scarf
	add(m, V(s * 0.22, s * 0.6, s * 0.12), cf * CFrame.new(s * 0.3, s * 2.15, -s * 0.48), EMBER, M.Fabric)
	add(m, V(s * 0.6, s * 0.12, s * 0.6), cf * CFrame.new(0, s * 3.2, 0) * VERT, EMBER, M.Fabric, CYL) -- beanie
	add(m, V(s * 0.25, s * 0.25, s * 0.25), cf * CFrame.new(0, s * 3.35, 0), CREAM, M.Fabric, BALL)
end

local function pine(m, x, y, z, s)
	add(m, V(1.2 * s, 0.6 * s, 0.6 * s), CFrame.new(x, y + 0.6 * s, z) * VERT, LOG, M.Wood, CYL)
	for i, r in { 3, 2.3, 1.5 } do
		add(m, V(1.4 * s, r * s, r * s), CFrame.new(x, y + (0.8 + i * 1.2) * s, z) * VERT, PINE, M.Grass, CYL)
		add(m, V(0.3 * s, (r - 0.3) * s, (r - 0.3) * s), CFrame.new(x, y + (1.55 + i * 1.2) * s, z) * VERT, SNOW, M.Snow, CYL) -- snow on each layer
	end
end

local function knitRug(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), EMBER, M.Fabric)
	add(m, V(w - 0.8, 0.1, d - 0.8), CFrame.new(x, y + 0.05, z), CREAM, M.Fabric)
	for i = -2, 2 do -- a zigzag band of red diamonds
		add(m, V(0.9, 0.12, 0.9), CFrame.new(x + i * w * 0.18, y + 0.06, z - d * 0.3) * CFrame.Angles(0, math.rad(45), 0), EMBER, M.Fabric)
		add(m, V(0.9, 0.12, 0.9), CFrame.new(x + i * w * 0.18, y + 0.06, z + d * 0.3) * CFrame.Angles(0, math.rad(45), 0), EMBER, M.Fabric)
	end
	add(m, V(w * 0.35, 0.13, w * 0.35), CFrame.new(x, y + 0.07, z) * CFrame.Angles(0, math.rad(45), 0), PINE, M.Fabric)
	snowflake(m, CFrame.new(x, y + 0.16, z) * CFrame.Angles(math.rad(-90), 0, 0), w * 0.16, SNOW, M.Fabric)
end

local function icicles(m, a, b, n)
	for i = 0, n - 1 do
		local p = a:Lerp(b, (i + 0.5) / n)
		local len = 0.6 + ((i * 7) % 5) * 0.2
		add(m, V(0.22, len, 0.22), CFrame.new(p - V(0, len / 2, 0)), ICE, M.Ice)
		add(m, V(0.12, len * 0.4, 0.12), CFrame.new(p - V(0, len * 1.15, 0)), ICE, M.Ice)
	end
end

-- ===== main shop =====
-- pine garlands along the top of both side walls (from z -22: the front corner pillars start at -22.4), snowflakes between
local garland = model("SnowGarland")
for _, sx in { -1, 1 } do
	local x = sx * 26.3
	for i = 0, 3 do
		local z0 = -22 + i * 11.5
		swag(garland, V(x, 16.6, z0), V(x, 16.6, z0 + 11.5), 1.1, 0.32, PINE, M.Grass)
		swag(garland, V(x, 16.45, z0), V(x, 16.45, z0 + 11.5), 0.95, 0.1, EMBER, M.Fabric)
		snowflake(garland, CFrame.lookAt(V(x - sx * 0.1, 15.2, z0 + 5.75), V(0, 15.2, z0 + 5.75)), 0.6, SNOW)
	end
end

local flakes = model("WallSnowflakes")
for i, z in { -16, -2, 12 } do
	snowflake(flakes, CFrame.lookAt(V(-26.5, 13, z), V(0, 13, z)), if i == 2 then 1.4 else 1.2, if i == 2 then ICE else SNOW)
end
for i, z in { -12, 4, 18 } do
	snowflake(flakes, CFrame.lookAt(V(26.5, 13, z), V(0, 13, z)), if i == 2 then 1.4 else 1.2, if i == 2 then ICE else SNOW)
end

local lamps = model("Lanterns")
lantern(lamps, -15, 6, 17.35, 13.8, 1.4, { 16, 0.8 })
lantern(lamps, 2, -6, 17.35, 13.8, 1.4, { 16, 0.8 })

local rug = model("KnitRug")
knitRug(rug, 0, 0.72, -17, 9, 12)

-- front-left corner, the only free box: x -22.2..-14.2, z -26.4..-22.6 (walls step in to -22.4, delivery from -14)
local corner = model("SnowmanCorner")
snowman(corner, -16.4, 0.7, -24.4, 1.15, V(0, 0, 1))
for _, dx in { -21.4, -20.3 } do -- a pair of skis leaning on the front wall
	add(corner, V(0.7, 6.4, 0.12), CFrame.new(dx, 3.8, -25.95) * CFrame.Angles(math.rad(-8), 0, 0), EMBER, M.SmoothPlastic)
end
add(corner, V(0.1, 5.4, 0.1), CFrame.new(-19.4, 3.3, -25.8) * CFrame.Angles(math.rad(-8), 0, math.rad(4)), IRON, M.Metal) -- poles
add(corner, V(0.1, 5.4, 0.1), CFrame.new(-19, 3.3, -25.8) * CFrame.Angles(math.rad(-8), 0, math.rad(-4)), IRON, M.Metal)
add(corner, V(2.2, 0.3, 1.2), CFrame.new(-20.4, 0.95, -23.6), LOG, M.Wood) -- a little sled
for _, sz in { -0.5, 0.5 } do
	add(corner, V(2.6, 0.12, 0.12), CFrame.new(-20.4, 0.76, -23.6 + sz), EMBER, M.Metal)
end

-- ===== back room =====
local backWall = model("BackFlakes", "BackRoom")
snowflake(backWall, CFrame.lookAt(V(-14, 10.5, 59.3), V(-14, 10.5, 0)), 2, SNOW) -- beside the back window (about x -9.5..9.5)
snowflake(backWall, CFrame.lookAt(V(14, 10.5, 59.3), V(14, 10.5, 0)), 2, ICE)
icicles(backWall, V(-26.5, 17.2, 59.2), V(26.5, 17.2, 59.2), 22)

local gear = model("WinterGear", "BackRoom")
for _, c in { { -24, 56.2, 0 }, { -21, 56.6, 0 } } do
	add(gear, V(2.6, 2.4, 2.6), CFrame.new(c[1], 1.9, c[2]), LOG, M.WoodPlanks)
end
add(gear, V(2.4, 0.5, 2.2), CFrame.new(-24, 3.35, 56.2), EMBER, M.Fabric) -- folded knit blankets
add(gear, V(2.3, 0.45, 2.1), CFrame.new(-24, 3.8, 56.2), CREAM, M.Fabric)
pine(gear, 23, 0.7, 56.4, 0.9)
snowman(gear, 20, 0.7, 57, 0.8, V(0, 0, -1))

local backLamps = model("BackLamps", "BackRoom")
lantern(backLamps, -10, 50, 17.4, 14, 1.2, { 14, 0.7 })
lantern(backLamps, 10, 50, 17.4, 14, 1.2)

-- ===== showroom (upstairs) =====
local big = model("SnowflakeChandelier", "Showroom")
local hub = V(-3, 29, -16)
snowflake(big, CFrame.new(hub), 3.2, SNOW) -- facing the stairs, like the giant parol
snowflake(big, CFrame.new(hub + V(0, 0, 0.3)), 2, ICE, M.Neon)
add(big, V(1, 1, 1), CFrame.new(hub + V(0, 0, -0.3)), GLOW, M.Neon, BALL, { 24, 1, C(200, 230, 255) })
for _, d in { V(-2.4, 2.2, 0), V(2.4, 2.2, 0), V(0, 3.2, 0) } do
	bar(big, hub + d, V(hub.X + d.X * 0.3, 37, hub.Z), 0.1, SNOW, M.Fabric)
end
for k = 0, 5 do -- small flakes floating round it
	local a = k * math.pi / 3 + 0.4
	local p = hub + V(math.cos(a) * 6, -1.5 + (k % 3) * 0.8, math.sin(a) * 6)
	bar(big, p, V(p.X, 37, p.Z), 0.04, SNOW, M.Fabric)
	snowflake(big, CFrame.lookAt(p, p + V(0, 0, -1)), 0.6, ICE)
end

local banners = model("WinterBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		bar(banners, V(x, 31, z - 3), V(x, 31, z + 3), 0.3, LOG, M.Wood)
		for i = 0, 4 do
			add(banners, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then EMBER else CREAM, M.Fabric)
		end
		add(banners, V(0.18, 0.25, 5), CFrame.new(x, 25.5, z), PINE, M.Fabric)
	end
end
local showRug = model("ShowRug", "Showroom")
knitRug(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room (open roof deck): fire pit corner =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46: only the right side (x 16..26) and the corners are free.
local fire = model("FirePit", "UpperBackRoom")
local fx, fz = 22, 53.5
for k = 0, 9 do -- a ring of stones
	local a = k * math.pi / 5
	add(fire, V(1.1, 0.8, 1.1), CFrame.new(fx + math.cos(a) * 2, 18.9, fz + math.sin(a) * 2), STONE, M.Slate, BALL)
end
for k = 0, 2 do -- crossed logs
	local a = k * math.pi / 3
	add(fire, V(3, 0.5, 0.5), CFrame.new(fx, 19.0, fz) * CFrame.Angles(0, a, 0), LOG, M.Wood, CYL)
end
add(fire, V(1.2, 1.8, 1.2), CFrame.new(fx, 20.1, fz), FLAME, M.Neon, BALL, { 18, 1, FLAME })
add(fire, V(0.7, 1.2, 0.7), CFrame.new(fx + 0.3, 20.7, fz - 0.2), C(255, 210, 90), M.Neon, BALL)
for _, dz in { -3.6, 3.6 } do -- log benches either side of the fire
	add(fire, V(4.4, 1.2, 1.2), CFrame.new(fx + 0.5, 19.1, fz + dz), LOG, M.Wood, CYL)
end
local lounge = model("Lounge", "UpperBackRoom")
knitRug(lounge, 18, 18.5, fz, 4, 10)
pine(lounge, -24, 18.5, 57, 0.8)
pine(lounge, 23.5, 18.5, 31.5, 0.8)
snowman(lounge, 25, 18.5, 58.2, 0.8, V(-1, 0, -1).Unit)
for _, h in { { 25.6, 48.2, -1.2 }, { 17, 58.6, 1.2 } } do -- standing lantern posts with an arm (nothing to hang from up here)
	bar(lounge, V(h[1], 18.5, h[2]), V(h[1], 24, h[2]), 0.25, IRON, M.Metal)
	bar(lounge, V(h[1], 23.9, h[2]), V(h[1] + h[3], 23.9, h[2]), 0.15, IRON, M.Metal)
	lantern(lounge, h[1] + h[3], h[2], 23.9, 22.6, 0.9, { 12, 0.6 })
end

-- ===== merge per colour, place, copy (same as the other builders; glass lanterns stay see-through) =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Winter"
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
				warn("[BuildWinterInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", if p.Material == M.Glass then 0.5 elseif p.Material == M.Ice then 0.2 else 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallWinter")
	out:SetAttribute("NeedsRoom", m.room)
	out.Parent = built
	task.wait()
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Winter")
	if old then
		old.Name = plot.Name .. "_Interior_Winter_" .. os.time()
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
return string.format("Winter interior: %d parts per plot", count)
