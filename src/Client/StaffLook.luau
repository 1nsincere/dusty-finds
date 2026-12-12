-- StaffLook.luau (StarterPlayerScripts.Client.StaffLook)
-- Purpose: what hired staff look like (docs/17): a Townsfolk body in a uniform made here from plain parts, one per rarity:
-- Common = canvas work clothes and a flat cap, Rare = blue shop uniform, Epic = purple and silver, Legendary = black and gold
-- with a top hat and a soft glow. Restorers wear an apron with a brush, Merchandisers a vest with a price tag. The pins on the chest
-- count the rarity (1-4). The same role + rarity is always the same person, on the bench (StaffStop) and in the shop (StaffNpcs).
-- Also the pieces both staff screens share (hire card and Staff window): Portrait, Chips, ShiftDots.
-- Owner: Dev 3 (Sean). Depends on: NpcKit, HudKit (Reduced = no sparkles), UiSkin, Config.Staff, StaffRules. Client only, visual only.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local Staff = require(Shared.Config:WaitForChild("Staff"))
local StaffRules = require(Shared:WaitForChild("StaffRules"))
local HudKit = require(script.Parent:WaitForChild("HudKit"))
local NpcKit = require(script.Parent:WaitForChild("NpcKit"))

local StaffLook = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

StaffLook.COLOR = { -- name tags and cards
	Common = rgb(214, 190, 160), Rare = rgb(63, 167, 255), Epic = rgb(145, 104, 255), Legendary = rgb(255, 200, 58),
}
StaffLook.ICON = { Restorer = "🧽", Merchandiser = "🏷️" }

-- which Townsfolk body (face, hair) wears the uniform
local BASE = {
	Restorer = { Common = "Student", Rare = "Jogger", Epic = "Vendor", Legendary = "Grandpa" },
	Merchandiser = { Common = "Teen", Rare = "Shopper", Epic = "Collector", Legendary = "Vendor" },
}
-- main = apron / vest, trim = edges and straps, metal = pins and buckles
local OUTFIT = {
	Common = {
		shirt = rgb(206, 190, 160), pants = rgb(92, 84, 74), shoes = rgb(70, 50, 36), main = rgb(139, 98, 62), trim = rgb(104, 70, 42),
		hat = rgb(150, 122, 88), metal = rgb(190, 160, 110), pins = 1,
	},
	Rare = {
		shirt = rgb(232, 240, 250), pants = rgb(38, 56, 92), shoes = rgb(30, 34, 46), main = rgb(45, 112, 196), trim = rgb(240, 246, 255),
		hat = rgb(45, 112, 196), metal = rgb(220, 228, 238), pins = 2,
	},
	Epic = {
		shirt = rgb(60, 48, 84), pants = rgb(40, 34, 56), shoes = rgb(26, 22, 34), main = rgb(126, 78, 214), trim = rgb(206, 208, 224),
		hat = rgb(94, 56, 168), metal = rgb(214, 218, 232), pins = 3,
	},
	Legendary = {
		shirt = rgb(250, 244, 230), pants = rgb(28, 24, 28), shoes = rgb(20, 18, 20), main = rgb(34, 28, 34), trim = rgb(236, 186, 70),
		hat = rgb(28, 24, 28), metal = rgb(255, 206, 92), pins = 4,
	},
}

-- One small part fixed to a body part. kind: nil = box, "ball" = ellipsoid, "tube" = cylinder standing up.
local function add(model: Model, to: BasePart, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, kind: string?): Part
	local part = Instance.new("Part")
	part.Name = "Uniform"
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	part.CastShadow = false
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	if kind == "tube" then
		part.Shape = Enum.PartType.Cylinder -- lies along X: turned upright here
		part.Size = Vector3.new(size.Y, size.X, size.Z)
		offset *= CFrame.Angles(0, 0, math.rad(90))
	else
		part.Size = size
		if kind == "ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
	end
	part.CFrame = to.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = to, part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = model
	return part
end

local function recolor(model: Model, names: { string }, color: Color3)
	for _, name in names do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = color
			part.Material = Enum.Material.SmoothPlastic
		end
	end
end

