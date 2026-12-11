--!nocheck
-- BuildPlazaDetails.luau: run in the Studio Command Bar (Edit mode), or paste via MCP execute_luau. Re-runnable.
-- Small Pinoy touches on the plaza round the Bayan park (2026-12-08, Ace + Claude), kept phone-cheap for the perf handoff:
-- no lights, no particles, no textures, nothing animated, about 40 parts, Text only on 3 SurfaceGuis (MaxDistance 90).
--   * 2 barangay tarpaulins (greeting from Kap Luz, park rules from Tanod Berto) on bamboo frames
--   * a chalk piko (hopscotch) on the ground: ONE invisible part + a SurfaceGui (no part per line)
--   * softdrink crates behind the karinderya, a sleeping aspin, a curled-up cat, an old bike with a basket
-- Kit: tools/blender/plaza_details.py -> asset 114900803720193 -> ServerStorage.PlazaDetailsKit_Raw.
-- Output: Workspace.CanalTownAssembly.PlazaDetails (our own folder: rebuilt each run).
-- SEASON NOTE: TARPS[1] says "Maligayang Pasko at Manigong Bagong Taon"; change its text after Jan 6.

local KIT = game.ServerStorage:FindFirstChild("PlazaDetailsKit_Raw")
assert(KIT, "insert asset 114900803720193 into ServerStorage as PlazaDetailsKit_Raw first")
local CENTRE = Vector3.new(-80, 0, 0)
local TARPS = {
	{ deg = 121, r = 72.5, top = "MALIGAYANG PASKO AT MANIGONG BAGONG TAON!", sub = "Mula kay Kap Luz at sa Sangguniang Barangay",
		band = Color3.fromRGB(200, 40, 50), band2 = Color3.fromRGB(30, 120, 70) },
	{ deg = 340, r = 72.5, top = "WELCOME SA BAYAN PARK!", sub = "Bawal magkalat. Bawal ang pasaway. - Tanod Berto",
		band = Color3.fromRGB(31, 107, 99), band2 = Color3.fromRGB(227, 178, 60) },
}
local PROPS = {
	{ piece = "Bike", deg = 129.5, r = 71.8, yaw = 75 },
	{ piece = "Cat", deg = 344.5, r = 70.6, yaw = 200 },
	{ piece = "Crates", deg = 33, r = 71.2, yaw = 18 },
	{ piece = "Aspin", deg = 205, r = 64, yaw = 300 },
}
local PIKO = { deg = 140, r = 64 } -- clear of the banderitas pole at 151
local COLLIDE = { Crates = true } -- the rest is walk-through (pets and a thin frame shouldn't trip anyone)
local COLOURS = {
	Pole = Color3.fromRGB(200, 168, 102), Sign = Color3.fromRGB(246, 242, 232), Rope = Color3.fromRGB(183, 155, 107),
	Body1 = Color3.fromRGB(200, 50, 60), Body2 = Color3.fromRGB(232, 178, 44), Bottle = Color3.fromRGB(62, 110, 74), Cap = Color3.fromRGB(217, 212, 200),
	Dark = Color3.fromRGB(110, 74, 40), Nose = Color3.fromRGB(34, 34, 34), Light = Color3.fromRGB(243, 210, 162), Stripe = Color3.fromRGB(150, 90, 40),
	Tyre = Color3.fromRGB(35, 38, 43), Steel = Color3.fromRGB(201, 206, 211), Frame = Color3.fromRGB(47, 110, 143), Seat = Color3.fromRGB(58, 42, 34),
	Basket = Color3.fromRGB(185, 138, 88),
}
local FUR = { Aspin = Color3.fromRGB(169, 119, 63), Cat = Color3.fromRGB(224, 154, 74) }

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.CanalTownWow.Park, workspace.CanalTownBlockout }
local function ground(deg: number, r: number): Vector3
	local p = CENTRE + Vector3.new(math.cos(math.rad(deg)) * r, 0, math.sin(math.rad(deg)) * r)
	local hit = workspace:Raycast(p + Vector3.new(0, 60, 0), Vector3.new(0, -100, 0), rayParams)
	return Vector3.new(p.X, hit and hit.Position.Y or 18.15, p.Z)
end

-- split the kit by prefix; each piece gets its pivot at the bottom centre, facing its front
local pieces = {}
for _, d in KIT:GetDescendants() do
	if d:IsA("BasePart") then
		local prefix, group = d.Name:match("^(%w+)_(%w+)")
		if prefix then
			pieces[prefix] = pieces[prefix] or Instance.new("Model")
			pieces[prefix].Name = prefix
			local p = d:Clone()
			p.Name = group
			for _, s in p:GetChildren() do
				if s:IsA("SurfaceAppearance") then
					s:Destroy()
				end
			end
			p.Anchored, p.CanTouch = true, false
			p.CanCollide = COLLIDE[prefix] == true
			p.CanQuery = COLLIDE[prefix] == true
			p.CastShadow = prefix ~= "Cat" and group ~= "Bottle" and group ~= "Cap" and group ~= "Rope"
			p.Material = if group == "Fur" or group == "Dark" or group == "Light" or group == "Stripe" then Enum.Material.Fabric
				elseif group == "Pole" then Enum.Material.Wood
				elseif group == "Bottle" then Enum.Material.Glass
				elseif group == "Steel" then Enum.Material.Metal
				elseif group == "Basket" then Enum.Material.Wood
				else Enum.Material.SmoothPlastic
			if group == "Bottle" then
				p.Transparency = 0.2
			end
			-- the kit's colours live in SurfaceAppearances we just removed: set them here
			local colour = if group == "Fur" then FUR[prefix] else COLOURS[group]
			if colour then
				p.Color = colour
			end
			p.Parent = pieces[prefix]
		end
	end
