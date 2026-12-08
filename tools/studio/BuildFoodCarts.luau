--!strict
-- BuildFoodCarts.luau: swaps the plaza's template food carts for the Blender carts (tools/blender/food_carts.py -> Open Cloud
-- asset, inserted as ServerStorage.FoodCartsKit_Raw). Run in the Studio Command Bar (Edit mode) or through the Studio MCP.
-- Owner: Dev 3 (Sean) look / Claude 2026-12-08. Safe to re-run: it rebuilds from the raw kit and only replaces <Name>Cart models.
--
-- Contract kept for TownTalk (src/Client/TownTalk.local.luau, cart vendors):
--   * same model names in Workspace.CanalTownAssembly.FoodCarts (<Name>Cart), same spot, same facing
--   * a "FoodSign" part with a SurfaceGui whose face normal points to the CUSTOMER side and is parallel to the model's LookVector
--     (the vendor stands on the other side)
-- The old carts (and their separate <Name>Cart_Food props) are MOVED, not deleted, to ServerStorage.FoodCartsBackup_20261208.

local ServerStorage = game:GetService("ServerStorage")

local RAW = ServerStorage:FindFirstChild("FoodCartsKit_Raw")
assert(RAW, "insert the FoodCarts asset into ServerStorage as FoodCartsKit_Raw first")
local CARTS = workspace:FindFirstChild("CanalTownAssembly") and workspace.CanalTownAssembly:FindFirstChild("FoodCarts")
assert(CARTS, "Workspace.CanalTownAssembly.FoodCarts not found")

local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local M = Enum.Material
-- group suffix -> { colour, material, transparency? }
local LOOKS: { [string]: { any } } = {
	Steel = { hex("C9CED3"), M.Metal }, Iron = { hex("2E3238"), M.Metal }, Tyre = { hex("23262B"), M.Rubber }, Rubber = { hex("23262B"), M.Rubber },
	Rim = { hex("C9CED3"), M.Metal }, Hub = { hex("C9CED3"), M.Metal }, Paint = { hex("2F7F78"), M.SmoothPlastic },
	Trim = { hex("E3B23C"), M.Metal }, Sign = { hex("F4EBD6"), M.SmoothPlastic }, Tank = { hex("C23B2E"), M.SmoothPlastic },
	Wok = { hex("2E3238"), M.Metal }, Oil = { hex("B5832A"), M.Glass, 0.15 }, Balls = { hex("D9893A"), M.SmoothPlastic },
	Sweet = { hex("5A2E1A"), M.Glass, 0.1 }, Spicy = { hex("B3261E"), M.Glass, 0.1 }, Vinegar = { hex("E8E2C8"), M.Glass, 0.3 },
	Cup = { hex("F6F3EA"), M.SmoothPlastic }, Bamboo = { hex("C8A866"), M.Wood }, BambooDk = { hex("9C7A3E"), M.Wood },
	Pole = { hex("2E3238"), M.Metal }, UmbrellaA = { hex("C8323C"), M.Fabric }, UmbrellaB = { hex("F2C849"), M.Fabric },
	Alum = { hex("D5D8DB"), M.Metal }, Wood = { hex("8A5A36"), M.Wood }, Rope = { hex("B79B6B"), M.Fabric },
	Arnibal = { hex("7A4320"), M.Glass, 0.1 }, Sago = { hex("E9E3D3"), M.Glass, 0.2 },
	Pastel = { hex("9ED9C3"), M.SmoothPlastic }, Pink = { hex("F2A7B8"), M.SmoothPlastic }, Frame = { hex("FBF7EC"), M.SmoothPlastic },
	Glass = { hex("CFE8F0"), M.Glass, 0.6 }, Lid = { hex("E3B23C"), M.Metal }, Ice = { hex("D8F0FA"), M.Ice, 0.15 },
	FillUbe = { hex("7A4BA8"), M.SmoothPlastic }, FillYellow = { hex("F0C44C"), M.SmoothPlastic }, FillRed = { hex("8E2A2A"), M.SmoothPlastic },
	FillGreen = { hex("7CC26B"), M.SmoothPlastic }, FillPink = { hex("F2A7B8"), M.SmoothPlastic },
	WoodDk = { hex("5E3A22"), M.Wood }, WoodLt = { hex("C99A62"), M.Wood }, WheelWood = { hex("5E3A22"), M.Wood },
	Clay = { hex("A85A3A"), M.Slate }, Glow = { hex("FF7A2A"), M.Neon }, Caramel = { hex("8A4A16"), M.Glass, 0.05 },
	Banana = { hex("C98A2E"), M.SmoothPlastic }, Thatch = { hex("B8945A"), M.Grass },
	Coal = { hex("1E1E1E"), M.Slate }, Meat = { hex("8E3A22"), M.SmoothPlastic }, Isaw = { hex("6B3A26"), M.SmoothPlastic },
	Basin = { hex("BFC5CA"), M.Metal }, Woven = { hex("C9A46A"), M.Fabric }, Tin = { hex("9AA3A8"), M.CorrodedMetal },
	Bread = { hex("C9893F"), M.SmoothPlastic }, Kraft = { hex("B98A58"), M.Cardboard }, Turon = { hex("D8A040"), M.SmoothPlastic },
	Brass = { hex("C89A3C"), M.Metal },
}
-- the sign text and paint per cart (board sizes match food_carts.py sign_board calls)
local SIGNS: { [string]: { text: string, w: number, h: number, ink: Color3, sub: string? } } = {
	Fishball = { text = "FISHBALL", sub = "kikiam · kwek-kwek", w = 3.8, h = 0.9, ink = hex("1F6B63") },
	Taho = { text = "TAHO", sub = "mainit pa!", w = 3.2, h = 0.75, ink = hex("6B3A1E") },
	HaloHalo = { text = "HALO-HALO", sub = "extra ube", w = 3.6, h = 0.85, ink = hex("B0476A") },
	BananaCue = { text = "BANANA CUE", sub = "camote cue din", w = 3.4, h = 0.8, ink = hex("6B3A1E") },
	Barbecue = { text = "IHAW-IHAW", sub = "bbq · isaw · betamax", w = 3.4, h = 0.8, ink = hex("F4EBD6") },
	Pandesal = { text = "MALUNGGAY PANDESAL", sub = "turon · 3 for ₱10", w = 3.0, h = 0.85, ink = hex("6B3A1E") },
}

