--!nocheck
-- BuildPondLife.luau: run in the Studio Command Bar (Edit mode), or paste via MCP execute_luau. Re-runnable.
-- Makes the Bayan park moat look like a real pond (2026-12-08, Ace + Claude):
--   * water: deeper teal glass over a dark pebble bed, so it reads as depth instead of a flat cyan disc
--   * Workspace.CanalTownWow.BayanPark.Pond: lily pads, lotus flowers, reed clumps, mossy stones (from the Blender kit
--     tools/blender/pond_life.py -> asset 84631889387125 -> ServerStorage.PondLifeKit_Raw) and 5 koi in Pond.Koi
--     (ParkLifeController swims them round the moat on the client).
--   * optional: set Pond's RippleImage attribute (rbxassetid://...) to the uploaded assets/textures/pond_ripples.png and the
--     client drifts two copies over the water.
-- Nothing here collides or can be clicked: decor only. The old moat look is kept in attributes on the Moat (OldColor ...).

local KIT = game.ServerStorage:FindFirstChild("PondLifeKit_Raw")
assert(KIT, "insert asset 84631889387125 into ServerStorage as PondLifeKit_Raw first")
local town = workspace.CanalTownWow
local park, art = town.Park, town.BayanPark
local CENTRE = Vector3.new(-80, 0, 0)
local WATER_TOP = 18.2 -- top of Park.Moat
local BED_TOP = 17.99 -- just above the plaza slab (17.95)

-- ===== water =====
local moat = park.Moat
if moat:GetAttribute("OldColor") == nil then
	moat:SetAttribute("OldColor", moat.Color)
	moat:SetAttribute("OldTransparency", moat.Transparency)
	moat:SetAttribute("OldReflectance", moat.Reflectance)
end
moat.Color = Color3.fromRGB(34, 112, 118)
moat.Transparency = 0.32
moat.Reflectance = 0.28
moat.Material = Enum.Material.Glass

local bed = park:FindFirstChild("PondBed") or Instance.new("Part")
bed.Name = "PondBed"
bed.Shape = Enum.PartType.Cylinder
bed.Size = Vector3.new(0.04, moat.Size.Y - 0.6, moat.Size.Z - 0.6)
bed.CFrame = moat.CFrame.Rotation + Vector3.new(moat.Position.X, BED_TOP - 0.02, moat.Position.Z)
bed.Color = Color3.fromRGB(40, 66, 56)
bed.Material = Enum.Material.Pebble
bed.Anchored, bed.CanCollide, bed.CanQuery, bed.CanTouch, bed.CastShadow = true, false, false, false, false
bed.Parent = park

-- ===== the kit: split by prefix, colour by group =====
local LOOKS = {
	Pad = { Color3.fromRGB(78, 138, 58), Enum.Material.SmoothPlastic },
	Petal = { Color3.fromRGB(242, 160, 190), Enum.Material.SmoothPlastic },
	PetalIn = { Color3.fromRGB(251, 214, 228), Enum.Material.SmoothPlastic },
	Seed = { Color3.fromRGB(232, 194, 58), Enum.Material.SmoothPlastic },
	Blade = { Color3.fromRGB(111, 138, 58), Enum.Material.Grass },
	Head = { Color3.fromRGB(107, 68, 38), Enum.Material.Fabric },
	Rock = { Color3.fromRGB(132, 130, 122), Enum.Material.Slate },
	Moss = { Color3.fromRGB(92, 124, 56), Enum.Material.Grass },
	Body = nil, -- per koi below
	Patch = nil,
	Fin = { Color3.fromRGB(244, 217, 194), Enum.Material.SmoothPlastic },
	Eye = { Color3.fromRGB(30, 28, 26), Enum.Material.SmoothPlastic },
}
local KOI = {
	Koi1 = { Body = Color3.fromRGB(247, 243, 234), Patch = Color3.fromRGB(232, 102, 42) },
	Koi2 = { Body = Color3.fromRGB(233, 169, 58), Patch = Color3.fromRGB(37, 34, 31) },
}

local pieces: { [string]: Model } = {}
for _, d in KIT:GetDescendants() do
	if d:IsA("BasePart") then
		local prefix, group = d.Name:match("^(%w+)_(%w+)")
		if prefix then
			local m = pieces[prefix]
			if m == nil then
				m = Instance.new("Model")
				m.Name = prefix
				pieces[prefix] = m
			end
			local p = d:Clone()
			p.Name = group
			local look = LOOKS[group]
			local koi = KOI[prefix]
			if koi and koi[group] then
				p.Color = koi[group]
				p.Material = Enum.Material.SmoothPlastic
			elseif look then
				p.Color, p.Material = look[1], look[2]
			end
			for _, s in p:GetChildren() do
				if s:IsA("SurfaceAppearance") then
					s:Destroy()
				end
			end
			if group == "Fin" then
				p.Transparency = 0.2
			end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			p.CastShadow = group == "Rock" or group == "Blade"
			p.Parent = m
		end
	end
