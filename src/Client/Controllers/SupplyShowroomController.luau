-- SupplyShowroomController.luau (StarterPlayerScripts.Client.Controllers.SupplyShowroomController)
-- Purpose: the live crate display in the Warehouse (Sean, 2026-12-05): every crate in Config/Crates stands behind the Supply
-- Crates counter as its real box model (1.5x), on a stepped oak display, cheapest at the front. A brass plaque in front of each
-- crate gives its name and "$price · Lv n", or "LOCKED · Lv n" while your level is too low, or "COMING SOON" for crates that
-- are not sold yet. When you level up, a crate that unlocks gives off a burst of sparkles.
-- It stands where the Warehouse's six crate pallets were (removed 2026-12-05); its layout is Config/SupplyShowroom.
-- CLIENT ONLY: it reads the shared config and my level (ClientState), so nothing is sent or saved; buying still happens at the
-- counter (ShipmentService checks everything).
-- Owner: Dev 3 (Sean). Depends on: Shared.Config (Crates, SupplyShowroom, UiSkin), ReplicatedStorage.Assets.Boxes (box models,
-- tools/blender/crates.py), UiTheme, ClientState (level, settings.reduceEffects).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Crates = require(Config:WaitForChild("Crates"))
local SHOW = require(Config:WaitForChild("SupplyShowroom"))
local Skin = require(Config:WaitForChild("UiSkin"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local SupplyShowroomController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local OAK = Color3.fromRGB(181, 138, 87)
local OAK_DARK = Color3.fromRGB(110, 74, 44)
local GOLD = Color3.fromRGB(214, 170, 72)
local RISER_H = 0.4
local UPDATE_EVERY = 1 / 20
local DRAW_STUDS = 160 -- no point turning crates nobody is close enough to see

local spots: { any } = {}
local folder: Folder? = nil

local function log(...)
	if DEBUG then
		print("[SupplyShowroomController]", ...)
	end
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function solid(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance, collide: boolean?): Part
	return make("Part", {
		Name = name, Size = size, CFrame = cf, Color = color, Material = material, Anchored = true, CanCollide = collide == true,
		CanQuery = collide == true, CanTouch = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

local function myLevel(): number
	return tonumber(ClientState.Get("level")) or 1
end

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

-- Crates in display order: on sale first, then coming soon; each group by level, then price.
local function crateList(): { any }
	local list = {}
	for _, crate in Crates do
		if type(crate) == "table" and crate.id and crate.boxModel and not crate.groupOnly then -- the group's Insider Crate is never shown
			table.insert(list, crate)
		end
	end
	table.sort(list, function(a, b)
		local sa, sb = a.comingSoon == true, b.comingSoon == true
		if sa ~= sb then
			return not sa
		end
		if a.requiredLevel ~= b.requiredLevel then
			return a.requiredLevel < b.requiredLevel
		end
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.id < b.id
	end)
	return list
end

-- A clone of the crate's box model, scaled, with nothing on it that can be touched or clicked.
local function boxModel(crate: any): Model?
	local boxes = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Boxes")
	local template = boxes and (boxes:FindFirstChild(crate.boxModel) or boxes:FindFirstChild("Box"))
	if template == nil then
		return nil
	end
	local model = template:Clone()
	if not model:IsA("Model") then
		local m = Instance.new("Model")
		model.Parent = m
		model = m
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	model:ScaleTo(model:GetScale() * SHOW.Scale)
	return model :: Model
end

-- The plaque in front of a crate: tilted back toward the hall, name on top, the state line under it.
local function plaque(parent: Instance, x: number, topY: number, z: number, width: number): (TextLabel, TextLabel)
	local w = math.clamp(width, 2.6, 4.6)
	local holder = make("Model", { Name = "Plaque" }, parent)
	local cf = CFrame.new(x, topY + 0.75, z) * CFrame.Angles(math.rad(30), 0, 0)
	solid("Post", Vector3.new(0.14, 0.5, 0.14), CFrame.new(x, topY + 0.25, z + 0.1), GOLD, Enum.Material.Metal, holder)
	solid("Frame", Vector3.new(w + 0.18, 1.25, 0.08), cf * CFrame.new(0, 0, 0.05), GOLD, Enum.Material.Metal, holder)
	local board = solid("Board", Vector3.new(w, 1.07, 0.08), cf, Color3.fromRGB(34, 20, 14), Enum.Material.SmoothPlastic, holder)
	local gui = make("SurfaceGui", {
		Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 60, LightInfluence = 0,
		ResetOnSpawn = false, MaxDistance = 120,
	}, board)
	local function line(y: number, h: number, font: Font, maxSize: number): TextLabel
		local l = make("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromScale(0.04, y), Size = UDim2.fromScale(0.92, h), TextScaled = true,
			FontFace = font, TextColor3 = C.cream, Text = "",
		}, gui)
		make("UITextSizeConstraint", { MaxTextSize = maxSize }, l)
		return l
	end
	return line(0.07, 0.48, Skin.FONT_TITLE, 32), line(0.58, 0.36, Skin.FONT_NUMBER, 26)
end

-- Fill a spot's plaque and glow from the crate and my level.
local function paint(spot: any)
	local crate = spot.crate
	local level = myLevel()
	local locked = level < crate.requiredLevel
	spot.title.Text = string.upper(crate.name or crate.id)
	local glow
	if crate.comingSoon then
		spot.state.Text = `COMING SOON · LV {crate.requiredLevel}`
		spot.state.TextColor3 = SHOW.ComingSoonColor
		glow = SHOW.ComingSoonColor
	elseif locked then
		spot.state.Text = `LOCKED · LV {crate.requiredLevel}`
		spot.state.TextColor3 = SHOW.LockedColor
		glow = SHOW.TierColors[crate.tier] or GOLD
	else
		local price = if crate.price == 0 then "FREE" else UiTheme.formatCash(crate.price)
		spot.state.Text = `{price} · LV {crate.requiredLevel}+`
		spot.state.TextColor3 = C.gold
		glow = SHOW.TierColors[crate.tier] or GOLD
	end
	spot.glow.Color = glow
	-- a crate that just unlocked (I levelled up while it was on show): sparkle once
	if spot.wasLocked and not locked and not crate.comingSoon and not reduceEffects() then
		spot.burst:Emit(50)
		log("unlocked:", crate.id)
	end
	spot.wasLocked = locked
end

local function build()
	local f = make("Folder", { Name = "SupplyShowroom" }, workspace)
	folder = f
	local list = crateList()
	local perRow = math.max(1, SHOW.PerRow)
	local tiers = math.ceil(#list / perRow)
	local depth = SHOW.TierDepth
	local front = SHOW.Center.Z - tiers * depth / 2
	local floorY = SHOW.Center.Y
	local display = make("Model", { Name = "Display" }, f)
	for t = 1, tiers do
		local h = SHOW.TierHeights[t] or ((SHOW.TierHeights[#SHOW.TierHeights] or 1) + (t - #SHOW.TierHeights) * 2.5)
		local z = front + (t - 0.5) * depth
		local topY = floorY + h
		-- each step runs down to the floor, so the display reads as one solid oak stand
		solid("Step", Vector3.new(SHOW.Width, h - 0.2, depth), CFrame.new(SHOW.Center.X, floorY + (h - 0.2) / 2, z), OAK_DARK, Enum.Material.Wood, display, true)
		solid("Tread", Vector3.new(SHOW.Width + 0.2, 0.2, depth + 0.1), CFrame.new(SHOW.Center.X, topY - 0.1, z), OAK, Enum.Material.WoodPlanks, display, true)
		solid("Nosing", Vector3.new(SHOW.Width + 0.3, 0.14, 0.14), CFrame.new(SHOW.Center.X, topY - 0.02, z - depth / 2 - 0.05), GOLD, Enum.Material.Metal, display)
		-- one soft light per step (not one per crate)
		local lamp = solid("Lamp", Vector3.new(0.2, 0.2, 0.2), CFrame.new(SHOW.Center.X, topY + 4, z - 1), GOLD, Enum.Material.Metal, display)
		lamp.Transparency = 1
		make("PointLight", { Range = 12, Brightness = 0.6, Color = Color3.fromRGB(255, 226, 170), Shadows = false }, lamp)

		-- this row's crates, spread evenly along the step
		local row = {}
		for i = (t - 1) * perRow + 1, math.min(t * perRow, #list) do
			table.insert(row, list[i])
		end
		local slot = SHOW.Width / #row
		for i, crate in row do
			local model = boxModel(crate)
			if model then
				-- seen from the hall (looking +Z) world +X is on the left, so the cheapest crate goes at the +X end and reads first
				local x = SHOW.Center.X + SHOW.Width / 2 - (i - 0.5) * slot
				model.Name = "Crate_" .. crate.id
				model.Parent = f
				local boxCf, size = model:GetBoundingBox()
				local crateZ = z + 0.9 -- a little back from the step's edge, leaving room for the plaque
				local riser = solid("Riser", Vector3.new(math.max(size.X, size.Z) + 0.6, RISER_H, math.max(size.X, size.Z) + 0.6),
					CFrame.new(x, topY + RISER_H / 2, crateZ), Color3.fromRGB(70, 44, 28), Enum.Material.Wood, display)
				local glow = solid("Glow", riser.Size + Vector3.new(0.25, -RISER_H + 0.12, 0.25), CFrame.new(x, topY + 0.07, crateZ),
					GOLD, Enum.Material.Neon, display)
				local burst = make("ParticleEmitter", {
					Texture = "rbxasset://textures/particles/sparkles_main.dds", LightEmission = 1, Rate = 0, Lifetime = NumberRange.new(0.6, 1.2),
					Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Top,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }),
					Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.new(1, 1, 1)),
				}, riser)
				local title, state = plaque(display, x, topY, z - depth / 2 + 0.55, slot - 0.5)
				local spot = {
					crate = crate, model = model, x = x, z = crateZ, baseY = topY + RISER_H + size.Y / 2,
					boxToPivot = boxCf:Inverse() * model:GetPivot(), glow = glow, burst = burst, title = title, state = state,
					phase = (#spots * 1.3) % (2 * math.pi), wasLocked = nil,
				}
				paint(spot)
				table.insert(spots, spot)
			end
		end
	end
	log(`ready: {#spots} crates on {tiers} steps`)
end

local function update()
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - SHOW.Center).Magnitude > DRAW_STUDS then
		return
	end
	local clock = os.clock()
	local amp = math.rad(SHOW.SwayDegrees or 20)
	for _, spot in spots do
		local yaw = amp * math.sin(clock / (SHOW.SwaySeconds or 10) * 2 * math.pi + spot.phase)
		local target = CFrame.new(spot.x, spot.baseY, spot.z) * CFrame.Angles(0, yaw, 0)
		spot.model:PivotTo(target * spot.boxToPivot)
	end
end

function SupplyShowroomController.Init(_controllers)
end

function SupplyShowroomController.Start()
	if SHOW.Enabled ~= true then
		log("off (Config.SupplyShowroom.Enabled)")
		return
	end
	build()
	ClientState.OnChanged("level", function()
		for _, spot in spots do
			paint(spot)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= UPDATE_EVERY then
			acc = 0
			update()
		end
	end)
end

return SupplyShowroomController
