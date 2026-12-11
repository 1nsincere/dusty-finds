-- LightingController.luau
-- Purpose: the day/night cycle and the town's mood. Blends Lighting, Atmosphere, Bloom, colour grade and sun rays
-- through Config.DayNight keyframes. Night is lit by the sky (moonlight + ambient) plus the Philippine-style street
-- lights (TownT2.StreetLights), each with its own fixed orange SpotLight that is on all night; decorative lanterns and
-- windows only take a warm tint, and every shop gets one fixed warm ceiling light. No lights follow the camera, so
-- nothing switches on/off as you move. Client only: every change is local.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.DayNight, ClientState (settings.reduceEffects), Lighting children
-- (Atmosphere, BloomEffect, ColorCorrectionEffect, SunRaysEffect, Sky), Workspace.Plots.PlotN.Floor,
-- Shared.Config.Zones (special places blend in their own look, e.g. ShinShin's House).
-- Time = workspace:GetServerTimeNow(), so all players on a server share the same time of day without any remote.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local DayNight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("DayNight"))
local Hours = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hours"))
local Zones = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Zones"))

local LightingController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local UPDATE_EVERY = 0.1 -- seconds between look updates (the clock moves slowly; 10 Hz is smooth)
local LAMP_NAMES = { StairPostLamp = true, Lantern = true, Bulb = true, PierLamp = true }
local WINDOW_ROOTS = { "BlenderHouses", "BlenderBuildings" } -- under Workspace.CanalTownWow

type Saved = { material: Enum.Material, color: Color3, transparency: number, reflectance: number }

local lamps: { [BasePart]: Saved } = {}
local windows: { [BasePart]: Saved } = {}
local streetLenses: { [BasePart]: Light } = {} -- SodiumLens -> its fixed SpotLight (all on at night, no distance logic)
local fillLights: { Light } = {} -- invisible NightFill PointLights (all on at night unless Reduce effects)
local shopLights2: { [Light]: BasePart } = {} -- shop interior lights (ShopProps.ShopLights parts, attributes Day/Night brightness)
local shopLights: { PointLight } = {}
local lightsOn: boolean? = nil
local blackout = false -- the new-player intro (docs/24): the town's lamps stay off on this client until it is relit
local reduceEffects = false

-- the lamps really glow right now: night and no blackout
local function lit(): boolean
	return lightsOn == true and not blackout
end
local lastSegment = ""

local atmosphere: Atmosphere?
local bloom: BloomEffect?
local grade: ColorCorrectionEffect?
local sunRays: SunRaysEffect?

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function save(part: BasePart): Saved
	return { material = part.Material, color = part.Color, transparency = part.Transparency, reflectance = part.Reflectance }
end

-- Which sky hour it is right now: the shared in-game clock (Shared.Hours, paced by DayNight.SEGMENTS, same for everyone on the server).
local function currentClock(): (number, string)
	-- Testing aid: set a number attribute PreviewClock on Lighting (e.g. 21) to hold that time; remove it to resume.
	local preview = Lighting:GetAttribute("PreviewClock")
	if type(preview) == "number" then
		return preview % 24, "Preview"
	end
	local hour = Hours.now()
	return hour, if hour >= 18.5 or hour < 5 then "Night" elseif hour < 7.5 then "Dawn" elseif hour < 15.5 then "Day" else "GoldenHour"
end