end
-- each piece's pivot: bottom centre; koi: facing their head (body -> eyes)
for name, m in pieces do
	local cf, size = m:GetBoundingBox()
	local base = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
	if KOI[name] then
		local body, eye = m:FindFirstChild("Body"), m:FindFirstChild("Eye")
		local head = (eye.Position - body.Position) * Vector3.new(1, 0, 1)
		m.WorldPivot = CFrame.lookAt(body.Position, body.Position + head.Unit)
	else
		m.WorldPivot = CFrame.new(base)
	end
end

local old = art:FindFirstChild("Pond")
if old then
	old:Destroy() -- our own folder from an earlier run of this script
end
local folder = Instance.new("Folder")
folder.Name = "Pond"
local koiFolder = Instance.new("Folder")
koiFolder.Name = "Koi"
koiFolder.Parent = folder

local rng = Random.new(1208)
local function ring(deg: number, r: number, y: number): Vector3
	return CENTRE + Vector3.new(math.cos(math.rad(deg)) * r, y, math.sin(math.rad(deg)) * r)
end
local function place(name: string, pos: Vector3, yaw: number?, scale: number?)
	local m = pieces[name]:Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw or rng:NextNumber(0, 360)), 0))
	m.Parent = folder
	return m
end

-- bridges are at 0 / 90 / 180 / 270 degrees: keep 12 degrees clear of them
-- lily pad patches (a few pads + a lotus), never a full ring: ponds look real when things gather in corners
for _, patch in { { deg = 24, n = 5 }, { deg = 141, n = 4 }, { deg = 208, n = 6 }, { deg = 303, n = 4 } } do
	for i = 1, patch.n do
		local deg = patch.deg + rng:NextNumber(-9, 9)
		local r = rng:NextNumber(39.2, 45.8)
		place(if i % 3 == 0 then "Pad2" else "Pad1", ring(deg, r, WATER_TOP + 0.02), nil, rng:NextNumber(0.85, 1.2))
	end
	place("Lotus", ring(patch.deg + rng:NextNumber(-4, 4), rng:NextNumber(40.5, 44.5), WATER_TOP + 0.02), nil, rng:NextNumber(0.95, 1.15))
end
-- reeds where water meets the walls
for _, spot in { { 52, 38.2 }, { 118, 47.1 }, { 163, 38.3 }, { 246, 38.2 }, { 331, 47 }, { 72, 47.2 } } do
	place("Reeds", ring(spot[1], spot[2], BED_TOP), nil, rng:NextNumber(0.85, 1.15))
	place("Reeds", ring(spot[1] + rng:NextNumber(2.5, 4), spot[2] + rng:NextNumber(-0.5, 0.5), BED_TOP), nil, rng:NextNumber(0.6, 0.85))
end
-- mossy stones, big + small pairs against the walls
for _, spot in { { 66, 37.9 }, { 127, 47.2 }, { 197, 38 }, { 283, 47.2 }, { 352, 38.1 } } do
	place("Stone1", ring(spot[1], spot[2], BED_TOP), nil, rng:NextNumber(0.9, 1.25))
	place("Stone2", ring(spot[1] + rng:NextNumber(1.8, 2.6), spot[2] + rng:NextNumber(-0.4, 0.4), BED_TOP), nil, rng:NextNumber(0.8, 1.1))
end
-- koi: 5 fish, 1.5x the kit size (about 2 studs long); the client swims them
for i = 1, 5 do
	local m = place(if i % 2 == 1 then "Koi1" else "Koi2", ring(i * 72, 42.5, 18.04), i * 72 + 90, 1.5)
	m.Name = "Koi" .. i
	m.Parent = koiFolder
end

folder:SetAttribute("RippleImage", "rbxassetid://92183615107254") -- assets/textures/pond_ripples.png (decal 123177288489067)
folder.Parent = art
game:GetService("ChangeHistoryService"):SetWaypoint("Pond life")
local n = 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
print(`[BuildPondLife] pond built: {#folder:GetChildren() - 1} pieces + {#koiFolder:GetChildren()} koi, {n} parts`)
return `{#folder:GetChildren() - 1} pieces, {#koiFolder:GetChildren()} koi, {n} parts`
