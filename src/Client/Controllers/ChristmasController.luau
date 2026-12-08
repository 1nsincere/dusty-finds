-- ChristmasController.luau (StarterPlayerScripts.Client.Controllers.ChristmasController)
-- Purpose: the Pasko (Filipino Christmas) feel in the WORLD, Dec 1 - Jan 6 (Config.Seasons, Studio override Workspace.SeasonOverride):
--   * a light snowfall around you (off under a roof, fewer flakes on phones / Reduce effects),
--   * the town-square tree twinkles in waves of warm colours and gets a golden topper,
--   * a ring of parol lamp-poles around the tree that sway and glow,
--   * string lights over every shop door.
-- With the Bayan Life park (docs/21; Workspace.CanalTownWow.BayanPark) the real parols, gift pile and lamps are in the map, so the
-- client poles and fake gifts are skipped (10 fewer lights). Tree bulbs are picked up as they stream in.
-- Everything is built on THIS client only (nothing is saved or sent); Reduce effects trims it. Free for everyone and kept subtle.
-- Owner: Dev 1 (Ace) with Claude. Depends on: Shared.ChristmasUi (the season rule + colours), ClientState (settings.reduceEffects).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChristmasUi = require(Shared:WaitForChild("ChristmasUi"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local ChristmasController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local player = Players.LocalPlayer
local PUFF = "rbxassetid://99671732803183" -- the soft puff sprite RestorationFx uses
local STAR = "rbxassetid://70480965980346"

local WARM = {
	Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 244, 214), Color3.fromRGB(120, 210, 140),
}

local folder: Folder? = nil
local snowPart: Part? = nil
local snow: ParticleEmitter? = nil
local treeBulbs: { { part: BasePart, base: Color3, i: number } } = {}
local treeCenter: Vector3? = nil
local parolPoles: { { model: Model, home: CFrame, phase: number } } = {}
local stringBeads: { { part: BasePart, i: number } } = {}
local built = false

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function lowPower(): boolean
	return reduceEffects() or UserInputService.TouchEnabled
end

local function part(parent: Instance, name: string, size: Vector3, color: Color3, cf: CFrame, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- ===== Snow =====
local function buildSnow()
	local p = part(folder :: Folder, "SnowEmitter", Vector3.new(90, 1, 90), Color3.new(1, 1, 1), CFrame.new(), false)
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = PUFF
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.35) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.25), NumberSequenceKeypoint.new(0.85, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(8, 11)
	e.Speed = NumberRange.new(3, 5)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(18, 18)
	e.Acceleration = Vector3.new(1.2, 0, 0.6) -- a gentle drift
	e.Rate = 0
	e.LightInfluence = 0.15
	e.LightEmission = 0.35
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Parent = p
	snowPart, snow = p, e
end

local function roofed(origin: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, folder }
	return workspace:Raycast(origin, Vector3.new(0, 90, 0), params) ~= nil
end

local function bayanPark(): boolean
	local town = workspace:FindFirstChild("CanalTownWow")
	return town ~= nil and town:FindFirstChild("BayanPark") ~= nil
end

-- ===== The tree =====
local function buildTree()
	local town = workspace:FindFirstChild("CanalTownWow")
	local tree = town and town:FindFirstChild("ChristmasTree")
	if not (tree and tree:IsA("Model")) then
		return
	end
	local cf, size = tree:GetBoundingBox()
	treeCenter = cf.Position
	if tree:GetAttribute("Season") ~= nil then
		-- the Bayan park tree: its pivot is the bottom centre and its height is known even before every part has streamed in
		local pivot = tree:GetPivot().Position
		size = Vector3.new(size.X, 31 * tree:GetScale(), size.Z)
		cf = CFrame.new(pivot + Vector3.new(0, size.Y / 2, 0))
		treeCenter = cf.Position
	end
	local n = 0
	local function addBulb(d: Instance)
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			n += 1
			table.insert(treeBulbs, { part = d, base = d.Color, i = n })
		end
	end
	for _, d in tree:GetDescendants() do
		addBulb(d)
	end
	tree.DescendantAdded:Connect(addBulb) -- streaming: bulbs arrive when the player comes near
	-- a golden topper: soft glow + slow star glints at the tip
	local top = cf.Position + Vector3.new(0, size.Y / 2 - 1, 0)
	local topper = part(folder :: Folder, "TreeTopper", Vector3.new(1, 1, 1), Color3.new(1, 1, 1), CFrame.new(top), false)
	topper.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 214, 140)
	light.Range = 26
	light.Brightness = 1.2
	light.Parent = topper
	local glints = Instance.new("ParticleEmitter")
	glints.Texture = STAR
	glints.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170))
	glints.LightEmission = 1
	glints.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 1.6), NumberSequenceKeypoint.new(1, 0) })
	glints.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	glints.Lifetime = NumberRange.new(1.2, 2)
	glints.Speed = NumberRange.new(1, 3)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.Rate = if lowPower() then 3 else 8
	glints.RotSpeed = NumberRange.new(-60, 60)
	glints.Parent = topper
