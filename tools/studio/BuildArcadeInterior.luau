-- BuildArcadeInterior.luau: the Retro Arcade indoor decor (theme interior #5; docs/22). Neon pink + cyan on midnight blue.
-- Studio EDIT mode, Command Bar, then File > Save. Builds Plot<n>.ThemeInterior.Decor_Arcade (ShowWithWall = "WallArcade").
-- Arcade is a permanent paid theme (Config.Seasons "always"), so this shows all year when the owner uses the Arcade Midnight wall.
-- Hidden when built, no collision. Re-running moves the old folder to ServerStorage.DecorArchive (nothing is deleted).
-- Coordinates are plot-local (Floor centre). Ground floor y 0.7 / ceiling 17.3; upstairs floor 18.5; walls x +-27; back room z 29..60.
-- Side walls: display shelves and wall slots reach y ~11, so the pixel signs live at y 11.6..14. Pixel art is our own (hearts, stars, coins).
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

local MIDNIGHT, BODY, LILAC = C(36, 30, 70), C(24, 20, 44), C(196, 176, 232)
local PINK, CYAN, YELLOW, LIME = C(255, 84, 170), C(70, 230, 255), C(255, 220, 70), C(130, 240, 110)
local WHITE, RED, IRON = C(245, 245, 255), C(255, 80, 80), C(60, 56, 80)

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
		l.Color, l.Range, l.Brightness, l.Shadows, l.Enabled = light[3] or PINK, light[1], light[2], false, false
		l.Parent = p
	end
	table.insert(m.parts, p)
	return p
end

local function bar(m, a, b, thick, color, mat)
	add(m, V(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
end

-- pixel art on a plane. cf = centre, facing the room (its LookVector points into the room). '.' = empty
local function pixels(m, cf, grid, px, palette)
	local rows, cols = #grid, #grid[1]
	for r, line in grid do
		for c = 1, cols do
			local ch = string.sub(line, c, c)
			if ch ~= "." then
				local x = (c - (cols + 1) / 2) * px
				local y = ((rows + 1) / 2 - r) * px
				add(m, V(px, px, 0.12), cf * CFrame.new(x, y, -0.06), palette[ch], M.Neon)
			end
		end
	end
end

local HEART = { ".PP.PP.", "PPPPPPP", "PPPPPPP", ".PPPPP.", "..PPP..", "...P..." }
local STAR = { "...Y...", "..YYY..", "YYYYYYY", ".YYYYY.", ".YY.YY.", "YY...YY" }
local COIN = { "..YYY..", ".YWYYY.", "YWYYYYY", "YWYYYYY", "YYYYYYY", ".YYYYY.", "..YYY.." }
local BOLT = { "...CC", "..CC.", ".CCCC", "..CC.", ".CC..", "CC..." }
local SMILE = { ".LLLLL.", "LLLLLLL", "LL.L.LL", "LLLLLLL", "L.LLL.L", "LL...LL", ".LLLLL." }
local PAD = { "..CC.......", "..CC...P...", "CCCCCC.P.P.", "..CC...P...", "..CC......." }
local PAL = { P = PINK, Y = YELLOW, W = WHITE, C = CYAN, L = LIME }

-- a sign: a dark board with a neon edge and pixel art on it
local function sign(m, pos, normal, grid, px, edge)
	local cf = CFrame.lookAt(pos, pos + normal)
	local w, h = #grid[1] * px + 0.8, #grid * px + 0.8
	add(m, V(w, h, 0.15), cf * CFrame.new(0, 0, -0.08), BODY)
	for _, s in { -1, 1 } do
		add(m, V(w, 0.12, 0.08), cf * CFrame.new(0, s * h / 2, -0.17), edge, M.Neon)
		add(m, V(0.12, h, 0.08), cf * CFrame.new(s * w / 2, 0, -0.17), edge, M.Neon)
	end
	pixels(m, cf * CFrame.new(0, 0, -0.16), grid, px, PAL)
end

-- an arcade cabinet standing on (x, y, z), its screen looking along dir
local function cabinet(m, x, y, z, dir, screen, light)
	local cf = CFrame.lookAt(V(x, y, z), V(x, y, z) + dir)
	local at = function(a, b, c)
		return cf * CFrame.new(a, b, c)
	end
	add(m, V(2.6, 3, 2.4), at(0, 1.5, 0), MIDNIGHT) -- base
	add(m, V(2.6, 0.5, 1.2), at(0, 3.2, -0.7) * CFrame.Angles(math.rad(-15), 0, 0), BODY) -- control deck
	add(m, V(2.6, 3, 1.6), at(0, 4.8, 0.4), MIDNIGHT) -- head
	add(m, V(2, 1.7, 0.1), at(0, 4.9, -0.42) * CFrame.Angles(math.rad(-8), 0, 0), screen, M.Neon, nil, light)
	add(m, V(2.6, 0.7, 1.9), at(0, 6.6, 0.2), PINK, M.Neon) -- marquee
	for _, s in { -1, 1 } do
		add(m, V(0.1, 6.9, 2.45), at(s * 1.33, 3.45, 0), CYAN, M.Neon) -- side stripes
	end
	add(m, V(0.18, 0.5, 0.18), at(-0.6, 3.65, -0.8), IRON) -- joystick
	add(m, V(0.35, 0.35, 0.35), at(-0.6, 3.95, -0.8), RED, M.SmoothPlastic, BALL)
	for i, c in { YELLOW, LIME, PINK } do
		add(m, V(0.12, 0.28, 0.28), at(0.1 + i * 0.35, 3.45, -0.85) * VERT, c, M.Neon, CYL)
	end
	add(m, V(0.6, 0.5, 0.05), at(0, 1.6, -1.21), YELLOW, M.Neon) -- coin slot
end

-- a neon ring lamp hanging from the ceiling
local function ringLamp(m, x, z, ceiling, y, r, n, c1, c2, light)
	local ring = {}
	for k = 0, n - 1 do
		local a = k * math.pi * 2 / n
		table.insert(ring, V(x + math.cos(a) * r, y, z + math.sin(a) * r))
	end
	for k = 1, n do
		bar(m, ring[k], ring[k % n + 1], 0.3, c1, M.Neon)
		bar(m, ring[k] + V(0, -0.5, 0), ring[k % n + 1] + V(0, -0.5, 0), 0.2, c2, M.Neon)
	end
	for k = 1, n, math.max(1, n // 3) do
		bar(m, ring[k], V(x, ceiling, z), 0.08, IRON, M.Metal)
	end
	add(m, V(0.6, 0.6, 0.6), CFrame.new(x, y - 0.6, z), WHITE, M.Neon, BALL, light)
end

local function rug(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), BODY, M.Fabric)
	add(m, V(w - 1.2, 0.1, d - 1.2), CFrame.new(x, y + 0.05, z), MIDNIGHT, M.Fabric)
	-- a border of coloured squares, like pixels
	local cols = { PINK, CYAN, YELLOW, LIME }
	local k = 0
	for i = -w / 2 + 0.3, w / 2 - 0.3, 0.6 do
		for _, s in { -1, 1 } do
			k += 1
			add(m, V(0.5, 0.12, 0.5), CFrame.new(x + i, y + 0.06, z + s * (d / 2 - 0.3)), cols[k % 4 + 1], M.Fabric)
		end
	end
	for j = -d / 2 + 0.9, d / 2 - 0.9, 0.6 do
		for _, s in { -1, 1 } do
			k += 1
			add(m, V(0.5, 0.12, 0.5), CFrame.new(x + s * (w / 2 - 0.3), y + 0.06, z + j), cols[k % 4 + 1], M.Fabric)
		end
	end
end

-- a claw machine: cabinet, glass box, prizes, a claw
local function clawMachine(m, x, y, z, dir, light)
	local cf = CFrame.lookAt(V(x, y, z), V(x, y, z) + dir)
	local at = function(a, b, c)
		return cf * CFrame.new(a, b, c)
	end
	add(m, V(3, 2.6, 3), at(0, 1.3, 0), PINK)
	add(m, V(2.8, 3.2, 2.8), at(0, 4.2, 0), C(190, 230, 255), M.Glass)
	add(m, V(3, 0.8, 3), at(0, 6.2, 0), MIDNIGHT)
	add(m, V(3.02, 0.3, 3.02), at(0, 6.2, 0), CYAN, M.Neon, nil, light)
	for i, c in { YELLOW, LIME, CYAN, WHITE, PINK, YELLOW, LIME } do
		local a = i * 0.9
		add(m, V(0.7, 0.7, 0.7), at(math.cos(a) * 0.8, 2.95 + (i % 2) * 0.3, math.sin(a) * 0.8), c, M.SmoothPlastic, BALL)
	end
	add(m, V(0.08, 1.2, 0.08), at(0.3, 5.2, 0.2), IRON, M.Metal)
	for _, s in { -1, 1 } do
		add(m, V(0.08, 0.6, 0.08), at(0.3 + s * 0.2, 4.45, 0.2) * CFrame.Angles(0, 0, math.rad(s * 25)), IRON, M.Metal)
	end
end

-- ===== main shop =====
-- double neon strip along the top of both side walls (from z -22: the front corner pillars start at -22.4)
local strips = model("NeonStrips")
for _, sx in { -1, 1 } do
	local x = sx * 26.4
	bar(strips, V(x, 16.6, -22), V(x, 16.6, 25), 0.25, PINK, M.Neon)
	bar(strips, V(x, 16.0, -22), V(x, 16.0, 25), 0.18, CYAN, M.Neon)
end

local signs = model("PixelSigns")
sign(signs, V(-26.6, 12.8, -16), V(1, 0, 0), HEART, 0.36, CYAN)
sign(signs, V(-26.6, 12.8, -2), V(1, 0, 0), STAR, 0.36, PINK)
sign(signs, V(-26.6, 12.8, 12), V(1, 0, 0), COIN, 0.32, LIME)
sign(signs, V(26.6, 12.8, -12), V(-1, 0, 0), BOLT, 0.4, PINK)
sign(signs, V(26.6, 12.8, 4), V(-1, 0, 0), SMILE, 0.32, CYAN)
sign(signs, V(26.6, 12.8, 18), V(-1, 0, 0), HEART, 0.36, YELLOW)

local lamps = model("RingLamps")
ringLamp(lamps, -15, 6, 17.35, 14, 1.6, 8, PINK, CYAN, { 16, 0.8, PINK })
ringLamp(lamps, 2, -6, 17.35, 14, 1.6, 8, CYAN, PINK, { 16, 0.8, CYAN })

local pixelRug = model("PixelRug")
rug(pixelRug, 0, 0.72, -17, 9, 12)

-- front-left corner, the only free box: x -22.2..-14.2, z -26.4..-22.6 (walls step in to -22.4, delivery from -14)
local corner = model("ArcadeCorner")
cabinet(corner, -20.5, 0.7, -24.9, V(0, 0, 1), CYAN, { 10, 0.7, CYAN })
cabinet(corner, -17.4, 0.7, -24.9, V(0, 0, 1), LIME, { 10, 0.7, LIME })

-- ===== back room =====
local backSigns = model("BackSigns", "BackRoom")
sign(backSigns, V(-14.5, 10.5, 59.4), V(0, 0, -1), PAD, 0.4, PINK) -- beside the back window (about x -9.5..9.5), never over it
sign(backSigns, V(14.5, 10.5, 59.4), V(0, 0, -1), STAR, 0.4, CYAN)

local claw = model("ClawMachine", "BackRoom")
clawMachine(claw, -23, 0.7, 57.4, V(0, 0, -1), { 12, 0.8, CYAN })

local backCab = model("BackCabinets", "BackRoom")
cabinet(backCab, 23.4, 0.7, 57.8, V(0, 0, -1), PINK, { 10, 0.7, PINK })
cabinet(backCab, 20.3, 0.7, 57.8, V(0, 0, -1), YELLOW)

local backLamps = model("BackLamps", "BackRoom")
ringLamp(backLamps, -10, 50, 17.4, 14.2, 1.2, 6, PINK, CYAN, { 14, 0.7, PINK })
ringLamp(backLamps, 10, 50, 17.4, 14.2, 1.2, 6, CYAN, PINK)

-- ===== showroom (upstairs) =====
local big = model("NeonHalo", "Showroom")
local hub = V(-3, 29, -16)
ringLamp(big, hub.X, hub.Z, 37, hub.Y, 3.6, 12, PINK, CYAN, { 24, 1, PINK })
ringLamp(big, hub.X, hub.Z, hub.Y + 3, hub.Y - 1.4, 2, 8, YELLOW, LIME)
for k = 0, 7 do -- pixel cubes dangling from the big ring
	local a = k * math.pi / 4
	local p = V(hub.X + math.cos(a) * 3.6, hub.Y - 1.6 - (k % 2) * 0.8, hub.Z + math.sin(a) * 3.6)
	bar(big, p, p + V(0, 1.6 + (k % 2) * 0.8, 0), 0.05, IRON, M.Metal)
	add(big, V(0.6, 0.6, 0.6), CFrame.new(p), ({ PINK, CYAN, YELLOW, LIME })[k % 4 + 1], M.Neon)
end

local banners = model("ArcadeBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		bar(banners, V(x, 31, z - 3), V(x, 31, z + 3), 0.3, IRON, M.Metal)
		for i = 0, 4 do
			add(banners, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then MIDNIGHT else LILAC, M.Fabric)
		end
		add(banners, V(0.18, 0.25, 5), CFrame.new(x, 25.5, z), PINK, M.Neon)
	end
end
local showRug = model("ShowRug", "Showroom")
rug(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room: the game-night corner =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46: only the right side (x 16..26) and the corners are free.
local tv = model("GameCorner", "UpperBackRoom")
add(tv, V(1.6, 2.4, 6), CFrame.new(25.4, 19.7, 53.5), BODY, M.Wood) -- low stand
add(tv, V(0.6, 3.4, 5.2), CFrame.new(25.6, 22.6, 53.5), IRON) -- the TV
add(tv, V(0.1, 2.9, 4.7), CFrame.new(25.28, 22.6, 53.5), CYAN, M.Neon, nil, { 12, 0.7, CYAN })
pixels(tv, CFrame.lookAt(V(25.2, 22.6, 53.5), V(20, 22.6, 53.5)), SMILE, 0.3, PAL)
for _, b in { { 20.2, 51.2, PINK }, { 20.2, 55.8, CYAN } } do -- beanbags
	add(tv, V(2.8, 1.8, 2.8), CFrame.new(b[1], 19.4, b[2]), b[3], M.Fabric, BALL)
end
add(tv, V(0.9, 0.25, 0.5), CFrame.new(22.4, 18.65, 53.4), WHITE) -- a controller on the floor
local lounge = model("Lounge", "UpperBackRoom")
rug(lounge, 20.5, 18.5, 53.5, 7, 12)
for _, p in { V(-24, 18.5, 57), V(23.5, 18.5, 31.5) } do -- glowing pixel-block stacks in the corners
	add(lounge, V(1.4, 1.4, 1.4), CFrame.new(p + V(0, 0.7, 0)), PINK, M.Neon)
	add(lounge, V(1.1, 1.1, 1.1), CFrame.new(p + V(0.2, 1.95, 0.1)), CYAN, M.Neon)
	add(lounge, V(0.8, 0.8, 0.8), CFrame.new(p + V(-0.1, 2.9, -0.1)), YELLOW, M.Neon)
end

-- ===== merge per colour, place, copy (same as the other builders; glass stays see-through) =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Arcade"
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
				warn("[BuildArcadeInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", if p.Material == M.Glass then 0.6 else 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallArcade")
	out:SetAttribute("NeedsRoom", m.room)
	out.Parent = built
	task.wait()
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Arcade")
	if old then
		old.Name = plot.Name .. "_Interior_Arcade_" .. os.time()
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
return string.format("Arcade interior: %d parts per plot", count)