local function dress(model: Model, role: string, rarity: string, skin: Color3)
	local head, chest, hips = model:FindFirstChild("Head"), model:FindFirstChild("UpperTorso"), model:FindFirstChild("LowerTorso")
	if not (head and chest and hips and head:IsA("BasePart") and chest:IsA("BasePart") and hips:IsA("BasePart")) then
		return
	end
	local o = OUTFIT[rarity] or OUTFIT.Common
	for _, d in model:GetChildren() do
		local keep = d:IsA("Accessory") and (d.AccessoryType == Enum.AccessoryType.Hair or d.AccessoryType == Enum.AccessoryType.Face)
		if d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") or (d:IsA("Accessory") and not keep) then
			d:Destroy() -- BodyColors too: it would paint the skin colour over the uniform
		end
	end
	recolor(model, { "Head", "LeftHand", "RightHand" }, skin)
	recolor(model, { "UpperTorso", "LeftUpperArm", "RightUpperArm" }, o.shirt)
	recolor(model, { "LeftLowerArm", "RightLowerArm" }, if rarity == "Common" then skin else o.shirt) -- Common rolls the sleeves up
	recolor(model, { "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }, o.pants)
	recolor(model, { "LeftFoot", "RightFoot" }, o.shoes)

	local w, h, d = chest.Size.X, chest.Size.Y, chest.Size.Z
	local front = -(d / 2 + 0.05)
	local fabric = if rarity == "Common" then Enum.Material.Fabric else Enum.Material.SmoothPlastic

	-- belt with a buckle
	add(model, hips, Vector3.new(hips.Size.X + 0.06, 0.2, hips.Size.Z + 0.08), CFrame.new(0, hips.Size.Y / 2 - 0.05, 0), o.trim)
	add(model, hips, Vector3.new(0.34, 0.26, 0.08), CFrame.new(0, hips.Size.Y / 2 - 0.05, -(hips.Size.Z / 2 + 0.06)), o.metal, Enum.Material.Metal)

	if role == "Restorer" then
		-- apron: bib, straps, hem, pocket with a brush
		add(model, chest, Vector3.new(w * 0.62, h * 0.72, 0.1), CFrame.new(0, -h * 0.12, front), o.main, fabric)
		add(model, chest, Vector3.new(w * 0.66, 0.1, 0.13), CFrame.new(0, h * 0.24, front), o.trim, fabric)
		for _, side in { -1, 1 } do
			add(model, chest, Vector3.new(0.16, h * 0.3, 0.1), CFrame.new(side * w * 0.25, h * 0.38, front), o.trim, fabric)
			add(model, chest, Vector3.new(0.16, 0.08, d + 0.16), CFrame.new(side * w * 0.25, h / 2 + 0.02, 0), o.trim, fabric)
		end
		add(model, hips, Vector3.new(hips.Size.X * 0.7, 0.5, 0.1), CFrame.new(0, -0.18, -(hips.Size.Z / 2 + 0.1)), o.main, fabric)
		add(model, chest, Vector3.new(0.62, 0.42, 0.1), CFrame.new(-w * 0.1, -h * 0.28, front - 0.07), o.trim, fabric)
		add(model, chest, Vector3.new(0.1, 0.5, 0.08), CFrame.new(-w * 0.16, -h * 0.02, front - 0.09), rgb(176, 120, 70), Enum.Material.Wood)
		add(model, chest, Vector3.new(0.2, 0.2, 0.1), CFrame.new(-w * 0.16, h * 0.17, front - 0.09), rgb(240, 226, 196), Enum.Material.Fabric)
	else
		-- vest: two front panels, the back, and a price tag on the belt
		for _, side in { -1, 1 } do
			add(model, chest, Vector3.new(w * 0.36, h * 0.94, 0.1), CFrame.new(side * w * 0.3, 0, front), o.main, fabric)
			add(model, chest, Vector3.new(0.08, h * 0.94, 0.13), CFrame.new(side * w * 0.13, 0, front), o.trim, fabric)
		end
		add(model, chest, Vector3.new(w * 0.92, h * 0.94, 0.1), CFrame.new(0, 0, -front), o.main, fabric)
		add(model, hips, Vector3.new(0.4, 0.46, 0.08), CFrame.new(w * 0.34, -0.2, -(hips.Size.Z / 2 + 0.1)), rgb(255, 244, 214))
		add(model, hips, Vector3.new(0.24, 0.07, 0.1), CFrame.new(w * 0.34, -0.2, -(hips.Size.Z / 2 + 0.11)), rgb(204, 70, 60))
		if rarity == "Rare" then -- a tie
			add(model, chest, Vector3.new(0.2, h * 0.5, 0.08), CFrame.new(0, h * 0.2, front), rgb(204, 70, 60))
		end
	end
	if rarity == "Epic" or rarity == "Legendary" then
		for _, side in { -1, 1 } do -- bow tie and shoulder boards
			add(model, chest, Vector3.new(0.3, 0.24, 0.12), CFrame.new(side * 0.2, h * 0.42, front - 0.04) * CFrame.Angles(0, 0, math.rad(side * 14)), o.trim)
			add(model, chest, Vector3.new(0.5, 0.12, d * 0.8), CFrame.new(side * (w / 2 - 0.12), h / 2 + 0.05, 0), o.trim, Enum.Material.Metal)
		end
		add(model, chest, Vector3.new(0.14, 0.18, 0.14), CFrame.new(0, h * 0.42, front - 0.05), o.metal, Enum.Material.Metal)
	end
	-- rarity pins
	for i = 1, o.pins do
		add(model, chest, Vector3.new(0.15, 0.15, 0.08), CFrame.new(w * 0.2 + ((i - 1) % 2) * 0.2, h * 0.14 - math.floor((i - 1) / 2) * 0.2, front - 0.07)
			* CFrame.Angles(0, 0, math.rad(45)), o.metal, Enum.Material.Metal)
	end

	-- hats (fixed to the head, wide enough to sit over the hair)
	local top = head.Size.Y / 2
	local hw = head.Size.X
	if rarity == "Legendary" then
		add(model, head, Vector3.new(hw * 1.75, 0.1, hw * 1.75), CFrame.new(0, top + 0.1, 0), o.hat, nil, "tube")
		add(model, head, Vector3.new(hw * 1.14, 0.95, hw * 1.14), CFrame.new(0, top + 0.58, 0), o.hat, nil, "tube")
		add(model, head, Vector3.new(hw * 1.17, 0.2, hw * 1.17), CFrame.new(0, top + 0.25, 0), o.trim, Enum.Material.Metal, "tube")
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range = rgb(255, 214, 130), 0.6, 7
		light.Parent = chest
		if not HudKit.Reduced() then
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparkle.Color = ColorSequence.new(rgb(255, 220, 130))
			sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.22), NumberSequenceKeypoint.new(1, 0) })
			sparkle.Rate, sparkle.Lifetime, sparkle.Speed = 5, NumberRange.new(1, 1.8), NumberRange.new(0.3, 0.8)
			sparkle.SpreadAngle = Vector2.new(180, 180)
			sparkle.LightEmission = 0.6
			sparkle.Parent = chest
		end
	else
		add(model, head, Vector3.new(hw * 1.36, 0.85, hw * 1.4), CFrame.new(0, top + 0.02, 0.04), o.hat, fabric, "ball")
		add(model, head, Vector3.new(hw * 1.02, 0.1, 0.62), CFrame.new(0, top - 0.02, -hw * 0.82) * CFrame.Angles(math.rad(-6), 0, 0),
			if rarity == "Common" then o.trim else o.main, fabric)
		if rarity ~= "Common" then
			add(model, head, Vector3.new(0.3, 0.3, 0.08), CFrame.new(0, top + 0.16, -hw * 0.69) * CFrame.Angles(math.rad(-18), 0, math.rad(45)), o.metal, Enum.Material.Metal)
		end
	end
