-- GraphicsController.luau (StarterPlayerScripts.Client.Controllers.GraphicsController)
-- Purpose: adaptive quality (perf plan Phase 4). Picks a tier from the device, watches FPS, steps down / up, and lets
--   a player override it. Every change is REVERSIBLE: nothing is deleted, originals are remembered, High/Ultra = today's look.
-- Owner: Dev 1 (Ace). Depends on: nothing else (finds lights / emitters / Lighting effects by class, so no model tags needed).
-- Override: set the LocalPlayer attribute "DF_GfxTier" to Auto / Ultra / High / Medium / Low / UltraLow (a Settings button can do this later).
-- 2026-12-12 polish (docs/38 §3.1-3.2): thresholds follow the device's frame cap, stutter counts, severe drops take 2 steps,
--   the start tier reads the player's Roblox graphics slider, and the settled tier is remembered for the session.
--   Debug attributes: DF_GfxFps, DF_GfxLow1, DF_GfxCap, DF_GfxSettled.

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
-- fine / medium = show parts tagged DF_GfxFine / DF_GfxMedium (decoration only, tagged in Studio, docs/38 §3.3);
-- propShadows = tagged parts keep their shadows
local SETTINGS = {
	Ultra = { lights = math.huge, particles = 1, beams = true, fx = { SunRays = true, DepthOfField = true, Bloom = true }, shadows = true, clouds = true, deco = true, far = nil, fine = true, medium = true, propShadows = true },
	High = { lights = math.huge, particles = 1, beams = true, fx = { SunRays = true, DepthOfField = true, Bloom = true }, shadows = true, clouds = true, deco = true, far = nil, fine = true, medium = true, propShadows = true },
	Medium = { lights = 80, particles = 0.6, beams = true, fx = { Bloom = true }, shadows = true, clouds = true, deco = true, far = 700, fine = true, medium = true, propShadows = false },
	Low = { lights = 40, particles = 0.35, beams = true, fx = {}, shadows = true, clouds = false, deco = false, far = 500, fine = false, medium = true, propShadows = false },
	UltraLow = { lights = 25, particles = 0.15, beams = false, fx = {}, shadows = false, clouds = false, deco = false, far = 400, fine = false, medium = false, propShadows = false },
}
local CollectionService = game:GetService("CollectionService")
local DETAIL_TAGS = { DF_GfxFine = "fine", DF_GfxMedium = "medium" }
-- [part] = original values; every change is local to this client and restored exactly when the tier goes back up
local detail: { [BasePart]: { kind: string, collide: boolean, shadow: boolean } } = {}
local AUTO_CEILING = 2 -- auto never climbs above High (Ultra only by player choice)
local WINDOW_SECONDS = 8
-- thresholds are fractions of the device's frame cap (docs/38 P1): a player capped at 30 fps is NOT a slow device.
-- With the usual 60 cap these give the old numbers (45 down, 55 up).
local DOWN_RATIO = 0.75
local UP_RATIO = 0.92
local SEVERE_RATIO = 0.5 -- under half the cap: two steps at once (docs/38 P4)
local CAPS = { 30, 40, 48, 60 } -- common frame caps (Roblox FPS setting, battery modes)
local HITCH_SECONDS = 0.05 -- a frame longer than this is a visible stutter (docs/38 P2)
local HITCH_BAD_PCT = 3 -- more than this % of hitch frames in a window counts as a bad window
local HITCH_GOOD_PCT = 1 -- stepping up also needs fewer than this
local SETTLE_SECONDS = 120 -- a tier that held this long is remembered for the session (respawns start there)
local STEP_UP_WINDOWS = 4 -- 4 x 8 s = 30 s of good FPS before stepping up
-- memory guard (docs/38 §3.4), touch devices only: above this the tier steps down once and auto stops climbing for a while.
-- 1400 MB is a first guess: tune it with real phones (telemetry, §3.6).
local MEMORY_SOFT_MB = 1400
local MEMORY_CHECK_SECONDS = 10
local MEMORY_HOLD_SECONDS = 300
local memoryHoldUntil = 0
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

-- show / hide one tagged decoration part for the current tier (LocalTransparencyModifier: never reparented, so streaming
-- and other scripts are not disturbed); its decals / textures / surface signs follow it
local function applyDetail(part: BasePart)
	local info = detail[part]
	if not info then
		return
	end
	local s = SETTINGS[TIERS[tierIndex]]
	local show = if info.kind == "fine" then s.fine else s.medium
	part.LocalTransparencyModifier = if show then 0 else 1
	part.CanCollide = info.collide and show
	part.CastShadow = info.shadow and s.propShadows
	for _, d in part:GetChildren() do
		if d:IsA("Decal") then
			d.LocalTransparencyModifier = if show then 0 else 1
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			d.Enabled = show
		end
	end
end

local function trackDetail(inst: Instance, kind: string)
	if inst:IsA("BasePart") and detail[inst] == nil then
		detail[inst] = { kind = kind, collide = inst.CanCollide, shadow = inst.CastShadow }
		applyDetail(inst)
	end
end

local function applyTier(index: number)
	tierIndex = index
	local name = TIERS[index]
	local s = SETTINGS[name]
	for part in detail do
		applyDetail(part)
	end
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

