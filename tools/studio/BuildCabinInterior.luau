-- BuildCabinInterior.luau: the Cozy Cabin indoor decor (theme interior #2, after the Beach House pilot; docs/22).
-- Studio EDIT mode, Command Bar, then File > Save. Builds Plot<n>.ThemeInterior.Decor_Cabin: Models tagged ShowWithWall = "WallCabin"
-- (+ NeedsRoom for the expansion rooms); SeasonService shows them. Hidden when built. No collision. Re-running moves the old folder to
-- ServerStorage.DecorArchive (nothing is deleted).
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
local VERT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing up
local ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- a cylinder lying along z
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder

-- the Cabin walls are honey logs: the decor is darker wood, iron, cream, pine green and plaid red so it stands out
local WALNUT, LOG, BARK = C(92, 58, 36), C(128, 86, 52), C(70, 46, 30)
local IRON, CREAM, PINE = C(40, 38, 36), C(238, 222, 190), C(52, 92, 62)
local PLAID, PLAID2, STONE, ANTLER = C(168, 46, 42), C(46, 70, 52), C(128, 122, 114), C(226, 210, 180)
local GLOW, FLAME = C(255, 196, 120), C(255, 140, 50)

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

-- a straight bar (beam, chain, antler tine) between two points
local function bar(m, a, b, thick, color, mat)
	add(m, V(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
end

-- a round log between two points
local function log(m, a, b, r, color)
	add(m, V((b - a).Magnitude, r * 2, r * 2), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), color or LOG, M.Wood, CYL)
end

-- an iron lantern hanging on a chain from the ceiling: cap, four corner posts, a warm glowing core
local function lantern(m, x, z, ceiling, bottom)
	bar(m, V(x, ceiling, z), V(x, bottom + 2.2, z), 0.12, IRON, M.Metal)
	add(m, V(1.6, 0.3, 1.6), CFrame.new(x, bottom + 2.1, z), IRON, M.Metal)
	add(m, V(1.6, 0.25, 1.6), CFrame.new(x, bottom, z), IRON, M.Metal)
	for _, c in { { -0.7, -0.7 }, { -0.7, 0.7 }, { 0.7, -0.7 }, { 0.7, 0.7 } } do
		add(m, V(0.14, 2, 0.14), CFrame.new(x + c[1], bottom + 1.05, z + c[2]), IRON, M.Metal)
	end
	add(m, V(1, 1.4, 1), CFrame.new(x, bottom + 1.05, z), GLOW, M.Neon, nil, { 16, 0.8 })
end

-- a plaid rug: red base, dark green bands both ways, thin cream lines
local function plaid(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), PLAID, M.Fabric)
	for _, f in { -0.3, 0, 0.3 } do
		add(m, V(w - 0.4, 0.1, d * 0.1), CFrame.new(x, y + 0.05, z + f * d), PLAID2, M.Fabric)
		add(m, V(w * 0.1, 0.1, d - 0.4), CFrame.new(x + f * w, y + 0.06, z), PLAID2, M.Fabric)
	end
	add(m, V(w - 0.4, 0.11, 0.15), CFrame.new(x, y + 0.07, z - d * 0.15), CREAM, M.Fabric)
	add(m, V(w - 0.4, 0.11, 0.15), CFrame.new(x, y + 0.07, z + d * 0.15), CREAM, M.Fabric)
end

-- a little pine tree: trunk and three stacked tiers
local function pine(m, x, y, z, s)
	add(m, V(1.4 * s, 0.8 * s, 0.8 * s), CFrame.new(x, y + 0.7 * s, z) * VERT, BARK, M.Wood, CYL)
	for i, r in { 4.2, 3.2, 2.1 } do
		add(m, V(1.3 * s, r * s, r * s), CFrame.new(x, y + (1.1 + i * 1.2) * s, z) * VERT, PINE, M.Grass, CYL)
	end
	add(m, V(0.6 * s, 0.6 * s, 0.6 * s), CFrame.new(x, y + 5.3 * s, z), GLOW, M.Neon, BALL)
end

-- antlers on a round wooden plaque, flat on a wall. at(u, v) turns wall coordinates into plot-local points
local function antlers(m, at, out, u, v, s)
	add(m, V(0.3, 2.2 * s, 1.7 * s), CFrame.lookAt(at(u, v), at(u, v) + out) * ALONG_Z, WALNUT, M.Wood, CYL)
	for _, side in { -1, 1 } do
		local root = at(u + side * 0.4 * s, v + 0.5 * s)
		local tip = at(u + side * 1.8 * s, v + 2.6 * s)
		bar(m, root, tip, 0.22 * s, ANTLER)
		for k = 1, 3 do
			local p = root:Lerp(tip, k / 3.5)
			bar(m, p, p + (at(u + side * 0.3 * s, v + 1 * s) - at(u, v)), 0.16 * s, ANTLER)
		end
	end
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

-- dark log beams along the top of both side walls, with short braces (above the shelves, below the open roof)
local beams = model("LogBeams")
for _, side in { -1, 1 } do
	local x = side * 26.2
	log(beams, V(x, 16.3, -26), V(x, 16.3, 24), 0.45, WALNUT)
	for z = -21, 19, 10 do
		bar(beams, V(x, 13.6, z), V(x, 16, z + 2.4), 0.35, WALNUT, M.Wood)
	end
end

local lamps = model("IronLanterns")
for _, p in { { -15, -15 }, { -15, 6 }, { 2, -6 }, { 2, 14 } } do
	lantern(lamps, p[1], p[2], 17.35, 12.2)
end

local rug = model("PlaidRug")
plaid(rug, 0, 0.72, -17, 9, 12)

-- firewood stack and a little pine in the front-left corner. Measured 2026-12-08: the walls step in to x -22.4 near the front, Shelf1
-- starts at z -22.4 and the delivery keep-clear starts at x -14, so the free box is x -22.2..-14.2, z -26.4..-22.6. The front-right
-- corner is the counter + queue keep-clear zone: nothing goes there.
local corner = model("FirewoodCorner")
for row = 0, 2 do
	for i = 0, 2 - row do
		local x = -17.5 + i * 1.15 + row * 0.58
		add(corner, V(3.2, 1.1, 1.1), CFrame.new(x, 1.25 + row * 0.98, -24.5) * ALONG_Z, if (i + row) % 2 == 0 then LOG else BARK, M.Wood, CYL)
	end
end
add(corner, V(3.8, 0.3, 3.6), CFrame.new(-16.35, 0.85, -24.5), WALNUT, M.Wood)
pine(corner, -20.2, 0.7, -24.4, 0.9)

-- ===== back room =====
local back = model("AntlerWall", "BackRoom")
local function backWall(x0, y0)
	return function(u, v)
		return V(x0 + u, y0 + v, 59.5)
	end
end
local intoRoom = V(0, 0, -1)
antlers(back, backWall(0, 0), intoRoom, -11.5, 9.5, 1.3) -- beside the back window (y 6..15), never over it
antlers(back, backWall(0, 0), intoRoom, 11.5, 9.5, 1.3)
for _, s in { -1, 1 } do -- two crossed snowshoe paddles further out
	bar(back, V(s * 15, 5, 59.4), V(s * 20, 14.5, 59.4), 0.3, WALNUT, M.Wood)
	add(back, V(1.6, 3.2, 0.2), CFrame.lookAt(V(s * 15.6, 6.2, 59.4), V(s * 20, 14.5, 59.4)) * CFrame.Angles(math.rad(90), 0, 0), LOG, M.Wood)
end

local crates = model("CabinCrates", "BackRoom")
for _, c in { { -24, 56, 0 }, { -21, 56.5, 0 }, { -23, 56.2, 2.6 } } do
	add(crates, V(2.6, 2.6, 2.6), CFrame.new(c[1], 2 + c[3], c[2]), LOG, M.WoodPlanks)
end
for _, x in { 21, 24 } do -- barrels with iron bands
	add(crates, V(3, 2.4, 2.4), CFrame.new(x, 2.2, 56.5) * VERT, WALNUT, M.WoodPlanks, CYL)
	for _, y in { 1.4, 3 } do
		add(crates, V(0.2, 2.5, 2.5), CFrame.new(x, y, 56.5) * VERT, IRON, M.Metal, CYL)
	end
end
local backLamps = model("BackLamps", "BackRoom")
lantern(backLamps, -10, 50, 17.4, 12.2)
lantern(backLamps, 10, 50, 17.4, 12.2)

-- ===== showroom (upstairs) =====
-- centrepiece: a wooden ring chandelier with candles and antlers, on three iron chains
local chand = model("AntlerChandelier", "Showroom")
local hub = V(-3, 29, -16)
local function flat(u, v, up)
	return hub + V(u, up or 0, v)
end
for k = 0, 11 do
	local a, b = k * math.pi / 6, (k + 1) * math.pi / 6
	bar(chand, flat(math.cos(a) * 3.6, math.sin(a) * 3.6), flat(math.cos(b) * 3.6, math.sin(b) * 3.6), 0.55, WALNUT, M.Wood)
end
for k = 0, 5 do
	local a = k * math.pi / 3
	local p = flat(math.cos(a) * 3.6, math.sin(a) * 3.6)
	add(chand, V(1, 0.45, 0.45), CFrame.new(p + V(0, 0.75, 0)) * VERT, CREAM, M.SmoothPlastic, CYL) -- candle
	add(chand, V(0.3, 0.3, 0.3), CFrame.new(p + V(0, 1.4, 0)), FLAME, M.Neon, BALL, if k % 2 == 0 then { 18, 0.8, FLAME } else nil)
	-- an antler tine curling out and up between the candles
	local mid = (k + 0.5) * math.pi / 3
	local root = flat(math.cos(mid) * 3.6, math.sin(mid) * 3.6)
	bar(chand, root, flat(math.cos(mid) * 5, math.sin(mid) * 5, 1.4), 0.22, ANTLER)
end
chand.hang = {}
for k = 0, 2 do
	local a = k * math.pi * 2 / 3
	table.insert(chand.hang, flat(math.cos(a) * 3.6, math.sin(a) * 3.6))
end

local banners = model("PlaidBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		log(banners, V(x, 31, z - 3), V(x, 31, z + 3), 0.2, WALNUT)
		for i = 0, 4 do
			add(banners, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then PLAID else PLAID2, M.Fabric)
		end
		add(banners, V(0.18, 0.25, 5), CFrame.new(x, 25.5, z), CREAM, M.Fabric)
	end
end
local showRug = model("ShowRug", "Showroom")
plaid(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room: the fireplace lounge =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46, so the lounge uses only the right side (x 16..26) and corners.
local fire = model("Fireplace", "UpperBackRoom")
local fx, fy, fz = 25.2, 18.5, 53.5
add(fire, V(2.4, 8.5, 8), CFrame.new(fx, fy + 4.25, fz), STONE, M.Cobblestone) -- the stone chimney breast
add(fire, V(2.2, 5, 3.4), CFrame.new(fx, fy + 10.7, fz), STONE, M.Cobblestone) -- chimney going up
add(fire, V(0.5, 3.2, 4.2), CFrame.new(fx - 1.05, fy + 2, fz), C(26, 22, 20), M.Slate) -- firebox opening
add(fire, V(1.6, 0.5, 9), CFrame.new(fx - 0.6, fy + 5.2, fz), WALNUT, M.Wood) -- mantel
for i, z in { -1, 0, 1 } do
	add(fire, V(2.6, 0.5, 0.5), CFrame.new(fx - 1.4, fy + 0.6, fz + z * 0.9) * CFrame.Angles(0, math.rad(80), 0), BARK, M.Wood, CYL)
	if i == 2 then
		add(fire, V(0.9, 1.4, 1.6), CFrame.new(fx - 1.4, fy + 1.4, fz), FLAME, M.Neon, BALL, { 22, 1.4, FLAME })
	end
end
add(fire, V(0.6, 0.9, 0.6), CFrame.new(fx - 0.9, fy + 1.3, fz - 0.9), C(255, 214, 120), M.Neon, BALL)
add(fire, V(0.6, 0.9, 0.6), CFrame.new(fx - 0.9, fy + 1.3, fz + 0.9), C(255, 214, 120), M.Neon, BALL)
-- on the mantel: two candles and a small pine
for _, z in { fz - 3.2, fz + 3.2 } do
	add(fire, V(1, 0.45, 0.45), CFrame.new(fx - 0.6, fy + 5.95, z) * VERT, CREAM, M.SmoothPlastic, CYL)
	add(fire, V(0.3, 0.3, 0.3), CFrame.new(fx - 0.6, fy + 6.6, z), FLAME, M.Neon, BALL)
end

local lounge = model("Lounge", "UpperBackRoom")
plaid(lounge, 20, fy, fz, 6, 9)
-- an armchair facing the fire
local function armchair(x, z)
	add(lounge, V(3, 1.4, 3), CFrame.new(x, fy + 1.2, z), PLAID, M.Fabric) -- seat
	add(lounge, V(0.8, 3.4, 3), CFrame.new(x - 1.3, fy + 2.2, z), PLAID, M.Fabric) -- back (away from the fire)
	add(lounge, V(3, 1.2, 0.6), CFrame.new(x, fy + 2.3, z - 1.4), PLAID2, M.Fabric)
	add(lounge, V(3, 1.2, 0.6), CFrame.new(x, fy + 2.3, z + 1.4), PLAID2, M.Fabric)
	for _, c in { { -1.2, -1.2 }, { -1.2, 1.2 }, { 1.2, -1.2 }, { 1.2, 1.2 } } do
		add(lounge, V(0.4, 0.5, 0.4), CFrame.new(x + c[1], fy + 0.25, z + c[2]), WALNUT, M.Wood)
	end
end
armchair(18.2, 50)
armchair(18.2, 57)
pine(lounge, -24, fy, 57, 1)
pine(lounge, 23.5, fy, 31.5, 0.9)

-- the pitched roof's underside over the showroom (measured from the mesh for the Beach build, 2026-12-08)
local roofY = 37
for _, pt in chand.hang do
	bar(chand, pt, V(hub.X, roofY, hub.Z), 0.14, IRON, M.Metal)
end

-- ===== merge per colour, place, copy (same as the Beach builder) =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Cabin"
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
				warn("[BuildCabinInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallCabin")
	out:SetAttribute("NeedsRoom", m.room)
	out.Parent = built
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Cabin")
	if old then
		old.Name = plot.Name .. "_Interior_Cabin_" .. os.time()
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
return string.format("Cabin interior: %d parts per plot, chandelier chains to y=%.1f", count, roofY)