end

-- A new staff body in uniform (not parented), or nil while the Townsfolk looks are missing. `name` = the tag over the head.
function StaffLook.Make(role: string, rarity: string, name: string?): any
	local base = (BASE[role] or BASE.Restorer)[rarity] or "Teen"
	local seed = 11
	for i = 1, #(role .. rarity) do
		seed = (seed * 31 + string.byte(role .. rarity, i)) % 2147483647
	end
	local person = NpcKit.ExtraPerson(Random.new(seed), { base }, name)
	local body = NpcKit.MakeBody(person)
	if body then
		dress(body.model, role, rarity, person.skin)
	end
	return body
end

-- ===== shared UI pieces =====

local make = HudKit.make
local C = Skin.COLORS

-- Head and shoulders of this staff member in a rounded frame with their rarity colour. dim = not working / empty look.
function StaffLook.Portrait(parent: Instance, role: string, rarity: string, size: number, position: UDim2): Frame
	local color = StaffLook.COLOR[rarity] or StaffLook.COLOR.Common
	local frame = make("Frame", { Name = "Portrait", BackgroundColor3 = color, BorderSizePixel = 0, Position = position, Size = UDim2.fromOffset(size, size) }, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, frame)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(235, 235, 235), Color3.fromRGB(95, 95, 95)) }, frame)
	make("UIStroke", { Color = color, Thickness = 2.5 }, frame)
	local view = make("ViewportFrame", {
		Name = "View", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(170, 165, 160),
		LightColor = Color3.fromRGB(255, 244, 225), LightDirection = Vector3.new(-0.5, -1, 0.8),
	}, frame)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, view)
	local body = if NpcKit.LoadLooks() then StaffLook.Make(role, rarity) else nil
	local head = body and body.model:FindFirstChild("Head")
	if body and head then
		body.model:PivotTo(CFrame.new())
		body.model.Parent = view
		local tall = if rarity == "Legendary" then 0.45 else 0.1 -- room for the top hat
		local at = head.Position + Vector3.new(0, tall - 0.35, 0)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.CFrame = CFrame.lookAt(at + Vector3.new(-1.6, 0.5, -(6.4 + tall * 2.5)), at) -- the body looks along -Z
		camera.Parent = view
		view.CurrentCamera = camera
	end
	return frame
