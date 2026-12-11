-- BuildBanigInterior.luau: the Banig Weave indoor decor (theme interior #6; docs/22). Straw, bamboo, ube and capiz: a Filipino native home.
-- Studio EDIT mode, Command Bar, then File > Save. Builds Plot<n>.ThemeInterior.Decor_Banig (ShowWithWall = "WallBanig").
-- Banig is a permanent paid theme (Config.Seasons), so this shows all year when the owner uses the Banig Straw wall.
-- Hidden when built, no collision. Re-running moves the old folder to ServerStorage.DecorArchive (nothing is deleted).
-- Coordinates are plot-local (Floor centre). Ground floor y 0.7 / ceiling 17.3; upstairs floor 18.5; walls x +-27; back room z 29..60.
-- Side walls: display shelves and wall slots reach y ~11, so the wall mats live at y 11.6..14.4.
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

local STRAW, BAMBOO, UBE, RED = C(236, 217, 168), C(168, 132, 70), C(106, 76, 147), C(190, 60, 60)
local GREEN, CAPIZ, GLOW, CLAY = C(60, 130, 80), C(246, 240, 226), C(255, 222, 160), C(170, 90, 56)
local NODE, LEAF, CUSHION = C(120, 92, 46), C(70, 140, 70), C(230, 200, 120)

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

-- a bamboo pole from a to b, with darker nodes every ~2 studs
local function bamboo(m, a, b, thick)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	add(m, V(thick, thick, len), cf, BAMBOO, M.Wood)
	local n = math.max(1, math.floor(len / 2.2))
	for i = 1, n do
		local t = i / (n + 1) - 0.5
		add(m, V(thick + 0.08, thick + 0.08, 0.14), cf * CFrame.new(0, 0, t * len), NODE, M.Wood)
	end
end

local function bar(m, a, b, thick, color, mat)
	add(m, V(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
end

-- a woven banig mat on a wall: straw base with coloured checks. pos = wall surface, normal = into the room
local function mat(m, pos, normal, w, h, c1, c2)
	local cf = CFrame.lookAt(pos, pos + normal)
	add(m, V(w, h, 0.12), cf * CFrame.new(0, 0, -0.06), STRAW, M.Fabric)
	for i = -1, 1 do
		add(m, V(w, 0.22, 0.05), cf * CFrame.new(0, i * h * 0.3, -0.13), c1, M.Fabric)
		add(m, V(0.22, h, 0.05), cf * CFrame.new(i * w * 0.3, 0, -0.14), c2, M.Fabric)
	end
	for _, s in { -1, 1 } do -- diamond centres
		add(m, V(0.45, 0.45, 0.05), cf * CFrame.new(s * w * 0.15, 0, -0.15) * CFrame.Angles(0, 0, math.rad(45)), c1, M.Fabric)
	end
	add(m, V(w + 0.2, 0.14, 0.1), cf * CFrame.new(0, h / 2, -0.08), BAMBOO, M.Wood) -- top and bottom edge sticks
	add(m, V(w + 0.2, 0.14, 0.1), cf * CFrame.new(0, -h / 2, -0.08), BAMBOO, M.Wood)
end

-- a capiz lantern hanging from the ceiling: rings of shell discs round a warm glow
local function capiz(m, x, z, ceiling, y, r, light)
	bar(m, V(x, ceiling, z), V(x, y + r * 1.2, z), 0.08, BAMBOO, M.Fabric)
	add(m, V(r * 1.1, r * 1.1, r * 1.1), CFrame.new(x, y, z), GLOW, M.Neon, BALL, light)
	for tier, rr in { r * 0.6, r, r * 0.8 } do
		local yy = y + (2 - tier) * r * 0.5
		local n = 8
		for k = 0, n - 1 do
			local a = k * math.pi * 2 / n + tier * 0.2
			add(m, V(0.06, r * 0.5, r * 0.5), CFrame.new(x + math.cos(a) * rr, yy, z + math.sin(a) * rr) * CFrame.Angles(0, -a, 0), CAPIZ, M.Glass, CYL)
		end
	end
	for k = 0, 5 do -- shell strands below
		local a = k * math.pi / 3
		for j = 1, 3 do
			add(m, V(0.05, 0.3, 0.3), CFrame.new(x + math.cos(a) * r * 0.5, y - r * 0.6 - j * 0.35, z + math.sin(a) * r * 0.5), CAPIZ, M.Glass, CYL)
		end
	end
end

local function rug(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), BAMBOO, M.Fabric)
	add(m, V(w - 0.6, 0.1, d - 0.6), CFrame.new(x, y + 0.05, z), STRAW, M.Fabric)
	for i = -2, 2 do
		add(m, V(w - 0.6, 0.12, 0.3), CFrame.new(x, y + 0.06, z + i * d * 0.18), if i % 2 == 0 then UBE else RED, M.Fabric)
	end
	for i = -1, 1 do
		add(m, V(0.3, 0.13, d - 0.6), CFrame.new(x + i * w * 0.3, y + 0.07, z), GREEN, M.Fabric)
	end
end

local function jar(m, x, y, z, s)
	add(m, V(s * 1.3, s, s * 1.3), CFrame.new(x, y + s * 0.5, z), CLAY, M.Slate, BALL)
	add(m, V(s * 0.3, s * 0.7, s * 0.7), CFrame.new(x, y + s * 1.05, z) * VERT, CLAY, M.Slate, CYL)
end

local function plant(m, x, y, z, s)
	add(m, V(s * 1.2, s * 1.2, s * 1.2), CFrame.new(x, y + s * 0.6, z) * VERT, CLAY, M.Slate, CYL)
	for k = 0, 5 do
		local a = k * math.pi / 3
		local tip = V(x + math.cos(a) * s * 1.6, y + s * 2.4, z + math.sin(a) * s * 1.6)
		add(m, V(s * 0.5, 0.08, s * 1.9), CFrame.lookAt(V(x, y + s * 1.4, z):Lerp(tip, 0.5), tip), LEAF, M.Grass)
	end
end

local function basket(m, x, y, z, r, h)
	add(m, V(h, r * 2, r * 2), CFrame.new(x, y + h / 2, z) * VERT, BAMBOO, M.Fabric, CYL)
	add(m, V(0.18, r * 2.1, r * 2.1), CFrame.new(x, y + h, z) * VERT, UBE, M.Fabric, CYL)
end

-- ===== main shop =====
-- bamboo rails along the top of both side walls (from z -22: the front corner pillars start at -22.4), with capiz strands
local rails = model("BambooRails")
for _, sx in { -1, 1 } do
	local x = sx * 26.4
	bamboo(rails, V(x, 16.5, -22), V(x, 16.5, 25), 0.35)
	for z = -18, 22, 8 do
		for j = 1, 3 do
			add(rails, V(0.05, 0.32, 0.32), CFrame.new(x - math.sign(x) * 0.1, 16.2 - j * 0.38, z), CAPIZ, M.Glass, CYL)
		end
	end
end

local mats = model("WallMats")
for i, z in { -16, -2, 12 } do
	mat(mats, V(-26.6, 13, z), V(1, 0, 0), 4, 2.6, if i % 2 == 1 then UBE else RED, GREEN)
end
for i, z in { -12, 4, 18 } do
	mat(mats, V(26.6, 13, z), V(-1, 0, 0), 4, 2.6, if i % 2 == 0 then UBE else RED, GREEN)
end

local lamps = model("CapizLanterns")
capiz(lamps, -15, 6, 17.35, 13.6, 1.2, { 16, 0.8 })
capiz(lamps, 2, -6, 17.35, 13.6, 1.2, { 16, 0.8 })

local banigRug = model("BanigRug")
rug(banigRug, 0, 0.72, -17, 9, 12)

-- front-left corner, the only free box: x -22.2..-14.2, z -26.4..-22.6 (walls step in to -22.4, delivery from -14)
local corner = model("BanigCorner")
for i = 0, 2 do -- rolled banig mats standing in a basket
	add(corner, V(4.2, 0.7, 0.7), CFrame.new(-21.2 + i * 0.6, 2.7, -25.4 + (i % 2) * 0.4) * VERT * CFrame.Angles(math.rad(6 - i * 6), 0, 0), if i == 1 then UBE else STRAW, M.Fabric, CYL)
end
basket(corner, -20.6, 0.7, -25.2, 1.2, 1.4)
jar(corner, -18.2, 0.7, -25.4, 1.4)
jar(corner, -16.6, 0.7, -25.6, 1)
plant(corner, -15.6, 0.7, -23.8, 0.9)

-- ===== back room =====
local backMats = model("BackMats", "BackRoom")
mat(backMats, V(-14.5, 10.5, 59.4), V(0, 0, -1), 4.6, 4, UBE, RED) -- beside the back window (about x -9.5..9.5), never over it
mat(backMats, V(14.5, 10.5, 59.4), V(0, 0, -1), 4.6, 4, RED, UBE)

local baskets = model("Baskets", "BackRoom")
basket(baskets, -24, 0.7, 56.8, 1.4, 1.8)
basket(baskets, -21.2, 0.7, 57.2, 1.1, 1.4)
basket(baskets, -23.6, 2.5, 56.8, 0.9, 1)
jar(baskets, 22, 0.7, 56.8, 1.6)
jar(baskets, 24.2, 0.7, 57.4, 1.2)
plant(baskets, 24, 0.7, 54.6, 1)

local backLamps = model("BackLamps", "BackRoom")
capiz(backLamps, -10, 50, 17.4, 14, 1, { 14, 0.7 })
capiz(backLamps, 10, 50, 17.4, 14, 1)

-- ===== showroom (upstairs) =====
local big = model("CapizChandelier", "Showroom")
local hub = V(-3, 29, -16)
capiz(big, hub.X, hub.Z, 37, hub.Y, 2.6, { 24, 1 })
for k = 0, 5 do -- bamboo spokes and small capiz lanterns round it
	local a = k * math.pi / 3
	local tip = hub + V(math.cos(a) * 5, 1.5, math.sin(a) * 5)
	bamboo(big, hub + V(0, 3.2, 0), tip, 0.22)
	add(big, V(0.8, 0.8, 0.8), CFrame.new(tip - V(0, 1, 0)), GLOW, M.Neon, BALL)
	bar(big, tip, tip - V(0, 0.6, 0), 0.06, BAMBOO, M.Fabric)
end

local banners = model("BanigBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		bamboo(banners, V(x, 31, z - 3), V(x, 31, z + 3), 0.3)
		for i = 0, 4 do
			add(banners, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then STRAW else UBE, M.Fabric)
		end
		add(banners, V(0.18, 0.25, 5), CFrame.new(x, 25.5, z), RED, M.Fabric)
	end
end
local showRug = model("ShowRug", "Showroom")
rug(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room: the bamboo lounge =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46: only the right side (x 16..26) and the corners are free.
local lounge = model("BambooLounge", "UpperBackRoom")
local sx, sz = 24.4, 53.5 -- a bamboo sofa against the right wall, facing the room
for _, dz in { -3, 3 } do
	bamboo(lounge, V(sx - 1, 18.5, sz + dz), V(sx - 1, 20.6, sz + dz), 0.3) -- front legs / arms
	bamboo(lounge, V(sx + 1, 18.5, sz + dz), V(sx + 1, 22.4, sz + dz), 0.3) -- back legs
	bamboo(lounge, V(sx - 1, 20.6, sz + dz), V(sx + 1, 20.6, sz + dz), 0.25) -- arm rest
end
bamboo(lounge, V(sx - 1, 19.8, sz - 3), V(sx - 1, 19.8, sz + 3), 0.3)
bamboo(lounge, V(sx + 1, 22.3, sz - 3), V(sx + 1, 22.3, sz + 3), 0.3)
for i = -2, 2 do
	bamboo(lounge, V(sx + 1, 19.8, sz + i * 1.2), V(sx + 1, 22.3, sz + i * 1.2), 0.2)
end
add(lounge, V(2, 0.5, 5.8), CFrame.new(sx, 20.1, sz), CUSHION, M.Fabric)
add(lounge, V(0.5, 1.6, 2.6), CFrame.new(sx + 0.6, 21.2, sz - 1.4), UBE, M.Fabric)
add(lounge, V(0.5, 1.6, 2.6), CFrame.new(sx + 0.6, 21.2, sz + 1.4), RED, M.Fabric)
add(lounge, V(1.8, 0.25, 1.8), CFrame.new(20.4, 20.2, sz), BAMBOO, M.Wood) -- small table
for _, d in { V(-0.7, 0, -0.7), V(0.7, 0, -0.7), V(-0.7, 0, 0.7), V(0.7, 0, 0.7) } do
	bamboo(lounge, V(20.4, 18.5, sz) + d, V(20.4, 20.1, sz) + d, 0.18)
end
jar(lounge, 20.4, 20.3, sz, 0.6)
rug(lounge, 21, 18.5, sz, 7, 12)
-- the upper back room is an open roof deck (no ceiling), so its capiz lamp hangs from a bamboo post with an arm
bamboo(lounge, V(24.6, 18.5, 58.4), V(24.6, 26.6, 58.4), 0.3)
bamboo(lounge, V(24.6, 26.4, 58.4), V(22.4, 26.4, 58.4), 0.22)
capiz(lounge, 22.6, 58.4, 26.4, 24.6, 0.8, { 12, 0.6 })
plant(lounge, -24, 18.5, 57, 1)
plant(lounge, 23.5, 18.5, 31.5, 1)

-- ===== merge per colour, place, copy (same as the other builders; capiz shells keep their glassy look) =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Banig"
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
				warn("[BuildBanigInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", if p.Material == M.Glass then 0.25 else 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallBanig")
	out:SetAttribute("NeedsRoom", m.room)
	out.Parent = built
	task.wait()
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Banig")
	if old then
		old.Name = plot.Name .. "_Interior_Banig_" .. os.time()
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
return string.format("Banig interior: %d parts per plot", count)