end

-- ===== Parol lamp-poles around the tree =====
local function buildParol(parent: Instance, color: Color3, color2: Color3, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "Parol"
	local origin = CFrame.new()
	local s = 3.2 * scale
	local a = part(m, "StarA", Vector3.new(s, s, 0.5 * scale), color, origin, true)
	local b = part(m, "StarB", Vector3.new(s, s, 0.5 * scale), color2, origin * CFrame.Angles(0, 0, math.rad(45)), true)
	part(m, "Core", Vector3.new(s * 0.5, s * 0.5, 0.9 * scale), Color3.fromRGB(255, 248, 225), origin, true)
	for i, len in { 2.2, 3.4, 2.2 } do
		part(m, "Tail" .. i, Vector3.new(0.18 * scale, len * scale, 0.18 * scale), if i == 2 then color2 else color,
			origin * CFrame.new((i - 2) * 0.7 * scale, -s * 0.5 - len * scale * 0.5, 0), true)
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 16
	light.Brightness = 0.9
	light.Parent = a
	m.PrimaryPart = a
	m.Parent = parent
	return m
end

local function groundY(x: number, z: number, from: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, player.Character }
	local hit = workspace:Raycast(Vector3.new(x, from + 30, z), Vector3.new(0, -90, 0), params)
	return if hit then hit.Position.Y else from
end

local function buildPoles()
	if treeCenter == nil or bayanPark() then
		return
	end
	local count = if lowPower() then 6 else 10
	local radius = 34
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + 0.3
		local x, z = treeCenter.X + math.cos(ang) * radius, treeCenter.Z + math.sin(ang) * radius
		local y = groundY(x, z, treeCenter.Y - 22)
		local pole = part(folder :: Folder, "Pole", Vector3.new(0.5, 14, 0.5), Color3.fromRGB(70, 48, 34), CFrame.new(x, y + 7, z), false)
		pole.Material = Enum.Material.Wood
		local arm = part(folder :: Folder, "Arm", Vector3.new(0.35, 0.35, 3), Color3.fromRGB(70, 48, 34), CFrame.new(x, y + 13.6, z) * CFrame.Angles(0, -ang, 0) * CFrame.new(0, 0, -1.4), false)
		arm.Material = Enum.Material.Wood
		local colors = ({ { WARM[2], WARM[1] }, { WARM[1], WARM[2] }, { WARM[3], WARM[2] }, { WARM[4], WARM[2] } })[(i - 1) % 4 + 1]
		local model = buildParol(folder :: Folder, colors[1], colors[2], 1.1)
		local home = CFrame.new(x, y + 12.2, z) * CFrame.Angles(0, -ang + math.pi / 2, 0) * CFrame.new(0, 0, -2.8)
		model:PivotTo(home)
		table.insert(parolPoles, { model = model, home = home, phase = i * 1.3 })
	end
end

-- ===== String lights over every shop door =====
local function buildStrings()
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		local path = plot:FindFirstChild("CustomerPath")
		local door = path and path:FindFirstChild("Door")
		local approach = path and path:FindFirstChild("Approach")
		if door and approach and door:IsA("BasePart") and approach:IsA("BasePart") then
			local out = Vector3.new(approach.Position.X - door.Position.X, 0, approach.Position.Z - door.Position.Z)
			if out.Magnitude > 0.1 then
				out = out.Unit
				local side = Vector3.new(-out.Z, 0, out.X)
				-- hung from the bottom of the shop sign's frame, on a visible wire, so nothing floats in the doorway
				local half, beads, last = 8.6, 15, nil :: Vector3?
				for k = 0, beads do
					local f = k / beads
					local sag = math.sin(f * math.pi) * 0.7
					local pos = door.Position + out * 3.5 + side * (-half + f * half * 2) + Vector3.new(0, 9.95 - sag, 0)
					local b = part(folder :: Folder, "Bead", Vector3.new(0.5, 0.5, 0.5), WARM[k % #WARM + 1], CFrame.new(pos), true)
					b.Shape = Enum.PartType.Ball
					table.insert(stringBeads, { part = b, i = k })
					if last then
						part(folder :: Folder, "Wire", Vector3.new(0.08, 0.08, (pos - last).Magnitude), Color3.fromRGB(40, 34, 28), CFrame.lookAt((pos + last) / 2, pos), false)
					end
					last = pos
				end
			end
		end
	end
end

-- ===== Garlands over the stalls and counters (skin / shelf stalls, Paint Bar, supply counter, decor counters) =====
local STALL_NAMES = { "SkinStall", "ShelfStall", "PaintCounter", "SupplyCounter", "Counter_GalleryStudy", "Counter_CozyLiving", "Counter_KitchenNook" }

local function garland(target: Instance)
	local cf, size
	if target:IsA("Model") then
		cf, size = target:GetBoundingBox()
	elseif target:IsA("BasePart") then
		cf, size = target.CFrame, target.Size
	else
		return
	end
	-- along the longer horizontal side, a little above the top, swagging in swags of five beads
	local alongX = size.X >= size.Z
	local axis = if alongX then cf.RightVector else cf.LookVector
	local length = math.max(size.X, size.Z) + 1
	local top = cf.Position + Vector3.new(0, size.Y / 2 + 1.2, 0)
	local count = math.clamp(math.floor(length / 1.1), 6, 22)
	for k = 0, count do
		local f = k / count
		local swag = math.sin(((k % 5) + 0.5) / 5 * math.pi) * 0.6
		local pos = top + axis * (-length / 2 + f * length) - Vector3.new(0, swag, 0)
		local b = part(folder :: Folder, "StallBead", Vector3.new(0.45, 0.45, 0.45), WARM[k % #WARM + 1], CFrame.new(pos), true)
		b.Shape = Enum.PartType.Ball
		table.insert(stringBeads, { part = b, i = k })
	end
end

local function buildStalls()
	for _, name in STALL_NAMES do
		local target = workspace:FindFirstChild(name, true)
		if target then
			garland(target)
		end
	end
end

-- ===== The in-game HUD: a thin garland along the top edge, hidden while you restore =====
local function buildHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PaskoHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	ChristmasUi.Garland(gui, { zIndex = 2 })
	local function sync()
		gui.Enabled = player:GetAttribute("DF_Restoring") ~= true and not reduceEffects()
		ChristmasUi.SetCalm(reduceEffects()) -- the button lights stay lit but stop twinkling
	end
	-- Christmas lights on the HUD buttons (left column + top right; Sean 2026-12-05, were snow caps); new ones get them as they appear
	task.spawn(function()
		local hud = gui.Parent:WaitForChild("HUD", 20)
		if not hud then
			return
		end
		for _, name in { "LeftButtons", "TopRight" } do
			local holder = hud:WaitForChild(name, 10)
			if holder then
				for _, b in holder:GetChildren() do
					if b:IsA("GuiButton") then
						ChristmasUi.ButtonLights(b)
					end
				end
				holder.ChildAdded:Connect(function(b)
					if b:IsA("GuiButton") then
						task.defer(ChristmasUi.ButtonLights, b)
					end
				end)
			end
		end
	end)
	player:GetAttributeChangedSignal("DF_Restoring"):Connect(sync)
	ClientState.OnChanged("settings", sync) -- Reduce effects switched on / off
	sync()
end

-- ===== Extras: gifts + glow under the tree, wreaths on the shop doors, a warm colour grade =====
local function buildExtras()
	if treeCenter and not bayanPark() then
		local base = Vector3.new(treeCenter.X, groundY(treeCenter.X, treeCenter.Z, treeCenter.Y - 22), treeCenter.Z)
		local boxColors = { Color3.fromRGB(214, 72, 64), Color3.fromRGB(86, 150, 98), Color3.fromRGB(255, 206, 110), Color3.fromRGB(240, 240, 235) }
		local rng = Random.new(7)
		for i = 1, 14 do
			local ang = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(11, 17)
			local s = rng:NextNumber(1.6, 3)
			local pos = base + Vector3.new(math.cos(ang) * r, s / 2, math.sin(ang) * r)
			local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			local c = boxColors[i % #boxColors + 1]
			part(folder :: Folder, "Gift", Vector3.new(s, s, s), c, cf, false)
			local ribbon = boxColors[(i + 1) % #boxColors + 1]
			part(folder :: Folder, "Ribbon", Vector3.new(s * 1.04, s * 1.04, s * 0.2), ribbon, cf, false)
			part(folder :: Folder, "Ribbon", Vector3.new(s * 0.2, s * 1.04, s * 1.04), ribbon, cf, false)
			part(folder :: Folder, "Bow", Vector3.new(s * 0.45, s * 0.3, s * 0.45), ribbon, cf * CFrame.new(0, s * 0.6, 0), false)
		end
		-- a soft warm pool of light at the foot of the tree
		local glow = part(folder :: Folder, "TreeGlow", Vector3.new(1, 1, 1), Color3.new(1, 1, 1), CFrame.new(base + Vector3.new(0, 6, 0)), false)
		glow.Transparency = 1
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 190, 120)
		l.Range = 40
		l.Brightness = 1.4
		l.Parent = glow
	end
	-- a wreath (green ring, red berries, red bow) on every shop door
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		local path = plot:FindFirstChild("CustomerPath")
		local door = path and path:FindFirstChild("Door")
		local approach = path and path:FindFirstChild("Approach")
		if door and approach and door:IsA("BasePart") and approach:IsA("BasePart") then
			local out = Vector3.new(approach.Position.X - door.Position.X, 0, approach.Position.Z - door.Position.Z)
			if out.Magnitude > 0.1 then
				out = out.Unit
				-- flat on the wall beside the door (it used to hang in the open doorway)
				local beside = Vector3.new(-out.Z, 0, out.X) * 9
				local center = door.Position - out * 0.6 + beside + Vector3.new(0, 7.4, 0)
				local face = CFrame.lookAt(center, center + out)
				for k = 0, 11 do
					local a = k / 12 * math.pi * 2
					local leaf = part(folder :: Folder, "Wreath", Vector3.new(0.9, 0.9, 0.5), Color3.fromRGB(46, 120, 66), face * CFrame.new(math.cos(a) * 1.5, math.sin(a) * 1.5, 0), false)
					leaf.Shape = Enum.PartType.Ball
					if k % 3 == 0 then
						local berry = part(folder :: Folder, "Berry", Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(214, 72, 64), face * CFrame.new(math.cos(a) * 1.5, math.sin(a) * 1.5, -0.35), false)
						berry.Shape = Enum.PartType.Ball
					end
				end
				part(folder :: Folder, "WreathBow", Vector3.new(1.2, 0.7, 0.4), Color3.fromRGB(214, 72, 64), face * CFrame.new(0, -1.55, -0.2), false)
			end
		end
	end
	-- a faint warm grade over the whole town (looks only; removed with the season)
	local Lighting = game:GetService("Lighting")
	if not Lighting:FindFirstChild("PaskoGrade") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "PaskoGrade"
		cc.TintColor = Color3.fromRGB(255, 240, 226)
		cc.Saturation = 0.06
		cc.Contrast = 0.03
		cc.Parent = Lighting
	end
end

-- ===== Frame loop =====
local acc = 0
local function step(dt: number)
	local cam = workspace.CurrentCamera
	if cam == nil then
		return
	end
	local t = os.clock()
	if snowPart and snow then
		snowPart.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 34, 0))
		local rate = if reduceEffects() then 14 elseif UserInputService.TouchEnabled then 32 else 70
		snow.Rate = if roofed(cam.CFrame.Position) then 0 else rate
	end
	for _, pole in parolPoles do
		pole.model:PivotTo(pole.home * CFrame.Angles(math.sin(t * 1.1 + pole.phase) * 0.07, 0, math.sin(t * 0.8 + pole.phase) * 0.09))
	end
	acc += dt
	if acc < 0.1 then
		return
	end
	acc = 0
	local camPos = cam.CFrame.Position
	if treeCenter and (camPos - treeCenter).Magnitude < 220 then
		for _, bulb in treeBulbs do
			local w = math.floor(t * 1.4 + bulb.i * 0.37)
			local pulse = 0.5 + 0.5 * math.sin(t * 2.6 + bulb.i * 0.9)
			bulb.part.Color = bulb.base:Lerp(WARM[w % #WARM + 1], 0.7 * pulse)
			bulb.part.Transparency = 0.45 * (1 - pulse)
		end
	end
	for _, bead in stringBeads do
		if (bead.part.Position - camPos).Magnitude < 160 then
			local pulse = 0.5 + 0.5 * math.sin(t * 3 + bead.i * 1.1)
			bead.part.Transparency = 0.5 * (1 - pulse)
		end
	end
end

local function build()
	if built then
		return
	end
	built = true
	folder = Instance.new("Folder")
	folder.Name = "PaskoClient"
	folder.Parent = workspace
	buildSnow()
	buildTree()
	buildPoles()
	buildStrings()
	buildStalls()
	buildExtras()
	buildHud()
	RunService.Heartbeat:Connect(step)
	if DEBUG then
		print(string.format("[ChristmasController] on: %d tree bulbs, %d parol poles, %d door beads", #treeBulbs, #parolPoles, #stringBeads))
	end
end

function ChristmasController.Init(_controllers) end

function ChristmasController.Start()
	-- the world streams in after the controllers start: wait a moment, then check the season (re-check the override while testing)
	task.spawn(function()
		task.wait(4)
		while not built do
			if ChristmasUi.IsActive() then
				local ok, err = pcall(build)
				if not ok then
					warn("[ChristmasController] failed to build:", err)
				end
				break
			end
			task.wait(30)
		end
	end)
end

return ChristmasController
