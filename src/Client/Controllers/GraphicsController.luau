-- GraphicsController.luau (StarterPlayerScripts.Client.Controllers.GraphicsController)
-- Purpose: adaptive quality (perf plan Phase 4). Picks a tier from the device, watches FPS, steps down / up, and lets
--   a player override it. Every change is REVERSIBLE: nothing is deleted, originals are remembered, High/Ultra = today's look.
-- Owner: Dev 1 (Ace). Depends on: nothing else (finds lights / emitters / Lighting effects by class, so no model tags needed).
-- Override: set the LocalPlayer attribute "DF_GfxTier" to Auto / Ultra / High / Medium / Low / UltraLow (a Settings button can do this later).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local DEBUG = RunService:IsStudio()
local player = Players.LocalPlayer

local GraphicsController = {}

-- index 1 = best. lights = max Enabled lights kept near the camera; particles = Rate multiplier; fx = Lighting post effects kept
local TIERS = { "Ultra", "High", "Medium", "Low", "UltraLow" }
local SETTINGS = {
	Ultra = { lights = math.huge, particles = 1, beams = true, fx = { SunRays = true, DepthOfField = true, Bloom = true }, shadows = true, clouds = true, deco = true, far = nil },
	High = { lights = math.huge, particles = 1, beams = true, fx = { SunRays = true, DepthOfField = true, Bloom = true }, shadows = true, clouds = true, deco = true, far = nil },
	Medium = { lights = 80, particles = 0.6, beams = true, fx = { Bloom = true }, shadows = true, clouds = true, deco = true, far = 700 },
	Low = { lights = 40, particles = 0.35, beams = true, fx = {}, shadows = true, clouds = false, deco = false, far = 500 },
	UltraLow = { lights = 25, particles = 0.15, beams = false, fx = {}, shadows = false, clouds = false, deco = false, far = 400 },
}
local AUTO_CEILING = 2 -- auto never climbs above High (Ultra only by player choice)
local WINDOW_SECONDS = 8
local STEP_DOWN_FPS = 45
local STEP_UP_FPS = 55
local STEP_UP_WINDOWS = 4 -- 4 x 8 s = 30 s of good FPS before stepping up
local MIN_SECONDS_BETWEEN_STEPS = 30
local WARMUP_SECONDS = 12 -- after the client is ready; the join itself is always slow
local LIGHT_REFRESH = 2.5

local tierIndex = 2
local autoMode = true
local lastChange = 0
local goodWindows = 0
local stats = {} -- [tier] = { seconds, frames }

local lights: { [Instance]: boolean } = {}
local disabledByUs: { [Instance]: RBXScriptConnection } = {}
local selfWrite = false
local emitters: { [ParticleEmitter]: number } = {}
local beams: { [Beam]: boolean } = {}
local originals = { shadows = nil :: boolean?, deco = nil :: boolean? }

local function log(...)
	if DEBUG then
		print("[GraphicsController]", ...)
	end
end

local function track(inst: Instance)
	if inst:IsA("Light") then
		lights[inst] = true
	elseif inst:IsA("ParticleEmitter") then
		if inst:GetAttribute("DF_GfxBaseRate") == nil then
			inst:SetAttribute("DF_GfxBaseRate", inst.Rate)
		end
		emitters[inst] = inst:GetAttribute("DF_GfxBaseRate")
		inst.Rate = emitters[inst] * SETTINGS[TIERS[tierIndex]].particles
	elseif inst:IsA("Beam") then
		if inst:GetAttribute("DF_GfxBeamOn") == nil then
			inst:SetAttribute("DF_GfxBeamOn", inst.Enabled)
		end
		beams[inst] = true
		if not SETTINGS[TIERS[tierIndex]].beams then
			inst.Enabled = false
		end
	end
end

local function untrack(inst: Instance)
	lights[inst] = nil
	emitters[inst :: any] = nil
	beams[inst :: any] = nil
	local conn = disabledByUs[inst]
	if conn then
		conn:Disconnect()
		disabledByUs[inst] = nil
	end