-- 1. straighten the raw kit: the importer mirrors Blender X, so build a right-handed frame from the Fishball sign (front = -Z)
local work = RAW:Clone()
for _, pkg in work:GetDescendants() do
	if pkg:IsA("PackageLink") then
		pkg:Destroy()
	end
end
local parts: { MeshPart } = {}
local byName: { [string]: MeshPart } = {}
for _, d in work:GetDescendants() do
	if d:IsA("MeshPart") then
		d.Name = (d.Name:gsub("_mesh$", ""))
		table.insert(parts, d)
		byName[d.Name] = d
	end
end
local sign, body = byName.Fishball_Sign, byName.Fishball_Steel
assert(sign and body, "kit is missing Fishball_Sign / Fishball_Steel")
local front = Vector3.new(sign.Position.X - body.Position.X, 0, sign.Position.Z - body.Position.Z).Unit
local zAxis = -front
local kitFrame = CFrame.fromMatrix(body.Position, Vector3.yAxis:Cross(zAxis), Vector3.yAxis, zAxis)
for _, p in parts do
	p.CFrame = kitFrame:ToObjectSpace(p.CFrame)
end

-- 2. one Model per cart, coloured, no collision on the meshes (an invisible hitbox does that)
local models: { [string]: Model } = {}
for _, p in parts do
	local prefix, suffix = p.Name:match("^([^_]+)_(.+)$")
	assert(prefix and suffix, "bad part name " .. p.Name)
	local m = models[prefix]
	if not m then
		m = Instance.new("Model")
		m.Name = prefix .. "Cart"
		models[prefix] = m
	end
	p.Name = suffix
	local look = LOOKS[suffix]
	if look then
		p.Color = look[1]
		p.Material = look[2]
		p.Transparency = look[3] or 0
	else
		warn("[BuildFoodCarts] no look for", prefix, suffix)
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = suffix ~= "Glow" and suffix ~= "Glass"
	p.CollisionFidelity = Enum.CollisionFidelity.Box
	p.RenderFidelity = Enum.RenderFidelity.Automatic
	p.Parent = m
end

local function bounds(m: Model): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, s in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(-1, -1, 1),
				Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) } do
				local w = p.CFrame:PointToWorldSpace(h * s)
				lo = lo:Min(w)
				hi = hi:Max(w)
			end
		end
	end
	return lo, hi
end