-- Blend the two keyframes around `clock` (wrapping past midnight).
local function sample(clock: number)
	local keys = DayNight.KEYS
	local a, b = keys[#keys], keys[1]
	local aClock, bClock = a.clock - 24, b.clock
	for i = 1, #keys do
		local nextKey = keys[i + 1]
		local nextClock = nextKey and nextKey.clock or (keys[1].clock + 24)
		if clock >= keys[i].clock and clock < nextClock then
			a, b = keys[i], nextKey or keys[1]
			aClock, bClock = keys[i].clock, nextClock
			break
		end
	end
	local t = if bClock > aClock then math.clamp((clock - aClock) / (bClock - aClock), 0, 1) else 0
	return a, b, t
end

local function isLampPart(part: BasePart): boolean
	if LAMP_NAMES[part.Name] then
		return true
	end
	local parent = part.Parent
	return parent ~= nil and string.sub(parent.Name, -5) == "_Lamp"
end

local function isWindowPart(part: BasePart): boolean
	local parent = part.Parent
	if not parent or not part:IsA("MeshPart") then
		return false
	end
	if not (string.sub(parent.Name, -6) == "_Glass" or string.sub(parent.Name, -8) == "_UpGlass") then
		return false
	end
	local wow = workspace:FindFirstChild("CanalTownWow")
	for _, rootName in WINDOW_ROOTS do
		local root = wow and wow:FindFirstChild(rootName)
		if root and part:IsDescendantOf(root) then
			return true
		end
	end
	-- the upper floor of each shop (the ground floor glass stays clear so you can see into the shop)
	return parent.Parent ~= nil and parent.Parent.Name == "Upper"
end

local function applyLamp(part: BasePart, saved: Saved, on: boolean)
	local cfg = DayNight.LAMP_NIGHT
	-- many bulbs are Neon in the model itself: by day they are always matte, at night they glow only if cfg.glow
	local dayMaterial = if saved.material == Enum.Material.Neon then Enum.Material.SmoothPlastic else saved.material
	part.Material = if on and cfg.glow then Enum.Material.Neon else dayMaterial
	part.Color = if on then rgb(cfg.color) else saved.color
	-- StreetLamp/WallLamp lanterns carry a real PointLight named "LampLight": switch it with the same night window
	local lampLight = part:FindFirstChild("LampLight")
	if lampLight and lampLight:IsA("PointLight") then
		lampLight.Enabled = on
	end
end

local function applyWindow(part: BasePart, saved: Saved, on: boolean)
	if on then
		local cfg = DayNight.WINDOW_NIGHT
		part.Material = if cfg.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = rgb(cfg.color)
		part.Transparency = 0
		part.Reflectance = 0
	else
		part.Material = saved.material
		part.Color = saved.color
		part.Transparency = saved.transparency
		part.Reflectance = saved.reflectance
	end
end

local function applyStreetLight(lens: BasePart, light: Light, on: boolean)
	local cfg = DayNight.STREET_LIGHT
	lens.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lens.Color = rgb(if on then cfg.lensNight else cfg.lensDay)
	light.Color = rgb(cfg.color)
	light.Brightness = cfg.brightness
	light.Range = cfg.range
	if light:IsA("SpotLight") then
		light.Angle = cfg.angle
	end
	light.Enabled = on
end

local function applyFill(light: Light)
	local cfg = DayNight.NIGHT_FILL
	light.Color = rgb(cfg.color)
	light.Brightness = cfg.brightness
	if light:IsA("PointLight") then
		light.Range = cfg.range
	end
	light.Enabled = lit() and not reduceEffects
end

local function consider(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	if inst:GetAttribute("ShopLight") then
		local light = inst:FindFirstChildWhichIsA("Light")
		if light and not shopLights2[light] then
			shopLights2[light] = inst
			local level = if lit() then inst:GetAttribute("Night") else inst:GetAttribute("Day")
			if type(level) == "number" then
				light.Brightness = level
			end
		end
		return
	end
	if inst.Name == "NightFill" then
		local light = inst:FindFirstChildWhichIsA("Light")
		if light and not table.find(fillLights, light) then
			table.insert(fillLights, light)
			applyFill(light)
		end
		return
	end
	if inst.Name == "SodiumLens" and streetLenses[inst] == nil then
		local light = inst:FindFirstChildWhichIsA("Light")
		if light then
			streetLenses[inst] = light
			applyStreetLight(inst, light, lit())
		end
		return
	end
	if lamps[inst] == nil and isLampPart(inst) then
		local saved = save(inst)
		lamps[inst] = saved
		if lightsOn ~= nil then
			applyLamp(inst, saved, lit())
		end
	elseif windows[inst] == nil and isWindowPart(inst) then
		local saved = save(inst)
		windows[inst] = saved
		if lightsOn ~= nil then
			applyWindow(inst, saved, lit())
		end
	end
end

local function setLights(night: boolean)
	if lightsOn == night then
		return
	end
	lightsOn = night
	local on = lit() -- what every lamp below shows (night, unless the intro's blackout is on)
	for part, saved in lamps do
		if part.Parent then
			applyLamp(part, saved, on)
		else
			lamps[part] = nil
		end
	end
	for part, saved in windows do
		if part.Parent then
			applyWindow(part, saved, on)
		else
			windows[part] = nil
		end
	end
	for _, light in shopLights do
		light.Enabled = on
	end
	for lens, light in streetLenses do
		if lens.Parent then
			applyStreetLight(lens, light, on)
		else
			streetLenses[lens] = nil
		end
	end
	for _, light in fillLights do
		applyFill(light)
	end
	for light, part in shopLights2 do
		if part.Parent then
			local level = part:GetAttribute(if on then "Night" else "Day")
			if type(level) == "number" then
				light.Brightness = level
			end
		else
			shopLights2[light] = nil
		end
	end
	if DEBUG then
		print(`[LightingController] lights {if on then "ON" else "OFF"} ({#shopLights} shops)`)
	end
end

local function makeShopLights()
	local plots = workspace:WaitForChild("Plots", 30)
	if not plots then
		return
	end
	local cfg = DayNight.SHOP_LIGHT
	for _, plot in plots:GetChildren() do
		local floor = plot:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			local attachment = Instance.new("Attachment")
			attachment.Name = "NightShopLight"
			attachment.Position = Vector3.new(0, cfg.height, 0)
			attachment.Parent = floor
			local light = Instance.new("PointLight")
			light.Range = cfg.range
			light.Brightness = cfg.brightness
			light.Color = rgb(cfg.color)
			light.Shadows = false
			light.Enabled = lit()
			light.Parent = attachment
			table.insert(shopLights, light)
		end
	end
end

-- Inside a shop (standing over a plot's Floor, under the roof): a warmer, slightly softer grade for the cozy shop look.
local function isIndoors(): boolean
	local character = game:GetService("Players").LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local plots = workspace:FindFirstChild("Plots")
	if not root or not plots then
		return false
	end
	for _, plot in plots:GetChildren() do
		local floor = plot:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			local rel = floor.CFrame:PointToObjectSpace(root.Position)
			if math.abs(rel.X) <= floor.Size.X / 2 and math.abs(rel.Z) <= floor.Size.Z / 2 and rel.Y > -2 and rel.Y < 16 then
				return true
			end
		end
	end
	return false
end
local indoorBlend = 0 -- eases 0 -> 1 when walking in, so the grade change is smooth
local zoneBlend = 0 -- same for a special zone's look (Config/Zones)
local zoneLook: { [string]: any }? = nil -- the blended look of the zone(s) I'm in / just left

local function updateLook()
	local clock, segment = currentClock()
	local a, b, t = sample(clock)
	local function n(key: string): number
		return lerp(a[key], b[key], t)
	end
	local function c(key: string): Color3
		return rgb(a[key]):Lerp(rgb(b[key]), t)
	end

	Lighting.ClockTime = clock
	Lighting.Brightness = n("brightness")
	Lighting.ExposureCompensation = n("exposure")
	Lighting.Ambient = c("ambient")
	Lighting.OutdoorAmbient = c("outdoor")
	Lighting.ColorShift_Top = c("shiftTop")
	if atmosphere then
		atmosphere.Color = c("atmoColor")
		atmosphere.Decay = c("atmoDecay")
		atmosphere.Density = n("atmoDensity")
		atmosphere.Haze = n("atmoHaze")
		atmosphere.Glare = n("atmoGlare")
	end
	if bloom then
		bloom.Intensity = n("bloom")
	end
	indoorBlend += ((if isIndoors() then 1 else 0) - indoorBlend) * 0.15
	local indoor = DayNight.INDOOR
	if grade then
		grade.TintColor = c("ccTint"):Lerp(rgb(indoor.ccTint), indoorBlend * indoor.tintAmount)
		grade.Saturation = n("ccSat") + indoor.ccSat * indoorBlend
		grade.Contrast = n("ccContrast") + indoor.ccContrast * indoorBlend
	end
	if bloom then
		bloom.Intensity = n("bloom") + indoor.bloom * indoorBlend
	end
	if sunRays then
		sunRays.Enabled = not reduceEffects
		sunRays.Intensity = n("sunRays")
	end

	-- a special place (Config/Zones, e.g. ShinShin's House): blend its own look on top of the day/night one
	local character = game:GetService("Players").LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local zone = root and Zones.at(root.Position)
	local zoneSpeed = zone and zone.blendSpeed or 0.06
	if zone then
		-- zoneLook eases toward the current zone's look, so garden -> inside (or back) is a smooth change too
		if zoneLook == nil then
			zoneLook = table.clone(zone.look)
		else
			for key, target in zone.look do
				local cur = zoneLook[key]
				if type(target) == "number" then
					zoneLook[key] = lerp(cur, target, zoneSpeed)
				else
					zoneLook[key] = { lerp(cur[1], target[1], zoneSpeed), lerp(cur[2], target[2], zoneSpeed), lerp(cur[3], target[3], zoneSpeed) }
				end
			end
		end
	end
	zoneBlend += ((if zone then 1 else 0) - zoneBlend) * zoneSpeed
	if zone == nil and zoneBlend < 0.001 then
		zoneLook = nil
	end
	if zoneLook and zoneBlend > 0.001 then
		local z, k = zoneLook, zoneBlend
		Lighting.Brightness = lerp(Lighting.Brightness, z.brightness, k)
		Lighting.ExposureCompensation = lerp(Lighting.ExposureCompensation, z.exposure, k)
		Lighting.Ambient = Lighting.Ambient:Lerp(rgb(z.ambient), k)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(rgb(z.outdoor), k)
		if atmosphere then
			atmosphere.Color = atmosphere.Color:Lerp(rgb(z.atmoColor), k)
			atmosphere.Density = lerp(atmosphere.Density, z.atmoDensity, k)
			atmosphere.Haze = lerp(atmosphere.Haze, z.atmoHaze, k)
		end
		if grade then
			grade.TintColor = grade.TintColor:Lerp(rgb(z.ccTint), k * z.tintAmount)
			grade.Saturation += z.ccSat * k
			grade.Contrast += z.ccContrast * k
		end
		if bloom then
			bloom.Intensity += z.bloom * k
		end
	end

	setLights(n("lights") > DayNight.LIGHTS_ON_ABOVE)

	Lighting:SetAttribute("DayNightClock", math.floor(clock * 10) / 10) -- read-only display for testers (local)
	if DEBUG and segment ~= lastSegment then
		lastSegment = segment
		print(`[LightingController] {segment} (clock {string.format("%.1f", clock)})`)
	end
end

-- The new-player intro (IntroController, docs/24): true = every town lamp, window and shop light off on this client
-- (the day/night look keeps running); false = back to normal. Other players are never affected.
function LightingController.SetBlackout(on: boolean)
	if blackout == on then
		return
	end
	blackout = on
	local night = lightsOn
	if night ~= nil then
		lightsOn = nil -- force setLights to re-apply everything
		setLights(night)
	end
end

-- The intro's light wave (docs/24 "Wow 2"): every lamp, window and street light switches on in order of distance from
-- `origin` (studsPerSecond), day or night, holds for `hold` seconds, then the blackout ends and the normal day/night look
-- returns. Returns how long the wave takes to reach the farthest lamp.
function LightingController.Wave(origin: Vector3, studsPerSecond: number, hold: number): number
	local steps: { { d: number, fn: () -> () } } = {}
	local function add(part: BasePart, fn: () -> ())
		table.insert(steps, { d = (part.Position - origin).Magnitude, fn = function()
			if part.Parent then
				fn()
			end
		end })
	end
	for part, saved in lamps do
		add(part, function() applyLamp(part, saved, true) end)
	end
	for part, saved in windows do
		add(part, function() applyWindow(part, saved, true) end)
	end
	for lens, light in streetLenses do
		add(lens, function() applyStreetLight(lens, light, true) end)
	end
	local farthest = 0
	for _, step in steps do
		farthest = math.max(farthest, step.d)
		task.delay(step.d / studsPerSecond, step.fn)
	end
	local total = farthest / studsPerSecond
	task.delay(total + hold, function()
		blackout = false
		local night = lightsOn
		if night ~= nil then
			lightsOn = nil -- re-apply the real look (lamps go back off by day)
			setLights(night)
		end
	end)
	if DEBUG then
		print(`[LightingController] wave: {#steps} lights over {math.floor(total * 10) / 10} s`)
	end
	return total
end

function LightingController.Init(_controllers)
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if DEBUG and not (atmosphere and bloom and grade) then
		warn("[LightingController] Lighting is missing Atmosphere / Bloom / ColorCorrection; the cycle still runs without them")
	end
end

function LightingController.Start()
	reduceEffects = ClientState.Get("settings.reduceEffects") == true
	ClientState.OnChanged("settings", function()
		reduceEffects = ClientState.Get("settings.reduceEffects") == true
		for _, light in fillLights do
			applyFill(light)
		end
	end)

	for _, inst in workspace:GetDescendants() do
		consider(inst)
	end
	workspace.DescendantAdded:Connect(consider) -- streamed-in or rebuilt art
	-- Phones (touch and no keyboard): shadow-casting lights are one of the costliest things a phone draws, and the town has about 66 of them
	-- (street lamps, shop counter / pendant / bench lights). Switch their shadows off for this player only (client side, nothing replicates).
	local UserInputService = game:GetService("UserInputService")
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local function noShadow(inst: Instance)
			if inst:IsA("Light") and inst.Shadows then
				inst.Shadows = false
			end
		end
		for _, inst in workspace:GetDescendants() do
			noShadow(inst)
		end
		workspace.DescendantAdded:Connect(noShadow)
	end
	-- (the old single night ceiling light per shop is replaced by the placed ShopProps.ShopLights; makeShopLights unused)

	local sinceLook = UPDATE_EVERY
	updateLook()
	RunService.Heartbeat:Connect(function(dt)
		sinceLook += dt
		if sinceLook >= UPDATE_EVERY then
			sinceLook = 0
			updateLook()
		end
	end)
	if DEBUG then
		local lampCount, windowCount = 0, 0
		for _ in lamps do
			lampCount += 1
		end
		for _ in windows do
			windowCount += 1
		end
		print(`[LightingController] ready: {lampCount} lamps, {windowCount} window meshes, cycle {Hours.CYCLE_SECONDS} s`)
	end
end

return LightingController