-- start guess (docs/38 P3); the FPS monitor still corrects it. Order: this session's settled tier, the player's own
-- Roblox graphics slider, then the platform (a big touch screen is a tablet: Medium; a phone: Low; else High).
local function guessStartTier(): number
	local settled = player:GetAttribute("DF_GfxSettled")
	if type(settled) == "string" and table.find(TIERS, settled) then
		return table.find(TIERS, settled) :: number
	end
	local level: number? = nil
	-- not in Studio: there the slider is the editor's own setting, and teammates testing would always start low
	if not RunService:IsStudio() then
		pcall(function()
			local q = UserSettings():GetService("UserGameSettings").SavedQualityLevel
			if q ~= Enum.SavedQualitySetting.Automatic then
				level = q.Value -- QualityLevel1..10 have Value 1..10
			end
		end)
	end
	if level then
		return if level <= 3 then 4 elseif level <= 6 then 3 else 2
	end
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if touchOnly then
		local size = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.zero
		return if math.min(size.X, size.Y) >= 700 then 3 else 4
	end
	return 2
end

-- window statistics from the frame times: average fps, 1%-low fps, % of hitch frames, and the frame cap if the device
-- is clearly locked to one (steady frames sitting on 30 / 40 / 48 / 60)
local function windowStats(times: { number }, total: number)
	local n = #times
	local avg = n / total
	local sorted = table.clone(times)
	table.sort(sorted)
	local median = sorted[math.max(1, math.floor(n * 0.5))]
	local p95 = sorted[math.max(1, math.floor(n * 0.95))]
	local p99 = sorted[math.max(1, math.floor(n * 0.99))]
	local hitches = 0
	for _, t in times do
		if t > HITCH_SECONDS then
			hitches += 1
		end
	end
	local cap: number? = nil
	if p95 < median * 1.25 then
		for _, c in CAPS do
			if math.abs(avg - c) <= 2 then
				cap = c
			end
		end
	end
	return avg, 1 / p99, hitches / n * 100, cap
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
	-- tagged decoration: follow it as it streams in / out
	for tagName, kind in DETAIL_TAGS do
		for _, inst in CollectionService:GetTagged(tagName) do
			trackDetail(inst, kind)
		end
		CollectionService:GetInstanceAddedSignal(tagName):Connect(function(inst)
			trackDetail(inst, kind)
		end)
		CollectionService:GetInstanceRemovedSignal(tagName):Connect(function(inst)
			detail[inst :: BasePart] = nil
		end)
	end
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

	-- memory guard: phones run out of memory before they run out of frames
	-- (not in Studio: the Device Simulator reports touch but Studio itself uses ~3 GB, which would always trip it)
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not RunService:IsStudio() then
		task.spawn(function()
			local Stats = game:GetService("Stats")
			while true do
				task.wait(MEMORY_CHECK_SECONDS)
				local mb = Stats:GetTotalMemoryUsageMb()
				player:SetAttribute("DF_GfxMemMb", math.floor(mb))
				if autoMode and mb > MEMORY_SOFT_MB and tierIndex < #TIERS and os.clock() >= memoryHoldUntil then
					memoryHoldUntil = os.clock() + MEMORY_HOLD_SECONDS
					lastChange = os.clock()
					log(string.format("memory %.0f MB: stepping DOWN, no step-up for %d s", mb, MEMORY_HOLD_SECONDS))
					applyTier(tierIndex + 1)
				end
			end
		end)
	end

	-- FPS monitor: rolling windows of frame times; at most one step per MIN_SECONDS_BETWEEN_STEPS (a severe drop takes two);
	-- never fights a player override. Thresholds follow the device's frame cap (docs/38 P1-P4).
	local acc = 0
	local times: { number } = {}
	local cap = 60
	local capVotes = 0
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
		table.insert(times, dt)
		if acc < WINDOW_SECONDS then
			return
		end
		local fps, low1, hitchPct, seenCap = windowStats(times, acc)
		local entry = stats[TIERS[tierIndex]] or { seconds = 0, frames = 0 }
		entry.seconds += acc
		entry.frames += #times
		stats[TIERS[tierIndex]] = entry
		acc = 0
		table.clear(times)
		-- a cap must show up in 2 windows in a row before it is trusted; running clearly above it clears it again
		if seenCap and seenCap < 60 then
			capVotes += 1
			if capVotes >= 2 then
				cap = seenCap
			end
		else
			capVotes = 0
			if fps > cap + 5 then
				cap = 60
			end
		end
		player:SetAttribute("DF_GfxFps", math.floor(fps))
		player:SetAttribute("DF_GfxLow1", math.floor(low1))
		player:SetAttribute("DF_GfxCap", cap)
		local focused = true
		pcall(function()
			focused = UserInputService.WindowFocused
		end)
		if not autoMode or not focused or os.clock() - readyAt < WARMUP_SECONDS then
			goodWindows = 0
			return
		end
		local sinceChange = os.clock() - lastChange
		if autoMode and sinceChange >= SETTLE_SECONDS and player:GetAttribute("DF_GfxSettled") ~= TIERS[tierIndex] then
			player:SetAttribute("DF_GfxSettled", TIERS[tierIndex])
		end
		local bad = fps < cap * DOWN_RATIO or hitchPct > HITCH_BAD_PCT
		local good = fps > cap * UP_RATIO and hitchPct < HITCH_GOOD_PCT
		if bad and tierIndex < #TIERS and sinceChange >= MIN_SECONDS_BETWEEN_STEPS then
			goodWindows = 0
			lastChange = os.clock()
			local steps = if fps < cap * SEVERE_RATIO then 2 else 1
			log(string.format("%.0f fps (1%%-low %.0f, %.1f%% hitches, cap %d): stepping DOWN %d", fps, low1, hitchPct, cap, steps))
			applyTier(math.min(#TIERS, tierIndex + steps))
		elseif good and tierIndex > AUTO_CEILING and os.clock() >= memoryHoldUntil then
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
