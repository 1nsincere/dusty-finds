-- BuildPlazaLife.luau: dresses the upper plaza so it feels lived in (docs/21 "Bayan Life"). Uses ServerStorage.PlazaLifeKit_Raw
-- (tools/blender/plaza_life.py -> Open Cloud asset). Run in Studio (Edit) via the Command Bar or the Studio MCP.
-- Re-runnable: it rebuilds Workspace.CanalTownAssembly.PlazaLife (only that folder) every time.
-- Owner: Dev 3 (Sean) look / Claude 2026-12-08.
--
-- What it builds (all anchored, decor never blocks walkers: CanCollide only on poles, pots and table tops)
--   * a karinderya corner by the water in front of the hawker nook: 2 tables, 6 monobloc chairs (real Seats: players can sit,
--     PlazaLife NPCs eat there), each Seat named EatSeat<n>
--   * banderitas strung between tall bamboo poles over the nook, the north entrance and the west side
--   * clay plant pots along the fence
-- Sizes fit every avatar: chair seat 1.55 studs, table 2.6, lowest flag >= 8.5 studs above the ground (tall Rthro is ~7).

local ServerStorage = game:GetService("ServerStorage")
local RAW = ServerStorage:FindFirstChild("PlazaLifeKit_Raw")
assert(RAW, "insert the PlazaLife asset into ServerStorage as PlazaLifeKit_Raw first")
local ASSEMBLY = workspace:WaitForChild("CanalTownAssembly")

local PLAZA = Vector3.new(-80, 0, 0)
local RNG = Random.new(1208) -- same chair jitter on every rebuild
local POLE_TOP = 12.5 -- studs above the ground where a string ties on

local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local M = Enum.Material
local LOOKS: { [string]: { any } } = {
	Rope = { hex("8C7A5C"), M.Fabric }, FlagRed = { hex("D6343C"), M.Fabric }, FlagYellow = { hex("F2C230"), M.Fabric },
	FlagBlue = { hex("2F6FC0"), M.Fabric }, FlagWhite = { hex("F7F3EA"), M.Fabric }, FlagGreen = { hex("2F9A55"), M.Fabric },
	Plastic = { hex("F4F4F1"), M.SmoothPlastic }, Cloth = { hex("C8323C"), M.Fabric }, ClothWhite = { hex("F7F3EA"), M.Fabric },
	Steel = { hex("B9BEC3"), M.Metal }, Plate = { hex("F7F3EA"), M.SmoothPlastic }, Calamansi = { hex("6FA83A"), M.SmoothPlastic },
	Sauce = { hex("5A2E1A"), M.Glass }, Clay = { hex("B5603E"), M.Slate }, Soil = { hex("3B2A1E"), M.Ground },
	Leaf = { hex("3F8F3A"), M.Grass }, Leaf2 = { hex("5FAE4A"), M.Grass }, Bloom = { hex("E85C8A"), M.SmoothPlastic },
}

local function ring(deg: number, r: number): Vector3
	return PLAZA + Vector3.new(math.cos(math.rad(deg)) * r, 0, math.sin(math.rad(deg)) * r)
end
local out = ASSEMBLY:FindFirstChild("PlazaLife")
if out then
	out:Destroy()
end
out = Instance.new("Folder")
out.Name = "PlazaLife"

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { out, ASSEMBLY:FindFirstChild("FoodCarts") }
local function ground(p: Vector3): Vector3
	local hit = workspace:Raycast(Vector3.new(p.X, 60, p.Z), Vector3.new(0, -80, 0), params)
	return Vector3.new(p.X, if hit then hit.Position.Y else 18.15, p.Z)
end

-- 1. split the raw kit into templates by prefix
local work = RAW:Clone()
for _, d in work:GetDescendants() do
	if d:IsA("PackageLink") then
		d:Destroy()
	end
end
local kit: { [string]: Model } = {}
for _, p in work:GetDescendants() do
	if p:IsA("MeshPart") then
		local name = (p.Name:gsub("_mesh$", ""))
		local prefix, suffix = name:match("^([^_]+)_(.+)$")
		local m = kit[prefix]
		if not m then
			m = Instance.new("Model")
			m.Name = prefix
			kit[prefix] = m
		end
		p.Name = suffix
		local look = LOOKS[suffix]
		if look then
			p.Color = look[1]
			p.Material = look[2]
		else
			warn("[BuildPlazaLife] no look for", name)
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = not suffix:match("^Flag")
		p.CollisionFidelity = Enum.CollisionFidelity.Box
		p.Parent = m
	end
