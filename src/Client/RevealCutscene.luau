-- RevealCutscene.luau (StarterPlayerScripts.Client.RevealCutscene)
-- Purpose: the cinematic end-of-box reveal for Relic / Mythic / Secret finds (Ace, 2026-12-04: "make it well made").
--   1. In your shop: the camera leaves you, glides to the crate on your delivery pallet, the crate rattles and leaks light,
--      and the camera pushes into the gap until its warm light fills the frame. Cut to black.
--   2. The appraiser's back room (Assets.RevealSet, realistic textured models from tools/blender/reveal_set.py, built far
--      above the town, only on this client): a lamp clicks on and stutters over a workbench. One sealed walnut-and-brass
--      case (Assets.RevealCase) per special find stands on it, light leaking from its seam and keyhole. Each case does the
--      CLIMB: the leak starts Epic purple and turns one step higher at a time (Epic -> Legendary -> Relic -> Mythic -> Secret),
--      each step a hard cut to a close angle, a jolt, dust from the seam, a straining latch, the lamp shivering. It stops at the
--      real rarity (never a fake-out). A Secret kills the lamp; the keyhole pulses red with a heartbeat; then a drained glitch.
--   3. The reveal: hit-stop, the latches snap, the lid swings back on its hinge, light spills up out of the velvet, the item
--      rises turning while the camera cranes up, and the name fades in (serif, quiet). Several finds: lowest first, Secret
--      last, then a slow dolly along the bench.
--   4. The lamp clicks off; back to your shop.
-- First-ever pull of an item = the full version; repeats = a ~3 s short version. 4+ finds in one box: short versions.
-- Film look: letterbox bars, colour grade, depth of field, bloom, handheld sway; Reduce effects = no shake / sway / strobe,
-- softer flashes, shorter holds. Low-end devices: fewer particles, no shadows / depth of field. SKIP button (or gamepad B) skips.
-- "The Last Seal" (docs/20, 2026-12-07): the player HOLDS (anywhere) to break each seal of the climb; the hold after the real
-- rarity opens the case. Repeats: one quick hold per case. A seal breaks by itself after SEAL_IDLE seconds without a press.
-- Slow-motion finale on first-ever finds, a shockwave + light shaft as the lid opens, and the Secret's whispered dark
-- phase with a verdict that types the player's name (2026-12-08 polish pass).
-- A guard ALWAYS gives back the camera, HUD, controls, music and lighting, even if something errors or you respawn.
-- Client only, no remotes: the server already rolled the items; this only decides how they are shown.
-- Owner: Dev 1 (Ace) with Claude. Depends on: Shared.Config.Items, Shared.Config.Sounds (CUTSCENE), UiTheme (rarity colours),
-- ItemVfx (the item's own aura), ReplicatedStorage.Assets.RevealSet / RevealCase / Items / UnboxCrates / Boxes,
-- Workspace.Plots (DeliveryPoint, Floor).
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
-- "The Last Seal" (docs/20): the player holds to break each seal; the hold after the real rarity opens the case
local SEAL_HOLD = { 0.5, 0.7, 0.9, 1.1 } -- seconds of holding per seal, first-ever find (Legendary, Relic, Mythic, Secret)
local OPEN_HOLD = 1.0 -- the last hold (opens the case); looks the same as a seal so the player never knows it's the last
local QUICK_HOLD = 0.35 -- repeats / big hauls: one quick hold per case, then the short climb plays by itself
local SEAL_IDLE = 7 -- seconds without a press before a seal breaks by itself (nobody gets stuck)
-- docs/20 stage 2: the appraiser's verdict, stamped onto the title card. A Secret gets no stamp: it is beyond his scale,
-- so a handwritten line types itself out instead.
local VERDICT = { Relic = "AUTHENTIC.", Mythic = "UNPRECEDENTED." }
local SECRET_LINE = "I have never seen this before," -- the Secret's handwritten verdict; the player's name follows when it types out
local STAMP_INK = Color3.fromRGB(206, 52, 44)
local APPRAISER_LOOK = "Grandpa" -- the townsfolk look (Assets.Townsfolk) the Appraiser wears (docs/20 stage 4)
local APPRAISER_SCALE = 1.3 -- bigger than the townsfolk: the reveal bench is tall (seated, his head clears it by ~2 studs)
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

-- ===== sound preload =====
-- A Sound made on the spot waits for its audio to download before it makes a noise (about 0.7 s for this set), which made
-- every cue land late. Load them all once on FIRST PLAY and clone the loaded copies at play time. Lazy on purpose
-- (performance: the set is 11.4 MB): a player who never sees a cutscene never downloads it. Warm() starts the preload early
-- for a caller that knows a reveal is coming (a delivery arriving, a box about to open).
local soundTemplates: { [string]: Sound } = {}
local soundsReady = false
local preloadStarted = false
local function startPreload()
	if preloadStarted then
		return
	end
	preloadStarted = true
	task.spawn(function()
		local folder = Instance.new("Folder")
		folder.Name = "DF_RevealSounds"
		local list = {}
		for name, cfg in SoundsConfig.CUTSCENE or {} do
			local s = Instance.new("Sound")
			s.Name = name
			s.SoundId = "rbxassetid://" .. tostring(cfg.id)
			s.Volume = 0
			s.Parent = folder
			soundTemplates[name] = s
			table.insert(list, s)
		end
		folder.Parent = SoundService
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		soundsReady = true
		log("sounds preloaded:", #list)
	end)
end

-- Starts the sound preload now (no-op after the first call). Call when a reveal is imminent so the first cues are not late.
function RevealCutscene.Warm()
	startPreload()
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
	-- the sounds load lazily on first play (Warm() callers start it earlier); the wait below covers the ~0.7 s download
	startPreload()
	-- a pull right after joining: give the preload a moment so the first cues are not late (never longer than 0.8 s; the
	-- box show calls Warm() as soon as a special turns up, so it is usually ready by now)
	local waitT = os.clock()
	while not soundsReady and os.clock() - waitT < 0.8 do
		task.wait()
	end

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
		local template = soundTemplates[name]
		local s = if template then template:Clone() else Instance.new("Sound")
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
		-- skip the silent lead-in so the sound hits on the cut it belongs to
		s.TimePosition = cfg.start or 0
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
	-- a SKIP button (holding anywhere breaks the seals now, so skipping needs its own button; gamepad B also skips)
	local skipPill = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.975, 0.945), Size = UDim2.fromScale(0.16, 0.06),
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 21,
	}, gui)
	new("UIAspectRatioConstraint", { AspectRatio = 3.2 }, skipPill)
	local skipText = new("TextLabel", {
		Size = UDim2.fromScale(1, 0.7), BackgroundTransparency = 1, FontFace = FONT_TEXT, TextScaled = true,
		TextColor3 = WARM, TextTransparency = 1, Text = "SKIP  ›", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 21,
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

	-- the seal prompt: a ring at the bottom that fills while the player holds (docs/20 stage 1)
	local prompt = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromScale(0.13, 0.13),
		SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Visible = false, ZIndex = 25,
	}, gui)
	local promptScale = new("UIScale", { Scale = 1 }, prompt)
	local ringBack = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 25 }, prompt)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ringBack)
	local ringStroke = new("UIStroke", { Color = WARM, Thickness = 2.5, Transparency = 0.2 }, ringBack)
	local ringFill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 0),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, ZIndex = 26,
	}, prompt)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ringFill)
	local promptText = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.3),
		BackgroundTransparency = 1, FontFace = FONT_TITLE, TextScaled = true, TextColor3 = WHITE, Text = "HOLD", ZIndex = 27,
	}, prompt)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.4 }, promptText)
	local promptHint = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1.12), Size = UDim2.fromScale(3.2, 0.3),
		BackgroundTransparency = 1, FontFace = FONT_TEXT, TextScaled = true, TextColor3 = WARM, Text = "", ZIndex = 25,
	}, prompt)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.5 }, promptHint)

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
			bloom.Intensity = if on then 0.4 else bloomSaved.Intensity
			bloom.Threshold = if on then 1.15 else bloomSaved.Threshold
			bloom.Size = if on then 24 else bloomSaved.Size
		end
		if dof and not low and on then
			dof.Enabled = true
			dof.FarIntensity = 0.45
			dof.NearIntensity = 0.2
			dof.InFocusRadius = 4
		end
		tween(grade, 0.8, { Contrast = if on then 0.14 else 0, Saturation = if on then 0.08 else 0 })
	end
	-- docs/39 stage 4: each tier has its own mood in the back room instead of the same orange. Relic's own colour IS orange-red,
	-- so its room goes cool and dusty to let the find pop; Mythic leans magenta; a Secret starts cold and grey.
	local GRADES = {
		Relic = { tint = Color3.fromRGB(214, 230, 255), sat = -0.42, contrast = 0.16 },
		Mythic = { tint = Color3.fromRGB(255, 226, 246), sat = -0.08, contrast = 0.18 },
		Secret = { tint = Color3.fromRGB(226, 232, 245), sat = -0.32, contrast = 0.2 },
	}
	local function gradeFor(rarity: string, seconds: number)
		local g = GRADES[rarity] or { tint = Color3.fromRGB(230, 239, 255), sat = -0.18, contrast = 0.14 }
		local goal = { TintColor = g.tint, Saturation = g.sat, Contrast = g.contrast }
		if seconds <= 0 then
			for k, v in goal do
				(grade :: any)[k] = v
			end
		else
			tween(grade, seconds, goal)
		end
		return g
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
	-- never WaitForChild here: this game has no PlayerModule, so waiting for it froze the start of every cutscene for 2 s
	-- (found 2026-12-12, docs/39 stage 4; the same trap MainMenuController hit on 2026-12-08). Without one, sink the
	-- movement actions instead, so nobody walks off while the camera is away.
	local scripts = player:FindFirstChild("PlayerScripts")
	local pmScript = scripts and scripts:FindFirstChild("PlayerModule")
	if pmScript then
		pcall(function()
			local pm = require(pmScript :: ModuleScript) :: any
			S.controls = pm:GetControls()
			S.controls:Disable()
		end)
	else
		pcall(function()
			game:GetService("ContextActionService"):BindActionAtPriority("DF_RevealLock", function()
				return Enum.ContextActionResult.Sink
			end, false, 3000, Enum.PlayerActions.CharacterForward, Enum.PlayerActions.CharacterBackward,
				Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight) -- not jump: Space breaks the seals
			S.lockBound = true
		end)
	end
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
	-- the slow-motion finale: time is a dial (1 = full speed). The scene clock (warp.t) runs on it, so the latches,
	-- the lid and the rising item can crawl while the camera and the beats hold their pace
	local slowmo = 1
	local warp = { t = 0 }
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
		local step = if freeze then 0 else dt * slowmo
		warp.t += step
		if slowmo < 1 then
			slowmo = math.min(1, slowmo + dt * 0.55) -- the finale eases back up to full speed
		end
		local keep = {}
		for _, fn in S.updaters do
			local ok, res = pcall(fn, step, now)
			if ok and res ~= false then
				table.insert(keep, fn)
			end
		end
		S.updaters = keep
	end))

	-- ---------- input: hold anywhere = break a seal; the SKIP button (or gamepad B) = skip ----------
	local presses: { [any]: number } = {} -- press start times that count for the seals (not the ones on the SKIP button)
	local started = os.clock()
	local function isPress(input: InputObject): boolean
		local t = input.UserInputType
		return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonA
	end
	table.insert(S.conns, UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if input.KeyCode == Enum.KeyCode.ButtonB and not S.outro and os.clock() - started > 0.6 then
			skipped = true
		elseif isPress(input) and not gameProcessed then
			presses[input] = os.clock()
		end
	end))
	table.insert(S.conns, UserInputService.InputEnded:Connect(function(input)
		presses[input] = nil
	end))
	table.insert(S.conns, skipPill.Activated:Connect(function()
		if not S.outro and os.clock() - started > 0.6 then
			skipped = true
		end
	end))
	table.insert(S.conns, RunService.Heartbeat:Connect(function()
		if os.clock() - started < 0.6 then
			return
		end
		if skipText.TextTransparency > 0.99 and not S.outro then
			tween(skipText, 0.5, { TextTransparency = 0.35 })
		end
	end))
	skipFill.Visible = false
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

	-- ---------- the appraiser's back room ----------
	-- Assets.RevealSet (room, bench, lamps, props) + one Assets.RevealCase per find, both from tools/blender/reveal_set.py with
	-- realistic textures. The set's pivot = floor centre, looking INTO the room; the case's pivot = bottom centre, looking out of
	-- its front (keyhole side). Built far above the town, only on this client.
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local setTemplate = assets and assets:FindFirstChild("RevealSet")
	local caseTemplate = assets and assets:FindFirstChild("RevealCase")
	local SET_OK = setTemplate ~= nil and setTemplate:IsA("Model") and caseTemplate ~= nil and caseTemplate:IsA("Model")
	local stage = new("Folder", { Name = "Stage" }, root)
	local SERIF = Font.fromEnum(Enum.Font.Garamond)
	local FONT_NAME = Font.new(SERIF.Family, Enum.FontWeight.SemiBold)
	local FONT_ITALIC = Font.new(SERIF.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
	local FONT_CAPS = Font.new(Font.fromEnum(Enum.Font.JosefinSans).Family, Enum.FontWeight.SemiBold)
	counter.FontFace = FONT_CAPS
	skipText.FontFace = FONT_CAPS

	local LAMP_ON = Color3.fromRGB(255, 226, 178)
	local LAMP_OFF = Color3.fromRGB(58, 50, 42)
	local LAMP_LIGHT = Color3.fromRGB(255, 226, 192)
	local frontDir = Vector3.new(0, 0, 1) -- towards the camera (the set's pivot looks the other way, into the room)
	local benchTopY, caseZ, caseX = STAGE.Y + 3.2, STAGE.Z - 7, STAGE.X
	local bulb: BasePart?, deskBulb: BasePart? = nil, nil
	local lampSpot, lampFill, motes, deskLight, windowLight
	local lampLevel = 0
	local cases = {}

	-- inside the room the town's sky and sun must not light it: darker ambient while we are in there (re-applied every frame,
	-- because the day/night controller tweens these too); the guard puts the town's values back
	local INTERIOR = {
		Ambient = Color3.fromRGB(16, 14, 18),
		OutdoorAmbient = Color3.fromRGB(26, 24, 30),
		EnvironmentDiffuseScale = 0.1,
		EnvironmentSpecularScale = 0.35,
		ExposureCompensation = 0.25,
	}
	local interiorSaved = {}
	for k in INTERIOR do
		interiorSaved[k] = (Lighting :: any)[k]
	end
	remember(Lighting, { "Ambient", "OutdoorAmbient", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ExposureCompensation" })
	local function applyInterior()
		for k, v in INTERIOR do
			if (Lighting :: any)[k] ~= v then
				(Lighting :: any)[k] = v
			end
		end
	end
	local function leaveInterior()
		S.inSet = false
		grade.TintColor = WHITE
		for k, v in interiorSaved do
			(Lighting :: any)[k] = v
		end
	end
	onFrame(function()
		if S.inSet then
			applyInterior()
		end
		return true
	end)

	local function setLamp(level: number)
		lampLevel = level
		if bulb then
			bulb.Material = if level > 0.05 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			bulb.Color = LAMP_OFF:Lerp(LAMP_ON, math.clamp(level, 0, 1))
		end
		if lampSpot then
			lampSpot.Brightness = 2.8 * level
			lampFill.Brightness = 0.5 * level
			motes.Enabled = level > 0.05
		end
	end
	-- the lamp shivers: { {level, seconds}, ... } played on its own thread, then back to full
	local function flickerLamp(pattern: { { number } })
		task.spawn(function()
			for _, step in pattern do
				if not stage.Parent then
					return
				end
				setLamp(step[1])
				task.wait(step[2])
			end
			if stage.Parent and not S.lampDead then
				setLamp(1)
			end
		end)
	end

	if SET_OK then
		local room = (setTemplate :: Model):Clone()
		for _, p in room:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			end
		end
		room:PivotTo(CFrame.new(STAGE))
		room.Parent = stage
		local function rp(name: string): BasePart?
			local p = room:FindFirstChild(name, true)
			return if p and p:IsA("BasePart") then p else nil
		end
		local top, blotter = rp("Reveal_BenchTop"), rp("Reveal_Blotter")
		if top then
			benchTopY = top.Position.Y + top.Size.Y / 2
		end
		if blotter then
			caseX, caseZ = blotter.Position.X, blotter.Position.Z
		end
		-- a wall behind the camera: the room is open on that side in the model
		part({ Name = "FrontWall", Size = Vector3.new(44, 22, 1), CFrame = CFrame.new(STAGE + Vector3.new(0, 10, 10.6)), Color = Color3.fromRGB(28, 24, 22) }, stage)
		-- the night window: dark blue glass with a cool light in front of it
		local glass = rp("Reveal_Glass")
		if glass then
			glass.Material = Enum.Material.SmoothPlastic
			glass.Color = Color3.fromRGB(18, 28, 46)
			glass.Reflectance = 0.15
			local wl = part({ Name = "WindowLight", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(glass.Position + Vector3.new(2, 0, 0)) }, stage)
			windowLight = new("PointLight", { Range = 18, Brightness = 0.55, Color = Color3.fromRGB(120, 150, 215), Shadows = false }, wl)
		end
		for _, name in { "Reveal_Jars", "Reveal_BrushJar", "Reveal_Lens", "Reveal_CabinetGlass" } do
			local g = rp(name)
			if g then
				g.Material = Enum.Material.Glass
				g.Transparency = if name == "Reveal_Lens" then 0.75 else 0.4
				if name == "Reveal_Lens" then
					g.Color = Color3.fromRGB(70, 82, 88)
				end
			end
		end
		-- the pendant: the key light, a soft fill, a faint cone of light with dust drifting in it
		bulb = rp("Reveal_Bulb")
		if bulb then
			lampSpot = new("SpotLight", { Face = Enum.NormalId.Bottom, Angle = 78, Range = 24, Brightness = 0, Color = LAMP_LIGHT, Shadows = not low }, bulb)
			lampFill = new("PointLight", { Range = 20, Brightness = 0, Color = LAMP_LIGHT, Shadows = false }, bulb)
			local moteBox = part({ Name = "Motes", Size = Vector3.new(8, 4.5, 4.5), Transparency = 1, CFrame = CFrame.new(Vector3.new(bulb.Position.X, benchTopY + 2.6, bulb.Position.Z)) }, stage)
			motes = new("ParticleEmitter", {
				Texture = FX.glow, Rate = if low then 5 else 14, Lifetime = NumberRange.new(6, 10), Speed = NumberRange.new(0.04, 0.18),
				SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.035), NumberSequenceKeypoint.new(1, 0.02) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 1) }),
				LightEmission = 0.5, LightInfluence = 0.5, Color = ColorSequence.new(LAMP_ON), RotSpeed = NumberRange.new(-15, 15), Enabled = false,
			}, moteBox)
		end
		deskBulb = rp("Reveal_LampBulb")
		if deskBulb then
			deskBulb.Material = Enum.Material.Neon
			deskBulb.Color = LAMP_ON
			deskLight = new("PointLight", { Range = 9, Brightness = 0, Color = LAMP_LIGHT, Shadows = false }, deskBulb)
		end
		for _, name in { "Reveal_Bulb", "Reveal_LampBulb" } do
			local b = rp(name)
			if b then
				b.CastShadow = false
			end
		end
	end

	-- ---------- the sealed cases ----------
	local SPOT_W = 12.5 -- usable bench width for the cases (the ends hold the lamp, the jars and the magnifier)
	local caseScale = math.min(1, SPOT_W / (n * 3.6))
	local spacing = if n > 1 then math.min(4.0, (SPOT_W - 3.0 * caseScale) / (n - 1)) else 0
	local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local GLOW_DARK = Color3.fromRGB(12, 7, 6)

	local function buildCase(i: number)
		local model = (caseTemplate :: Model):Clone()
		local s = caseScale
		if s < 1 then
			pcall(function()
				model:ScaleTo(s)
			end)
		end
		local x = (i - (n + 1) / 2) * spacing
		local spot = Vector3.new(caseX + x, benchTopY, caseZ)
		local pv = CFrame.lookAt(spot, spot + frontDir)
		model:PivotTo(pv)
		model.Parent = stage
		local function cp(name: string): BasePart
			local p = model:FindFirstChild("RevealCase_" .. name, true)
			assert(p and p:IsA("BasePart"), "RevealCase is missing RevealCase_" .. name)
			return p
		end
		local body, seam, keyhole = cp("Body"), cp("Seam"), cp("Keyhole")
		local lidParts = { cp("Lid"), cp("LidBrass"), cp("LidVelvet") }
		local latchL, latchR = cp("LatchL"), cp("LatchR")
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			end
		end
		for _, p in { seam, keyhole } do
			p.Material = Enum.Material.Neon
			p.CastShadow = false
			p.Transparency = 1
		end
		local bodyLocal = pv:ToObjectSpace(body.CFrame)
		local topY = bodyLocal.Y + body.Size.Y / 2 -- the top of the body = where the lid sits
		local hingeLocal = CFrame.new(0, topY + 0.015 * s, body.Size.Z / 2 - 0.11 * s) -- the back top edge
		local function latchPivot(l: BasePart)
			local lp = pv:ToObjectSpace(l.CFrame)
			return CFrame.new(lp.X, lp.Y + l.Size.Y / 2 - 0.06 * s, lp.Z)
		end
		local P = {
			index = i, model = model, pv = pv, scale = s, body = body, seam = seam, keyhole = keyhole, latchR = latchR,
			centre = (pv * CFrame.new(0, topY * 0.62, 0)).Position,
			topPos = (pv * CFrame.new(0, topY, 0)).Position,
			itemRest = (pv * CFrame.new(0, topY + 1.35 * s, 0)).Position,
			color = rarityColor("Epic"), glow = 0, rattle = 0, jolt = 0, lidOpen = 0, open = 0,
			latch = { L = { part = latchL, pivot = latchPivot(latchL), open = 0, kick = 0 }, R = { part = latchR, pivot = latchPivot(latchR), open = 0, kick = 0 } },
			homes = {}, lidHomes = {}, latchHomes = {},
		}
		for _, p in lidParts do
			P.lidHomes[p] = p.CFrame
		end
		P.latchHomes[latchL] = latchL.CFrame
		P.latchHomes[latchR] = latchR.CFrame
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and not P.lidHomes[p] and not P.latchHomes[p] then
				P.homes[p] = p.CFrame
			end
		end
		P.hingeLocal = hingeLocal
		-- the light leaking out of the seam, the light that spills up when the lid opens, a key light from the pendant's side
		P.leak = new("PointLight", { Range = 6 * s, Brightness = 0, Color = P.color, Shadows = false }, seam)
		P.keyLeak = new("PointLight", { Range = 2.4 * s, Brightness = 0, Color = P.color, Shadows = false }, keyhole)
		local spillPart = part({ Name = "Spill", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = pv * CFrame.new(0, topY - 0.25 * s, 0) }, model)
		P.spill = new("SpotLight", { Face = Enum.NormalId.Top, Angle = 62, Range = 14, Brightness = 0, Color = P.color, Shadows = not low }, spillPart)
		P.embers = new("ParticleEmitter", {
			Texture = FX.ember, Rate = 0, Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(0.6, 2.2), SpreadAngle = Vector2.new(28, 28),
			EmissionDirection = Enum.NormalId.Top, Drag = 0.8, Acceleration = Vector3.new(0, 0.6, 0), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.07), NumberSequenceKeypoint.new(1, 0) }), Color = ColorSequence.new(P.color),
		}, spillPart)
		P.dust = new("ParticleEmitter", {
			Texture = SMOKE, Rate = 0, Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(0.3, 1.1), SpreadAngle = Vector2.new(70, 70),
			EmissionDirection = Enum.NormalId.Top, Drag = 1.6, Acceleration = Vector3.new(0, 0.35, 0), LightEmission = 0.05, LightInfluence = 1,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, RotSpeed = NumberRange.new(-40, 40),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22 * s), NumberSequenceKeypoint.new(1, 0.85 * s) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) }),
			Color = ColorSequence.new(Color3.fromRGB(176, 160, 138)),
		}, seam)
		local keyPart = part({
			Name = "KeyLight", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1,
			CFrame = CFrame.lookAt(P.centre + Vector3.new(-1.2, 6.4, 3.2), P.centre),
		}, model)
		P.key = new("SpotLight", { Face = Enum.NormalId.Front, Angle = 30, Range = 14, Brightness = 0, Color = LAMP_LIGHT, Shadows = false }, keyPart)

		onFrame(function(dt, now)
			if not model.Parent then
				return false
			end
			P.jolt *= math.exp(-dt * 8)
			local a = P.rattle + P.jolt
			local off = CFrame.new(math.noise(now * 23, i, 1) * a, math.abs(math.noise(now * 19, i, 2)) * a * 0.5 + P.jolt * 0.35, math.noise(now * 21, i, 3) * a)
				* CFrame.Angles(math.noise(now * 17, i, 4) * a * 0.25, math.noise(now * 11, i, 6) * a * 0.1, math.noise(now * 15, i, 5) * a * 0.25)
			local bodyCF = P.pv * CFrame.new(0, P.lift or 0, 0) * off -- lift: a Mythic case levitates (docs/39 stage 6)
			local still = bodyCF * P.pv:Inverse()
			for p, home in P.homes do
				p.CFrame = still * home
			end
			-- the lid chatters on its hinge while the case strains (the light spikes through the gap when it does)
			local chatter = if P.open > 0 then 0 else math.abs(math.noise(now * 31, i, 7)) * a * 0.9
			local lidRot = (bodyCF * P.hingeLocal) * CFrame.Angles(P.lidOpen + chatter, 0, 0) * (P.pv * P.hingeLocal):Inverse()
			for p, home in P.lidHomes do
				p.CFrame = lidRot * home
			end
			for _, L in P.latch do
				L.kick *= math.exp(-dt * 7)
				local r = (bodyCF * L.pivot) * CFrame.Angles(L.open + L.kick, 0, 0) * (P.pv * L.pivot):Inverse()
				L.part.CFrame = r * P.latchHomes[L.part]
			end
			-- the leak: seam + keyhole glow, breathing faster as it strains
			local breathe = 0.5 + 0.5 * math.sin(now * (2.2 + a * 70))
			local g = math.clamp(P.glow * (0.82 + 0.18 * breathe) + chatter * 6, 0, 2)
			-- solid glow parts, dimmed by colour (see-through overlapping parts would glow brighter where they overlap)
			P.seam.Transparency = if P.open > 0 then 1 else 0
			P.seam.Color = GLOW_DARK:Lerp(P.color, math.clamp(g * 1.0, 0, 1))
			P.keyhole.Transparency = 0
			P.keyhole.Color = GLOW_DARK:Lerp(P.color, math.clamp(g * 1.25, 0, 1))
			P.keyLeak.Color = P.color
			P.keyLeak.Brightness = g * 0.9
			P.leak.Color = P.color
			P.leak.Brightness = g * 1.5
			P.leak.Range = (4 + g * 3) * P.scale
			P.spill.Color = P.color
			P.spill.Brightness = P.open * (2.4 + breathe * 0.5)
			return true
		end)
		return P
	end
	if SET_OK then
		for i = 1, n do
			cases[i] = buildCase(i)
		end
	end

	-- the item model, scaled so its biggest side is `fit` studs, its centre at `centre`
	local function spawnItem(itemId: string, centre: Vector3, fit: number)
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
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Material = Enum.Material.Glass, Color = WHITE }, model)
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
			model:ScaleTo(model:GetScale() * (fit / biggest))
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

	-- ---------- the Appraiser (docs/20 stage 4) ----------
	-- An old appraiser sits on a stool at the right end of the bench, turned to the case. He is a client-only copy of a
	-- townsfolk look (ReplicatedStorage.Assets.Townsfolk), posed from code: every frame his joints ease towards a pose
	-- (AnimationConstraint.Transform; a Motor6D rig works the same). He leans in as the seals break; in the long version a
	-- short reaction shot after the reveal shows him: Relic = glasses off, Mythic = jumps up and the stool tips over,
	-- Secret = jumps up, the stool tips, and he backs away. No look in Assets = simply no Appraiser.
	local A = nil
	do
		local looks = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Townsfolk")
		local template = looks and (looks:FindFirstChild(APPRAISER_LOOK) or looks:FindFirstChildWhichIsA("Model"))
		local model = template and template:Clone()
		if model then
			model:ScaleTo(APPRAISER_SCALE) -- the townsfolk are small for this tall bench
		end
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local root = model and model:FindFirstChild("HumanoidRootPart")
		local head = model and model:FindFirstChild("Head")
		local upperLeg = model and model:FindFirstChild("RightUpperLeg")
		if model and humanoid and root and head and upperLeg and root:IsA("BasePart") and head:IsA("BasePart") and upperLeg:IsA("BasePart") then
			local joints = {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Anchored = d == root
				elseif d:IsA("LocalScript") or d:IsA("Script") or d:IsA("Animator") then
					d:Destroy() -- nothing may play animations over the poses
				elseif (d:IsA("AnimationConstraint") or d:IsA("Motor6D")) and d.Name ~= "Root" then
					joints[d.Name] = d
				end
			end
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.EvaluateStateMachine = false
			humanoid.BreakJointsOnDeath = false
			-- the stool height comes from the rig itself, so any look fits it
			local PERCH_DROP = 0.6 * APPRAISER_SCALE -- how much lower his hips sit on the stool than standing
			local standY = STAGE.Y + humanoid.HipHeight + root.Size.Y / 2
			local seat = Vector3.new(caseX + 7.4, STAGE.Y, caseZ + 3.3)
			local face = Vector3.new(caseX - seat.X, 0, caseZ - seat.Z).Unit
			local baseCF = CFrame.lookAt(Vector3.new(seat.X, standY, seat.Z), Vector3.new(seat.X, standY, seat.Z) + face)
			-- the stool (walnut, three legs): it tips over backwards about its back edge
			local stool = new("Model", { Name = "AppraiserStool" }, stage)
			local seatTop = humanoid.HipHeight - PERCH_DROP - upperLeg.Size.Z / 2 -- a tall workshop stool: the bench is high
			local stoolCF = CFrame.lookAt(seat - face * 0.1, seat - face * 0.1 + face)
			local WALNUT = Color3.fromRGB(78, 50, 32)
			part({ Name = "Seat", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 1.5, 1.5), CFrame = stoolCF * CFrame.new(0, seatTop - 0.11, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = WALNUT, Material = Enum.Material.Wood }, stool)
			for k = 0, 2 do
				local a = math.rad(k * 120 + 30)
				local off = Vector3.new(math.cos(a) * 0.5, (seatTop - 0.22) / 2, math.sin(a) * 0.5)
				part({ Name = "Leg", Size = Vector3.new(0.14, seatTop - 0.22, 0.14), CFrame = stoolCF * CFrame.new(off), Color = WALNUT, Material = Enum.Material.Wood }, stool)
			end
			stool.PrimaryPart = stool:FindFirstChild("Seat") :: BasePart
			local stoolHome = stool:GetPivot()
			-- round brass reading glasses on his nose; a Weld, so they can move to his hand
			local glasses = part({ Name = "Glasses", Size = Vector3.new(0.6, 0.2, 0.05), Transparency = 1 }, model)
			glasses.Anchored = false
			local hs = head.Size
			for side = -1, 1, 2 do
				local ring = part({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, hs.X * 0.27, hs.X * 0.27), Color = Color3.fromRGB(196, 158, 84), Material = Enum.Material.Metal }, glasses)
				ring.Anchored = false
				ring.CFrame = glasses.CFrame * CFrame.new(side * hs.X * 0.16, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
				new("WeldConstraint", { Part0 = glasses, Part1 = ring }, ring)
				local lens = part({ Name = "Lens", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, hs.X * 0.22, hs.X * 0.22), Color = Color3.fromRGB(220, 236, 255), Material = Enum.Material.Glass, Transparency = 0.55 }, glasses)
				lens.Anchored = false
				lens.CFrame = ring.CFrame
				new("WeldConstraint", { Part0 = glasses, Part1 = lens }, lens)
			end
			local ON_NOSE = CFrame.new(0, hs.Y * 0.08, -(hs.Z / 2 + 0.05))
			local IN_HAND = CFrame.new(0, -0.25, -0.2) * CFrame.Angles(math.rad(-70), 0, 0)
			local glassesWeld = new("Weld", { Part0 = head, Part1 = glasses, C0 = ON_NOSE }, glasses)
			root.CFrame = baseCF
			model.Name = "Appraiser"
			model.Parent = stage

			-- poses: degrees per joint (X = swing forward, Z = out to the side), sit = how far down on the stool, back = studs
			local function P(j, sit, back) return { j = j, sit = sit, back = back or 0 } end
			local SEATED_LEGS = { LeftHip = { 72, 0, 4 }, RightHip = { 72, 0, -4 }, LeftKnee = { -62, 0, 0 }, RightKnee = { -62, 0, 0 } }
			local function seated(extra)
				local j = table.clone(SEATED_LEGS)
				for k, v in extra do
					j[k] = v
				end
				return j
			end
			local POSES = {
				sit = P(seated({ Waist = { -8, 0, 0 }, Neck = { -10, 0, 0 }, LeftShoulder = { 38, 0, 6 }, RightShoulder = { 38, 0, -6 }, LeftElbow = { 50, 0, 0 }, RightElbow = { 50, 0, 0 } }), 1),
				lean = P(seated({ Waist = { -30, 0, 0 }, Neck = { -6, 0, 0 }, LeftShoulder = { 62, 0, 10 }, RightShoulder = { 62, 0, -10 }, LeftElbow = { 40, 0, 0 }, RightElbow = { 40, 0, 0 } }), 1),
				slump = P(seated({ Waist = { 4, 0, 0 }, Neck = { -22, 0, 0 }, LeftShoulder = { 8, 0, 4 }, RightShoulder = { 8, 0, -4 }, LeftElbow = { 25, 0, 0 }, RightElbow = { 25, 0, 0 } }), 1),
				glassesUp = P(seated({ Waist = { -4, 0, 0 }, Neck = { 4, 0, 0 }, LeftShoulder = { 30, 0, 6 }, LeftElbow = { 45, 0, 0 }, RightShoulder = { 105, 0, -24 }, RightElbow = { 118, 0, 0 } }), 1),
				glassesDown = P(seated({ Waist = { 4, 0, 0 }, Neck = { 8, 0, 0 }, LeftShoulder = { 30, 0, 6 }, LeftElbow = { 45, 0, 0 }, RightShoulder = { 48, 0, 6 }, RightElbow = { 70, 0, 0 } }), 1),
				jump = P({ Waist = { 10, 0, 0 }, Neck = { 12, 0, 0 }, LeftShoulder = { 30, 0, -40 }, RightShoulder = { 30, 0, 40 }, LeftElbow = { 50, 0, 0 }, RightElbow = { 50, 0, 0 } }, 0),
				backAway = P({ Waist = { 14, 0, 0 }, Neck = { 10, 0, 0 }, LeftShoulder = { 85, 0, -18 }, RightShoulder = { 85, 0, 18 }, LeftElbow = { 55, 0, 0 }, RightElbow = { 55, 0, 0 }, LeftHip = { -12, 0, 0 }, RightKnee = { -20, 0, 0 } }, 0, 2.6),
			}
			A = { pose = POSES.sit, speed = 6, sit = 1, back = 0, cur = {}, tip = 0, tipTo = 0, tipT = 0, drop = PERCH_DROP, alive = true }
			for name, v in POSES.sit.j do
				A.cur[name] = Vector3.new(v[1], v[2], v[3])
			end
			local backDir = -face
			local tipAxis = face:Cross(UP) -- a positive turn about it takes the stool's top backwards
			local tipPivot = Vector3.new(seat.X, STAGE.Y, seat.Z) + backDir * 0.75 - face * 0.1
			local born = os.clock()
			onFrame(function(dt)
				if not model.Parent then
					A.alive = false
					return false
				end
				local a = 1 - math.exp(-dt * A.speed)
				for name, joint in joints do
					local t = A.pose.j[name]
					local goal = if t then Vector3.new(t[1], t[2], t[3]) else Vector3.zero
					local c = (A.cur[name] or Vector3.zero):Lerp(goal, a)
					A.cur[name] = c
					local breath = if name == "Waist" then math.sin((os.clock() - born) * 1.7) * 1.2 else 0
					joint.Transform = CFrame.Angles(math.rad(c.X + breath), math.rad(c.Y), math.rad(c.Z))
				end
				A.sit += (A.pose.sit - A.sit) * a
				A.back += (A.pose.back - A.back) * (1 - math.exp(-dt * 2.2))
				root.CFrame = baseCF * CFrame.new(0, -A.drop * A.sit, A.back)
				-- the stool: a quick fall, one bounce on the floor
				if A.tipTo ~= A.tip then
					local k = math.clamp((os.clock() - A.tipT) / 0.55, 0, 1)
					local ang = ease(k, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out) * A.tipTo
					stool:PivotTo(CFrame.new(tipPivot) * CFrame.fromAxisAngle(tipAxis, ang) * CFrame.new(-tipPivot) * stoolHome)
					if k >= 1 then
						A.tip = A.tipTo
					end
				end
				return true
			end)
			function A.set(name: string, speed: number?)
				A.pose = POSES[name] or POSES.sit
				A.speed = speed or 6
			end
			-- lean in a little more with every seal (k 0..1)
			function A.lean(k: number, speed: number?)
				local s, l = POSES.sit.j, POSES.lean.j
				local j = {}
				for name, v in l do
					local b = s[name] or { 0, 0, 0 }
					j[name] = { lerp(b[1], v[1], k), lerp(b[2], v[2], k), lerp(b[3], v[3], k) }
				end
				A.pose = { j = j, sit = 1, back = 0 }
				A.speed = speed or 4
			end
			-- back on his stool, glasses on, stool upright (between cases, while the camera is on the next case)
			function A.reset()
				A.set("sit")
				A.tip, A.tipTo = 0, 0
				stool:PivotTo(stoolHome)
				glassesWeld.Part0 = head
				glassesWeld.C0 = ON_NOSE
			end
			local function waitAlive(t: number): boolean
				task.wait(t)
				return A.alive
			end
			function A.react(rarity: string)
				if rarity == "Relic" then
					A.set("glassesUp", 9)
					if not waitAlive(0.42) then return end
					glassesWeld.Part0 = model:FindFirstChild("RightHand") or head
					glassesWeld.C0 = if glassesWeld.Part0 == head then ON_NOSE else IN_HAND
					A.set("glassesDown", 5)
				else
					A.set("jump", 16)
					if not waitAlive(0.06) then return end
					A.tipT, A.tipTo = os.clock(), math.rad(86)
					task.delay(0.2, function()
						if A.alive then
							play("impact", 0.35)
						end
					end)
					if rarity == "Secret" then
						if not waitAlive(0.45) then return end
						A.set("backAway", 5)
					end
				end
			end
			-- where to frame him in the reaction shot
			A.headPos = function(): Vector3
				return head.Position
			end
		elseif model then
			model:Destroy()
		end
	end

	-- the reaction shot (long version only): a wide look at the open case and the Appraiser as he reacts
	local REACT_SECS = { Relic = 1.7, Mythic = 1.5, Secret = 2.1 }
	local function reactionShot(P, find): boolean
		if not (A and A.alive and REACT_SECS[find.rarity]) then
			return false
		end
		phase("react")
		-- over the open case's shoulder, towards his face (he sits turned to the case)
		local look = A.headPos():Lerp(P.centre, 0.3) - UP * 0.5
		cutTo({ eye = P.centre + Vector3.new(-3.6, 1.7, 5.2), target = look, fov = 40 })
		moveTo({ eye = P.centre + Vector3.new(-3.2, 1.6, 4.7), target = look, fov = 38 }, REACT_SECS[find.rarity] + 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		beat(0.22)
		task.spawn(A.react, find.rarity)
		beat(REACT_SECS[find.rarity])
		phase("reacted") -- test hook: DF_RevealPauseAt = "reacted" freezes on his final pose
		return true
	end

	-- ---------- the title card: quiet and typeset, not a sticker ----------
	local function showTitle(find)
		local color = rarityColor(find.rarity)
		local frame = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.875), Size = UDim2.fromScale(0.8, 0.22),
			BackgroundTransparency = 1, ZIndex = 30,
		}, gui)
		local function text(props)
			props.BackgroundTransparency = 1
			props.TextScaled = true
			props.TextTransparency = 1
			props.AnchorPoint = Vector2.new(0.5, 0)
			return new("TextLabel", props, frame)
		end
		-- the rarity: readable, in its own colour (docs/39 stage 4: it was 18 px and easy to miss)
		local label = text({ Position = UDim2.fromScale(0.5, 0.0), Size = UDim2.fromScale(0.5, 0.17), FontFace = FONT_CAPS, TextColor3 = lighten(color, 0.2), Text = spaced(find.rarity), ZIndex = 31 })
		new("UITextSizeConstraint", { MaxTextSize = 30 }, label)
		new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.45 }, label)
		local rules = {}
		for _, side in { -1, 1 } do
			local r = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.2, 0.105), Size = UDim2.new(0, 0, 0, 1),
				BackgroundColor3 = lighten(color, 0.3), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 31,
			}, frame)
			new("UIGradient", {
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, if side < 0 then 1 else 0), NumberSequenceKeypoint.new(1, if side < 0 then 0 else 1) }),
			}, r)
			table.insert(rules, r)
		end
		local shadow = text({ Position = UDim2.new(0.5, 0, 0.22, 2), Size = UDim2.fromScale(1, 0.44), FontFace = FONT_NAME, TextColor3 = Color3.new(0, 0, 0), Text = find.name, ZIndex = 31 })
		new("UITextSizeConstraint", { MaxTextSize = 58 }, shadow)
		local name = text({ Position = UDim2.fromScale(0.5, 0.22), Size = UDim2.fromScale(1, 0.44), FontFace = FONT_NAME, TextColor3 = Color3.fromRGB(255, 246, 232), Text = find.name, ZIndex = 32 })
		new("UITextSizeConstraint", { MaxTextSize = 58 }, name)
		local sub
		if find.isNew then
			sub = text({ Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.7, 0.17), FontFace = FONT_ITALIC, TextColor3 = WARM, Text = "a new find for your collection", ZIndex = 31 })
			new("UITextSizeConstraint", { MaxTextSize = 22 }, sub)
		end
		-- fade up and settle: the rarity first, then the name, then the line under it
		local function rise(o: TextLabel, delay: number, alpha: number)
			local goal = o.Position
			o.Position = goal + UDim2.fromScale(0, 0.06)
			task.delay(delay, function()
				if o.Parent then
					tween(o, 0.9, { TextTransparency = alpha, Position = goal }, Enum.EasingStyle.Quint)
				end
			end)
		end
		rise(label, 0, 0)
		rise(shadow, 0.15, 0.55)
		rise(name, 0.15, 0)
		if sub then
			rise(sub, 0.6, 0.2)
		end
		task.delay(0.1, function()
			for _, r in rules do
				tween(r, 0.8, { Size = UDim2.new(0.12, 0, 0, 1) }, Enum.EasingStyle.Quint)
			end
		end)
		-- the verdict (docs/20 stage 2): an ink stamp slams onto the card after the name has settled
		local verdict = VERDICT[find.rarity]
		if verdict then
			local stamp = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.86, 0.1), Size = UDim2.fromScale(0.3, 0.3),
				BackgroundTransparency = 1, Rotation = -9 + rng:NextNumber(-2, 2), ZIndex = 33, Visible = false,
			}, frame)
			new("UICorner", { CornerRadius = UDim.new(0.12, 0) }, stamp)
			local border = new("UIStroke", { Color = STAMP_INK, Thickness = 3, Transparency = 0.1 }, stamp)
			local ink = new("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.88, 0.7),
				BackgroundTransparency = 1, FontFace = Font.new(FONT_CAPS.Family, Enum.FontWeight.Bold), TextScaled = true,
				TextColor3 = STAMP_INK, TextTransparency = 0.1, Text = verdict, ZIndex = 34,
			}, stamp)
			local scale = new("UIScale", { Scale = 2.6 }, stamp)
			task.delay(0.95, function()
				if not frame.Parent then
					return
				end
				stamp.Visible = true
				tween(scale, 0.13, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(0.13, function()
					if not frame.Parent then
						return
					end
					play("impact", 0.55)
					punch(1.5, 0.12)
					-- a little ink squash on impact, then it settles
					scale.Scale = 0.94
					tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
					if not (find.isNew and not fast and not reduce) then
						return
					end
					local at = stamp.Position
					if find.rarity == "Relic" then
						-- docs/39 stage 5: ink splats out round the stamp (they fade with the title)
						for _ = 1, 9 do
							local d = rng:NextNumber(0.02, 0.06)
							local blot = new("Frame", {
								AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromScale(d, d * 3), BackgroundColor3 = STAMP_INK,
								BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 32,
							}, frame)
							new("UICorner", { CornerRadius = UDim.new(1, 0) }, blot)
							new("UIAspectRatioConstraint", { AspectRatio = rng:NextNumber(0.8, 1.3) }, blot) -- round, whatever the card's shape
							local a = rng:NextNumber(0, math.pi * 2)
							local r = rng:NextNumber(0.1, 0.2)
							tween(blot, 0.12, { Position = at + UDim2.fromScale(math.cos(a) * r, math.sin(a) * r * 5) })
						end
					elseif find.rarity == "Mythic" then
						-- docs/39 stage 6: the verdict shatters onto the screen: glass shards burst out of the stamp
						for _ = 1, 16 do
							local d = rng:NextNumber(0.03, 0.07)
							local shard = new("ImageLabel", {
								AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromScale(d, d * 3), BackgroundTransparency = 1,
								Image = "rbxassetid://98894193057604", ImageColor3 = lighten(rarityColor("Mythic"), 0.5), Rotation = rng:NextNumber(0, 360), ZIndex = 35,
							}, frame)
							new("UIAspectRatioConstraint", { AspectRatio = 0.45 }, shard)
							local a = rng:NextNumber(0, math.pi * 2)
							local r = rng:NextNumber(0.25, 0.6)
							tween(shard, 0.6, { Position = at + UDim2.fromScale(math.cos(a) * r, math.sin(a) * r * 5), Rotation = shard.Rotation + rng:NextNumber(-200, 200), ImageTransparency = 1 })
							task.delay(0.65, function()
								shard:Destroy()
							end)
						end
						play("glitch2", 0.5)
					end
				end)
			end)
			-- hideTitle fades every TextLabel and Frame; the stamp's border (a UIStroke) follows its text
			task.spawn(function()
				while frame.Parent and ink.TextTransparency < 0.99 do
					border.Transparency = math.max(0.1, ink.TextTransparency)
					task.wait(0.05)
				end
				border.Transparency = 1
			end)
		elseif find.rarity == "Secret" then
			-- no verdict: a handwritten line types itself out, letter by letter (all at once in the short version)
			local secretLine = SECRET_LINE .. " " .. player.DisplayName .. "."
			local line = text({
				Position = UDim2.fromScale(0.5, 1.09), Size = UDim2.fromScale(0.7, 0.19), FontFace = FONT_ITALIC, -- inside the letterbox bar, like a subtitle
				TextColor3 = Color3.fromRGB(255, 236, 228), Text = secretLine, ZIndex = 32,
			})
			new("UITextSizeConstraint", { MaxTextSize = 26 }, line)
			local long = find.isNew and not fast
			line.MaxVisibleGraphemes = if long then 0 else -1
			task.delay(if long then 1.1 else 0.5, function()
				if not frame.Parent then
					return
				end
				tween(line, 0.3, { TextTransparency = 0.05 })
				if long then
					for i = 1, #secretLine do
						if not frame.Parent then
							return
						end
						line.MaxVisibleGraphemes = i
						task.wait(if string.sub(secretLine, i, i) == " " then 0.09 else 0.055)
					end
				end
			end)
		end
		-- a Secret's name stutters in (red / cyan copies jitter for half a second)
		if find.rarity == "Secret" and not reduce then
			local ghosts = {}
			for _, c in { Color3.fromRGB(255, 40, 60), Color3.fromRGB(40, 230, 255) } do
				local g = name:Clone()
				g.TextColor3 = c
				g.ZIndex = 31
				g.Parent = frame
				table.insert(ghosts, g)
			end
			local t0 = os.clock()
			onFrame(function()
				local t = os.clock() - t0 - 0.15
				if t > 0.55 or not frame.Parent then
					for _, g in ghosts do
						g:Destroy()
					end
					return false
				end
				for k, g in ghosts do
					local amp = math.max(0, 1 - t / 0.55) * 0.008
					g.TextTransparency = 0.5
					g.Position = UDim2.fromScale(0.5 + rng:NextNumber(-1, 1) * amp * (if k == 1 then 1 else -1), 0.22 + rng:NextNumber(-0.5, 0.5) * amp)
				end
				return true
			end)
		end
		return function()
			for _, d in frame:GetDescendants() do
				if d:IsA("TextLabel") then
					tween(d, 0.5, { TextTransparency = 1 })
				elseif d:IsA("Frame") then
					tween(d, 0.5, { BackgroundTransparency = 1 })
				end
			end
			task.delay(0.55, function()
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
		barsIn(if firstLong then 0.9 else 0.4)
		filmLook(true)
		S.filmOn = true
		if anchor and firstLong then -- a repeat skips the crate in the shop: straight into the room (docs/39 stage 4, ≤ 6 s)
			crate = spawnCrate(anchor)
			hideDeliveryBoxes()
			S.hideChar = true
			local c, inward, right = crate.centre, anchor.LookVector, anchor.RightVector
			local wide = { eye = c + inward * 9 + right * 3.2 + UP * 3.4, target = c + UP * 0.15, fov = 46 }
			play("whoosh")
			-- docs/39 stage 4: about 2 s here (was ~3.5). A whip-pan, not a glide: the player came for the case, not the shop
			if near then
				moveTo(wide, 0.55 * slow, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, (rig.eye + wide.eye) / 2 + UP * 3)
			else
				flashScreen(Color3.new(0, 0, 0), 0, 0.4)
				cutTo(wide)
			end
			-- the crate wakes up: it glows, rattles harder and harder, the lid lifts on the light
			tween(crate.glow, 0.7 * slow, { Transparency = 0.15 })
			tween(crate.light, 0.7 * slow, { Brightness = 3 })
			local t0 = os.clock()
			onFrame(function()
				if not crate.model.Parent or S.leftShop then
					return false
				end
				local k = math.clamp((os.clock() - t0) / (1.4 * slow), 0, 1)
				crate.rattle = 0.01 + k * k * 0.07
				crate.lift = k * 0.12
				return true
			end)
			beat(0.6 * slow)
			S.drone = play("drone", 0)
			if S.drone then
				tween(S.drone, 1.2, { Volume = SoundsConfig.CUTSCENE.drone.volume })
			end
			moveTo({ eye = c + inward * 5.4 + right * 1.5 + UP * 2.1, target = c + UP * 0.3, fov = 40 }, 0.45 * slow, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			beat(0.45 * slow)
			-- push into the gap: the crate's warm light swallows the frame, then a cut to black
			play("riser")
			local dive = 0.4 * slow + 0.05
			moveTo({ eye = crate.top + UP * 0.25 + inward * 0.2, target = crate.top - UP * 2, fov = 92 }, dive, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			flash.BackgroundColor3 = LAMP_ON:Lerp(rarityColor("Epic"), 0.35)
			tween(flash, dive * 0.9, { BackgroundTransparency = 0.05 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			beat(dive)
		else
			play("whoosh")
			tween(black, 0.25, { BackgroundTransparency = 0 })
			beat(0.25)
		end
		S.leftShop = true
		black.BackgroundTransparency = 0 -- the back room is dark until the lamp clicks on
		flash.BackgroundTransparency = 1
	end

	local function benchMid(): Vector3
		return Vector3.new(caseX, benchTopY + 1.0, caseZ)
	end

	local function establish()
		S.inSet = true
		applyInterior()
		-- the town's grade is warm; under a tungsten lamp that turns everything orange: cooler and a touch less saturated in here
		gradeFor(finds[1].rarity, 0)
		setLamp(0)
		local firstLong = (not fast) and finds[1].isNew
		local mid = benchMid()
		local back = 11.5 + math.max(0, n - 2) * 0.8
		cutTo({ eye = mid + Vector3.new(3.0, 2.6, back), target = mid + UP * 0.4, fov = 38 })
		moveTo({ eye = mid + Vector3.new(1.4, 1.8, back - 3.4), target = mid + UP * 0.2, fov = 35 }, if firstLong then 3.0 else 1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		-- docs/39 stage 4: the lamp clicks on almost at once (the room was ~3 s of waiting before the first hold)
		beat(if firstLong then 0.15 else 0.08)
		phase("stage")
		-- the lamp clicks on and stutters before it holds (a repeat: it just comes on)
		play("lightOn")
		black.BackgroundTransparency = 1
		setLamp(1)
		if firstLong then
			beat(0.06)
			setLamp(0.12)
			beat(0.1)
			setLamp(0.85)
			beat(0.05)
			setLamp(0.25)
			beat(0.14)
			setLamp(1)
		end
		if deskLight then
			tween(deskLight, 0.6, { Brightness = 1.1 })
		end
		beat(if firstLong then 0.2 else 0.1)
		-- every sealed case shows a thin line of light at its seam
		for _, P in cases do
			P.color = rarityColor("Epic")
			P.glow = 0.45
			P.rattle = 0.002
			beat(if firstLong then 0.08 else 0.04)
		end
		if n > 1 then
			setCounter(string.format("%d   SPECIAL   FINDS", n))
		end
		beat(if firstLong then 0.35 else 0.12)
	end

	-- close angles for the strain beats (from the aim point, +Z = towards the camera): keyhole, low side, high three-quarter, latch
	local INSERTS = {
		{ off = Vector3.new(0.5, 0.15, 3.6), aim = "keyhole", fov = 32 },
		{ off = Vector3.new(-3.3, -0.3, 3.7), aim = "centre", fov = 36 },
		{ off = Vector3.new(2.4, 2.3, 3.6), aim = "centre", fov = 34 },
		{ off = Vector3.new(1.9, 0.45, 3.0), aim = "latch", fov = 30 },
	}
	local function aimPoint(P, which: string): Vector3
		if which == "keyhole" then
			return P.keyhole.Position
		elseif which == "latch" then
			return P.latchR.Position
		end
		return P.centre
	end

	-- ===== docs/39 stages 5-7: the signature moments (Relic "The Memory", Mythic "The Storm", Secret "The Silence") =====
	local MAGENTA = rarityColor("Mythic")
	local BRONZE = Color3.fromRGB(205, 140, 80)
	local BLOOD = Color3.fromRGB(255, 18, 28)

	-- Mythic: the case levitates. Eases P.lift (studs, read by the case's pose every frame) to `to` over `seconds`
	local function liftTo(P, to: number, seconds: number)
		local from = P.lift or 0
		local t0 = os.clock()
		P.liftToken = (P.liftToken or 0) + 1
		local mine = P.liftToken
		onFrame(function()
			if P.liftToken ~= mine then
				return false
			end
			local k = if seconds <= 0 then 1 else math.clamp((os.clock() - t0) / seconds, 0, 1)
			P.lift = lerp(from, to, ease(k, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
			return k < 1
		end)
	end

	-- a jagged neon bolt between two points in the room, gone after `life` seconds (Mythic: lightning between the latches)
	local function bolt3D(a: Vector3, b: Vector3, color: Color3, width: number, life: number)
		if reduce then
			return
		end
		local dir = b - a
		local len = dir.Magnitude
		if len < 1e-3 then
			return
		end
		local side = dir:Cross(Vector3.zAxis)
		side = if side.Magnitude < 1e-3 then Vector3.xAxis else side.Unit
		local up2 = dir.Unit:Cross(side)
		local prev = a
		for k = 1, 6 do
			local p = if k == 6 then b else a + dir * (k / 6) + (side * rng:NextNumber(-1, 1) + up2 * rng:NextNumber(-1, 1)) * len * 0.12
			local seg = part({
				Name = "Bolt", Material = Enum.Material.Neon, Color = color, CastShadow = false,
				Size = Vector3.new(width, width, (p - prev).Magnitude), CFrame = CFrame.lookAt((prev + p) / 2, p),
			}, stage)
			task.delay(life, function()
				seg:Destroy()
			end)
			prev = p
		end
	end

	-- a ring of glowing rune tiles turning round a point (Relic: under the item; Mythic: orbiting it). Runs until `seconds`.
	local function runeRing(centre: Vector3, radius: number, color: Color3, tilt: CFrame, speed: number, seconds: number, tile: number)
		if reduce then
			return
		end
		local tiles = {}
		local count = if low then 8 else 14
		for k = 1, count do
			tiles[k] = part({
				Name = "Rune", Material = Enum.Material.Neon, Color = color, CastShadow = false, Transparency = 1,
				Size = Vector3.new(tile, tile * 0.25, tile * (if k % 3 == 0 then 1.8 else 1)),
			}, stage)
		end
		local t0 = warp.t
		onFrame(function()
			local t = warp.t - t0
			if t > seconds or not stage.Parent then
				for _, p in tiles do
					p:Destroy()
				end
				return false
			end
			local fade = math.min(t / 0.4, 1) * math.clamp((seconds - t) / 0.5, 0, 1)
			for k, p in tiles do
				local a = (k / count) * math.pi * 2 + t * speed
				p.CFrame = CFrame.new(centre) * tilt * CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0)
				p.Transparency = 1 - fade * 0.85
			end
			return true
		end)
	end

	-- Relic: the memory flash. For a moment the scene becomes an old sepia photograph (grade + a cream photo border + a
	-- flash), then snaps back to colour
	local function memoryFlash(seconds: number)
		flashScreen(Color3.fromRGB(255, 240, 210), 0.7, 0.3)
		local was = { TintColor = grade.TintColor, Saturation = grade.Saturation, Contrast = grade.Contrast, Brightness = grade.Brightness }
		grade.TintColor = Color3.fromRGB(255, 218, 165)
		grade.Saturation = -1
		grade.Contrast = 0.32
		grade.Brightness = 0.05
		local photo = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 19 }, gui)
		local border = new("UIStroke", { Color = Color3.fromRGB(246, 236, 214), Thickness = 26, Transparency = 0.05, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, photo)
		local grain = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = vignette.Image, ImageColor3 = Color3.fromRGB(70, 45, 20), ImageTransparency = 0.35, ZIndex = 19 }, photo)
		play("whooshOut", 0.6)
		beat(seconds)
		flashScreen(WHITE, 0.5, 0.25)
		for k, v in was do
			(grade :: any)[k] = v
		end
		border:Destroy()
		grain:Destroy()
		photo:Destroy()
	end

	-- Secret: red veins spread across the front of the case from the keyhole, the only colour in a grey world
	local function redVeins(P, seconds: number)
		if reduce then
			return
		end
		local s = P.scale
		local front = P.keyhole.Position + Vector3.new(0, 0, 0.03 * s)
		local veins = {}
		for v = 1, (if low then 4 else 7) do
			local ang = (v / 7) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local pos = front
			for k = 1, 5 do
				ang += rng:NextNumber(-0.6, 0.6)
				local len = rng:NextNumber(0.07, 0.15) * s
				local nextPos = pos + Vector3.new(math.cos(ang), math.sin(ang) * 0.6, 0) * len
				table.insert(veins, { from = pos, to = nextPos, at = (k - 1) / 5, w = (0.026 - k * 0.004) * s })
				pos = nextPos
			end
		end
		local parts = {}
		for i, v in veins do
			parts[i] = part({ Name = "Vein", Material = Enum.Material.Neon, Color = BLOOD, CastShadow = false, Transparency = 1, Size = Vector3.new(0.01, 0.01, 0.01) }, stage)
		end
		local t0 = os.clock()
		onFrame(function()
			local k = math.clamp((os.clock() - t0) / seconds, 0, 1)
			for i, v in veins do
				local p = parts[i]
				if not p.Parent then
					return false
				end
				local local01 = math.clamp((k - v.at) * 5, 0, 1)
				if local01 > 0 then
					local tip = v.from:Lerp(v.to, local01)
					p.Size = Vector3.new(math.max(v.w, 0.012), math.max(v.w, 0.012) * 0.5, math.max((tip - v.from).Magnitude, 0.01))
					p.CFrame = CFrame.lookAt((v.from + tip) / 2, tip + Vector3.new(0, 0, 1e-4))
					p.Transparency = 0
				end
			end
			if P.open > 0 then
				for _, p in parts do
					p:Destroy()
				end
				return false
			end
			return true
		end)
	end

	local function strainStep(P, rarity: string, k: number, long: boolean)
		local color = rarityColor(rarity)
		-- hard cut on the hit, then a slow drift in
		local ins = INSERTS[((k - 1) % #INSERTS) + 1]
		local aim = aimPoint(P, ins.aim)
		cutTo({ eye = aim + ins.off * P.scale, target = aim, fov = ins.fov })
		moveTo({ eye = aim + ins.off * P.scale * 0.88, target = aim, fov = ins.fov - 2 }, if long then 1.5 else 0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		play("crack")
		if rarity == "Legendary" then
			play("stepLegendary")
		elseif rarity == "Relic" then
			play("stepRelic")
		elseif rarity == "Mythic" then
			play("stepMythic")
		end
		-- the case jolts, dust shakes out of the seam, a latch strains, the light inside turns the next colour
		P.color = color
		P.glow = 0.45 + k * 0.22
		P.jolt = 0.05 + k * 0.012
		P.dust:Emit(if low then 4 else 8 + k * 3)
		P.latch[if k % 2 == 1 then "R" else "L"].kick = 0.18 + k * 0.05
		flickerLamp({ { 0.55, 0.05 }, { 1, 0.06 }, { 0.8, 0.04 } })
		local storm = long and (P.target == "Mythic" or P.target == "Secret")
		if lampSpot then
			lampSpot.Color = if storm then LAMP_LIGHT:Lerp(MAGENTA, 0.5) else LAMP_LIGHT:Lerp(color, 0.1)
		end
		punch(-2 - k * 0.6, 0.08 + k * 0.02)
		if storm then
			-- docs/39 stage 6: magenta lightning arcs between the latches and the case rises off the bench a little more
			local s = P.scale
			task.spawn(function()
				for _ = 1, 3 do
					if not P.latch.L.part.Parent then
						return
					end
					bolt3D(P.latch.L.part.Position, P.latch.R.part.Position, lighten(MAGENTA, 0.35), 0.035 * s, 0.07)
					bolt3D(P.latch.L.part.Position, P.centre + UP * 0.9 * s, MAGENTA, 0.025 * s, 0.07)
					task.wait(0.1)
				end
			end)
			liftTo(P, (P.lift or 0) + 0.14 * s, 0.7)
		elseif long and P.target == "Relic" then
			-- docs/39 stage 5: every crack of a Relic puffs a cloud of old dust out of the seam
			P.dust:Emit(if low then 6 else 18)
		end
	end

	local function secretDark(P, long: boolean)
		-- docs/39 stage 7, "The Silence": the world drains to black and white and the dust stops dead in the air
		tween(grade, if long then 1.2 else 0.4, { Saturation = -0.82, Contrast = 0.3, TintColor = WHITE }) -- (not -1: full grey would drain the red veins too; Roblox has no selective colour)
		if not reduce then
			P.dust.TimeScale = 0
			if motes then
				motes.TimeScale = 0
			end
		end
		liftTo(P, 0, 0.15)
		-- the bulb flares and dies
		play("crack", 1.2)
		punch(-4, 0.25)
		setLamp(1.5)
		beat(0.05)
		S.lampDead = true
		setLamp(0)
		if deskLight then
			deskLight.Brightness = 0
		end
		if deskBulb then
			deskBulb.Material = Enum.Material.SmoothPlastic
			deskBulb.Color = LAMP_OFF
		end
		if windowLight then
			windowLight.Brightness = 0.12
		end
		for _, Q in cases do
			if Q ~= P then
				Q.savedGlow = Q.glow
				Q.glow = 0
			end
		end
		fadeSound(S.drone, 0.25)
		S.drone = nil
		-- a whisper in the dark: the drone bed pitched far down and quiet, a voice under the heartbeat
		local whisper = play("drone", 0)
		if whisper then
			whisper.PlaybackSpeed = 0.45
			tween(whisper, 1.4, { Volume = 0.32 })
			S.whisper = whisper
		end
		P.rattle = 0
		P.color = Color3.fromRGB(255, 18, 28)
		P.glow = 0.12
		beat(if long then 1.0 else 0.4)
		-- a heartbeat in the dark: the keyhole pulses red with it
		local kh = P.keyhole.Position
		cutTo({ eye = kh + Vector3.new(0.25, 0.06, 1.9) * P.scale, target = kh, fov = 28 })
		moveTo({ eye = kh + Vector3.new(0.2, 0.05, 1.6) * P.scale, target = kh, fov = 26 }, 2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		play("heartbeat")
		redVeins(P, if long then 1.8 else 0.8) -- red veins spread from the keyhole: the only colour on screen
		vignette.ImageColor3 = Color3.fromRGB(90, 0, 8)
		for _ = 1, 2 do
			P.glow = 1.1
			P.jolt = 0.02
			tween(vignette, 0.12, { ImageTransparency = 0.1 })
			beat(0.14)
			P.glow = 0.2
			tween(vignette, 0.4, { ImageTransparency = 0.5 })
			beat(if long then 0.5 else 0.2)
		end
		beat(if long then 0.3 else 0.1)
		phase("glitch")
		-- the glitch: the room stutters back, drained of colour
		vignette.ImageColor3 = Color3.new(0, 0, 0)
		vignette.ImageTransparency = 0.2
		grade.Saturation = -1
		grade.Contrast = 0.45
		play("glitch")
		play("glitch2")
		P.color = WHITE
		P.glow = 1.6
		P.rattle = 0.06
		local secs = if reduce then 0.35 else (if long then 0.9 else 0.45)
		if not reduce then
			glitchScreen(secs)
		end
		local t0 = os.clock()
		while os.clock() - t0 < secs do
			setLamp(rng:NextNumber(0.2, 1))
			if not reduce then
				local ins = INSERTS[rng:NextInteger(1, #INSERTS)]
				local aim = aimPoint(P, ins.aim)
				cutTo({ eye = aim + ins.off * P.scale * rng:NextNumber(0.8, 1.05), target = aim, fov = ins.fov + rng:NextNumber(-5, 5), roll = rng:NextNumber(-0.07, 0.07) })
				P.dust:Emit(3)
			end
			beat(rng:NextNumber(0.05, 0.09))
		end
		cutTo({ eye = P.centre + Vector3.new(0.4, 0.4, 4.2) * P.scale, target = P.centre, fov = 34 })
	end

	local function reveal(P, find, long: boolean)
		local color = rarityColor(find.rarity)
		local rank = RANK[find.rarity] or 3
		-- hit-stop: everything holds its breath
		freeze = true
		if S.drone then
			fadeSound(S.drone, 0.08)
			S.drone = nil
		end
		if S.whisper then
			fadeSound(S.whisper, 0.6)
			S.whisper = nil
		end
		local sig = long and not reduce -- the signature moments are for first-ever finds (docs/39 stages 5-7)
		S.storm = (S.storm or 0) + 1 -- the window lightning stops
		-- Mythic: the hanging case freezes for a beat, then slams down onto the bench as it blows open
		beat(if sig and find.rarity == "Mythic" then 0.3 else 0.13)
		liftTo(P, 0, 0.1)
		freeze = false
		P.dust.TimeScale = 1 -- (a Secret froze the dust in the air)
		if motes then
			motes.TimeScale = 1
		end
		local silent = sig and find.rarity == "Secret" -- the Secret opens with no sound at all
		-- the slow-motion finale (first-ever finds): time crawls as the case gives, then eases back to speed.
		-- The hit plays again pitched down and stretched, like the world dragging it out
		if long and not reduce then
			slowmo = 0.16
			local sub = if silent then nil else play("impact", 0.8)
			if sub then
				sub.PlaybackSpeed = 0.5
			end
		end
		-- the room comes back: lamp, desk lamp, colour
		S.lampDead = false
		setLamp(1)
		if lampSpot then
			lampSpot.Color = LAMP_LIGHT
		end
		if deskLight then
			deskLight.Brightness = 1.1
		end
		if deskBulb then
			deskBulb.Material = Enum.Material.Neon
			deskBulb.Color = LAMP_ON
		end
		if windowLight then
			windowLight.Brightness = 0.55
		end
		for _, Q in cases do
			if Q.savedGlow then
				Q.glow = Q.savedGlow
				Q.savedGlow = nil
			end
		end
		if silent then
			-- the world stays black and white (the colour floods back out of the item later); one red shaft lights it
			grade.Saturation = -0.85 -- (near grey, but the red shaft and outline still read red)
			grade.Contrast = 0.3
			setLamp(0.35)
		else
			gradeFor(find.rarity, 0.7) -- (also brings the colour back after a Secret's drained glitch)
		end
		vignette.ImageTransparency = 0.25
		-- the latches snap open
		if not silent then
			play("crack", 0.9)
		end
		P.color = color
		P.glow = 1.6
		P.rattle = 0
		P.jolt = 0.1
		local t0 = warp.t -- the scene clock: the slow-motion finale stretches the snap
		onFrame(function()
			local k = ease((warp.t - t0) / 0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			P.latch.L.open = k * 2.1
			P.latch.R.open = k * 2.1
			return k < 1
		end)
		beat(0.18)
		-- the lid swings back on its hinge and the light spills up out of the velvet
		if not silent then
			play("impact")
			if rank >= 4 then
				play("slam")
			end
			if find.rarity == "Secret" then
				play("boom")
			end
		end
		local openT = warp.t -- the scene clock: the lid crawls open under the slow-motion finale
		local openSecs = if long then 0.75 else 0.5
		onFrame(function()
			local k = ease((warp.t - openT) / openSecs, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			P.lidOpen = k * 1.95
			P.open = math.clamp((warp.t - openT) / 0.25, 0, 1)
			return (warp.t - openT) < openSecs
		end)
		P.embers.Color = ColorSequence.new(lighten(color, 0.3))
		P.embers:Emit(if low then 8 else 22)
		P.dust:Emit(if low then 6 else 14)
		P.jolt = 0.12
		punch(4, 0.2)
		-- the shockwave and the light shaft: a ring of light races out across the bench as the lid opens, and a soft
		-- column of it climbs out of the case, dying as the glow settles (on the scene clock, so both crawl in slow motion)
		local s = P.scale
		if not reduce then
			local wave = disc(P.topPos + UP * 0.06 * s, 1.4 * s, 0.045, {
				Name = "Shockwave", Material = Enum.Material.Neon, Color = lighten(color, 0.4),
				Transparency = 0.15, CastShadow = false,
			}, stage)
			local waveT = warp.t
			onFrame(function()
				local t = warp.t - waveT
				if t > 0.85 or not wave.Parent then
					wave.Parent = nil
					return false
				end
				local k = ease(t / 0.85, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
				local d = lerp(1.4, 16, k) * s
				wave.Size = Vector3.new(0.045, d, d)
				wave.Transparency = lerp(0.15, 1, k)
				return true
			end)
			local shaft = disc(P.topPos + UP * 4.5 * s, 2.4 * s, 9 * s, {
				Name = "LightShaft", Material = Enum.Material.Neon, Color = lighten(color, 0.55),
					Transparency = 0.5, CastShadow = false,
			}, stage)
			tween(shaft, 2.8, { Transparency = 1 })
			task.delay(2.9, function()
				shaft.Parent = nil
			end)
		end
		-- Relic "The Memory" (docs/39 stage 5): as the lid opens, the scene becomes an old sepia photograph for a moment
		if sig and find.rarity == "Relic" then
			slowmo = 1
			memoryFlash(1.3)
		end
		-- the item rises out of the case, turning slowly
		local startY = P.topPos.Y - 0.35 * s
		local restY = P.itemRest.Y
		local model, place = spawnItem(find.itemId, Vector3.new(P.topPos.X, startY, P.topPos.Z), 1.8 * s)
		P.item = model
		local ringSecs = 12 -- the rings outlive the title; the stage is cleared at the end anyway
		if sig and find.rarity == "Relic" then
			-- a bronze rune ring turns slowly under the find
			runeRing(P.itemRest - UP * 0.75 * s, 0.95 * s, BRONZE, CFrame.identity, 0.6, ringSecs, 0.12 * s)
		elseif sig and find.rarity == "Mythic" then
			-- two rune rings orbit the find on tilted paths, and a crown of light stands over it
			runeRing(P.itemRest, 1.15 * s, MAGENTA, CFrame.Angles(math.rad(24), 0, math.rad(12)), 1.3, ringSecs, 0.09 * s)
			runeRing(P.itemRest, 1.35 * s, lighten(MAGENTA, 0.4), CFrame.Angles(math.rad(-30), 0, math.rad(-18)), -0.9, ringSecs, 0.07 * s)
			local crownAt = P.itemRest + UP * 0.82 * s
			for k = 1, 9 do
				local a = (k / 9) * math.pi * 2
				local spike = part({
					Name = "Crown", Material = Enum.Material.Neon, Color = lighten(MAGENTA, 0.5), CastShadow = false, Transparency = 1,
					Size = Vector3.new(0.05 * s, (if k % 2 == 0 then 0.42 else 0.28) * s, 0.05 * s),
					CFrame = CFrame.new(crownAt + Vector3.new(math.cos(a), 0, math.sin(a)) * 0.42 * s),
				}, stage)
				task.delay(0.25 + k * 0.03, function()
					tween(spike, 0.3, { Transparency = 0.1 })
				end)
			end
		elseif silent and model then
			-- the find in deep red with a red outline: the only colour in a grey world
			new("Highlight", {
				FillColor = BLOOD, FillTransparency = 0.72, OutlineColor = BLOOD, OutlineTransparency = 0,
				DepthMode = Enum.HighlightDepthMode.Occluded,
			}, model)
		end
		local born = warp.t -- the scene clock: the rise crawls with the slow-motion finale
		local riseTime = if long then 1.6 else 0.75
		onFrame(function()
			if not model.Parent then
				return false
			end
			local t = warp.t - born
			local k = ease(t / riseTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			local y = lerp(startY, restY, k) + math.sin(t * 1.4) * 0.05 * s * math.clamp(t - riseTime, 0, 1)
			place(CFrame.new(Vector3.new(P.topPos.X, y, P.topPos.Z)) * CFrame.Angles(0, t * 0.45 + (1 - math.clamp(t / riseTime, 0, 1)) * 1.4, 0))
			return true
		end)
		play("sparkle")
		task.delay(0.6, function()
			P.glow = 0.9
		end)
		-- crane: from low at the case front up to the item as it settles. The camera looks a little BELOW the item, so the
		-- item sits in the upper part of the frame and the title under it never covers it (docs/39 stage 4)
		local focus = P.itemRest
		local look = focus - UP * 0.38 * s
		cutTo({ eye = P.centre + Vector3.new(1.0, 0.25, 5.6) * s, target = P.topPos + UP * 0.4 * s, fov = 34 })
		moveTo({ eye = focus + Vector3.new(1.7, 1.0, 6.6) * s, target = look, fov = 30 }, riseTime * 1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		beat(riseTime * 1.1)
		if silent then
			-- docs/39 stage 7: one piano note, and the colour floods back outward from the find (a ring of light racing out
			-- across the screen while the grade comes back)
			play("note")
			local wave = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.02, 0.02),
				BackgroundTransparency = 1, ZIndex = 18,
			}, gui)
			new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Width }, wave)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, wave)
			local ring = new("UIStroke", { Color = Color3.fromRGB(255, 120, 120), Thickness = 10, Transparency = 0.2 }, wave)
			tween(wave, 1.4, { Size = UDim2.fromScale(2.4, 2.4) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			tween(ring, 1.4, { Transparency = 1, Thickness = 40 })
			task.delay(1.5, function()
				wave:Destroy()
			end)
			gradeFor("Secret", 1.4)
			setLamp(1)
			beat(1.0)
		end
		-- docs/39 stage 4: the Appraiser reacts BEFORE the name, so the name is the last word (it was after the title before)
		local reacted = long and reactionShot(P, find)
		-- a slow orbit while the name holds
		local hold = if long then (if find.rarity == "Secret" then 3.6 else 2.5) else 1.0 -- long enough to read the verdict (stage 2)
		local dir = Vector3.new(1.7, 1.0, 6.6) * s
		local a0 = math.atan2(dir.X, dir.Z)
		local flatD = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
		if reacted then
			cutTo({ eye = focus + dir, target = look, fov = 30 }) -- back on the find
		end
		local hideTitle = showTitle(find)
		phase("reveal")
		runShot(function(e)
			local a = a0 + e * 0.5
			return focus + Vector3.new(math.sin(a) * flatD, dir.Y + e * 0.3 * s, math.cos(a) * flatD), look, 30 + e * 2, 0
		end, hold + 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
		beat(hold)
		hideTitle()
		beat(0.3)
	end

	-- wait until the player has held for `seconds` (letting go drains it). While held the case strains harder, the glow
	-- brightens and the camera leans in. Breaks by itself after SEAL_IDLE seconds without a press.
	local hintShown = false
	local function awaitHold(P, seconds: number)
		local baseRattle, baseGlow = P.rattle, P.glow
		ringFill.BackgroundColor3 = lighten(P.color, 0.25)
		ringStroke.Color = lighten(P.color, 0.45)
		ringFill.Size = UDim2.fromScale(0, 0)
		promptHint.Text = if hintShown then "" else "hold to break the seal"
		hintShown = true
		S.promptToken = (S.promptToken or 0) + 1 -- cancels a hide still pending from the last seal
		promptScale.Scale = 0.6
		prompt.Visible = true
		tween(promptScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		local held, idle, k = 0, 0, 0
		local t0 = os.clock()
		-- only a press made after this prompt showed counts: each seal needs its own press (holding through would break them all)
		local function pressed(): boolean
			for _, at in presses do
				if at >= t0 then
					return true
				end
			end
			return false
		end
		while true do
			local dt = RunService.Heartbeat:Wait()
			if skipped then
				prompt.Visible = false
				error(SKIP, 0)
			end
			-- Studio test hook: DF_RevealAutoHold = true holds every seal by itself (timing runs and previews; never live)
			local autoHold = DEBUG and player:GetAttribute("DF_RevealAutoHold") == true and os.clock() - t0 > 0.3
			if autoHold or pressed() then
				held += dt
				idle = 0
			else
				held = math.max(0, held - dt * 1.5)
				idle += dt
			end
			k = math.clamp(held / seconds, 0, 1)
			if P.finalHold and not reduce then
				-- the Secret's last hold: the screen edge bleeds red and glitches, more the longer it is held (docs/39 stage 7)
				vignette.ImageColor3 = Color3.fromRGB(120, 0, 10)
				vignette.ImageTransparency = 0.6 - 0.5 * k
				if k > 0.2 and rng:NextNumber() < dt * (1.5 + 9 * k) then
					glitchScreen(0.06)
				end
			end
			ringFill.Size = UDim2.fromScale(0.15 + k * 0.85, 0.15 + k * 0.85)
			ringFill.BackgroundTransparency = if k > 0 then 0.2 else 1
			if k == 0 then -- waiting: the ring breathes so it reads as "press me"
				promptScale.Scale = 1 + math.sin((os.clock() - t0) * 5) * 0.05
			else
				promptScale.Scale = 1 + k * 0.08
			end
			P.rattle = baseRattle + k * 0.035
			P.glow = baseGlow + k * 0.6
			if not reduce then
				fovKick = math.min(fovKick, -k * 4) -- lean in while holding
			end
			if k >= 1 or idle >= SEAL_IDLE then
				break
			end
		end
		P.rattle, P.glow = baseRattle, baseGlow
		tween(promptScale, 0.15, { Scale = 1.3 })
		S.promptToken = (S.promptToken or 0) + 1
		local token = S.promptToken
		task.delay(0.15, function()
			if S.promptToken == token then -- not if the next seal's prompt is already up
				prompt.Visible = false
			end
		end)
	end

	-- docs/20 stage 2: the Secret false ending (long version only). After the Mythic seal it all goes quiet and dark, as if
	-- it were over: the glow dies, the drone fades, the lamp dims, the camera drifts back. Silence. Then one heartbeat, and a
	-- red crack opens where there was no seal: one more hold.
	local function falseEnding(P)
		phase("falseEnd")
		if A then
			A.set("slump", 2.5) -- it looks over: he sits back
		end
		S.storm = (S.storm or 0) + 1 -- the storm dies with the false ending
		liftTo(P, 0, 0.8) -- the levitating case sinks back onto the bench
		S.falseCrack = false
		if S.drone then
			fadeSound(S.drone, 1.2)
			S.drone = nil
		end
		P.rattle = 0
		local g0 = P.glow
		local t0 = os.clock()
		onFrame(function()
			local k = math.clamp((os.clock() - t0) / 1.3, 0, 1)
			if P.open > 0 or S.falseCrack then
				return false
			end
			P.glow = lerp(g0, 0, k)
			return k < 1
		end)
		for _, Q in cases do
			tween(Q.key, 1.3, { Brightness = 0.15 })
		end
		moveTo({ eye = P.centre + Vector3.new(2.6, 1.6, 7.4) * P.scale, target = P.centre, fov = 38 }, 3.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		for step = 1, 8 do
			setLamp(1 - step * 0.07)
			beat(0.12)
		end
		beat(1.5) -- the silence: it looks finished
		-- one heartbeat in the dark
		local hb = play("heartbeat", 0.9)
		task.delay(0.75, function()
			fadeSound(hb, 0.3)
		end)
		beat(0.55)
		-- a red crack where there was no seal
		S.falseCrack = true
		if A then
			A.lean(1, 14) -- the red crack: he jerks forward
		end
		play("crack", 1.1)
		local kh = P.keyhole.Position
		cutTo({ eye = kh + Vector3.new(0.35, 0.1, 2.3) * P.scale, target = kh, fov = 30 })
		moveTo({ eye = kh + Vector3.new(0.3, 0.08, 2.0) * P.scale, target = kh, fov = 28 }, 2.0, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		P.color = Color3.fromRGB(255, 18, 28)
		P.glow = 1.5
		P.jolt = 0.09
		P.dust:Emit(if low then 5 else 12)
		punch(-3, 0.16)
		tintPulse(Color3.fromRGB(120, 0, 10), 0.75, 0.6)
		beat(0.3)
		P.glow = 0.45
		P.rattle = 0.01
	end

	local function climb(i: number, find)
		local P = cases[i]
		local long = find.isNew and not fast
		local target = RANK[find.rarity] or 3
		if n > 1 then
			setCounter(string.format("SPECIAL   FIND   %d  /  %d", i, n))
		end
		-- approach this case; its own key light comes up, the others settle
		if i > 1 then
			play("whoosh", 0.6)
			gradeFor(find.rarity, 0.6) -- this case's own mood (docs/39 stage 4)
		end
		moveTo({ eye = P.centre + Vector3.new(2.2, 1.1, 5.2) * P.scale, target = P.centre, fov = 34 }, if long then 0.8 else 0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		for _, Q in cases do
			tween(Q.key, 0.5, { Brightness = if Q == P then 1.6 else 0.3 })
		end
		P.color = rarityColor("Epic")
		P.glow = 0.5
		P.target = find.rarity
		-- Mythic (and a Secret, which starts like one): the room is already wrong. The lamp hums magenta and lightning
		-- flashes in the window (docs/39 stage 6)
		if long and (find.rarity == "Mythic" or find.rarity == "Secret") then
			if lampSpot then
				lampSpot.Color = LAMP_LIGHT:Lerp(MAGENTA, 0.5)
			end
			S.storm = (S.storm or 0) + 1
			local mine = S.storm
			task.spawn(function()
				while S.storm == mine and gui.Parent do
					task.wait(rng:NextNumber(1.4, 2.8))
					if S.storm ~= mine or not gui.Parent then
						break
					end
					if windowLight then
						local was = windowLight.Brightness
						windowLight.Color = Color3.fromRGB(235, 200, 255)
						windowLight.Brightness = 5
						tween(windowLight, 0.3, { Brightness = was })
					end
					tintPulse(MAGENTA, if reduce then 0.95 else 0.86, 0.22)
				end
			end)
		end
		if not S.drone then
			S.drone = play("drone", 0)
			if S.drone then
				tween(S.drone, 1, { Volume = SoundsConfig.CUTSCENE.drone.volume })
			end
		end
		P.rattle = 0.004
		if A then
			A.reset() -- back on his stool for this case (the camera is on the case, so the snap is not seen)
			A.lean(if long then 0.15 else 0.6)
		end
		beat(if long then 0.25 else 0.15)
		if not long then
			-- repeats / big hauls: one quick hold, then the short climb plays by itself
			phase("hold")
			awaitHold(P, QUICK_HOLD)
		end
		-- the climb
		for st = 2, target do
			local r = LADDER[st]
			if long then
				-- the player breaks this seal: each one takes a little longer to hold
				P.rattle = 0.006 + (st - 1) * 0.007
				if r == "Secret" then
					falseEnding(P) -- it looks over... then a red crack where there was no seal
				end
				phase("hold" .. r)
				if A then
					A.lean(math.clamp((st - 1) / 4, 0, 1)) -- the Appraiser leans in closer with every seal
				end
				awaitHold(P, SEAL_HOLD[st - 1] or OPEN_HOLD)
			else
				-- tension: the case trembles harder, the light breathes faster (short: a repeat is ≤ 6 s, docs/39 stage 4)
				local tens = 0.24
				local tt0 = os.clock()
				local startRattle = P.rattle
				onFrame(function()
					local k = math.clamp((os.clock() - tt0) / (tens * HOLD), 0, 1)
					if P.open > 0 then
						return false
					end
					P.rattle = lerp(startRattle, 0.006 + st * 0.007, k)
					return k < 1
				end)
				beat(tens)
			end
			if r == "Secret" then
				phase("dark")
				secretDark(P, long)
			else
				strainStep(P, r, st - 1, long)
				phase("crack" .. r)
				beat(if long then 0.45 else 0.12)
			end
		end
		-- the last breath before it gives: in the long version the player holds once more, and this hold OPENS the case
		-- (the prompt looks the same as a seal, so they never know which hold is the last)
		if long then
			P.rattle = 0.006 + target * 0.007
			phase("holdOpen")
			P.finalHold = find.rarity == "Secret" -- the Secret's long last hold: a glitch grows at the screen edge (stage 7)
			awaitHold(P, OPEN_HOLD + (if find.rarity == "Secret" then 0.6 else 0))
			P.finalHold = false
			P.rattle = 0.05
			P.glow = 1.8
			play("riser", 0.6)
			beat(0.3)
		else
			beat(0.12)
		end
		reveal(P, find, long) -- (the Appraiser's reaction now plays inside it, before the title: docs/39 stage 4)
	end

	local function heroShot()
		local mid = benchMid()
		local span = (n - 1) * spacing / 2
		setCounter(string.format("%d   SPECIAL   FINDS", n))
		phase("hero")
		for _, Q in cases do
			tween(Q.key, 0.5, { Brightness = 1 })
		end
		cutTo({ eye = mid + Vector3.new(-span - 2.5, 2.0, 10.2), target = mid + UP * 0.6, fov = 40 })
		moveTo({ eye = mid + Vector3.new(span + 2.5, 2.6, 9.6), target = mid + UP * 0.6, fov = 38 }, if fast then 2.2 else 3.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		play("sparkle", 0.6)
		beat(if fast then 2.0 else 3.0)
	end

	local function outro()
		S.outro = true
		-- the lamp clicks off, and we are back in the shop
		play("lightOn", 0.7)
		setLamp(0)
		if deskLight then
			deskLight.Brightness = 0
		end
		tween(black, 0.25, { BackgroundTransparency = 0 })
		task.wait(0.28)
		leaveInterior()
		play("whooshOut")
		if crate then
			-- the crate sits open, its light dying out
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
		moveTo({ eye = back.Position, target = back.Position + back.LookVector * 12, fov = S.camFov }, 0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		tween(black, 0.45, { BackgroundTransparency = 1 })
		barsOut(0.7)
		filmLook(false)
		S.filmOn = false
		task.wait(0.35)
		S.hideChar = false
		setCharacterHidden(false)
		if crate then
			for _, p in crate.model:GetDescendants() do
				if p:IsA("BasePart") then
					tween(p, 0.5, { Transparency = 1 })
				end
			end
			task.wait(0.6)
		else
			task.wait(0.2) -- (a repeat had no crate in the shop: nothing to fade)
		end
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
		if not SET_OK then
			error("ReplicatedStorage.Assets.RevealSet / RevealCase are missing (import assets/models/RevealSet.glb)")
		end
		log("playing", n, "find(s), fast =", fast, "reduce =", reduce, "low =", low)
		phase("intro")
		intro()
		phase("establish")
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
		if S.lockBound then
			S.lockBound = false
			pcall(function()
				game:GetService("ContextActionService"):UnbindAction("DF_RevealLock")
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