end

local function lightPosition(light: Instance): Vector3?
	local parent = light.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	elseif parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	return nil
end

-- keep only the nearest `cap` enabled lights; give back the ones we switched off when the cap rises / the camera moves
local function refreshLights()
	local cap = SETTINGS[TIERS[tierIndex]].lights
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	selfWrite = true
	if cap == math.huge then
		for light, conn in disabledByUs do
			conn:Disconnect()
			disabledByUs[light] = nil
			if light.Parent then
				(light :: any).Enabled = true
			end
		end
		selfWrite = false
		return
	end
	local origin = camera.CFrame.Position
	local ranked = {}
	for light in lights do
		local l = light :: any
		if l.Enabled or disabledByUs[light] then
			local pos = lightPosition(light)
			if pos then
				table.insert(ranked, { light = l, d = (pos - origin).Magnitude })
			end
		end
	end
	table.sort(ranked, function(a, b)
		return a.d < b.d
	end)
	for i, entry in ranked do
		local l = entry.light
		if i <= cap then
			if disabledByUs[l] then
				disabledByUs[l]:Disconnect()
				disabledByUs[l] = nil
				l.Enabled = true
			end
		elseif l.Enabled then
			l.Enabled = false
			-- if another script changes it afterwards, it is theirs again: stop tracking it as ours
			disabledByUs[l] = l:GetPropertyChangedSignal("Enabled"):Connect(function()
				if l.Enabled then -- someone turned it back on: it is theirs again (our own write is "false", so it never lands here)
					local c = disabledByUs[l]
					if c then
						c:Disconnect()
						disabledByUs[l] = nil
					end
				end
			end)
		end
	end
	selfWrite = false
end

local fxLast: { [Instance]: boolean } = {} -- what we last wrote to each managed effect
local function applyFx()
	local s = SETTINGS[TIERS[tierIndex]]
	for _, name in { "SunRays", "DepthOfField", "Bloom" } do
		local child = Lighting:FindFirstChild(name)
		if child and child:IsA("PostEffect") then
			local want = child:GetAttribute("DF_GfxBaseOn") == true and s.fx[name] == true
			fxLast[child] = want
			child.Enabled = want
		end
	end
end

local function applyTier(index: number)
	tierIndex = index
	local name = TIERS[index]
	local s = SETTINGS[name]
	for e, base in emitters do
		e.Rate = base * s.particles
	end
	for b in beams do
		b.Enabled = if s.beams then (b:GetAttribute("DF_GfxBeamOn") == true) else false
	end
	-- only the three heavy effects are managed; colour grades (WarmGrade, PaskoGrade...) are the shop's mood and are never touched.
	-- Other scripts also toggle these (day / night): their writes become the new "base" and the tier is re-applied on top.
	for _, name in { "SunRays", "DepthOfField", "Bloom" } do
		local child = Lighting:FindFirstChild(name)
		if child and child:IsA("PostEffect") then
			if child:GetAttribute("DF_GfxBaseOn") == nil then
				child:SetAttribute("DF_GfxBaseOn", child.Enabled)
				child:GetPropertyChangedSignal("Enabled"):Connect(function()
					-- ignore our own write (signals can fire after the write returns, so compare values, not a flag)
					if child.Enabled ~= fxLast[child] then
						child:SetAttribute("DF_GfxBaseOn", child.Enabled)
						applyFx()
					end
				end)
			end
		end
	end
	applyFx()
	Lighting.GlobalShadows = if s.shadows then (originals.shadows ~= false) else false
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		if clouds:GetAttribute("DF_GfxBaseOn") == nil then
			clouds:SetAttribute("DF_GfxBaseOn", clouds.Enabled)
		end
		clouds.Enabled = clouds:GetAttribute("DF_GfxBaseOn") == true and s.clouds
	end
	pcall(function()
		Workspace.Terrain.Decoration = if s.deco then originals.deco ~= false else false
	end)
	-- note: Camera.FarPlaneZ is not readable / writable from scripts, so the far-plane step of the plan is skipped
	refreshLights()
	player:SetAttribute("DF_GfxCurrent", name)
	log("tier ->", name)
