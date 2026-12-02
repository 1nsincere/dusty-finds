-- BuildShinShinMansion_Phase1.luau  (run in Studio Edit mode through the MCP execute_luau, or paste into the command bar)
-- Purpose: ShinShin's Mansion, phase 1 = the walk-in SHELL: foundation, exterior walls with windows, a floor plan of 11 rooms on two floors,
-- stairs, ceilings, room lights, the front door (re-uses the old GF_Door + GF_DoorFrame so GFHouseService keeps working) and the Blender
-- exterior kit (roofs, tower cone, columns, balustrades) from tools/blender/shinshin_mansion_kit.py (asset 103093354930876).
-- Furniture and art come in phases 2-4. The old house is MOVED to ServerStorage.OldGFHouse (not deleted) so it can be put back.
-- House-local coordinates: lx across (tower at lx < 0), ly up (0 = ground-floor top), lz depth away from the front (lz = 0 = front wall).
-- World = (X0 + lx, Y0 + ly, Z0 + lz). Front faces -Z (the street / canal side).

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local X0, Y0, Z0 = 273, 5.2, -262
local KIT_ASSET = 103093354930876

local district = workspace.TownT2.Phase7.DistrictG
local old = district:FindFirstChild("GFHouse")
assert(old, "GFHouse not found")
assert(not district:FindFirstChild("GFHouse_New"), "GFHouse_New already exists: delete it first")

local root = Instance.new("Model")
root.Name = "GFHouse_New"
local function folder(n)
	local f = Instance.new("Folder")
	f.Name = n
	f.Parent = root
	return f
end
local fWalls, fFloors, fStairs, fWin, fExt, fLights = folder("Walls"), folder("Floors"), folder("Stairs"), folder("Windows"), folder("Exterior"), folder("Lights")
local fRooms = folder("Rooms")