end
for name, m in pieces do
	local cf, size = m:GetBoundingBox()
	local base = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
	local front = Vector3.new(0, 0, -1)
	if name == "Tarp" then
		local f = (m.Sign.Position - m.Pole.Position) * Vector3.new(1, 0, 1)
		if f.Magnitude > 0.01 then
			front = f.Unit
		end
	end
	m.WorldPivot = CFrame.lookAt(base, base + front)
end

local assembly = workspace.CanalTownAssembly
local old = assembly:FindFirstChild("PlazaDetails")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "PlazaDetails"

local function faceFor(part: BasePart, worldDir: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -2
	for _, id in Enum.NormalId:GetEnumItems() do
		local d = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(id)):Dot(worldDir)
		if d > bestDot then
			best, bestDot = id, d
		end
	end
	return best
end

-- tarpaulins: face the park centre
for i, t in TARPS do
	local m = pieces.Tarp:Clone()
	m.Name = "Tarp" .. i
	local at = ground(t.deg, t.r)
	m:PivotTo(CFrame.lookAt(at, Vector3.new(CENTRE.X, at.Y, CENTRE.Z)))
	m.Parent = folder
	local sign = m.Sign
	local gui = Instance.new("SurfaceGui")
	gui.Face = faceFor(sign, (Vector3.new(CENTRE.X, at.Y, CENTRE.Z) - at).Unit)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.MaxDistance = 90
	gui.LightInfluence = 0.6
	gui.Parent = sign
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(250, 247, 238)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	for k, band in { { 0, t.band }, { 0.88, t.band2 } } do
		local f = Instance.new("Frame")
		f.Name = "Band" .. k
		f.Position = UDim2.fromScale(0, band[1])
		f.Size = UDim2.fromScale(1, 0.12)
		f.BackgroundColor3 = band[2]
		f.BorderSizePixel = 0
		f.Parent = bg
	end
	local top = Instance.new("TextLabel")
	top.BackgroundTransparency = 1
	top.Position = UDim2.fromScale(0.04, 0.16)
	top.Size = UDim2.fromScale(0.92, 0.46)
	top.Font = Enum.Font.FredokaOne
	top.TextScaled = true
	top.TextWrapped = true
	top.TextColor3 = t.band
	top.Text = t.top
	top.Parent = bg
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0.06, 0.64)
	sub.Size = UDim2.fromScale(0.88, 0.2)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(60, 52, 44)
	sub.Text = t.sub
	sub.Parent = bg
end

for _, p in PROPS do
	local m = pieces[p.piece]:Clone()
	m:PivotTo(CFrame.new(ground(p.deg, p.r)) * CFrame.Angles(0, math.rad(p.yaw), 0))
	m.Parent = folder
end

-- piko: 1 invisible plate, the chalk drawn by a SurfaceGui. Layout (from the start line): 1, 2, 3, 4|5, 6, 7|8, langit
do
	local at = ground(PIKO.deg, PIKO.r)
	local tangent = Vector3.new(-math.sin(math.rad(PIKO.deg)), 0, math.cos(math.rad(PIKO.deg)))
	local plate = Instance.new("Part")
	plate.Name = "Piko"
	plate.Size = Vector3.new(15, 0.02, 4.6) -- the Top-face gui runs its height along X
	plate.CFrame = CFrame.lookAt(at + Vector3.new(0, 0.02, 0), at + Vector3.new(0, 0.02, 0) + tangent)
	plate.Transparency = 1
	plate.Anchored, plate.CanCollide, plate.CanQuery, plate.CanTouch, plate.CastShadow = true, false, false, false, false
	plate.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.MaxDistance = 90
	gui.LightInfluence = 1
	gui.Parent = plate
	-- rows from the far end (top of the gui) to the start line (bottom): {labels}
	local rows = { { "LANGIT" }, { "7", "8" }, { "6" }, { "4", "5" }, { "3" }, { "2" }, { "1" } }
	local h = 1 / #rows
	for i, row in rows do
		for j, label in row do
			local w = if #row == 1 then (if label == "LANGIT" then 0.9 else 0.5) else 0.45
			local x = if #row == 1 then (1 - w) / 2 else (j - 1) * 0.5 + 0.05
			local cell = Instance.new("Frame")
			cell.BackgroundTransparency = 1
			cell.Position = UDim2.fromScale(x, (i - 1) * h + 0.005)
			cell.Size = UDim2.fromScale(w, h - 0.01)
			cell.Parent = gui
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(250, 250, 245)
			stroke.Thickness = 3
			stroke.Transparency = 0.15
			stroke.Parent = cell
			if label == "LANGIT" then
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.5, 0)
				corner.Parent = cell
			end
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.TextColor3 = Color3.fromRGB(250, 250, 245)
			t.TextTransparency = 0.2
			t.Text = label
			t.Parent = cell
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.22, 0), UDim.new(0.22, 0)
			pad.Parent = t
		end
	end
end

folder.Parent = assembly
game:GetService("ChangeHistoryService"):SetWaypoint("Plaza details")
local n = 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
print(`[BuildPlazaDetails] {#folder:GetChildren()} details, {n} parts`)
return `{#folder:GetChildren()} details, {n} parts`