end

local function setTierByName(name: string)
	local index = table.find(TIERS, name)
	if index then
		applyTier(index)
	end
end

local function readOverride()
	local value = player:GetAttribute("DF_GfxTier")
	if type(value) == "string" and table.find(TIERS, value) then
		autoMode = false
		goodWindows = 0
		setTierByName(value)
	else
		autoMode = true
	end
end

-- platform guess only: the FPS monitor corrects it within a minute
local function guessStartTier(): number
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return if touchOnly then 4 else 2
end

function GraphicsController.SetTier(name: string) -- "Auto" or a tier name
	player:SetAttribute("DF_GfxTier", name)
end

function GraphicsController.GetTier(): string
	return TIERS[tierIndex]
end

function GraphicsController.GetStats()
	return stats
end

function GraphicsController.Init(_controllers) end

function GraphicsController.Start()
	originals.shadows = Lighting.GlobalShadows
	pcall(function()
		originals.deco = Workspace.Terrain.Decoration
	end)

	-- find existing lights / emitters / beams in chunks (the town is big) and follow new ones as they stream in
	task.spawn(function()
		local n = 0
		for _, d in Workspace:GetDescendants() do
			track(d)
			n += 1
			if n % 3000 == 0 then
				task.wait()
			end
		end
		refreshLights()
	end)
	Workspace.DescendantAdded:Connect(track)
	Workspace.DescendantRemoving:Connect(untrack)
	player:GetAttributeChangedSignal("DF_GfxTier"):Connect(readOverride)

	applyTier(guessStartTier())
	readOverride()

	task.spawn(function()
		while true do
			task.wait(LIGHT_REFRESH)
			if SETTINGS[TIERS[tierIndex]].lights ~= math.huge or next(disabledByUs) then
				refreshLights()
			end
		end
	end)

	-- FPS monitor: rolling windows; at most one step per MIN_SECONDS_BETWEEN_STEPS; never fights a player override
	local acc, frames = 0, 0
	local readyAt: number? = nil
	RunService.Heartbeat:Connect(function(dt)
		if not readyAt and player:GetAttribute("DF_ClientReady") == true then
			readyAt = os.clock()
			lastChange = os.clock()
		end
		if not readyAt then
			return
		end
		acc += dt
		frames += 1
		if acc < WINDOW_SECONDS then
			return
		end
		local fps = frames / acc
		local entry = stats[TIERS[tierIndex]] or { seconds = 0, frames = 0 }
		entry.seconds += acc
		entry.frames += frames
		stats[TIERS[tierIndex]] = entry
		acc, frames = 0, 0
		player:SetAttribute("DF_GfxFps", math.floor(fps))
		local focused = true
		pcall(function()
			focused = UserInputService.WindowFocused
		end)
		if not autoMode or not focused or os.clock() - readyAt < WARMUP_SECONDS then
			goodWindows = 0
			return
		end
		local sinceChange = os.clock() - lastChange
		if fps < STEP_DOWN_FPS and tierIndex < #TIERS and sinceChange >= MIN_SECONDS_BETWEEN_STEPS then
			goodWindows = 0
			lastChange = os.clock()
			log(string.format("%.0f fps: stepping DOWN", fps))
			applyTier(tierIndex + 1)
		elseif fps > STEP_UP_FPS and tierIndex > AUTO_CEILING then
			goodWindows += 1
			if goodWindows >= STEP_UP_WINDOWS and sinceChange >= MIN_SECONDS_BETWEEN_STEPS then
				goodWindows = 0
				lastChange = os.clock()
				log(string.format("%.0f fps: stepping UP", fps))
				applyTier(tierIndex - 1)
			end
		else
			goodWindows = 0
		end
	end)
	log("ready: start tier " .. TIERS[tierIndex] .. ", auto " .. tostring(autoMode))
end

return GraphicsController