local function plain(name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function paintSign(m: Model, info: { text: string, w: number, h: number, ink: Color3, sub: string? })
	local board = m:FindFirstChild("Sign") :: BasePart?
	assert(board, m.Name .. " has no Sign board")
	-- the kit is straight here: the customer side is -Z, so the sign plate looks along -Z
	local at = Vector3.new(board.Position.X, board.Position.Y, board.Position.Z) + Vector3.new(0, 0, -0.07)
	local plate = plain("FoodSign", Vector3.new(info.w - 0.1, info.h - 0.08, 0.02), CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FoodLabel"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 80
	gui.LightInfluence = 0.6
	gui.MaxDistance = 90
	gui.Parent = plate
	local title = Instance.new("TextLabel")
	title.Name = "Text"
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, if info.sub then 0.68 else 1)
	title.Font = Enum.Font.FredokaOne
	title.Text = info.text
	title.TextScaled = true
	title.TextColor3 = info.ink
	title.Parent = gui
	if info.sub then
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromScale(0, 0.64)
		sub.Size = UDim2.fromScale(1, 0.32)
		sub.Font = Enum.Font.GothamBold
		sub.Text = info.sub
		sub.TextScaled = true
		sub.TextColor3 = info.ink
		sub.TextTransparency = 0.15
		sub.Parent = gui
	end
	plate.Parent = m
end

-- a little life: smoke off the grill, steam off the wok and taho, a warm glow at the grill and the banana cue stove
local function effects(prefix: string, m: Model)
	local function emitter(partName: string, colour: Color3, rate: number, size: number, speed: number, life: number, transp: number)
		local part = m:FindFirstChild(partName)
		if not part then
			return
		end
		local att = Instance.new("Attachment")
		att.Name = "FxAttachment"
		att.Parent = part
		local e = Instance.new("ParticleEmitter")
		e.Name = "Steam"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(colour)
		e.Rate = rate
		e.Lifetime = NumberRange.new(life * 0.7, life)
		e.Speed = NumberRange.new(speed * 0.6, speed)
		e.SpreadAngle = Vector2.new(12, 12)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, transp), NumberSequenceKeypoint.new(1, 1) })
		e.RotSpeed = NumberRange.new(-20, 20)
		e.Rotation = NumberRange.new(0, 360)
		e.LightEmission = 0.1
		e.Acceleration = Vector3.new(0.4, 0.3, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = att
	end
	local function glow(partName: string, range: number, brightness: number)
		local part = m:FindFirstChild(partName)
		if not part then
			return
		end
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 70)
		light.Range = range
		light.Brightness = brightness
		light.Shadows = false
		light.Parent = part
	end
	if prefix == "Barbecue" then
		emitter("Coal", Color3.fromRGB(200, 200, 200), 4, 2.2, 2.2, 3.2, 0.55)
		glow("Glow", 9, 1.4)
	elseif prefix == "Fishball" then
		emitter("Oil", Color3.fromRGB(255, 255, 255), 2, 1.3, 1.4, 2.2, 0.75)
	elseif prefix == "Taho" then
		emitter("Alum", Color3.fromRGB(255, 255, 255), 1.2, 1.1, 1.0, 2.0, 0.8)
	elseif prefix == "BananaCue" then
		glow("Glow", 7, 1)
	end
end

-- 3. Root at the bottom centre (front = -Z), hitbox, sign, effects
for prefix, m in models do
	local info = SIGNS[prefix]
	assert(info, "no sign info for " .. prefix)
	paintSign(m, info)
	effects(prefix, m)
	local lo, hi = bounds(m)
	local root = plain("Root", Vector3.new(0.2, 0.2, 0.2), CFrame.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2))
	root.Parent = m
	m.PrimaryPart = root
	-- players bump into the cart body, not the umbrella or roof (CanQuery off so vendor / camera rays pass)
	local hit = plain("Hitbox", Vector3.new(math.min(hi.X - lo.X, 5.6), 3.4, math.min(hi.Z - lo.Z, 3.0)), CFrame.new((lo.X + hi.X) / 2, lo.Y + 1.7, (lo.Z + hi.Z) / 2))
	hit.CanCollide = true
	hit.Parent = m
	m:SetAttribute("BuiltBy", "BuildFoodCarts 2026-12-08")
end