local function hex(h) return Color3.fromHex(h) end
local C = {
	inner = hex("F7EFE4"), skin = hex("E8B4C4"), trim = hex("B79BDD"), trimDark = hex("8E6FBF"), cream = hex("FFF3DD"), gold = hex("F2C14E"),
	glass = hex("9FD3EE"), stone = hex("D9D2C5"), wood = hex("A9744F"), woodDark = hex("6E4A32"), marble = hex("F4EDF2"), tile = hex("E8E1D8"),
	carpetLilac = hex("8E7BB5"), carpetBlush = hex("F0C9D6"), door = hex("7A5C9E"),
}
local function W(lx, ly, lz) return Vector3.new(X0 + lx, Y0 + ly, Z0 + lz) end
local function mk(parent, name, cf, size, color, mat, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if transparency then p.Transparency = transparency end
	p.Parent = parent
	return p
end
local function box(parent, name, lx, ly, lz, sx, sy, sz, color, mat, transparency)
	return mk(parent, name, CFrame.new(W(lx, ly, lz)), Vector3.new(sx, sy, sz), color, mat, transparency)
end

-- ===== walls =====
-- cf = centre of the wall line at ly = 0 (world Y = Y0); local X runs along the wall, local +Z is the "skin" side (outside) when skin = +1.
-- openings: { c = centre along the wall (relative to its middle), w, sill, top, kind = "window" | "door" | "open", shutters = bool }
local function wall(parent, cf, len, y0, y1, thick, openings, skin, base)
	table.sort(openings, function(a, b) return a.c < b.c end)
	local pieces = {}
	local cur = -len / 2
	for _, o in openings do
		local a, b = o.c - o.w / 2, o.c + o.w / 2
		if a > cur then table.insert(pieces, { cur, a, y0, y1, true }) end
		if o.sill > y0 then table.insert(pieces, { a, b, y0, o.sill, false }) end
		if o.top < y1 then table.insert(pieces, { a, b, o.top, y1, false }) end
		cur = b
	end
	if cur < len / 2 then table.insert(pieces, { cur, len / 2, y0, y1, true }) end
	local base0 = Vector3.new(0, Y0, 0)
	local function at(x, y, z) return cf * CFrame.new(x, y, z) end
	for _, pc in pieces do
		local w, h = pc[2] - pc[1], pc[4] - pc[3]
		if w > 0.02 and h > 0.02 then
			mk(parent, "Wall", at((pc[1] + pc[2]) / 2, (pc[3] + pc[4]) / 2, 0), Vector3.new(w, h, thick), C.inner)
			if skin ~= 0 then
				mk(parent, "WallSkin", at((pc[1] + pc[2]) / 2, (pc[3] + pc[4]) / 2, skin * (thick / 2 + 0.075)), Vector3.new(w, h, 0.15), C.skin)
			end
			if base and pc[5] and w > 0.8 then
				for _, side in { -1, 1 } do
					mk(parent, "Baseboard", at((pc[1] + pc[2]) / 2, y0 + 0.3, side * (thick / 2 + 0.06)), Vector3.new(w, 0.6, 0.12), C.trim)
					mk(parent, "Crown", at((pc[1] + pc[2]) / 2, y1 - 0.25, side * (thick / 2 + 0.1)), Vector3.new(w, 0.5, 0.2), C.cream)
				end
			end
		end
	end
	for _, o in openings do
		local frameT = thick + 0.2
		local function strip(name, x, y, sx, sy, color)
			mk(fWin, name, at(o.c + x, y, 0), Vector3.new(sx, sy, frameT), color or C.trim)
		end
		strip("FrameTop", 0, o.top - 0.15, o.w + 0.5, 0.3)
		strip("FrameL", -(o.w / 2 + 0.1), (o.sill + o.top) / 2, 0.3, o.top - o.sill)
		strip("FrameR", (o.w / 2 + 0.1), (o.sill + o.top) / 2, 0.3, o.top - o.sill)
		if o.kind == "window" then
			strip("FrameSill", 0, o.sill + 0.12, o.w + 0.6, 0.25)
			local pane = mk(fWin, "Glass", at(o.c, (o.sill + o.top) / 2, 0), Vector3.new(o.w, o.top - o.sill - 0.3, 0.12), C.glass, Enum.Material.Glass, 0.55)
			pane.CastShadow = false
			mk(fWin, "MullionV", at(o.c, (o.sill + o.top) / 2, 0), Vector3.new(0.14, o.top - o.sill, 0.2), C.trim)
			mk(fWin, "MullionH", at(o.c, (o.sill + o.top) / 2 + 0.3, 0), Vector3.new(o.w, 0.14, 0.2), C.trim)
			if o.shutters and skin ~= 0 then
				for _, s in { -1, 1 } do
					mk(fWin, "Shutter", at(o.c + s * (o.w / 2 + 0.95), (o.sill + o.top) / 2, skin * (thick / 2 + 0.3)), Vector3.new(1.0, o.top - o.sill, 0.2), C.trimDark)
				end
			end
		elseif o.kind == "glassdoor" then
			mk(fWin, "Glass", at(o.c, (o.sill + o.top) / 2, 0), Vector3.new(o.w, o.top - o.sill, 0.12), C.glass, Enum.Material.Glass, 0.55).CanCollide = false -- the balcony door is walk-through
			mk(fWin, "MullionV", at(o.c, (o.sill + o.top) / 2, 0), Vector3.new(0.16, o.top - o.sill, 0.2), C.trim)
		end
	end
end

-- a straight wall between two points in house-local (lx, lz), increasing along its run; outwardSign tells which side is outside.
local function wallLine(parent, lx1, lz1, lx2, lz2, y0, y1, thick, openings, skin, base)
	local mid = W((lx1 + lx2) / 2, 0, (lz1 + lz2) / 2)
	local dx, dz = lx2 - lx1, lz2 - lz1
	local len = math.sqrt(dx * dx + dz * dz)
	local cf = CFrame.new(mid) * CFrame.Angles(0, -math.atan2(dz, dx), 0)
	-- openings are given as absolute lx (x-walls) or lz (z-walls): convert to "relative to the middle"
	local rel = {}
	for _, o in openings do
		local abs = o.at
		local mid1 = if math.abs(dx) > math.abs(dz) then (lx1 + lx2) / 2 else (lz1 + lz2) / 2
		table.insert(rel, { c = abs - mid1, w = o.w, sill = o.sill or y0, top = o.top, kind = o.kind or "open", shutters = o.shutters })
	end
	wall(parent, cf, len, y0, y1, thick, rel, skin, base)
end

local function win(at, shutters, sill, top, w) return { at = at, w = w or 3.4, sill = sill or 2.2, top = top or 7.4, kind = "window", shutters = shutters } end
local function door(at, w, top, kind) return { at = at, w = w, sill = 0, top = top, kind = kind or "open" } end

-- ===== foundation, ceilings, floors =====
local fnd = fFloors
box(fnd, "Foundation", 0, -0.6, 15, 40.4, 1.2, 30.4, C.stone, Enum.Material.Concrete)
box(fnd, "FoundationWing", 25, -0.6, 15, 10.4, 1.2, 22.4, C.stone, Enum.Material.Concrete)
box(fnd, "PorticoFloor", 0, -0.35, -5.2, 22, 0.7, 10.6, C.stone, Enum.Material.Marble)
local function disc(parent, name, lx, lz, ly, radius, thick, color, mat)
	local p = mk(parent, name, CFrame.new(W(lx, ly, lz)) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(thick, radius * 2, radius * 2), color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end
disc(fnd, "FoundationTower", -20, 8, -0.6, 7.3, 1.2, C.stone, Enum.Material.Concrete)

-- F2 slab (ceiling of the ground floor) with the stairwell cut out: lx -6.7..-2.7, lz 14..28
local function slab(name, lx0, lx1, lz0, lz1, ly0, ly1)
	box(fFloors, name, (lx0 + lx1) / 2, (ly0 + ly1) / 2, (lz0 + lz1) / 2, lx1 - lx0, ly1 - ly0, lz1 - lz0, C.inner)
end
slab("Slab2_A", -20, -6.7, 0, 30, 9, 10)
slab("Slab2_B", -2.7, 20, 0, 30, 9, 10)
slab("Slab2_C", -6.7, -2.7, 0, 14, 9, 10)
slab("Slab2_D", -6.7, -2.7, 28, 30, 9, 10)
slab("Slab3", -20, 20, 0, 30, 19, 20)               -- roof deck / attic ceiling
slab("SlabWing", 20, 30, 4, 26, 9, 10)               -- wing roof deck
disc(fFloors, "Slab2_Tower", -20, 8, 9.5, 7.2, 1, C.inner)
disc(fFloors, "Slab3_Tower", -20, 8, 19.5, 7.2, 1, C.inner)

local function floorPad(name, lx0, lx1, lz0, lz1, ly, color, mat)
	box(fFloors, name, (lx0 + lx1) / 2, ly + 0.06, (lz0 + lz1) / 2, lx1 - lx0, 0.12, lz1 - lz0, color, mat)
end
-- ground floor
floorPad("Floor_Hall", -6.7, 6.7, 1, 29, 0, C.marble, Enum.Material.Marble)
floorPad("Floor_Living", -19, -7.3, 1, 15.7, 0, C.wood, Enum.Material.WoodPlanks)
floorPad("Floor_Study", -19, -7.3, 16.3, 29, 0, C.woodDark, Enum.Material.WoodPlanks)
floorPad("Floor_Dining", 7.3, 19, 1, 15.7, 0, C.wood, Enum.Material.WoodPlanks)
floorPad("Floor_Kitchen", 7.3, 19, 16.3, 29, 0, C.tile, Enum.Material.Marble)
floorPad("Floor_Game", 20, 29.2, 4.8, 25.2, 0, C.carpetLilac, Enum.Material.Fabric)
disc(fFloors, "Floor_TowerBay", -20, 8, 0.06, 6.9, 0.12, C.wood, Enum.Material.WoodPlanks)
-- upper floor (floor top at ly = 10)
floorPad("Floor2_GalleryA", -2.7, 6.7, 1, 29, 10, C.wood, Enum.Material.WoodPlanks)
floorPad("Floor2_GalleryB", -6.7, -2.7, 1, 14, 10, C.wood, Enum.Material.WoodPlanks)
floorPad("Floor2_GalleryC", -6.7, -2.7, 28, 29, 10, C.wood, Enum.Material.WoodPlanks)
floorPad("Floor2_Studio", -19, -7.3, 1, 15.7, 10, C.wood, Enum.Material.WoodPlanks)
floorPad("Floor2_Closet", -19, -7.3, 16.3, 29, 10, C.carpetBlush, Enum.Material.Fabric)
floorPad("Floor2_Master", 7.3, 19, 1, 15.7, 10, C.carpetBlush, Enum.Material.Fabric)
floorPad("Floor2_Bath", 7.3, 19, 16.3, 29, 10, C.marble, Enum.Material.Marble)
disc(fFloors, "Floor2_TowerBay", -20, 8, 10.06, 6.9, 0.12, C.wood, Enum.Material.WoodPlanks)
-- balcony over the portico
box(fFloors, "BalconyFloor", 0, 9.75, -4.9, 21, 0.5, 9.8, C.stone, Enum.Material.Marble)

-- ===== exterior walls (pink skin outside, cream inside) =====
local H1, H2a, H2b = 9, 10, 19
-- front (lz 0..1): skin faces -Z, i.e. the cf +Z points back into the house, so skin = -1
wallLine(fWalls, -20, 0.5, 20, 0.5, 0, H1, 1.0, {
	door(0, 6.6, 7.8, "door"), win(-14, true), win(14, true),
}, -1, true)
wallLine(fWalls, -20, 0.5, 20, 0.5, H2a, H2b, 1.0, {
	{ at = 0, w = 5.4, sill = 10, top = 17.4, kind = "glassdoor" }, win(-14, true, 12.2, 17.4), win(14, true, 12.2, 17.4),
}, -1, true)
-- back (lz 29..30): outside is +Z
wallLine(fWalls, -20, 29.5, 20, 29.5, 0, H1, 1.0, { win(-13), win(0, false, 2.0, 8.0, 4.4), win(13) }, 1, true)
wallLine(fWalls, -20, 29.5, 20, 29.5, H2a, H2b, 1.0, { win(-13, false, 12.2, 17.4), win(0, false, 12.2, 17.4), win(13, false, 12.2, 17.4) }, 1, true)
-- left (lx -20..-19): tower bay arch lz 1.2..14.8, study window
wallLine(fWalls, -19.5, 0, -19.5, 30, 0, H1, 1.0, { door(8, 13.6, 8.2), win(22.5) }, 1, true)
wallLine(fWalls, -19.5, 0, -19.5, 30, H2a, H2b, 1.0, { { at = 8, w = 13.6, sill = 10, top = 18.2, kind = "open" }, win(22.5, false, 12.2, 17.4) }, 1, true)
-- right (lx 19..20): openings to the wing downstairs, windows upstairs
wallLine(fWalls, 19.5, 0, 19.5, 30, 0, H1, 1.0, { door(8, 5, 7.6), door(21, 4, 7.6), win(27.4, false, 2.2, 7.4, 2.4) }, -1, true)
wallLine(fWalls, 19.5, 0, 19.5, 30, H2a, H2b, 1.0, { win(8, false, 12.2, 17.4), win(22, false, 12.2, 17.4) }, -1, true)
-- wing (single storey, lx 20..30, lz 4..26)
wallLine(fWalls, 20, 4.4, 30, 4.4, 0, H1, 0.8, { win(25, true, 2.2, 7.4, 4.4) }, -1, true)
wallLine(fWalls, 20, 25.6, 30, 25.6, 0, H1, 0.8, { win(25, false, 2.2, 7.4, 4.4) }, 1, true)
wallLine(fWalls, 29.6, 4, 29.6, 26, 0, H1, 0.8, { win(10, false, 1.6, 7.6, 5), win(20, false, 1.6, 7.6, 5) }, -1, true)

-- ===== interior partitions =====
-- ground floor
wallLine(fWalls, -7, 1, -7, 29, 0, H1, 0.6, { door(8, 5, 7.6), door(22, 4, 7.6) }, 0, true)
wallLine(fWalls, 7, 1, 7, 29, 0, H1, 0.6, { door(8, 5, 7.6), door(22, 4, 7.6) }, 0, true)
wallLine(fWalls, -19, 16, -7, 16, 0, H1, 0.6, { door(-13, 4, 7.6) }, 0, true)
wallLine(fWalls, 7, 16, 19, 16, 0, H1, 0.6, { door(13, 3.5, 7.6) }, 0, true)
-- upper floor
wallLine(fWalls, -7, 1, -7, 29, H2a, H2b, 0.6, { { at = 8, w = 4.5, sill = 10, top = 17.6, kind = "open" }, { at = 22, w = 4, sill = 10, top = 17.6, kind = "open" } }, 0, true)
wallLine(fWalls, 7, 1, 7, 29, H2a, H2b, 0.6, { { at = 8, w = 4.5, sill = 10, top = 17.6, kind = "open" }, { at = 22, w = 4, sill = 10, top = 17.6, kind = "open" } }, 0, true)
wallLine(fWalls, -19, 16, -7, 16, H2a, H2b, 0.6, {}, 0, true)
wallLine(fWalls, 7, 16, 19, 16, H2a, H2b, 0.6, { { at = 13, w = 3.5, sill = 10, top = 17.6, kind = "open" } }, 0, true)

-- ===== round tower (a half-circle bay, 14 wall chords on each of two floors) =====
local TCX, TCZ, TR = -20, 8, 7
local N = 14
local a0, a1 = math.rad(81.8), math.rad(278.2)
for i = 0, N - 1 do
	local ta, tb = a0 + (a1 - a0) * i / N, a0 + (a1 - a0) * (i + 1) / N
	local p1 = Vector3.new(TCX + TR * math.cos(ta), 0, TCZ + TR * math.sin(ta))
	local p2 = Vector3.new(TCX + TR * math.cos(tb), 0, TCZ + TR * math.sin(tb))
	local mid = (p1 + p2) / 2
	local tm = (ta + tb) / 2
	local n = Vector3.new(math.cos(tm), 0, math.sin(tm)) -- outward in (lx, lz) = (world x, world z)
	local t = Vector3.new(n.Z, 0, -n.X)
	local len = (p2 - p1).Magnitude + 0.12
	local cf = CFrame.fromMatrix(W(mid.X, 0, mid.Z), t, Vector3.yAxis, n)
	local wins = (i >= 1 and i <= N - 2) and { { c = 0, w = 1.15, sill = 2.2, top = 7.4, kind = "window" } } or {}
	wall(fWalls, cf, len, 0, H1, 0.9, wins, 1, false)
	local wins2 = (i >= 1 and i <= N - 2) and { { c = 0, w = 1.15, sill = 12.2, top = 17.4, kind = "window" } } or {}
	wall(fWalls, cf, len, H2a, H2b, 0.9, wins2, 1, false)
end

-- ===== stairs (grand hall, left side, rising toward the back wall) =====
local STEPS, RISE, RUN, SW = 20, 0.5, 0.7, 4
for k = 1, STEPS do
	local z0 = 14 + RUN * (k - 1)
	box(fStairs, "Step" .. k, -4.5, RISE * k / 2, z0 + RUN / 2, SW, RISE * k, RUN + 0.02, C.cream, Enum.Material.WoodPlanks).Color = C.woodDark
end
-- stair rail along the open side (lx = -2.4) + upper stairwell rail
local function rail(name, p1, p2, size, color)
	local mid = (p1 + p2) / 2
	return mk(fStairs, name, CFrame.lookAt(mid, p2), Vector3.new(size, size, (p2 - p1).Magnitude), color)
end
rail("StairHandrail", W(-2.4, 1.6, 14), W(-2.4, 11.4, 28), 0.28, C.gold)
for k = 0, 7 do
	local z = 14.4 + k * 1.9
	box(fStairs, "StairPost", -2.4, RISE * ((z - 14) / RUN) / 2 + 0.8, z, 0.22, RISE * ((z - 14) / RUN) + 1.6, 0.22, C.cream)
end
box(fStairs, "UpperRailBase", -2.7, 10.65, 21, 0.18, 1.3, 14, C.cream, Enum.Material.SmoothPlastic, 0.35)
box(fStairs, "UpperRailTop", -2.7, 11.35, 21, 0.3, 0.2, 14.2, C.gold)

-- ===== room anchors (for the furniture phases) and lights =====
local rooms = {
	{ "Hall", 0, 0, 15, 9, 0 }, { "Living", -13, 0, 8, 9, 0 }, { "Study", -13, 0, 22.5, 9, 0 }, { "Dining", 13, 0, 8, 9, 0 },
	{ "Kitchen", 13, 0, 22.5, 9, 0 }, { "GameLounge", 25, 0, 15, 9, 0 },
	{ "Gallery", 0, 10, 15, 9, 0 }, { "PaintingStudio", -13, 10, 8, 9, 0 }, { "Closet", -13, 10, 22.5, 9, 0 },
	{ "MasterBedroom", 13, 10, 8, 9, 0 }, { "Bathroom", 13, 10, 22.5, 9, 0 },
}
for _, r in rooms do
	local a = mk(fRooms, "Room_" .. r[1], CFrame.new(W(r[2], r[3] + 0.2, r[4])), Vector3.new(1, 0.4, 1), Color3.new(1, 1, 1), nil, 1)
	a.CanCollide, a.CanQuery, a.CanTouch = false, false, false
	a:SetAttribute("RoomName", r[1])
	local lp = mk(fLights, "Light_" .. r[1], CFrame.new(W(r[2], r[3] + 8.2, r[4])), Vector3.new(0.4, 0.4, 0.4), Color3.new(1, 1, 1), Enum.Material.Neon, 1)
	lp.CanCollide, lp.CanQuery, lp.CanTouch = false, false, false
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = hex("FFE2B8"), if r[1] == "Hall" or r[1] == "Gallery" then 30 else 22, 0.9, false
	l.Parent = lp
end

-- ===== exterior kit (Blender): roofs, tower cone, columns, balustrades, steps =====
local raw = InsertService:LoadAsset(KIT_ASSET)
local KIT = {
	Roof = { "B8453F" }, RoofTrim = { "8E6FBF" }, Cornice = { "B79BDD" }, Column = { "FFF3DD" }, Balustrade = { "FFF3DD" }, Gold = { "F2C14E", Enum.Material.Metal },
	Stone = { "D9D2C5", Enum.Material.Concrete }, Wall = { "E8B4C4" }, Glass = { "9FD3EE", Enum.Material.Glass, 0.45 }, Water = { "8FD6F2", Enum.Material.Glass, 0.3 },
}
local rot = CFrame.new(X0, Y0, Z0) * CFrame.Angles(0, math.pi, 0) -- the importer turns the kit 180 degrees about Y
local kitCount = 0
for _, mp in raw:GetDescendants() do
	if mp:IsA("MeshPart") then
		local spec = KIT[mp.Name]
		local c = mp:Clone()
		c.CFrame = rot * mp.CFrame
		c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, true
		if spec then
			c.Color = hex(spec[1])
			c.Material = spec[2] or Enum.Material.SmoothPlastic
			c.Transparency = spec[3] or 0
		end
		c.Name = "Kit_" .. mp.Name
		c.Parent = fExt
		kitCount += 1
	end
end
raw:Destroy()
-- invisible collision for the three front steps and the balcony (the kit meshes do not collide)
for i = 0, 2 do
	local s = box(fExt, "StepCollision", 0, -0.35 - i * 0.4, -11.2 - i * 1.0, 10 + i * 1.6, 0.7, 1.1, C.stone, nil, 1)
	s.CanQuery = false
end

-- ===== front door: re-use the OLD GF_Door + GF_DoorFrame (prompts and attributes travel with them) =====
local oldDoor, oldFrame = old:FindFirstChild("GF_Door"), old:FindFirstChild("GF_DoorFrame")
assert(oldDoor and oldFrame, "old door parts missing")
oldDoor.Parent, oldFrame.Parent = root, root
oldDoor.Size = Vector3.new(6.4, 7.7, 0.5)
oldDoor.CFrame = CFrame.new(W(0, 3.85, 0.5))
oldDoor.Color = C.door
oldFrame.Size = Vector3.new(8.2, 0.9, 1.4)
oldFrame.CFrame = CFrame.new(W(0, 8.3, -0.1))
oldFrame.Color = C.trimDark
-- lamp over the door
local lamp = box(fExt, "DoorLamp", 0, 9.6, -0.9, 1.1, 1.1, 1.1, hex("FFDCB4"), Enum.Material.Neon)
local ll = Instance.new("PointLight")
ll.Range, ll.Brightness, ll.Color = 18, 1.2, hex("FFDCB4")
ll.Parent = lamp

-- ===== swap: old house out (kept in ServerStorage), new house in =====
old.Name = "OldGFHouse"
old.Parent = ServerStorage
root.Name = "GFHouse"
root.Parent = district
return string.format("built: %d kit meshes; walls %d, floors %d, windows %d, stairs %d", kitCount, #fWalls:GetChildren(), #fFloors:GetChildren(), #fWin:GetChildren(), #fStairs:GetChildren())
