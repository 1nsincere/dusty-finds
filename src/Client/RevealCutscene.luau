-- RevealCutscene.luau (StarterPlayerScripts.Client.RevealCutscene)
-- Purpose: the cinematic end-of-box reveal for Relic / Mythic / Secret finds (Ace, 2026-12-04: "make it well made").
--   1. In your shop: the camera leaves you, glides to the crate on your delivery pallet, the crate rattles and leaks light,
--      and the camera dives into the gap (white-out).
--   2. The reveal stage: a dark vault far above the town (built locally, nobody else sees it). One pedestal + sealed case per
--      special find, lined up. Each case does the CLIMB: it starts glowing Epic purple and cracks one step higher at a time
--      (Epic -> Legendary -> Relic -> Mythic -> Secret), each crack with its own colour, sound and a hard camera cut. It stops at
--      the real rarity (never a fake-out). A Secret kills every light, a heartbeat in the dark, then a black-and-white glitch.
--   3. The reveal: hit-stop, flash, the case blows apart, the item rises turning in a light pillar while the camera does a
--      dolly zoom, and the name slams in. Several finds: lowest first, Secret last, then a wide hero shot of them all.
--   4. Back out of the crate to your shop.
-- First-ever pull of an item = the full version; repeats = a ~3 s short version. 4+ finds in one box: short versions.
-- Film look: letterbox bars, colour grade, depth of field, bloom, handheld sway; Reduce effects = no shake / sway / strobe,
-- softer flashes, shorter holds. Low-end devices: fewer particles, no shadows / depth of field. Hold anywhere to skip.
-- A guard ALWAYS gives back the camera, HUD, controls, music and lighting, even if something errors or you respawn.
-- Client only, no remotes: the server already rolled the items; this only decides how they are shown.
-- Owner: Dev 1 (Ace) with Claude. Depends on: Shared.Config.Items, Shared.Config.Sounds (CUTSCENE), UiTheme (rarity colours),
-- ItemVfx (the item's own aura), ReplicatedStorage.Assets.Items / UnboxCrates / Boxes, Workspace.Plots (DeliveryPoint, Floor).
-- API: RevealCutscene.Play(finds, opts) -> "done" | "skip" | "busy" | "error"
--   finds = { { itemId: string, rarity: string?, name: string?, isNew: boolean? } }
--   opts  = { crate: string? (UnboxCrates model name), anchor: CFrame? (pallet top, LookVector = into the shop), reduce: boolean? }

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local SoundsConfig = require(Shared.Config:WaitForChild("Sounds"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))
local ItemVfx = nil
do
	local ok, mod = pcall(function()
		return require(script.Parent:WaitForChild("ItemVfx", 5) :: ModuleScript)
	end)
	ItemVfx = if ok then mod else nil
end

local RevealCutscene = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local LADDER = { "Epic", "Legendary", "Relic", "Mythic", "Secret" }
local RANK: { [string]: number } = {}
for i, r in LADDER do
	RANK[r] = i
end
local STAGE = Vector3.new(0, 3200, 0) -- the vault floor centre: far above the town, out of everyone's view
local UP = Vector3.new(0, 1, 0)
local SKIP = "__DF_REVEAL_SKIP__" -- error value that unwinds the timeline when the player holds to skip
local HOLD_TO_SKIP = 0.85 -- seconds of holding
local FX = { -- the Blender light sprites (tools/blender/unbox_vfx.py), same ids as UnboxingKit
	glow = "rbxassetid://93831669035461",
	flare = "rbxassetid://111849707739506",
	star = "rbxassetid://70480965980346",
	ring = "rbxassetid://119128261946876",
	bokeh = "rbxassetid://85365306515317",
	ember = "rbxassetid://85800166901274",
	vignette = "rbxassetid://114364691516249",
}
local FONT_TITLE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local FONT_TEXT = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold)
local WHITE = Color3.new(1, 1, 1)
local WARM = Color3.fromRGB(255, 238, 214)
local GOLD = Color3.fromRGB(168, 126, 60)
local GOLD_DARK = Color3.fromRGB(128, 96, 52)
local CASE_DARK = Color3.fromRGB(36, 30, 42)

local player = Players.LocalPlayer
local playing = false

local function log(...)
	if DEBUG then
		print("[RevealCutscene]", ...)
	end
end

-- Studio only: the current beat as an attribute on the local player, so a test can wait for a moment and screenshot it
-- (a test can also set the attribute DF_RevealPauseAt = a beat name: the timeline waits there until it is cleared)
local function phase(name: string)
	if DEBUG then
		player:SetAttribute("DF_RevealPhase", name)
		if name ~= "" and player:GetAttribute("DF_RevealPauseAt") == name then
			while player:GetAttribute("DF_RevealPauseAt") == name do
				task.wait(0.1)
			end
		end
	end
end