end
for _, n in { "Band24", "Band34", "Band44", "Monobloc", "Table", "Pot1", "Pot2" } do
	assert(kit[n], "kit is missing " .. n)
end

-- Blender X in this import = the long horizontal side of the 44-stud string (the strings have different centres, so their
-- centres can't give the axis). Blender Y = the perpendicular, signed from the Band24 row toward the Band44 row.
local _, bandSize = kit.Band44:GetBoundingBox()
local blenderX = if bandSize.X > bandSize.Z then Vector3.xAxis else Vector3.zAxis
local blenderY = Vector3.yAxis:Cross(blenderX).Unit
local rowDir = (kit.Band44:GetBoundingBox().Position - kit.Band24:GetBoundingBox().Position)
if rowDir:Dot(blenderY) < 0 then
	blenderY = -blenderY
end

local function root(m: Model, cf: CFrame)
	local r = Instance.new("Part")
	r.Name = "Root"
	r.Size = Vector3.new(0.2, 0.2, 0.2)
	r.Transparency = 1
	r.Anchored = true
	r.CanCollide = false
	r.CanQuery = false
	r.CanTouch = false
	r.CFrame = cf
	r.Parent = m
	m.PrimaryPart = r
end
local function bottomCentre(m: Model): Vector3
	local cf, size = m:GetBoundingBox()
	return Vector3.new(cf.X, cf.Y - size.Y / 2, cf.Z)
end
-- chairs / tables / pots: Root at the bottom centre, -Z = the Blender front (-Y), so PivotTo(lookAt(spot, target)) faces target
for _, n in { "Monobloc", "Table", "Pot1", "Pot2" } do
	local b = bottomCentre(kit[n])
	root(kit[n], CFrame.lookAt(b, b - blenderY))
end
-- banderitas: Root at the rope START, looking along the rope, so PivotTo(lookAt(a, b)) + ScaleTo(dist / L) strings it a -> b
local LENGTHS = { Band24 = 24, Band34 = 34, Band44 = 44 }
for n, L in LENGTHS do
	local m = kit[n]
	local cf, size = m:GetBoundingBox()
	local c = cf.Position
	local topY = c.Y + size.Y / 2 - 0.035
	local start = Vector3.new(c.X, topY, c.Z) - blenderX * (L / 2)
	root(m, CFrame.lookAt(start, start + blenderX))
	m:SetAttribute("Length", L)
end

-- 2. builders
local function pole(at: Vector3, parent: Instance): Vector3
	local g = ground(at)
	local p = Instance.new("Part")
	p.Name = "BambooPole"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(POLE_TOP + 0.6, 0.38, 0.38)
	p.CFrame = CFrame.new(g + Vector3.new(0, (POLE_TOP + 0.6) / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = hex("B89A5A")
	p.Material = M.Wood
	p.Anchored = true
	p.CanCollide = true
	p.CanTouch = false
	p.Parent = parent
	local cap = Instance.new("Part")
	cap.Name = "Cap"
	cap.Shape = Enum.PartType.Ball
	cap.Size = Vector3.new(0.6, 0.6, 0.6)
	cap.CFrame = CFrame.new(g + Vector3.new(0, POLE_TOP + 0.7, 0))
	cap.Color = hex("C8323C")
	cap.Material = M.SmoothPlastic
	cap.Anchored = true
	cap.CanCollide = false
	cap.CanQuery = false
	cap.CanTouch = false
	cap.Parent = parent
	return g + Vector3.new(0, POLE_TOP, 0)
end

local function hang(a: Vector3, b: Vector3, parent: Instance)
	local dist = (b - a).Magnitude
	local best, bestScale = "Band34", math.huge
	for n, L in LENGTHS do
		local s = dist / L
		if math.abs(math.log(s)) < math.abs(math.log(bestScale)) then
			best, bestScale = n, s
		end
	end
	local m = kit[best]:Clone()
	m.Name = "Banderitas"
	m:PivotTo(CFrame.lookAt(a, b))
	m:ScaleTo(bestScale)
	m.Parent = parent
end

local function placeAt(n: string, at: Vector3, face: Vector3, parent: Instance, name: string?): Model
	local m = kit[n]:Clone()
	m.Name = name or n
	local g = ground(at)
	m:PivotTo(CFrame.lookAt(g, Vector3.new(face.X, g.Y, face.Z)))
	m.Parent = parent
	return m
end

-- 3. the karinderya corner: two tables tucked between the hawker nook carts, three chairs each
local eat = Instance.new("Folder")
eat.Name = "Karinderya"
eat.Parent = out
local seatCount = 0
-- between the nook carts at r 65 (the moat water reaches r 48 and the walkers' ring path is r 56)
for _, spec in { { 37, 65, 0 }, { 53, 65, 40 } } do
	local t = ring(spec[1], spec[2])
	local tm = placeAt("Table", t, ring(spec[1], 60), eat, "Table")
	local top = Instance.new("Part") -- so players can put a foot on it / not walk through it
	top.Name = "TableHit"
	top.Size = Vector3.new(3.8, 2.6, 3.8)
	top.CFrame = tm:GetPivot() * CFrame.new(0, 1.3, 0)
	top.Transparency = 1
	top.Anchored = true
	top.CanQuery = false
	top.CanTouch = false
	top.Parent = tm
	for k = 0, 2 do
		local a = math.rad(spec[3] + 30 + k * 120)
		local tpos = ground(t)
		local cpos = tpos + Vector3.new(math.cos(a) * 2.7, 0, math.sin(a) * 2.7)
		local chair = placeAt("Monobloc", cpos, tpos, eat, "Monobloc")
		chair:PivotTo(chair:GetPivot() * CFrame.Angles(0, math.rad(RNG:NextInteger(-14, 14)), 0)) -- nobody lines chairs up perfectly
		seatCount += 1
		local seat = Instance.new("Seat")
		seat.Name = "EatSeat" .. seatCount
		seat.Size = Vector3.new(1.5, 0.2, 1.4)
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = false
		seat.CFrame = chair:GetPivot() * CFrame.new(0, 1.62, 0)
		seat.Parent = chair
	end
end

-- 4. banderitas on bamboo poles
local flags = Instance.new("Folder")
flags.Name = "Banderitas"
flags.Parent = out
local function poleAt(deg: number, r: number): Vector3
	return pole(ring(deg, r), flags)
end
-- over the hawker nook: a triangle
local n1, n2, n3 = poleAt(27, 70.5), poleAt(64, 70.5), poleAt(46, 51.5) -- between the two tables (45.5 stood on the water edge)
hang(n1, n2, flags)
hang(n1, n3, flags)
hang(n3, n2, flags)
-- across the north entrance (taho side) and the west (halo-halo side)
hang(poleAt(-101, 70.5), poleAt(-62, 70.5), flags)
hang(poleAt(151, 70.5), poleAt(186, 70.5), flags)

-- 5. plant pots along the fence
local pots = Instance.new("Folder")
pots.Name = "Pots"
pots.Parent = out
for i, spec in { { 18, 69, "Pot1" }, { 72, 68.5, "Pot2" }, { 171, 68.5, "Pot1" }, { -70, 69, "Pot2" }, { -108, 69, "Pot1" }, { 196, 68.5, "Pot2" } } do
	local at = ring(spec[1], spec[2])
	local p = placeAt(spec[3], at, PLAZA, pots, spec[3])
	p:PivotTo(p:GetPivot() * CFrame.Angles(0, math.rad(i * 47), 0))
	local hit = Instance.new("Part")
	hit.Name = "PotHit"
	hit.Size = Vector3.new(2, 1.4, 2)
	hit.CFrame = p:GetPivot() * CFrame.new(0, 0.7, 0)
	hit.Transparency = 1
	hit.Anchored = true
	hit.CanQuery = false
	hit.CanTouch = false
	hit.Parent = p
end

out.Parent = ASSEMBLY
work:Destroy()
game:GetService("ChangeHistoryService"):SetWaypoint("Build plaza life")
return `PlazaLife: {seatCount} eat seats, {#flags:GetChildren()} banderitas parts, {#pots:GetChildren()} pots`