end

-- What they do, in a few words each, built from Config.Staff so it can never disagree with the server.
function StaffLook.Facts(role: string, rarity: string): { string }
	if role == "Restorer" then
		local range = StaffRules.accuracyRange(rarity, "Common")
		local best = "Common"
		for _, name in { "Uncommon", "Rare", "Epic", "Legendary" } do
			if StaffRules.canRestore(rarity, name) then
				best = name
			end
		end
		return { `✨ {range[1]}-{range[2]}% clean`, `📦 Up to {best}`, `⭐ {math.floor(Staff.Restorer.XpShare * 100 + 0.5)}% XP` }
	end
	local def = Staff.Merchandiser[rarity]
	return { `⏱️ Refills in {def.delay}s`, `📦 Up to {def.maxRarity}`, `💰 +{math.floor(def.saleBonus * 100 + 0.5)}% sales` }
end

-- The facts as a row of small pills (wraps to a second line when there is no room).
function StaffLook.Chips(parent: Instance, role: string, rarity: string, position: UDim2, size: UDim2): Frame
	local row = make("Frame", { Name = "Chips", BackgroundTransparency = 1, Position = position, Size = size }, parent)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder }, row)
	for i, text in StaffLook.Facts(role, rarity) do
		local chip = make("TextLabel", {
			Name = "Chip" .. i, LayoutOrder = i, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 23), BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.25, FontFace = Skin.FONT_TEXT, Text = text, TextColor3 = C.cream, TextSize = 14,
		}, row)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, chip)
		make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, chip)
	end
	return row
end

-- One dot per shift of a hire: gold = still to work, dark = done.
function StaffLook.ShiftDots(parent: Instance, left: number, position: UDim2)
	local row = make("Frame", { Name = "Shifts", BackgroundTransparency = 1, Position = position, Size = UDim2.fromOffset(150, 16) }, parent)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	for i = 1, Staff.ShiftsPerHire do
		local dot = make("Frame", { Name = "Dot" .. i, LayoutOrder = i, BackgroundColor3 = if i <= left then C.gold else C.ink, BorderSizePixel = 0, Size = UDim2.fromOffset(12, 12) }, row)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	end
	make("TextLabel", {
		Name = "Text", LayoutOrder = 10, AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 16), FontFace = Skin.FONT_TEXT,
		Text = ` {left} shift{if left == 1 then "" else "s"} left`, TextColor3 = C.textDim, TextSize = 15,
	}, row)
end

return StaffLook