-- ===== small helpers =====

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function tween(o: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(o, TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function ease(a: number, style: Enum.EasingStyle, dir: Enum.EasingDirection): number
	return TweenService:GetValue(math.clamp(a, 0, 1), style, dir)
end

local function bezier(p0: Vector3, p1: Vector3, p2: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u) + p1 * (2 * u * t) + p2 * (t * t)
end

local function rarityColor(rarity: string): Color3
	return UiTheme.rarityColor(rarity)
end

local function lighten(c: Color3, k: number): Color3
	return c:Lerp(WHITE, k)
end

local function spaced(s: string): string
	return (string.gsub(string.upper(s), ".", "%0 ")):sub(1, -2)
end

local function part(props: { [string]: any }, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- a cylinder standing upright (Roblox cylinders run along X)
local function disc(centre: Vector3, diameter: number, height: number, props: { [string]: any }, parent: Instance?): Part
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = CFrame.new(centre) * CFrame.Angles(0, 0, math.rad(90))
	return part(props, parent)
end

local function lowEndDevice(): boolean
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	if ok and level ~= Enum.SavedQualitySetting.Automatic then
		return level.Value <= 4
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- my plot's delivery pallet: the top centre, facing into the shop
local function findPallet(): CFrame?
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local point = plot:FindFirstChild("DeliveryPoint")
			if point and point:IsA("BasePart") then
				local top = point.Position + Vector3.new(0, point.Size.Y / 2, 0)
				local floor = plot:FindFirstChild("Floor")
				local inward = if floor and floor:IsA("BasePart") then (floor.Position - point.Position) * Vector3.new(1, 0, 1) else point.CFrame.LookVector * Vector3.new(1, 0, 1)
				if inward.Magnitude < 0.01 then
					inward = Vector3.new(0, 0, 1)
				end
				return CFrame.lookAt(top, top + inward.Unit)
			end
		end
	end
	return nil
end

-- ===== the cutscene =====

function RevealCutscene.IsPlaying(): boolean
	return playing
end

function RevealCutscene.Play(findsIn: { any }, optsIn: { [string]: any }?): string
	if playing then
		return "busy"
	end
	local opts = optsIn or {}
	if #findsIn == 0 then
		return "done"
	end
	playing = true

	-- lowest first, Secret last (stable for equal rarities)
	local finds = {}
	for i, f in findsIn do
		local def = Items[f.itemId]
		table.insert(finds, {
			itemId = f.itemId,
			rarity = f.rarity or (def and def.rarity) or "Relic",
			name = f.name or (def and def.name) or f.itemId,
			isNew = f.isNew == true,
			order = i,
		})
	end
	table.sort(finds, function(a, b)
		local ra, rb = RANK[a.rarity] or 3, RANK[b.rarity] or 3
		if ra ~= rb then
			return ra < rb
		end
		return a.order < b.order
	end)
	local n = #finds
	local fast = n >= 4 -- a big haul: every find gets the short version
	local reduce = opts.reduce == true
	local low = lowEndDevice()
	local HOLD = if reduce then 0.65 else 1 -- Reduce effects: shorter holds

	local camera = workspace.CurrentCamera
	local S: { [string]: any } = {
		conns = {},
		updaters = {},
		sounds = {},
		hidden = {},
		restoreProps = {},
		boxesHidden = {},
	}
	local skipped = false

	-- ---------- timeline ----------
	local function beat(t: number)
		local t0 = os.clock()
		repeat
			RunService.Heartbeat:Wait()
			if skipped then
				error(SKIP, 0)
			end
		until os.clock() - t0 >= t * HOLD
	end
	local function onFrame(fn: (number, number) -> boolean?)
		table.insert(S.updaters, fn)
	end

	-- ---------- sound ----------
	local sfxGroup = SoundService:FindFirstChild("DF_sfx")
	local rng = Random.new()
	local function play(name: string, volumeScale: number?): Sound?
		local cfg = SoundsConfig.CUTSCENE and SoundsConfig.CUTSCENE[name]
		if not cfg then
			return nil
		end
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. tostring(cfg.id)
		s.Volume = (cfg.volume or 0.6) * (volumeScale or 1)
		s.Looped = cfg.looped == true
		if cfg.pitch then
			s.PlaybackSpeed = rng:NextNumber(cfg.pitch[1], cfg.pitch[2])
		end
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			s.SoundGroup = sfxGroup
		end
		s.Parent = SoundService
		S.sounds[s] = true
		s:Play()
		if cfg.stopAfter then
			task.delay(cfg.stopAfter, function()
				if s.Parent then
					tween(s, 0.6, { Volume = 0 })
					task.delay(0.65, function()
						S.sounds[s] = nil
						s:Destroy()
					end)
				end
			end)
		elseif not s.Looped then
			s.Ended:Once(function()
				S.sounds[s] = nil
				s:Destroy()
			end)
		end
		return s
	end
	local function fadeSound(s: Sound?, seconds: number)
		if s and s.Parent then
			tween(s, seconds, { Volume = 0 })
			task.delay(seconds + 0.05, function()
				S.sounds[s] = nil
				s:Destroy()
			end)
		end
	end

	-- ---------- screen (film overlay) ----------
	local gui = new("ScreenGui", {
		Name = "RevealCutscene",
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ResetOnSpawn = false,
		DisplayOrder = 760, -- over the unboxing show (700) and the HUD
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	S.gui = gui
	local vignette = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = FX.vignette, ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1, ZIndex = 2,
	}, gui)
	local tint = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3 }, gui)
	local glitchLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4, ClipsDescendants = true }, gui)
	local barTop = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 20 }, gui)
	local barBottom = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 20 }, gui)
	local counter = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.055), Size = UDim2.fromScale(0.6, 0.035),
		BackgroundTransparency = 1, FontFace = FONT_TEXT, TextScaled = true, TextColor3 = WARM, TextTransparency = 1, Text = "", ZIndex = 21,
	}, gui)
	local skipPill = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.975, 0.945), Size = UDim2.fromScale(0.13, 0.04),
		BackgroundTransparency = 1, ZIndex = 21,
	}, gui)
	new("UIAspectRatioConstraint", { AspectRatio = 4.2 }, skipPill)
	local skipText = new("TextLabel", {
		Size = UDim2.fromScale(1, 0.7), BackgroundTransparency = 1, FontFace = FONT_TEXT, TextScaled = true,
		TextColor3 = WARM, TextTransparency = 1, Text = "HOLD TO SKIP", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 21,
	}, skipPill)
	local skipTrack = new("Frame", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = WARM, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 21,
	}, skipPill)
	local skipFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 22 }, skipTrack)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 40 }, gui)
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 41 }, gui)
	S.black = black

	local function barsIn(seconds: number)
		tween(barTop, seconds, { Size = UDim2.new(1, 0, 0.11, 0) }, Enum.EasingStyle.Quint)
		tween(barBottom, seconds, { Size = UDim2.new(1, 0, 0.11, 0) }, Enum.EasingStyle.Quint)
		tween(vignette, seconds, { ImageTransparency = 0.25 })
	end
	local function barsOut(seconds: number)
		tween(barTop, seconds, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tween(barBottom, seconds, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tween(vignette, seconds, { ImageTransparency = 1 })
		tween(counter, seconds * 0.6, { TextTransparency = 1 })
		tween(skipText, seconds * 0.6, { TextTransparency = 1 })
		tween(skipTrack, seconds * 0.6, { BackgroundTransparency = 1 })
	end
	-- a screen flash: white by default; Reduce effects keeps it soft
	local function flashScreen(color: Color3, peak: number, fadeSeconds: number)
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = if reduce then math.max(peak, 0.55) else peak
		tween(flash, fadeSeconds, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end
	local function tintPulse(color: Color3, peak: number, fadeSeconds: number)
		tint.BackgroundColor3 = color
		tint.BackgroundTransparency = if reduce then math.max(peak, 0.85) else peak
		tween(tint, fadeSeconds, { BackgroundTransparency = 1 })
	end
	local function setCounter(text: string)
		counter.Text = text
		counter.TextTransparency = 1
		tween(counter, 0.4, { TextTransparency = 0.15 })
	end

	-- ---------- lighting (film grade) ----------
	local grade = new("ColorCorrectionEffect", { Name = "DF_RevealGrade", Contrast = 0, Saturation = 0, Brightness = 0, TintColor = WHITE }, Lighting)
	S.grade = grade
	local function remember(inst: Instance?, props: { string })
		if not inst then
			return
		end
		local saved = {}
		for _, k in props do
			saved[k] = (inst :: any)[k]
		end
		table.insert(S.restoreProps, { inst = inst, saved = saved })
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local bloomSaved = bloom and { Intensity = bloom.Intensity, Threshold = bloom.Threshold, Size = bloom.Size } or nil
	remember(bloom, { "Enabled", "Intensity", "Size", "Threshold" })
	if not low then
		remember(dof, { "Enabled", "FarIntensity", "NearIntensity", "FocusDistance", "InFocusRadius" })
	end
	local function filmLook(on: boolean)
		if bloom then
			bloom.Enabled = true
			bloom.Intensity = if on then math.max(bloomSaved.Intensity or 0.4, 0.55) else bloomSaved.Intensity
			bloom.Threshold = if on then math.min(bloomSaved.Threshold or 1, 0.95) else bloomSaved.Threshold
			bloom.Size = if on then 30 else bloomSaved.Size
		end
		if dof and not low and on then
			dof.Enabled = true
			dof.FarIntensity = 0.32
			dof.NearIntensity = 0.15
			dof.InFocusRadius = 6
		end
		tween(grade, 0.8, { Contrast = if on then 0.14 else 0, Saturation = if on then 0.08 else 0 })
	end

	-- ---------- HUD, chat, controls, music ----------
	local playerGui = player:WaitForChild("PlayerGui")
	local function hideScreen(g: Instance)
		if g == gui or not g:IsA("ScreenGui") then
			return
		end
		if g.Enabled then
			S.hidden[g] = true
			g.Enabled = false
		end
		table.insert(S.conns, g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if playing and g.Enabled and S.hidingHud then
				S.hidden[g] = true
				g.Enabled = false
			end
		end))
	end
	S.hidingHud = true
	for _, g in playerGui:GetChildren() do
		hideScreen(g)
	end
	table.insert(S.conns, playerGui.ChildAdded:Connect(function(g)
		task.defer(hideScreen, g)
	end))
	S.core = {}
	for _, t in { Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health } do
		local ok, on = pcall(function()
			return StarterGui:GetCoreGuiEnabled(t)
		end)
		if ok then
			S.core[t] = on
			pcall(function()
				StarterGui:SetCoreGuiEnabled(t, false)
			end)
		end
	end
	pcall(function()
		local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 2) :: ModuleScript) :: any
		S.controls = pm:GetControls()
		S.controls:Disable()
	end)
	S.duck = {}
	for _, name in { "DF_music", "DF_ambience" } do
		local g = SoundService:FindFirstChild(name)
		if g and g:IsA("SoundGroup") then
			S.duck[g] = g.Volume
			tween(g, 0.9, { Volume = g.Volume * 0.12 })
		end
	end

	-- ---------- camera rig ----------
	S.camType = camera.CameraType
	S.camSubject = camera.CameraSubject
	S.camFov = camera.FieldOfView
	S.camStart = camera.CFrame
	local rig = { eye = camera.CFrame.Position, target = camera.CFrame.Position + camera.CFrame.LookVector * 12, fov = camera.FieldOfView, roll = 0 }
	local shot: { [string]: any }? = nil
	local handheld = if reduce then 0 else 1
	local shake = 0
	local fovKick = 0
	local freeze = false
	local function copyRig(r)
		return { eye = r.eye, target = r.target, fov = r.fov, roll = r.roll or 0 }
	end
	-- run a camera move: fn(alpha 0..1 after easing) -> eye, target, fov, roll?
	local function runShot(fn: (number) -> (Vector3, Vector3, number, number?), seconds: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
		shot = { fn = fn, t0 = os.clock(), dur = math.max(seconds * HOLD, 1e-3), style = style or Enum.EasingStyle.Sine, dir = dir or Enum.EasingDirection.InOut }
	end
	local function moveTo(to, seconds: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, via: Vector3?)
		local from = copyRig(rig)
		runShot(function(e)
			local eye = if via then bezier(from.eye, via, to.eye, e) else from.eye:Lerp(to.eye, e)
			return eye, from.target:Lerp(to.target, e), lerp(from.fov, to.fov, e), lerp(from.roll, to.roll or 0, e)
		end, seconds, style, dir)
	end
	local function cutTo(to)
		shot = nil
		rig = copyRig(to)
	end
	local function punch(fov: number, shakeAmount: number)
		if reduce then
			return
		end
		fovKick += fov
		shake = math.max(shake, shakeAmount)
	end

	-- the local character hides during the shop shots (it stands right at the pallet)
	local function setCharacterHidden(hidden: boolean)
		local char = player.Character
		if not char then
			return
		end
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = if hidden then 1 else 0
			elseif hidden and (d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")) and (d :: any).Enabled then
				-- name tag / aura: its own controller may switch it back on, so it is switched off again every frame
				(d :: any).Enabled = false
				S.boxesHidden[d] = "enabled"
			end
		end
	end

	local seed = rng:NextNumber(0, 100)
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("DF_RevealCam", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local now = os.clock()
		if camera.CameraType ~= Enum.CameraType.Scriptable then -- another script took the camera back mid-scene: keep it
			camera.CameraType = Enum.CameraType.Scriptable
		end
		if shot then
			local a = (now - shot.t0) / shot.dur
			local e = ease(a, shot.style, shot.dir)
			local eye, target, fov, roll = shot.fn(e)
			rig.eye, rig.target, rig.fov, rig.roll = eye, target, fov, roll or 0
			if a >= 1 then
				shot = nil
			end
		end
		-- handheld sway: slow 3D noise, a little roll
		local hx = math.noise(now * 0.42, seed, 0.1) * 0.09 * handheld
		local hy = math.noise(seed, now * 0.37, 0.7) * 0.07 * handheld
		local hr = math.noise(now * 0.3, 1.7, seed) * 0.012 * handheld
		shake *= math.exp(-dt * 7.5)
		fovKick *= math.exp(-dt * 6)
		local s = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * shake
		local look = CFrame.lookAt(rig.eye, rig.target)
		local eye = rig.eye + look.RightVector * hx + look.UpVector * hy + s
		camera.CFrame = CFrame.lookAt(eye, rig.target + s * 0.5) * CFrame.Angles(0, 0, (rig.roll or 0) + hr)
		camera.FieldOfView = math.clamp(rig.fov + fovKick, 8, 110)
		if dof and not low and S.filmOn then
			dof.FocusDistance = (rig.target - rig.eye).Magnitude
		end
		if S.hideChar then
			setCharacterHidden(true)
		end
		-- the default camera fades out whatever stands between it and the character (the crate, in the shop shots): keep it shown
		if S.crateParts then
			for _, p in S.crateParts do
				p.LocalTransparencyModifier = 0
			end
		end
	end)
	S.camBound = true

	table.insert(S.conns, RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local step = if freeze then 0 else dt
		local keep = {}
		for _, fn in S.updaters do
			local ok, res = pcall(fn, step, now)
			if ok and res ~= false then
				table.insert(keep, fn)
			end
		end
		S.updaters = keep
	end))

	-- ---------- hold to skip ----------
	local presses: { [any]: boolean } = {}
	local holdT = 0
	local started = os.clock()
	local function isPress(input: InputObject): boolean
		local t = input.UserInputType
		return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonA
	end
	table.insert(S.conns, UserInputService.InputBegan:Connect(function(input)
		if isPress(input) then
			presses[input] = true
		end
	end))
	table.insert(S.conns, UserInputService.InputEnded:Connect(function(input)
		presses[input] = nil
	end))
	table.insert(S.conns, RunService.Heartbeat:Connect(function(dt)
		if os.clock() - started < 0.6 then
			return
		end
		if skipText.TextTransparency > 0.99 and not S.outro then
			tween(skipText, 0.5, { TextTransparency = 0.45 })
			tween(skipTrack, 0.5, { BackgroundTransparency = 0.75 })
		end
		if next(presses) and not S.outro then
			holdT += dt
		else
			holdT = math.max(0, holdT - dt * 3)
		end
		skipFill.Size = UDim2.fromScale(math.clamp(holdT / HOLD_TO_SKIP, 0, 1), 1)
		if holdT >= HOLD_TO_SKIP and not skipped then
			skipped = true
		end
	end))
	-- respawning mid-cutscene: stop cleanly (the guard gives everything back)
	table.insert(S.conns, player.CharacterRemoving:Connect(function()
		skipped = true
	end))

	-- ---------- the shop crate ----------
	local root = new("Folder", { Name = "DF_RevealLocal" }, workspace) -- client-made: only this player has it
	S.root = root
	local function spawnCrate(anchor: CFrame)
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local name = opts.crate or ""
		local template = assets and ((assets:FindFirstChild("UnboxCrates") and assets.UnboxCrates:FindFirstChild(name)) or (assets:FindFirstChild("Boxes") and assets.Boxes:FindFirstChild(name)))
		local model: Model
		if template and template:IsA("Model") then
			model = template:Clone()
		else
			model = Instance.new("Model")
			part({ Size = Vector3.new(2.2, 1.6, 2.2), Color = Color3.fromRGB(196, 150, 96), Material = Enum.Material.Cardboard }, model)
		end
		local lids = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				local n = p.Name
				if n:find("Lid_", 1, true) or n:find("Flap", 1, true) or n:find("Prop_", 1, true) then
					table.insert(lids, p)
				end
			end
		end
		local bcf, size = model:GetBoundingBox()
		local rel = bcf:ToObjectSpace(model:GetPivot())
		local centreCF = (anchor * CFrame.Angles(0, math.pi, 0)) + Vector3.new(0, size.Y / 2, 0) -- model front (+Z) faces into the shop
		model:PivotTo(centreCF * rel)
		model.Parent = root
		local homes = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				homes[p] = p.CFrame
			end
		end
		local base = centreCF.Position - Vector3.new(0, size.Y / 2, 0)
		-- the light sits at the lid line (the lowest edge of the lid / flap parts), so it never hovers once the lid is gone
		local glowY = size.Y * 0.86
		if #lids > 0 then
			local lowest = math.huge
			for _, p in lids do
				if not p.Name:find("Prop_", 1, true) then
					lowest = math.min(lowest, p.Position.Y - p.Size.Y / 2)
				end
			end
			if lowest < math.huge then
				glowY = math.clamp(lowest - base.Y - 0.04, size.Y * 0.4, size.Y * 0.95)
			end
		end
		local glow = part({
			Name = "Glow", Size = Vector3.new(size.X * 0.8, 0.06, size.Z * 0.8), CFrame = centreCF.Rotation + base + Vector3.new(0, glowY, 0),
			Material = Enum.Material.Neon, Color = rarityColor("Epic"), Transparency = 1,
		}, model)
		local light = new("PointLight", { Range = 12, Brightness = 0, Color = rarityColor("Epic"), Shadows = false }, glow)
		S.crateParts = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(S.crateParts, p)
			end
		end
		local crate = {
			model = model, centre = centreCF.Position, top = base + Vector3.new(0, size.Y, 0), size = size, cf = centreCF,
			rattle = 0, lift = 0, glow = glow, light = light,
		}
		onFrame(function(_dt, now)
			if not model.Parent then
				return false
			end
			local a = crate.rattle
			if a > 0 or crate.lift > 0 then
				local off = CFrame.new(math.noise(now * 21, 1) * a, math.abs(math.noise(now * 17, 2)) * a * 0.6, math.noise(now * 19, 3) * a)
					* CFrame.Angles(math.noise(now * 15, 4) * a * 0.25, 0, math.noise(now * 13, 5) * a * 0.25)
				local pivot = CFrame.new(base)
				for p, home in homes do
					local extra = if table.find(lids, p) then CFrame.new(0, crate.lift * (0.6 + 0.4 * math.abs(math.noise(now * 9, p.Size.X))), 0) else CFrame.new()
					p.CFrame = extra * pivot * off * pivot:Inverse() * home
				end
			end
			return true
		end)
		return crate
	end

	local function hideDeliveryBoxes()
		local boxes = workspace:FindFirstChild("MyBoxes")
		if not boxes then
			return
		end
		for _, d in boxes:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = 1
				S.boxesHidden[d] = "ltm"
			elseif (d:IsA("BillboardGui") or d:IsA("ProximityPrompt")) and d.Enabled then
				d.Enabled = false
				S.boxesHidden[d] = "enabled"
			end
		end
	end

	-- name tags, signs, chat bubbles and my aura would float in the shots (and camera-parented effects would follow the camera
	-- into the vault): switched off for the whole cutscene, switched back on by the guard
	local function hideClutter(near: Vector3)
		local function off(d: Instance)
			if (d:IsA("ParticleEmitter") or d:IsA("BillboardGui") or d:IsA("Trail") or d:IsA("Beam")) and (d :: any).Enabled then
				(d :: any).Enabled = false
				S.boxesHidden[d] = "enabled"
			end
		end
		for _, holder in { player.Character, camera } do
			if holder then
				for _, d in holder:GetDescendants() do
					off(d)
				end
			end
		end
		local plots = workspace:FindFirstChild("Plots")
		for _, plot in (if plots then plots:GetChildren() else {}) do
			if plot:GetAttribute("OwnerUserId") == player.UserId then
				for _, d in plot:GetDescendants() do
					if d:IsA("BillboardGui") then
						off(d)
					end
				end
			end
		end
		local shelf = workspace:FindFirstChild("ShelfItems")
		if shelf then
			for _, d in shelf:GetDescendants() do
				if d:IsA("BillboardGui") then
					local a = d.Adornee or d.Parent
					if a and a:IsA("BasePart") and (a.Position - near).Magnitude < 40 then
						off(d)
					end
				end
			end
		end
		local bubbles = game:GetService("TextChatService"):FindFirstChildOfClass("BubbleChatConfiguration")
		if bubbles and bubbles.Enabled then
			bubbles.Enabled = false
			S.boxesHidden[bubbles] = "enabled"
		end
	end

	-- ---------- the vault stage ----------
	local stage = new("Folder", { Name = "Stage" }, root)
	local tone = { color = rarityColor("Epic") } -- the current light colour of the stage (floor glow, motes)
	local W, H = 150, 64
	local wallColor = Color3.fromRGB(9, 7, 12)
	part({ Name = "Floor", Size = Vector3.new(W, 1, W), CFrame = CFrame.new(STAGE - Vector3.new(0, 0.5, 0)), Color = Color3.fromRGB(20, 16, 24), Material = Enum.Material.Marble, CastShadow = true }, stage)
	part({ Name = "Ceiling", Size = Vector3.new(W, 1, W), CFrame = CFrame.new(STAGE + Vector3.new(0, H, 0)), Color = wallColor, CastShadow = true }, stage)
	for _, d in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
		local size = if d.X ~= 0 then Vector3.new(1, H, W) else Vector3.new(W, H, 1)
		part({ Name = "Wall", Size = size, CFrame = CFrame.new(STAGE + d * (W / 2) + Vector3.new(0, H / 2, 0)), Color = wallColor, CastShadow = true }, stage)
	end
	-- a faint pool of coloured light on the floor under the row, and a soft back glow
	local floorGlow = disc(STAGE + Vector3.new(0, 0.03, 0), 34 + n * 6, 0.04, { Material = Enum.Material.Neon, Color = tone.color, Transparency = 0.93 }, stage)
	local backLight = part({ Name = "BackLight", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(STAGE + Vector3.new(0, 10, -18)) }, stage)
	local backPoint = new("PointLight", { Range = 40, Brightness = 0.6, Color = tone.color, Shadows = false }, backLight)
	-- floating dust in the light, and slow coloured motes rising
	local motesBox = part({ Name = "Motes", Size = Vector3.new(20 + n * 8, 10, 14), CFrame = CFrame.new(STAGE + Vector3.new(0, 5, 0)), Transparency = 1 }, stage)
	local dust = new("ParticleEmitter", {
		Texture = FX.bokeh, Rate = if low then 6 else 16, Lifetime = NumberRange.new(6, 10), Speed = NumberRange.new(0.1, 0.4),
		SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.12), NumberSequenceKeypoint.new(1, 0.06) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(WARM), RotSpeed = NumberRange.new(-20, 20),
	}, motesBox)
	local motes = new("ParticleEmitter", {
		Texture = FX.glow, Rate = if low then 4 else 10, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.4, 1.0),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25), Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.25), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		LightEmission = 1, LightInfluence = 0, Color = ColorSequence.new(tone.color),
	}, motesBox)
	local function setStageTone(color: Color3, seconds: number)
		tone.color = color
		tween(floorGlow, seconds, { Color = color })
		tween(backPoint, seconds, { Color = color })
		motes.Color = ColorSequence.new(lighten(color, 0.2))
	end

	-- pedestals + sealed cases, in a gentle arc facing the camera (+Z)
	local SPACING = 7.5
	local pedestals = {}
	local function buildPedestal(i: number)
		local x = (i - (n + 1) / 2) * SPACING
		local pos = STAGE + Vector3.new(x, 0, -math.abs(x) * 0.22)
		local model = new("Model", { Name = "Pedestal" .. i }, stage)
		disc(pos + Vector3.new(0, 0.25, 0), 4.4, 0.5, { Color = Color3.fromRGB(34, 29, 40), Material = Enum.Material.Marble }, model)
		disc(pos + Vector3.new(0, 0.5 + 0.8, 0), 3.2, 1.6, { Color = Color3.fromRGB(48, 41, 55), Material = Enum.Material.Marble }, model)
		disc(pos + Vector3.new(0, 2.1 + 0.18, 0), 3.9, 0.36, { Color = Color3.fromRGB(120, 92, 50), Material = Enum.Material.Metal }, model)
		local rim = disc(pos + Vector3.new(0, 2.1 + 0.37, 0), 3.95, 0.05, { Material = Enum.Material.Neon, Color = rarityColor("Epic"), Transparency = 0.35 }, model)
		-- a cover over the middle of the rim: only a thin edge of light shows, not a glowing plate
		disc(pos + Vector3.new(0, 2.1 + 0.39, 0), 3.72, 0.06, { Color = Color3.fromRGB(26, 22, 30), Material = Enum.Material.Metal }, model)
		local floorRing = disc(pos + Vector3.new(0, 0.04, 0), 6.5, 0.03, { Material = Enum.Material.Neon, Color = rarityColor("Epic"), Transparency = 0.8 }, model)
		local top = pos + Vector3.new(0, 2.46, 0)

		-- the spotlight from above-front, with a soft visible shaft
		local rigPos = pos + Vector3.new(0, 24, 7)
		local lamp = part({ Name = "Lamp", Size = Vector3.new(0.5, 0.5, 0.5), Transparency = 1, CFrame = CFrame.lookAt(rigPos, top) }, model)
		local spot = new("SpotLight", { Face = Enum.NormalId.Front, Angle = 34, Range = 45, Brightness = 0, Color = WARM, Shadows = not low }, lamp)
		local a0 = new("Attachment", {}, lamp)
		local floorAnchor = part({ Name = "ShaftEnd", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(pos + Vector3.new(0, 0.1, 0)) }, model)
		local a1 = new("Attachment", {}, floorAnchor)
		local shaft = new("Beam", {
			Attachment0 = a0, Attachment1 = a1, Width0 = 0.8, Width1 = 7, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
			Color = ColorSequence.new(WARM), Segments = 1, Enabled = false,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.97), NumberSequenceKeypoint.new(0.6, 0.9), NumberSequenceKeypoint.new(1, 0.96) }),
		}, lamp)

		-- the sealed case
		local s, bh = 2.1, 1.7
		local caseModel = new("Model", { Name = "Case" }, model)
		local caseParts = {}
		local neon = {}
		local function cp(props, isNeon: boolean?)
			local p = part(props, caseModel)
			table.insert(caseParts, p)
			if isNeon then
				table.insert(neon, p)
			end
			return p
		end
		local c = top + Vector3.new(0, bh / 2, 0)
		cp({ Name = "Body", Size = Vector3.new(s, bh, s), CFrame = CFrame.new(c), Color = CASE_DARK, Material = Enum.Material.Metal, CastShadow = true })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				cp({ Name = "Edge", Size = Vector3.new(0.16, bh, 0.16), CFrame = CFrame.new(c + Vector3.new(sx * s / 2, 0, sz * s / 2)), Color = GOLD, Material = Enum.Material.Metal })
			end
		end
		for _, sz in { -1, 1 } do
			cp({ Name = "Band", Size = Vector3.new(s + 0.16, 0.16, 0.16), CFrame = CFrame.new(top + Vector3.new(0, 0.08, sz * s / 2)), Color = GOLD, Material = Enum.Material.Metal })
			cp({ Name = "Band", Size = Vector3.new(0.16, 0.16, s + 0.16), CFrame = CFrame.new(top + Vector3.new(sz * s / 2, 0.08, 0)), Color = GOLD, Material = Enum.Material.Metal })
		end
		local seam = cp({ Name = "Seam", Size = Vector3.new(s + 0.02, 0.06, s + 0.02), CFrame = CFrame.new(top + Vector3.new(0, bh - 0.02, 0)), Material = Enum.Material.Neon, Color = rarityColor("Epic"), Transparency = 0.2 }, true)
		local lidY = top.Y + bh + 0.21
		local lid = cp({ Name = "Lid", Size = Vector3.new(s + 0.18, 0.42, s + 0.18), CFrame = CFrame.new(Vector3.new(c.X, lidY, c.Z)), Color = GOLD_DARK, Material = Enum.Material.Metal, CastShadow = true })
		cp({ Name = "LidTop", Size = Vector3.new(s - 0.5, 0.1, s - 0.5), CFrame = CFrame.new(Vector3.new(c.X, lidY + 0.25, c.Z)), Color = CASE_DARK, Material = Enum.Material.Metal })
		local emblem = cp({
			Name = "Emblem", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, 0.62, 0.62),
			CFrame = CFrame.new(Vector3.new(c.X, lidY + 0.32, c.Z)) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Neon, Color = rarityColor("Epic"),
		}, true)
		cp({
			Name = "Lock", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.66, 0.66),
			CFrame = CFrame.new(c + Vector3.new(0, 0.25, s / 2 + 0.05)) * CFrame.Angles(0, math.rad(90), 0), Color = GOLD, Material = Enum.Material.Metal,
		})
		cp({ Name = "Keyhole", Size = Vector3.new(0.1, 0.24, 0.04), CFrame = CFrame.new(c + Vector3.new(0, 0.22, s / 2 + 0.12)), Material = Enum.Material.Neon, Color = rarityColor("Epic") }, true)
		local inner = new("PointLight", { Range = 9, Brightness = 1.2, Color = rarityColor("Epic"), Shadows = false }, seam)
		local halo = new("BillboardGui", { Size = UDim2.fromScale(9, 9), LightInfluence = 0, AlwaysOnTop = false, Adornee = seam }, seam)
		local haloImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = FX.glow, ImageColor3 = rarityColor("Epic"), ImageTransparency = 0.75 }, halo)
		local homes = {}
		for _, p in caseParts do
			homes[p] = p.CFrame
		end
		local P = {
			index = i, pos = pos, top = top, centre = c, caseTop = Vector3.new(c.X, lidY + 0.3, c.Z), s = s, bh = bh,
			spot = spot, shaft = shaft, rim = rim, floorRing = floorRing, caseModel = caseModel, caseParts = caseParts, homes = homes,
			neon = neon, cracks = {}, inner = inner, haloImg = haloImg, lid = lid, rattle = 0, pulse = 0.6, color = rarityColor("Epic"),
			itemCentre = top + Vector3.new(0, 2.6, 0), model = model,
		}
		-- rattle + breathing light, every frame
		onFrame(function(dt, now)
			if not P.caseModel.Parent or P.opened then
				return not P.opened and P.caseModel.Parent ~= nil
			end
			local a = P.rattle
			local pivot = CFrame.new(top)
			local off = CFrame.new(math.noise(now * 23, i, 1) * a, math.abs(math.noise(now * 19, i, 2)) * a * 0.5, math.noise(now * 21, i, 3) * a)
				* CFrame.Angles(math.noise(now * 17, i, 4) * a * 0.3, math.noise(now * 11, i, 6) * a * 0.15, math.noise(now * 15, i, 5) * a * 0.3)
			local m = pivot * off * pivot:Inverse()
			for p, home in P.homes do
				p.CFrame = m * home
			end
			local breathe = 0.5 + 0.5 * math.sin(now * (2 + a * 60))
			P.inner.Brightness = P.pulse * 0.55 * (1 + breathe * 0.5)
			P.haloImg.ImageTransparency = math.clamp(0.88 - P.pulse * 0.12 - breathe * 0.05, 0.25, 1)
			return true
		end)
		return P
	end
	for i = 1, n do
		pedestals[i] = buildPedestal(i)
	end

	local function setCaseTone(P, color: Color3, seconds: number)
		P.color = color
		for _, p in P.neon do
			if seconds > 0 then
				tween(p, seconds, { Color = color })
			else
				p.Color = color
			end
		end
		for _, p in P.cracks do
			p.Color = color
		end
		tween(P.inner, seconds, { Color = color })
		tween(P.haloImg, seconds, { ImageColor3 = color })
		tween(P.rim, seconds, { Color = color })
		tween(P.floorRing, seconds, { Color = color })
	end

	-- a glowing crack spreads across one face of the case (segment by segment)
	local function addCrack(P, color: Color3, grow: number)
		local faces = {
			{ n = Vector3.new(0, 0, 1), u = Vector3.new(1, 0, 0), half = Vector2.new(P.s / 2, P.bh / 2) }, -- front
			{ n = Vector3.new(1, 0, 0), u = Vector3.new(0, 0, -1), half = Vector2.new(P.s / 2, P.bh / 2) }, -- right
			{ n = Vector3.new(-1, 0, 0), u = Vector3.new(0, 0, 1), half = Vector2.new(P.s / 2, P.bh / 2) }, -- left
		}
		local f = faces[rng:NextInteger(1, #faces)]
		local v = UP
		local origin = P.centre + f.n * (P.s / 2 + 0.012)
		local px, py = rng:NextNumber(-0.6, 0.6) * f.half.X, rng:NextNumber(-0.5, 0.6) * f.half.Y
		local ang = rng:NextNumber(0, math.pi * 2)
		local segs = rng:NextInteger(4, 7)
		for k = 1, segs do
			ang += rng:NextNumber(-0.9, 0.9)
			local len = rng:NextNumber(0.14, 0.32) * grow
			local nx = math.clamp(px + math.cos(ang) * len, -f.half.X * 0.95, f.half.X * 0.95)
			local ny = math.clamp(py + math.sin(ang) * len, -f.half.Y * 0.95, f.half.Y * 0.95)
			local a = origin + f.u * px + v * py
			local b = origin + f.u * nx + v * ny
			local d = b - a
			if d.Magnitude > 0.03 then
				local dirX = d.Unit
				local dirY = f.n:Cross(dirX)
				local p = part({
					Name = "Crack", Size = Vector3.new(d.Magnitude + 0.03, 0.045, 0.02), CFrame = CFrame.fromMatrix((a + b) / 2, dirX, dirY),
					Material = Enum.Material.Neon, Color = color, Transparency = 1,
				}, P.caseModel)
				table.insert(P.cracks, p)
				table.insert(P.caseParts, p)
				P.homes[p] = p.CFrame
				task.delay(k * 0.018, function()
					if p.Parent then
						p.Transparency = 0
					end
				end)
			end
			px, py = nx, ny
		end
	end

	-- a ring of light sweeps out across the floor
	local function shockwave(centre: Vector3, color: Color3, size: number, seconds: number)
		local ring = disc(centre + Vector3.new(0, 0.06, 0), 1, 0.04, { Material = Enum.Material.Neon, Color = color, Transparency = 0.15 }, stage)
		tween(ring, seconds, { Size = Vector3.new(0.04, size, size), Transparency = 1 }, Enum.EasingStyle.Quint)
		task.delay(seconds + 0.1, function()
			ring:Destroy()
		end)
	end

	local function burstAt(where: Vector3, color: Color3, count: number)
		local holder = part({ Name = "Burst", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(where) }, stage)
		local function emitter(props)
			return new("ParticleEmitter", props, holder)
		end
		local stars = emitter({
			Texture = FX.star, Rate = 0, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(6, 16), SpreadAngle = Vector2.new(180, 180),
			Drag = 3, Acceleration = Vector3.new(0, -4, 0), RotSpeed = NumberRange.new(-200, 200), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }), Color = ColorSequence.new(lighten(color, 0.35)),
		})
		local embers = emitter({
			Texture = FX.ember, Rate = 0, Lifetime = NumberRange.new(1, 2.2), Speed = NumberRange.new(3, 10), SpreadAngle = Vector2.new(180, 180),
			Drag = 2, Acceleration = Vector3.new(0, 2, 0), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) }), Color = ColorSequence.new(color),
		})
		local k = if low then 0.45 else 1
		stars:Emit(math.floor(count * k))
		embers:Emit(math.floor(count * 1.4 * k))
		task.delay(2.6, function()
			holder:Destroy()
		end)
	end

	-- the item model, scaled to fit, its centre at `centre`
	local function spawnItem(itemId: string, centre: Vector3)
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local folder = assets and assets:FindFirstChild("Items")
		local def = Items[itemId]
		local template = folder and (folder:FindFirstChild(def and def.model or itemId) or folder:FindFirstChild(itemId))
		local model: Model
		if template then
			local clone = template:Clone()
			if clone:IsA("Model") then
				model = clone
			else
				model = Instance.new("Model")
				clone.Parent = model
			end
		else
			model = Instance.new("Model")
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Material = Enum.Material.Neon, Color = WHITE }, model)
		end
		-- show it as it will look restored (same as the display shelf): loose parts in their sockets, dirt / rust / socket helpers gone
		local sockets, loose = model:FindFirstChild("Sockets"), model:FindFirstChild("LooseParts")
		if sockets and loose then
			for _, piece in loose:GetChildren() do
				local socket = sockets:FindFirstChild(piece.Name)
				if socket and socket:IsA("BasePart") and piece:IsA("BasePart") then
					piece.CFrame = socket.CFrame
					piece.Parent = model
				end
			end
		end
		for _, helper in { "Sockets", "LooseParts", "DirtSpots", "RustSpots" } do
			local h = model:FindFirstChild(helper)
			if h then
				h:Destroy()
			end
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			end
		end
		local _, size = model:GetBoundingBox()
		local biggest = math.max(size.X, size.Y, size.Z, 0.1)
		pcall(function()
			model:ScaleTo(model:GetScale() * (2.7 / biggest))
		end)
		local bcf = model:GetBoundingBox()
		local rel = bcf:ToObjectSpace(model:GetPivot())
		model.Parent = stage
		local function place(cf: CFrame)
			model:PivotTo(cf * rel)
		end
		place(CFrame.new(centre))
		if ItemVfx and ItemVfx.Attach then
			pcall(ItemVfx.Attach, model, itemId)
		end
		return model, place
	end

	-- ---------- the title card ----------
	local function showTitle(find)
		local color = rarityColor(find.rarity)
		local frame = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.875), Size = UDim2.fromScale(0.86, 0.24),
			BackgroundTransparency = 1, ZIndex = 30,
		}, gui)
		local scale = new("UIScale", { Scale = 1.3 }, frame)
		local label = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.02), Size = UDim2.fromScale(1, 0.17),
			BackgroundTransparency = 1, FontFace = FONT_TEXT, TextScaled = true, TextColor3 = lighten(color, 0.15), TextTransparency = 1,
			Text = "✦   " .. spaced(find.rarity) .. "   ✦", ZIndex = 31,
		}, frame)
		new("UITextSizeConstraint", { MaxTextSize = 26 }, label)
		local name = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1, 0.46),
			BackgroundTransparency = 1, FontFace = FONT_TITLE, TextScaled = true, TextColor3 = WHITE, TextTransparency = 1,
			Text = string.upper(find.name), ZIndex = 32,
		}, frame)
		new("UITextSizeConstraint", { MaxTextSize = 70 }, name)
		local stroke = new("UIStroke", { Thickness = 3, Color = Color3.fromRGB(14, 8, 10), Transparency = 1 }, name)
		new("UIGradient", {
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.55, WHITE), ColorSequenceKeypoint.new(1, lighten(color, 0.45)) }),
			Rotation = 90,
		}, name)
		local line = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.71), Size = UDim2.new(0, 0, 0, 2),
			BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 31,
		}, frame)
		new("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }),
		}, line)
		local stamp
		if find.isNew then
			stamp = new("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.fromScale(0.22, 0.16),
				BackgroundColor3 = color, BackgroundTransparency = 1, FontFace = FONT_TEXT, TextScaled = true,
				TextColor3 = Color3.fromRGB(20, 12, 10), TextTransparency = 1, Text = "NEW DISCOVERY", Rotation = -4, ZIndex = 33,
			}, frame)
			new("UICorner", { CornerRadius = UDim.new(0.3, 0) }, stamp)
			new("UIPadding", { PaddingLeft = UDim.new(0.08, 0), PaddingRight = UDim.new(0.08, 0), PaddingTop = UDim.new(0.12, 0), PaddingBottom = UDim.new(0.12, 0) }, stamp)
			new("UITextSizeConstraint", { MaxTextSize = 20 }, stamp)
		end
		-- slam in
		tween(scale, 0.38, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(name, 0.18, { TextTransparency = 0 })
		tween(stroke, 0.18, { Transparency = 0.15 })
		task.delay(0.12, function()
			tween(label, 0.35, { TextTransparency = 0 })
			tween(line, 0.55, { Size = UDim2.new(0.34, 0, 0, 2) }, Enum.EasingStyle.Quint)
		end)
		if stamp then
			local stampScale = new("UIScale", { Scale = 2 }, stamp)
			task.delay(0.45, function()
				if stamp.Parent then
					tween(stamp, 0.2, { BackgroundTransparency = 0, TextTransparency = 0 })
					tween(stampScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
					play("crack", 0.4)
				end
			end)
		end
		-- a Secret's name glitches in (RGB-split copies jitter for a moment)
		if find.rarity == "Secret" and not reduce then
			local ghosts = {}
			for _, c in { Color3.fromRGB(255, 40, 60), Color3.fromRGB(40, 230, 255) } do
				local g = name:Clone()
				for _, ch in g:GetChildren() do
					if not ch:IsA("UITextSizeConstraint") then
						ch:Destroy()
					end
				end
				g.TextColor3 = c
				g.TextTransparency = 0.35
				g.ZIndex = 31
				g.Parent = frame
				table.insert(ghosts, g)
			end
			local t0 = os.clock()
			onFrame(function()
				local t = os.clock() - t0
				if t > 0.7 or not frame.Parent then
					for _, g in ghosts do
						g:Destroy()
					end
					return false
				end
				for k, g in ghosts do
					local amp = (1 - t / 0.7) * 0.012
					g.Position = UDim2.fromScale(0.5 + rng:NextNumber(-1, 1) * amp * (if k == 1 then 1 else -1), 0.2 + rng:NextNumber(-0.5, 0.5) * amp)
				end
				return true
			end)
		end
		return function()
			for _, d in frame:GetDescendants() do
				if d:IsA("TextLabel") then
					tween(d, 0.3, { TextTransparency = 1, BackgroundTransparency = 1 })
				elseif d:IsA("UIStroke") then
					tween(d, 0.3, { Transparency = 1 })
				elseif d:IsA("Frame") then
					tween(d, 0.3, { BackgroundTransparency = 1 })
				end
			end
			task.delay(0.35, function()
				frame:Destroy()
			end)
		end
	end

	-- ---------- glitch (Secret) ----------
	local function glitchScreen(seconds: number)
		local t0 = os.clock()
		local bars = {}
		for _ = 1, 9 do
			table.insert(bars, new("Frame", { BorderSizePixel = 0, BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 5 }, glitchLayer))
		end
		onFrame(function()
			local t = os.clock() - t0
			if t > seconds then
				for _, b in bars do
					b:Destroy()
				end
				return false
			end
			for _, b in bars do
				if rng:NextNumber() < 0.5 then
					local h = rng:NextNumber(0.006, 0.06)
					b.Position = UDim2.fromScale(rng:NextNumber(-0.2, 0.1), rng:NextNumber(0, 1))
					b.Size = UDim2.fromScale(rng:NextNumber(0.5, 1.3), h)
					local pick = rng:NextInteger(1, 3)
					b.BackgroundColor3 = if pick == 1 then Color3.fromRGB(255, 40, 60) elseif pick == 2 then Color3.fromRGB(40, 230, 255) else WHITE
					b.BackgroundTransparency = rng:NextNumber(0.35, 0.8)
				else
					b.BackgroundTransparency = 1
				end
			end
			return true
		end)
	end

	-- =================== the timeline ===================

	local result = "done"
	local crate = nil
	local function intro()
		local anchor = opts.anchor or findPallet()
		local near = anchor and (anchor.Position - camera.CFrame.Position).Magnitude < 90
		local firstLong = (not fast) and finds[1].isNew
		local slow = if firstLong then 1 else 0.6
		hideClutter(if anchor then anchor.Position else camera.CFrame.Position)
		barsIn(0.9)
		filmLook(true)
		S.filmOn = true
		if anchor then
			crate = spawnCrate(anchor)
			hideDeliveryBoxes()
			S.hideChar = true
			local c, inward, right = crate.centre, anchor.LookVector, anchor.RightVector
			local wide = { eye = c + inward * 9 + right * 3.2 + UP * 3.4, target = c + UP * 0.15, fov = 46 }
			play("whoosh")
			if near then
				moveTo(wide, 1.5 * slow, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, (rig.eye + wide.eye) / 2 + UP * 3)
			else
				flashScreen(Color3.new(0, 0, 0), 0, 0.7)
				cutTo(wide)
			end
			-- the crate wakes up: it glows, rattles harder and harder, the lid lifts on the light
			tween(crate.glow, 1.4 * slow, { Transparency = 0.15 })
			tween(crate.light, 1.4 * slow, { Brightness = 3 })
			local t0 = os.clock()
			onFrame(function()
				if not crate.model.Parent or S.leftShop then
					return false
				end
				local k = math.clamp((os.clock() - t0) / (2.6 * slow), 0, 1)
				crate.rattle = 0.01 + k * k * 0.07
				crate.lift = k * 0.12
				return true
			end)
			beat(1.5 * slow)
			S.drone = play("drone", 0)
			if S.drone then
				tween(S.drone, 2, { Volume = SoundsConfig.CUTSCENE.drone.volume })
			end
			moveTo({ eye = c + inward * 5.4 + right * 1.5 + UP * 2.1, target = c + UP * 0.3, fov = 40 }, 1.1 * slow, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			beat(1.1 * slow)
			-- the dive into the light
			play("riser")
			local dive = 0.75 * slow + 0.1
			moveTo({ eye = crate.top + UP * 0.25 + inward * 0.2, target = crate.top - UP * 2, fov = 100 }, dive, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			tween(flash, dive * 0.9, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			flash.BackgroundColor3 = lighten(rarityColor("Epic"), 0.75)
			beat(dive)
		else
			flash.BackgroundColor3 = WHITE
			tween(flash, 0.5, { BackgroundTransparency = 0 })
			beat(0.5)
		end
		S.leftShop = true
		flash.BackgroundTransparency = 0
	end

	local function establish()
		local mid = STAGE + Vector3.new(0, 2.6, 0)
		local firstLong = (not fast) and finds[1].isNew
		if n > 1 then
			local back = 15 + n * 2.6
			cutTo({ eye = STAGE + Vector3.new(0, 2.2, back), target = mid, fov = 48 })
			moveTo({ eye = STAGE + Vector3.new(0, 3.4, back - 3), target = mid, fov = 46 }, (if firstLong then 3 else 1.6) + n * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		else
			local P = pedestals[1]
			cutTo({ eye = P.top + Vector3.new(0.8, -1.4, 8.5), target = P.centre + UP * 0.6, fov = 44 })
			moveTo({ eye = P.top + Vector3.new(2.2, 1.6, 8), target = P.centre, fov = 40 }, if firstLong then 2.6 else 1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		end
		play("whooshOut")
		tween(flash, 0.9, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		beat(0.35)
		phase("stage")
		-- the spotlights come on, one pedestal at a time
		for _, P in pedestals do
			play("lightOn")
			tween(P.spot, 0.12, { Brightness = 2.4 })
			P.shaft.Enabled = true
			beat(if firstLong then 0.32 else 0.14)
		end
		if n > 1 then
			setCounter(string.format("%d  SPECIAL  FINDS", n))
			beat(if firstLong then 1.1 else 0.5)
		else
			beat(if firstLong then 0.7 else 0.3)
		end
	end

	-- camera angles for the crack cuts (relative to the case centre): close low, high side, tight front, low wide
	local CRACK_ANGLES = {
		{ off = Vector3.new(-3.4, -0.5, 5.6), fov = 36 },
		{ off = Vector3.new(4.4, 3.2, 6.0), fov = 34 },
		{ off = Vector3.new(0.6, 0.5, 7.0), fov = 30 },
		{ off = Vector3.new(-5.4, -0.9, 7.8), fov = 42 },
	}

	local function crackStep(P, rarity: string, k: number, long: boolean)
		local color = rarityColor(rarity)
		-- hard cut on the hit, then a slow drift in
		local ang = CRACK_ANGLES[((k - 1) % #CRACK_ANGLES) + 1]
		local eye = P.centre + ang.off
		cutTo({ eye = eye, target = P.centre + UP * 0.1, fov = ang.fov })
		moveTo({ eye = P.centre + ang.off * 0.9, target = P.centre + UP * 0.15, fov = ang.fov - 2 }, if long then 1.4 else 0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		play("crack")
		if rarity == "Legendary" then
			play("stepLegendary")
		elseif rarity == "Relic" then
			play("stepRelic")
		elseif rarity == "Mythic" then
			play("stepMythic")
		end
		setCaseTone(P, color, 0)
		setStageTone(color, 0.4)
		for _ = 1, (if long then 3 else 2) do
			addCrack(P, color, 1 + k * 0.15)
		end
		P.pulse = 0.8 + k * 0.45
		P.spot.Color = WARM:Lerp(color, 0.25)
		tintPulse(color, 0.72, 0.5)
		flashScreen(lighten(color, 0.6), 0.82, 0.35)
		shockwave(P.pos, color, 16 + k * 3, 0.9)
		burstAt(P.centre + UP * 0.6, color, 10 + k * 4)
		punch(-4 - k, 0.18 + k * 0.04)
	end

	local function secretDark(P, long: boolean)
		-- every light dies
		play("crack", 1.2)
		punch(-6, 0.35)
		for _, Q in pedestals do
			tween(Q.spot, 0.12, { Brightness = 0 })
			Q.shaft.Enabled = false
		end
		tween(backPoint, 0.12, { Brightness = 0 })
		floorGlow.Transparency = 1
		P.pulse = 0
		for _, p in P.neon do
			p.Color = Color3.new(0, 0, 0)
		end
		for _, p in P.cracks do
			p.Color = Color3.new(0, 0, 0)
		end
		fadeSound(S.drone, 0.25)
		S.drone = nil
		tween(black, if reduce then 0.3 else 0.12, { BackgroundTransparency = 0 })
		P.rattle = 0
		beat(if long then 1.0 else 0.4)
		-- a heartbeat in the dark
		play("heartbeat")
		local red = Color3.fromRGB(150, 0, 12)
		vignette.ImageColor3 = red
		for _ = 1, 2 do
			tween(vignette, 0.12, { ImageTransparency = 0.1 })
			task.delay(0.16, function()
				tween(vignette, 0.4, { ImageTransparency = 0.6 })
			end)
			beat(if long then 0.62 else 0.3)
		end
		beat(if long then 0.35 else 0.1)
		phase("glitch")
		-- the glitch: the world comes back drained of colour, juddering
		vignette.ImageColor3 = Color3.new(0, 0, 0)
		vignette.ImageTransparency = 0.2
		grade.Saturation = -1
		grade.Contrast = 0.5
		black.BackgroundTransparency = 1
		play("glitch")
		play("glitch2")
		local white = WHITE
		setCaseTone(P, white, 0)
		P.pulse = 2.4
		P.rattle = 0.09
		for _, Q in pedestals do
			Q.spot.Brightness = 2
		end
		local secs = if reduce then 0.35 else (if long then 0.9 else 0.45)
		if not reduce then
			glitchScreen(secs)
		end
		local t0 = os.clock()
		while os.clock() - t0 < secs do
			if not reduce then
				local ang = CRACK_ANGLES[rng:NextInteger(1, #CRACK_ANGLES)]
				cutTo({ eye = P.centre + ang.off * rng:NextNumber(0.75, 1.05), target = P.centre, fov = ang.fov + rng:NextNumber(-6, 6), roll = rng:NextNumber(-0.08, 0.08) })
				addCrack(P, white, 1.6)
			end
			beat(rng:NextNumber(0.05, 0.09))
		end
		cutTo({ eye = P.centre + Vector3.new(0.3, 0.2, 4.4), target = P.centre, fov = 34 })
	end

	local function reveal(P, find, long: boolean)
		local color = rarityColor(find.rarity)
		local rank = RANK[find.rarity] or 3
		-- hit-stop: everything holds its breath for a beat
		freeze = true
		if S.drone then
			fadeSound(S.drone, 0.08)
			S.drone = nil
		end
		beat(0.13)
		freeze = false
		flashScreen(WHITE, 0, if long then 0.9 else 0.55)
		tween(grade, 0.7, { Saturation = 0.1, Contrast = 0.16 })
		vignette.ImageTransparency = 0.25
		play("impact")
		if rank >= 4 then
			play("slam")
		end
		if find.rarity == "Secret" then
			play("boom")
		end
		punch(10, 0.45)
		-- the case blows apart
		P.opened = true
		local centre = P.centre
		for _, p in P.caseParts do
			if p.Parent then
				local away = (p.Position - centre)
				away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 1, 0)
				local vel = away * rng:NextNumber(7, 13) + UP * rng:NextNumber(5, 11) + (if p == P.lid then UP * 9 else Vector3.zero)
				local spin = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
				local born = os.clock()
				onFrame(function(dt)
					if not p.Parent then
						return false
					end
					vel += Vector3.new(0, -38, 0) * dt
					p.CFrame = (p.CFrame + vel * dt) * CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
					local age = os.clock() - born
					if age > 0.55 then
						p.Transparency = math.min(1, p.Transparency + dt * 2.2)
					end
					if age > 1.6 then
						p:Destroy()
						return false
					end
					return true
				end)
			end
		end
		-- the light pillar
		local base = part({ Name = "PillarBase", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(P.top) }, stage)
		local b0 = new("Attachment", {}, base)
		local b1 = new("Attachment", { Position = Vector3.new(0, 0.2, 0) }, base)
		local outer = new("Beam", {
			Attachment0 = b0, Attachment1 = b1, Width0 = 2.6, Width1 = 4.2, FaceCamera = true, LightEmission = 1, LightInfluence = 0, Segments = 1,
			Color = ColorSequence.new(color), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.8, 0.75), NumberSequenceKeypoint.new(1, 1) }),
		}, base)
		local core = new("Beam", {
			Attachment0 = b0, Attachment1 = b1, Width0 = 0.7, Width1 = 1.1, FaceCamera = true, LightEmission = 1, LightInfluence = 0, Segments = 1,
			Color = ColorSequence.new(lighten(color, 0.6)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.85, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		}, base)
		tween(b1, 0.5, { Position = Vector3.new(0, H - 3, 0) }, Enum.EasingStyle.Quint)
		P.pillar = { outer = outer, core = core }
		-- the pillar flares on the burst, then thins to a narrow backlight: a camera-facing beam this wide would sit in front of the item
		task.delay(0.45, function()
			if outer.Parent then
				tween(outer, 0.7, { Width0 = 0.7, Width1 = 1.4 }, Enum.EasingStyle.Quad)
				tween(core, 0.7, { Width0 = 0.16, Width1 = 0.3 }, Enum.EasingStyle.Quad)
			end
		end)
		-- light, ring, sparks
		local glowPart = part({ Name = "ItemLight", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(P.itemCentre) }, stage)
		new("PointLight", { Range = 16, Brightness = 2.6, Color = color:Lerp(Color3.new(1, 1, 1), 0.65), Shadows = false }, glowPart) -- mostly white: the item shows its own colours
		local halo = new("BillboardGui", { Size = UDim2.fromScale(8, 8), LightInfluence = 0, Adornee = glowPart }, glowPart)
		new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = FX.glow, ImageColor3 = color, ImageTransparency = 0.72 }, halo)
		disc(P.top + Vector3.new(0, 0.02, 0), 3.6, 0.04, { Material = Enum.Material.Neon, Color = color, Transparency = 0.25 }, stage)
		setCaseTone(P, color, 0.3)
		setStageTone(color, 0.5)
		floorGlow.Transparency = 0.92
		for _, Q in pedestals do
			Q.shaft.Enabled = true
			tween(Q.spot, 0.4, { Brightness = if Q == P then 3 else 1.6, Color = WARM:Lerp(color, if Q == P then 0.3 else 0) })
		end
		tween(backPoint, 0.5, { Brightness = 1.2 })
		shockwave(P.pos, color, 46, 1.3)
		task.delay(0.12, function()
			shockwave(P.pos, lighten(color, 0.5), 30, 1.0)
		end)
		burstAt(P.top + UP * 1, color, if long then 46 else 26)
		-- the item rises out of the light, turning
		local model, place = spawnItem(find.itemId, P.top + UP * 0.6)
		P.item = model
		local born = os.clock()
		local riseTime = if long then 1.1 else 0.7
		onFrame(function()
			if not model.Parent then
				return false
			end
			local t = os.clock() - born
			local k = ease(t / riseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local y = lerp(0.6, 2.6, k) + math.sin(t * 1.6) * 0.08 * math.clamp(t - riseTime, 0, 1)
			place(CFrame.new(P.top + UP * y) * CFrame.Angles(0, t * 0.7 + (1 - math.clamp(t / riseTime, 0, 1)) * 2.4, 0))
			return true
		end)
		play("sparkle")
		-- dolly zoom: the camera glides in while the lens widens, so the item holds its size and the room stretches away
		local dir = Vector3.new(0.35, 0.18, 1).Unit
		local d0, fov0 = 11, 26
		local K = d0 * math.tan(math.rad(fov0 / 2))
		local d1 = if reduce then 9 else 5.6
		local focus = P.itemCentre
		runShot(function(e)
			local d = lerp(d0, d1, e)
			local fov = 2 * math.deg(math.atan(K / d))
			return focus + dir * d, focus + UP * (0.15 * (1 - e)), fov, 0
		end, if long then 1.5 else 0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local hideTitle = showTitle(find)
		phase("reveal")
		beat(if long then 1.5 else 0.9)
		-- a slow orbit while the name holds
		local hold = if long then (if find.rarity == "Secret" then 2.8 else 2.2) else 1.1
		local fovNow = 2 * math.deg(math.atan(K / d1))
		local a0 = math.atan2(dir.X, dir.Z)
		local flatD = d1 * math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
		local yOff = d1 * dir.Y
		runShot(function(e)
			local a = a0 + e * 0.55
			return focus + Vector3.new(math.sin(a) * flatD, yOff + e * 0.4, math.cos(a) * flatD), focus, fovNow + e * 3, 0
		end, hold + 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
		beat(hold)
		hideTitle()
		beat(0.25)
	end

	local function climb(i: number, find)
		local P = pedestals[i]
		local long = find.isNew and not fast
		local target = RANK[find.rarity] or 3
		if n > 1 then
			setCounter(string.format("SPECIAL  FIND   %d  /  %d", i, n))
		end
		-- approach this case
		if i > 1 then
			play("whoosh", 0.7)
		end
		moveTo({ eye = P.centre + Vector3.new(3, 1.2, 6.4), target = P.centre + UP * 0.2, fov = 36 }, if long then 1.1 else 0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		tween(P.spot, 0.3, { Brightness = 2.8 })
		setCaseTone(P, rarityColor("Epic"), 0.3)
		setStageTone(rarityColor("Epic"), 0.4)
		if not S.drone then
			S.drone = play("drone", 0)
			if S.drone then
				tween(S.drone, 1, { Volume = SoundsConfig.CUTSCENE.drone.volume })
			end
		end
		P.pulse = 0.8
		P.rattle = 0.008
		beat(if long then 1.1 else 0.55)
		-- the climb
		for s = 2, target do
			local r = LADDER[s]
			-- tension: the case shakes harder, the light breathes faster
			local tens = if long then (if s == 2 then 1.15 else 0.95) else 0.38
			local t0 = os.clock()
			local startRattle = P.rattle
			onFrame(function()
				local k = math.clamp((os.clock() - t0) / (tens * HOLD), 0, 1)
				if P.opened then
					return false
				end
				P.rattle = lerp(startRattle, 0.012 + s * 0.012, k)
				return k < 1
			end)
			beat(tens)
			if r == "Secret" then
				phase("dark")
				secretDark(P, long)
			else
				crackStep(P, r, s - 1, long)
				phase("crack" .. r)
				beat(if long then 0.45 else 0.18)
			end
		end
		-- the last breath before it bursts
		if long then
			P.rattle = 0.1
			P.pulse = 3
			play("riser", 0.6)
			beat(0.55)
		else
			beat(0.12)
		end
		reveal(P, find, long)
	end

	local function heroShot()
		local mid = STAGE + Vector3.new(0, 4.4, 0)
		local span = (n - 1) * SPACING / 2
		setCounter(string.format("%d  SPECIAL  FINDS", n))
		phase("hero")
		for _, P in pedestals do
			tween(P.spot, 0.4, { Brightness = 1.9 }) -- the items already glow (pillar + vfx): softer spots keep them from blowing out
			if P.pillar then
				tween(P.pillar.outer, 0.4, { Width0 = 0.5, Width1 = 1.0 })
			end
		end
		cutTo({ eye = STAGE + Vector3.new(-span - 3, 3.2, 15 + n * 1.5), target = mid, fov = 48 })
		moveTo({ eye = STAGE + Vector3.new(span + 3, 4.4, 14 + n * 1.5), target = mid, fov = 46 }, if fast then 2 else 2.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		play("sparkle", 0.6)
		beat(if fast then 1.8 else 2.6)
	end

	local function outro()
		S.outro = true
		play("whooshOut")
		local outFlash = if reduce then Color3.new(0, 0, 0) else WHITE
		flash.BackgroundColor3 = outFlash
		tween(flash, 0.35, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		moveTo({ eye = rig.eye + (rig.target - rig.eye) * 0.35, target = rig.target, fov = rig.fov + 25 }, 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.37)
		if crate then
			-- back in the shop: the crate sits open, its light dying out
			crate.rattle = 0
			crate.lift = 0
			for _, p in crate.model:GetDescendants() do
				if p:IsA("BasePart") and (p.Name:find("Lid_", 1, true) or p.Name:find("Flap", 1, true)) then
					p.Transparency = 1
				end
			end
			tween(crate.glow, 1.2, { Transparency = 1 })
			tween(crate.light, 1.2, { Brightness = 0 })
			cutTo({ eye = crate.top + UP * 0.5, target = crate.centre - UP * 0.5, fov = 80 })
		end
		local back = S.camStart :: CFrame
		moveTo({ eye = back.Position, target = back.Position + back.LookVector * 12, fov = S.camFov }, 1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		tween(flash, 0.6, { BackgroundTransparency = 1 })
		barsOut(0.9)
		filmLook(false)
		S.filmOn = false
		task.wait(0.5)
		S.hideChar = false
		setCharacterHidden(false)
		if crate then
			for _, p in crate.model:GetDescendants() do
				if p:IsA("BasePart") then
					tween(p, 0.5, { Transparency = 1 })
				end
			end
		end
		task.wait(0.6)
	end

	-- warm up the assets the stage needs (sounds, item meshes) while the shop part plays
	task.spawn(function()
		local list = {}
		for _, f in finds do
			local folder = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Items")
			local def = Items[f.itemId]
			local m = folder and folder:FindFirstChild(def and def.model or f.itemId)
			if m then
				table.insert(list, m)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)

	local ok, err = pcall(function()
		log("playing", n, "find(s), fast =", fast, "reduce =", reduce, "low =", low)
		intro()
		establish()
		for i, find in finds do
			climb(i, find)
		end
		if n > 1 then
			heroShot()
		end
		outro()
	end)
	if not ok then
		if err == SKIP then
			result = "skip"
			log("skipped")
		else
			result = "error"
			warn("[RevealCutscene] stopped by an error, restoring the game:", err)
		end
		-- cover the hand-back with a quick fade through black
		tween(black, 0.22, { BackgroundTransparency = 0 })
		task.wait(0.24)
	end

	-- =================== the guard: give everything back ===================
	local function restore()
		if S.camBound then
			RunService:UnbindFromRenderStep("DF_RevealCam")
		end
		for _, c in S.conns do
			c:Disconnect()
		end
		S.updaters = {}
		S.hidingHud = false
		for g in S.hidden do
			if g.Parent then
				g.Enabled = true
			end
		end
		for t, on in S.core do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(t, on)
			end)
		end
		if S.controls then
			pcall(function()
				S.controls:Enable()
			end)
		end
		setCharacterHidden(false)
		for d, kind in S.boxesHidden do
			if d.Parent then
				if kind == "ltm" then
					(d :: any).LocalTransparencyModifier = 0
				else
					(d :: any).Enabled = true
				end
			end
		end
		for g, vol in S.duck do
			if g.Parent then
				tween(g, 1.2, { Volume = vol })
			end
		end
		for s in S.sounds do
			if s.Parent then
				tween(s, 0.3, { Volume = 0 })
				task.delay(0.35, function()
					s:Destroy()
				end)
			end
		end
		for _, entry in S.restoreProps do
			for k, v in entry.saved do
				pcall(function()
					(entry.inst :: any)[k] = v
				end)
			end
		end
		if S.grade then
			S.grade:Destroy()
		end
		if S.root then
			S.root:Destroy()
		end
		camera.CameraType = S.camType or Enum.CameraType.Custom
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		camera.CameraSubject = hum or S.camSubject
		camera.FieldOfView = S.camFov or 70
		if result ~= "done" and S.camStart then
			camera.CFrame = S.camStart
		end
	end
	local okRestore, restoreErr = pcall(restore)
	if not okRestore then
		warn("[RevealCutscene] restore problem:", restoreErr)
		camera.CameraType = Enum.CameraType.Custom
	end
	-- lift the black cover (skip / error) and remove the overlay
	if result ~= "done" then
		tween(black, 0.35, { BackgroundTransparency = 1 })
		task.wait(0.37)
	end
	gui:Destroy()
	playing = false
	phase("")
	log("finished:", result)
	return result
end

return RevealCutscene