-- 4a. the new plaza layout (2026-12-08, not a mirrored ring any more): a hawker nook of three carts facing one shared spot in the
-- south-east, the pandesal bike parked along the museum path, halo-halo on the shady west side, taho by the north entrance.
-- Angles are degrees round the plaza centre from +X toward +Z; face = the point the customer side looks at (or a yaw off "inward").
local PLAZA = Vector3.new(-80, 0, 0)
local function ring(deg: number, r: number): Vector3
	return PLAZA + Vector3.new(math.cos(math.rad(deg)) * r, 0, math.sin(math.rad(deg)) * r)
end
local LAYOUT: { [string]: { at: Vector3, face: Vector3?, yaw: number? } } = {
	Barbecue = { at = ring(29, 64), face = ring(46, 53) },
	BananaCue = { at = ring(45, 62), face = ring(46, 53) }, -- r 67.5 put the vendor in a bench
	Fishball = { at = ring(61, 63), face = ring(46, 53) },
	Pandesal = { at = ring(79, 61), yaw = 75 },
	HaloHalo = { at = ring(166, 64), yaw = -18 },
	Taho = { at = ring(-77, 61), yaw = 28 },
}
local function layoutFor(prefix: string): (Vector3?, Vector3?)
	local l = LAYOUT[prefix]
	if not l then
		return nil, nil
	end
	local hit = workspace:Raycast(l.at + Vector3.new(0, 60, 0), Vector3.new(0, -80, 0))
	local ground = if hit then hit.Position.Y else 18.15
	local at = Vector3.new(l.at.X, ground, l.at.Z)
	local dir: Vector3
	if l.face then
		dir = Vector3.new(l.face.X - at.X, 0, l.face.Z - at.Z).Unit
	else
		local inward = Vector3.new(PLAZA.X - at.X, 0, PLAZA.Z - at.Z).Unit
		dir = CFrame.Angles(0, math.rad(l.yaw or 0), 0):VectorToWorldSpace(inward)
	end
	return at, dir
end

-- 4. swap them in: same spot (old bounding box bottom centre), same facing (old FoodSign front = the customer side)
local backup = ServerStorage:FindFirstChild("FoodCartsBackup_20261208")
if not backup then
	backup = Instance.new("Folder")
	backup.Name = "FoodCartsBackup_20261208"
	backup.Parent = ServerStorage
end
local placed = {}
for prefix, m in models do
	local name = prefix .. "Cart"
	local old = CARTS:FindFirstChild(name)
	local oldSaved = (backup :: Folder):FindFirstChild(name)
	local ref = old or oldSaved
	assert(ref and ref:IsA("Model"), "no old cart to place " .. name)
	local refSign = ref:FindFirstChild("FoodSign") :: BasePart?
	local refGui = refSign and refSign:FindFirstChildWhichIsA("SurfaceGui")
	if old and old:GetAttribute("BuiltBy") then
		-- a re-run: place on the previous new cart, whose sign already faces the customers
		refSign = old:FindFirstChild("FoodSign") :: BasePart?
		refGui = refSign and refSign:FindFirstChildWhichIsA("SurfaceGui")
	end
	assert(refSign and refGui, name .. " has no FoodSign")
	local n = refSign.CFrame:VectorToWorldSpace(Vector3.FromNormalId(refGui.Face))
	local face = Vector3.new(n.X, 0, n.Z).Unit
	local cf, size = (ref :: Model):GetBoundingBox()
	local bottom = Vector3.new(cf.X, cf.Y - size.Y / 2, cf.Z)
	if old and old:GetAttribute("BuiltBy") then
		bottom = (old :: Model):GetPivot().Position
		old:Destroy() -- only our own previous build is removed
	elseif old then
		old.Parent = backup
	end
	local food = CARTS:FindFirstChild(name .. "_Food")
	if food then
		food.Parent = backup
	end
	local newAt, newFace = layoutFor(prefix)
	if newAt and newFace then
		bottom, face = newAt, newFace
	end
	-- the Root's -Z (kit front) must point to `face`: lookAt points -Z at the target
	m:PivotTo(CFrame.lookAt(bottom, bottom + face))
	m.Parent = CARTS
	table.insert(placed, string.format("%s (%.1f, %.1f, %.1f)", name, bottom.X, bottom.Y, bottom.Z))
end
work:Destroy()
game:GetService("ChangeHistoryService"):SetWaypoint("Build plaza food carts")
table.sort(placed)
return "placed " .. #placed .. ": " .. table.concat(placed, ", ")
