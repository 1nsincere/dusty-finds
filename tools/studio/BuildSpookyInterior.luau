-- BuildSpookyInterior.luau: the Spooky Parlor indoor decor (theme interior #4; docs/22). Cute-spooky, never scary: kids play this.
-- Studio EDIT mode, Command Bar, then File > Save. Builds Plot<n>.ThemeInterior.Decor_Spooky (ShowWithWall = "WallSpooky").
-- Spooky is a permanent paid theme (Config.Seasons "always"), so this shows all year when the owner uses the Plum Parlor wall.
-- Hidden when built, no collision. Re-running moves the old folder to ServerStorage.DecorArchive (nothing is deleted).
-- Coordinates are plot-local (Floor centre). Ground floor y 0.7 / ceiling 17.3; upstairs floor 18.5; walls x +-27; back room z 29..60.
-- Side walls: display shelves and wall slots reach y ~11, the theme garlands sit at y 15+, so portraits live at y 11.6..14.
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

local PLUM, INK, BONE, PUMPKIN = C(86, 56, 112), C(40, 28, 52), C(226, 218, 196), C(238, 122, 34)
local IRON, GOLD, STEM, BREW = C(50, 46, 56), C(196, 150, 70), C(70, 110, 50), C(120, 230, 90)
local FLAME, EYE, VIOLET, WOOD = C(255, 176, 70), C(255, 214, 90), C(170, 110, 240), C(70, 46, 60)
local GLOW = C(255, 170, 80)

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

-- a sagging cord from a to b; returns the points so flags can hang from it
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

-- a candle standing on (x, y, z), with a little neon flame
local function candle(m, x, y, z, h, light)
	add(m, V(h, 0.4, 0.4), CFrame.new(x, y + h / 2, z) * VERT, BONE, M.SmoothPlastic, CYL)
	add(m, V(0.22, 0.32, 0.22), CFrame.new(x, y + h + 0.18, z), FLAME, M.Neon, BALL, light)
end

-- an iron ring chandelier hanging from the ceiling, candles round the rim
local function chandelier(m, x, z, ceiling, y, r, n, light)
	local ring = {}
	for k = 0, n - 1 do
		local a = k * math.pi * 2 / n
		table.insert(ring, V(x + math.cos(a) * r, y, z + math.sin(a) * r))
	end
	for k = 1, n do
		bar(m, ring[k], ring[k % n + 1], 0.22, IRON, M.Metal)
		candle(m, ring[k].X, y + 0.1, ring[k].Z, 0.9)
	end
	local top = V(x, y + r * 0.9, z)
	for k = 1, n, 2 do
		bar(m, ring[k], top, 0.1, IRON, M.Metal)
	end
	bar(m, top, V(x, ceiling, z), 0.14, IRON, M.Metal)
	add(m, V(0.5, 0.5, 0.5), CFrame.new(x, y - 0.2, z), FLAME, M.Neon, BALL, light)
end

-- a friendly jack-o'-lantern; dir = the way its face looks
local function pumpkin(m, pos, s, dir, light)
	local cf = CFrame.lookAt(pos + V(0, s / 2, 0), pos + V(0, s / 2, 0) + dir)
	add(m, V(s * 1.25, s, s * 1.25), cf, PUMPKIN, M.SmoothPlastic, BALL)
	add(m, V(s * 0.14, s * 0.35, s * 0.14), cf * CFrame.new(0, s * 0.55, 0), STEM, M.Grass)
	for _, sx in { -1, 1 } do
		add(m, V(s * 0.2, s * 0.2, s * 0.1), cf * CFrame.new(sx * s * 0.22, s * 0.1, -s * 0.58), EYE, M.Neon)
	end
	add(m, V(s * 0.5, s * 0.1, s * 0.1), cf * CFrame.new(0, -s * 0.16, -s * 0.56), EYE, M.Neon, nil, light)
end

-- a little bat hanging on a thread
local function bat(m, pos, s, ceiling)
	bar(m, V(pos.X, ceiling, pos.Z), pos + V(0, s * 0.3, 0), 0.05, IRON, M.Fabric)
	add(m, V(s * 0.5, s * 0.5, s * 0.5), CFrame.new(pos), INK, M.SmoothPlastic, BALL)
	for _, sx in { -1, 1 } do
		add(m, V(s * 0.9, 0.08, s * 0.45), CFrame.new(pos + V(sx * s * 0.6, s * 0.1, 0)) * CFrame.Angles(0, 0, math.rad(sx * 20)), INK)
	end
	for _, sx in { -1, 1 } do
		add(m, V(s * 0.1, s * 0.1, s * 0.05), CFrame.new(pos + V(sx * s * 0.1, s * 0.05, -s * 0.24)), EYE, M.Neon)
	end
end

-- a framed portrait on a wall. pos = the wall's surface, normal = into the room. kind: ghost, cat, pumpkin, bat
local function portrait(m, pos, normal, kind)
	local cf = CFrame.lookAt(pos, pos + normal)
	local w, h = 2.6, 2.4
	add(m, V(w + 0.5, h + 0.5, 0.15), cf * CFrame.new(0, 0, -0.08), GOLD, M.Metal)
	add(m, V(w, h, 0.2), cf * CFrame.new(0, 0, -0.12), INK)
	local f = function(x, y, d)
		return cf * CFrame.new(x, y, -0.22 - (d or 0))
	end
	if kind == "ghost" then
		add(m, V(1.1, 1.1, 0.06), f(0, 0.3), BONE, M.SmoothPlastic, BALL)
		add(m, V(1.1, 0.9, 0.06), f(0, -0.3), BONE)
		for _, sx in { -0.38, 0, 0.38 } do
			add(m, V(0.36, 0.36, 0.06), f(sx, -0.75), BONE, M.SmoothPlastic, BALL)
		end
		for _, sx in { -1, 1 } do
			add(m, V(0.18, 0.26, 0.04), f(sx * 0.2, 0.4, 0.04), INK)
		end
	elseif kind == "cat" then
		add(m, V(1, 1, 0.06), f(0, 0.35), IRON, M.SmoothPlastic, BALL)
		add(m, V(1.2, 0.9, 0.06), f(0, -0.45), IRON, M.SmoothPlastic, BALL)
		for _, sx in { -1, 1 } do
			add(m, V(0.3, 0.3, 0.05), f(sx * 0.3, 0.85) * CFrame.Angles(0, 0, math.rad(45)), IRON)
			add(m, V(0.16, 0.2, 0.04), f(sx * 0.2, 0.4, 0.04), BREW, M.Neon)
		end
	elseif kind == "pumpkin" then
		add(m, V(1.5, 1.2, 0.06), f(0, -0.1), PUMPKIN, M.SmoothPlastic, BALL)
		add(m, V(0.15, 0.4, 0.05), f(0, 0.6), STEM, M.Grass)
		for _, sx in { -1, 1 } do
			add(m, V(0.22, 0.22, 0.04), f(sx * 0.28, 0, 0.04), EYE, M.Neon)
		end
		add(m, V(0.6, 0.12, 0.04), f(0, -0.35, 0.04), EYE, M.Neon)
	else -- bat under a moon
		add(m, V(1, 1, 0.05), f(0.5, 0.45), BONE, M.SmoothPlastic, BALL)
		add(m, V(0.45, 0.45, 0.06), f(-0.2, -0.2), IRON, M.SmoothPlastic, BALL)
		for _, sx in { -1, 1 } do
			add(m, V(0.8, 0.1, 0.06), f(-0.2 + sx * 0.5, -0.1) * CFrame.Angles(0, 0, math.rad(sx * 20)), IRON)
		end
	end
end

-- a little cobweb across a top corner. c = the corner, a/b/d = unit vectors along the three edges that meet there
local function web(m, c, a, b, d, len)
	local ends = { c + a * len, c + b * len, c + d * len }
	for _, e in ends do
		bar(m, c, e, 0.06, BONE, M.Fabric)
	end
	for _, t in { 0.4, 0.75 } do
		for k = 1, 3 do
			bar(m, c:Lerp(ends[k], t), c:Lerp(ends[k % 3 + 1], t), 0.05, BONE, M.Fabric)
		end
	end
end

local function runner(m, x, y, z, w, d)
	add(m, V(w, 0.08, d), CFrame.new(x, y + 0.04, z), INK, M.Fabric)
	add(m, V(w - 0.8, 0.1, d - 0.8), CFrame.new(x, y + 0.05, z), PUMPKIN, M.Fabric)
	add(m, V(w - 1.4, 0.12, d - 1.4), CFrame.new(x, y + 0.06, z), PLUM, M.Fabric)
	for _, f in { -0.25, 0, 0.25 } do
		add(m, V(0.9, 0.13, 0.9), CFrame.new(x, y + 0.07, z + f * d) * CFrame.Angles(0, math.rad(45), 0), BONE, M.Fabric)
	end
end

local function cauldron(m, x, y, z, r, light)
	add(m, V(r * 2, r * 1.6, r * 2), CFrame.new(x, y + r * 1.05, z), IRON, M.Metal, BALL)
	add(m, V(0.3, r * 2.1, r * 2.1), CFrame.new(x, y + r * 1.55, z) * VERT, IRON, M.Metal, CYL) -- rim
	add(m, V(0.32, r * 1.8, r * 1.8), CFrame.new(x, y + r * 1.6, z) * VERT, BREW, M.Neon, CYL, light)
	for k = 0, 2 do
		local a = k * 2.1
		add(m, V(0.35, r * 0.6, 0.35), CFrame.new(x + math.cos(a) * r * 0.7, y + r * 0.3, z + math.sin(a) * r * 0.7), IRON, M.Metal)
	end
	for _, b in { { 0.3, 0.5, 0.2 }, { -0.4, 0.8, -0.1 }, { 0.1, 1.2, -0.3 } } do
		add(m, V(b[2] * 0.5, b[2] * 0.5, b[2] * 0.5), CFrame.new(x + b[1] * r, y + r * 1.7 + b[2] * 0.6, z + b[3] * r), BREW, M.Neon, BALL)
	end
end

local function bottle(m, x, y, z, h, color)
	add(m, V(h * 0.55, h * 0.55, h * 0.55), CFrame.new(x, y + h * 0.3, z), color, M.Neon, BALL)
	add(m, V(h * 0.4, h * 0.18, h * 0.18), CFrame.new(x, y + h * 0.7, z) * VERT, BONE, M.Glass, CYL)
	add(m, V(h * 0.12, h * 0.2, h * 0.2), CFrame.new(x, y + h * 0.95, z) * VERT, WOOD, M.Wood, CYL)
end

-- ===== main shop =====
-- plum bunting with diamond flags along the top of both side walls (from z -22: the front corner pillars start at -22.4)
local bunting = model("SpookyBunting")
for _, sx in { -1, 1 } do
	local x = sx * 26.3
	for i = 0, 3 do
		local z0 = -22 + i * 11.5
		local pts = swag(bunting, V(x, 16.6, z0), V(x, 16.6, z0 + 11.5), 0.9, 0.1, IRON, M.Fabric)
		for k = 2, 6 do
			add(bunting, V(0.08, 0.75, 0.75), CFrame.new(pts[k] - V(0, 0.5, 0)) * CFrame.Angles(math.rad(45), 0, 0), if k % 2 == 0 then PUMPKIN else PLUM, M.Fabric)
		end
	end
end

local portraits = model("Portraits")
for i, z in { -16, -2, 12 } do
	portrait(portraits, V(-26.6, 12.8, z), V(1, 0, 0), ({ "ghost", "cat", "pumpkin" })[i])
end
for i, z in { -12, 4, 18 } do
	portrait(portraits, V(26.6, 12.8, z), V(-1, 0, 0), ({ "bat", "pumpkin", "ghost" })[i])
end

local chandeliers = model("CandleChandeliers")
chandelier(chandeliers, -15, 6, 17.35, 13.4, 1.8, 6, { 16, 0.8 })
chandelier(chandeliers, 2, -6, 17.35, 13.4, 1.8, 6, { 16, 0.8 })

-- floating candles (no strings: that's the magic) and a few bats, all high above heads
local floating = model("FloatingCandles")
for _, c in { { -15, 12.6, -15 }, { -13.6, 13.4, -14 }, { -16.2, 13.9, -13.6 }, { 2, 12.8, 14 }, { 3.3, 13.6, 15 }, { 0.8, 14, 15.3 } } do
	candle(floating, c[1], c[2], c[3], 1.1)
end
for _, b in { { -8, 14.2, -12 }, { 9, 14.6, 2 }, { -6, 14.4, 16 } } do
	bat(floating, V(b[1], b[2], b[3]), 1.1, 17.35)
end

local rug = model("SpookyRunner")
runner(rug, 0, 0.72, -17, 9, 12)

-- front-left corner, the only free box: x -22.2..-14.2, z -26.4..-22.6 (walls step in to -22.4, delivery from -14)
local corner = model("PumpkinCorner")
local face = V(0, 0, 1)
pumpkin(corner, V(-20.6, 0.7, -24.8), 2.2, face, { 10, 0.7 })
pumpkin(corner, V(-20.4, 2.85, -24.9), 1.3, face)
pumpkin(corner, V(-18.6, 0.7, -23.7), 1.3, face)
cauldron(corner, -16, 0.7, -24.5, 1.4, { 12, 0.8, BREW })
candle(corner, -21.6, 0.7, -23.2, 1.2)
candle(corner, -17.6, 0.7, -25.8, 1.6)

-- ===== back room =====
-- potion shelves on the back wall beside the window (window spans about x -9.5..9.5, y 6..15)
local potions = model("PotionShelves", "BackRoom")
local brews = { BREW, VIOLET, PUMPKIN, C(90, 200, 230) }
for _, sx in { -1, 1 } do
	local x = sx * 14.5
	for j, y in { 6.5, 9, 11.5 } do
		add(potions, V(4.6, 0.25, 1.2), CFrame.new(x, y, 58.8), WOOD, M.Wood)
		for k = 0, 2 do
			bottle(potions, x - 1.4 + k * 1.4, y + 0.12, 58.8, 0.9 + ((j + k) % 3) * 0.25, brews[(j + k) % 4 + 1])
		end
	end
	for _, dx in { -2.2, 2.2 } do
		add(potions, V(0.3, 6.2, 1.2), CFrame.new(x + dx, 9.1, 58.8), WOOD, M.Wood)
	end
end

-- a coffin-shaped bookcase standing on the back wall, left corner
local coffin = model("CoffinBookcase", "BackRoom")
local cx, cz = -23, 58.6
local outline = { V(-1.1, 0, 0), V(-1.7, 5, 0), V(-1.1, 7.6, 0), V(1.1, 7.6, 0), V(1.7, 5, 0), V(1.1, 0, 0) }
for k = 1, #outline do
	local a, b = outline[k], outline[k % #outline + 1]
	bar(coffin, V(cx, 0.7, cz) + a, V(cx, 0.7, cz) + b, 0.35, PLUM, M.Wood)
end
add(coffin, V(2.6, 5, 0.2), CFrame.new(cx, 3.2, cz + 0.6), INK, M.Wood)
add(coffin, V(2.4, 2.6, 0.2), CFrame.new(cx, 7, cz + 0.6), INK, M.Wood)
for j, y in { 2.3, 4.2, 6.1 } do
	local w = if j == 3 then 2.6 else 2.8
	add(coffin, V(w, 0.2, 1.1), CFrame.new(cx, y, cz), PLUM, M.Wood)
	for k = 0, 3 do
		local bh = 1 + (k % 2) * 0.3
		add(coffin, V(0.4, bh, 0.8), CFrame.new(cx - w / 2 + 0.45 + k * 0.55, y + 0.1 + bh / 2, cz + 0.1), ({ PUMPKIN, VIOLET, BONE, STEM })[(j + k) % 4 + 1])
	end
end
add(coffin, V(0.6, 0.6, 0.6), CFrame.new(cx, 8.7, cz), EYE, M.Neon, BALL, { 10, 0.6 }) -- a little moon lamp on top

local backPumpkins = model("BackPumpkins", "BackRoom")
pumpkin(backPumpkins, V(21.5, 0.7, 56.8), 2, V(0, 0, -1), { 10, 0.6 })
pumpkin(backPumpkins, V(24, 0.7, 57.4), 1.5, V(0, 0, -1))
pumpkin(backPumpkins, V(23.6, 0.7, 55), 1.1, V(0, 0, -1))

local backLamps = model("BackLamps", "BackRoom")
chandelier(backLamps, -10, 50, 17.4, 13.6, 1.3, 5, { 14, 0.7 })
chandelier(backLamps, 10, 50, 17.4, 13.6, 1.3, 5)
for _, sx in { -1, 1 } do
	web(backLamps, V(sx * 26.5, 17.2, 59.2), V(-sx, 0, 0), V(0, 0, -1), V(0, -1, 0), 3)
end

-- ===== showroom (upstairs) =====
local grand = model("GrandChandelier", "Showroom")
local hub = V(-3, 28, -16)
chandelier(grand, hub.X, hub.Z, 37, hub.Y, 3.6, 10, { 24, 1 })
chandelier(grand, hub.X, hub.Z, hub.Y + 3.2, hub.Y - 1.2, 1.8, 6)
for k = 0, 5 do
	local a = k * math.pi / 3 + 0.3
	candle(grand, hub.X + math.cos(a) * 6.5, hub.Y - 2 + (k % 3) * 0.7, hub.Z + math.sin(a) * 6.5, 1.1)
end

local banners = model("SpookyBanners", "Showroom")
for _, z in { -16, 6 } do
	for _, side in { -1, 1 } do
		local x = side * 27.3
		bar(banners, V(x, 31, z - 3), V(x, 31, z + 3), 0.3, IRON, M.Metal)
		for i = 0, 4 do
			add(banners, V(0.15, 7, 1), CFrame.new(x, 27.3, z - 2 + i), if i % 2 == 0 then PLUM else INK, M.Fabric)
		end
		add(banners, V(0.18, 0.25, 5), CFrame.new(x, 25.5, z), PUMPKIN, M.Fabric)
	end
end
local showRug = model("ShowRug", "Showroom")
runner(showRug, -3, 18.5, -16, 12, 10)

-- ===== upper back room: the cauldron corner =====
-- Pedestals fill z 32 and z 54 (x -20..12) and shelves z 34..46: only the right side (x 16..26) and the corners are free.
local brewCorner = model("CauldronCorner", "UpperBackRoom")
cauldron(brewCorner, 22, 18.5, 53.5, 2.2, { 16, 1, BREW })
pumpkin(brewCorner, V(18.6, 18.5, 51), 1.6, V(-1, 0, 0), { 8, 0.5 })
pumpkin(brewCorner, V(18.8, 18.5, 56.4), 1.2, V(-1, 0, 0))
bar(brewCorner, V(25.2, 18.6, 57.6), V(25.9, 25.4, 59.1), 0.25, WOOD, M.Wood) -- a broom leaning on the wall
add(brewCorner, V(1.1, 1.8, 1.1), CFrame.new(25.15, 19.4, 57.5) * CFrame.Angles(math.rad(-6), 0, math.rad(5)), C(200, 160, 80), M.Grass)
local lounge = model("Lounge", "UpperBackRoom")
runner(lounge, 20.5, 18.5, 53.5, 7, 12)
pumpkin(lounge, V(-24, 18.5, 57), 1.6, V(1, 0, -1).Unit)
pumpkin(lounge, V(23.5, 18.5, 31.5), 1.6, V(-1, 0, 1).Unit)
-- no bats here: the upper back room is an open roof deck (no ceiling to hang from)

-- ===== merge per colour, place, copy (same as the Beach and Pasko builders) =====
local archive = ServerStorage:FindFirstChild("DecorArchive") or Instance.new("Folder")
archive.Name = "DecorArchive"
archive.Parent = ServerStorage

local built = Instance.new("Folder")
built.Name = "Decor_Spooky"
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
				warn("[BuildSpookyInterior] union failed in " .. m.name .. ": " .. tostring(u))
			end
		end
	end
	for _, p in out:GetChildren() do
		p.CastShadow = false
		p:SetAttribute("SeasonShownTransparency", 0)
		p.Transparency = 1
	end
	out:SetAttribute("ShowWithWall", "WallSpooky")
	out:SetAttribute("NeedsRoom", m.room)
	out.Parent = built
	task.wait()
end

for _, plot in plots:GetChildren() do
	local root = plot:FindFirstChild("ThemeInterior") or Instance.new("Folder")
	root.Name = "ThemeInterior"
	root.Parent = plot
	local old = root:FindFirstChild("Decor_Spooky")
	if old then
		old.Name = plot.Name .. "_Interior_Spooky_" .. os.time()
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
return string.format("Spooky interior: %d parts per plot", count)
