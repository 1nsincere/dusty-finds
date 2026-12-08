-- ArchitectArrivalController.luau (StarterPlayerScripts.Client.Controllers.ArchitectArrivalController)
-- Purpose: the entrance when The Architect (the dev title, worn: DF_OneOfOne + DF_LevelTitleId "OneOfOne") joins the server (Ace,
-- 2026-12-04). "Aura farm", not a party: no confetti, no emoji. For about 6 s every player sees the world drain to black and white,
-- cinema bars close in, an ink slash cuts across the screen, Ace's emblem STAMPS down (the screen shakes once), "THE ARCHITECT"
-- types itself out with a white sheen, then their name and "HAS ENTERED". In the world a white strike falls on The Architect and
-- an ink shockwave runs across the floor. The Architect sees their own entrance too.
-- Client only, no remote: it reads the Player attributes MonetizationService / ProgressionService already set. Players who were
-- here before you joined don't replay it; a respawn doesn't either. Reduce effects: no strike, shockwave or shake (the card stays).
-- Owner: Dev 1 (Ace). Depends on: ArchitectEmblem, ClientState (settings.reduceEffects), SoundController (Play),
-- MainMenuController (IsOpen: wait until the title screen is gone).

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local ArchitectEmblem = require(script.Parent.Parent:WaitForChild("ArchitectEmblem"))

local Alas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Alas"))

local ArchitectArrivalController = {}
local DEBUG = RunService:IsStudio()

local LOCAL_PLAYER = Players.LocalPlayer
local SHOW_SECONDS = 6
local WHITE = Color3.fromRGB(246, 246, 250)
local SILVER = Color3.fromRGB(170, 170, 178)
local INK = Color3.fromRGB(8, 8, 10)
local TITLE_FONT = Font.fromEnum(Enum.Font:FromName("Michroma") or Enum.Font.GothamBlack)
local NAME_FONT = Font.fromEnum(Enum.Font:FromName("Fondamento") or Enum.Font.GothamMedium)
local SMALL_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)

local others: { [string]: any } = {}
local shown: { [number]: boolean } = {}
local queue: { Player } = {}
local busy = false

local function log(...)
	if DEBUG then
		print("[ArchitectArrivalController]", ...)
	end
end

local function calm(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function isArchitect(player: Player): boolean
	return player:GetAttribute("DF_OneOfOne") == true and player:GetAttribute("DF_LevelTitleId") == "OneOfOne"
end

local function tween(object: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function sound(name: string)
	local s = others.SoundController
	if s and s.Play then
		pcall(s.Play, name)
	end
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Active = false
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- ===== In the world: a white strike from the sky and an ink shockwave across the floor =====
local function worldStrike(player: Player)
	if calm() then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local feet = root.Position - Vector3.new(0, 3, 0)
	local function neon(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = workspace.CurrentCamera -- local only
		return p
	end
	-- the strike: a thin white column that slams down, flashes and thins out
	local strike = neon("ArchitectStrike", Enum.PartType.Cylinder, Vector3.new(90, 0.2, 0.2),
		CFrame.new(feet + Vector3.new(0, 45, 0)) * CFrame.Angles(0, 0, math.rad(90)), WHITE)
	strike.Transparency = 0
	tween(strike, 0.08, { Size = Vector3.new(90, 2.4, 2.4) })
	local light = Instance.new("PointLight")
	light.Color = WHITE
	light.Brightness = 6
	light.Range = 30
	light.Parent = strike
	task.delay(0.12, function()
		tween(strike, 0.7, { Size = Vector3.new(90, 0.05, 0.05), Transparency = 1 }, Enum.EasingStyle.Quad)
		tween(light, 0.7, { Brightness = 0 })
	end)
	-- the shockwave: a flat ring of ink with a white edge running out across the floor
	local disc = Instance.new("Part")
	disc.Name = "ArchitectShockwave"
	disc.Size = Vector3.new(2, 0.05, 2)
	disc.CFrame = CFrame.new(feet + Vector3.new(0, 0.08, 0))
	disc.Transparency = 1
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.Parent = workspace.CurrentCamera
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Adornee = disc
	gui.Parent = disc
	local strokes = {}
	for _, spec in { { 6, 18, INK, 0.15 }, { 4, 4, WHITE, 0 }, { 40, 3, WHITE, 0.5 } } do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.new(1, -spec[1] * 2, 1, -spec[1] * 2)
		f.BackgroundTransparency = 1
		f.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local st = Instance.new("UIStroke")
		st.Thickness = spec[2]
		st.Color = spec[3]
		st.Transparency = spec[4]
		st.Parent = f
		table.insert(strokes, st)
	end
	tween(disc, 1.1, { Size = Vector3.new(34, 0.05, 34) })
	for _, st in strokes do
		tween(st, 1.1, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	-- dust thrown out from the feet
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(SILVER, INK)
	dust.LightEmission = 0
	dust.Rate = 0
	dust.Lifetime = NumberRange.new(0.8, 1.4)
	dust.Speed = NumberRange.new(10, 18)
	dust.SpreadAngle = Vector2.new(5, 180)
	dust.EmissionDirection = Enum.NormalId.Right
	dust.Drag = 4
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3.5) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	local att = Instance.new("Attachment")
	att.CFrame = CFrame.Angles(0, 0, math.rad(90)) -- Right points up: spray sideways all round
	att.Parent = disc
	dust.Parent = att
	dust:Emit(40)
	task.delay(2, function()
		strike:Destroy()
		disc:Destroy()
	end)
end

-- ===== On screen =====
local function show(player: Player)
	local name = player.DisplayName
	local screen = Instance.new("ScreenGui")
	screen.Name = "ArchitectArrival"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 60
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = LOCAL_PLAYER:WaitForChild("PlayerGui")

	-- the world drains to black and white
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "ArchitectGrade"
	grade.Parent = Lighting
	tween(grade, 0.45, { Saturation = -1, Contrast = 0.22, Brightness = -0.04 })

	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = INK
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Active = false
	dim.Parent = screen
	tween(dim, 0.45, { BackgroundTransparency = 0.5 })

	-- cinema bars
	local bars = {}
	for _, top in { true, false } do
		local b = Instance.new("Frame")
		b.AnchorPoint = Vector2.new(0, if top then 0 else 1)
		b.Position = UDim2.fromScale(0, if top then 0 else 1)
		b.Size = UDim2.fromScale(1, 0)
		b.BackgroundColor3 = Color3.new(0, 0, 0)
		b.BorderSizePixel = 0
		b.ZIndex = 8
		b.Active = false
		b.Parent = screen
		tween(b, 0.5, { Size = UDim2.fromScale(1, 0.12) })
		table.insert(bars, b)
	end

	-- the card, scaled to the screen
	local center = Instance.new("Frame")
	center.BackgroundTransparency = 1
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Size = UDim2.fromOffset(640, 360)
	center.Active = false
	center.Parent = screen
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local fit = Instance.new("UIScale")
	fit.Scale = math.clamp(math.min(view.X / 760, view.Y / 520), 0.5, 1.2)
	fit.Parent = center

	-- the ink slash: a dark brush band tearing across, a white hairline cutting through it
	local slash = Instance.new("Frame")
	slash.AnchorPoint = Vector2.new(0, 0.5)
	slash.Position = UDim2.new(-0.4, 0, 0.42, 0)
	slash.Size = UDim2.new(0, 0, 0, 150)
	slash.Rotation = -6
	slash.BackgroundColor3 = INK
	slash.BorderSizePixel = 0
	slash.Active = false
	slash.ZIndex = 2
	slash.Parent = center
	local slashFade = Instance.new("UIGradient")
	slashFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.15), NumberSequenceKeypoint.new(0.85, 0.05), NumberSequenceKeypoint.new(1, 1),
	})
	slashFade.Parent = slash
	local hair = Instance.new("Frame")
	hair.AnchorPoint = Vector2.new(0, 0.5)
	hair.Position = UDim2.new(-0.5, 0, 0.42, 0)
	hair.Size = UDim2.new(0, 0, 0, 2)
	hair.Rotation = -6
	hair.BackgroundColor3 = WHITE
	hair.BorderSizePixel = 0
	hair.Active = false
	hair.ZIndex = 3
	hair.Parent = center
	local hairFade = slashFade:Clone()
	hairFade.Parent = hair

	-- the emblem (stamps down at 0.75 s)
	local emblemHolder = Instance.new("Frame")
	emblemHolder.BackgroundTransparency = 1
	emblemHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	emblemHolder.Position = UDim2.fromScale(0.5, 0.24)
	emblemHolder.Size = UDim2.fromOffset(104, 104)
	emblemHolder.ZIndex = 4
	emblemHolder.Parent = center
	local emblem = ArchitectEmblem.Build(emblemHolder, WHITE, 104)
	ArchitectEmblem.SetTransparency(emblem, 1)
	local stampScale = Instance.new("UIScale")
	stampScale.Scale = 2.4
	stampScale.Parent = emblemHolder
	local glowRing = Instance.new("Frame") -- a white ring that bursts out of the emblem on the stamp
	glowRing.AnchorPoint = Vector2.new(0.5, 0.5)
	glowRing.Position = UDim2.fromScale(0.5, 0.24)
	glowRing.Size = UDim2.fromOffset(104, 104)
	glowRing.BackgroundTransparency = 1
	glowRing.Parent = center
	local glowCorner = Instance.new("UICorner")
	glowCorner.CornerRadius = UDim.new(0.5, 0)
	glowCorner.Parent = glowRing
	local glowStroke = Instance.new("UIStroke")
	glowStroke.Color = WHITE
	glowStroke.Thickness = 3
	glowStroke.Transparency = 1
	glowStroke.Parent = glowRing

	-- THE ARCHITECT, typed out
	local title = label(center, {
		Text = "THE ARCHITECT", FontFace = TITLE_FONT, TextScaled = true, TextColor3 = WHITE,
		TextStrokeColor3 = INK, TextStrokeTransparency = 0.2, MaxVisibleGraphemes = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.new(1, 0, 0, 58), ZIndex = 5,
	})
	local sheen = Instance.new("UIGradient")
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, SILVER), ColorSequenceKeypoint.new(0.42, Color3.fromRGB(214, 214, 220)),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.58, Color3.fromRGB(214, 214, 220)),
		ColorSequenceKeypoint.new(1, SILVER),
	})
	sheen.Offset = Vector2.new(-1.2, 0)
	sheen.Parent = title
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Position = UDim2.fromScale(0.5, 0.6)
	rule.Size = UDim2.new(0, 0, 0, 1)
	rule.BackgroundColor3 = WHITE
	rule.BorderSizePixel = 0
	rule.ZIndex = 5
	rule.Parent = center
	local ruleFade = Instance.new("UIGradient")
	ruleFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	ruleFade.Parent = rule
	local who = label(center, {
		Text = name, FontFace = NAME_FONT, TextScaled = true, TextColor3 = WHITE, TextTransparency = 1,
		TextStrokeColor3 = INK, TextStrokeTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.new(1, 0, 0, 40), ZIndex = 5,
	})
	local entered = label(center, {
		Text = "H A S   E N T E R E D", FontFace = SMALL_FONT, TextSize = 14, TextColor3 = SILVER, TextTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.83), Size = UDim2.new(1, 0, 0, 18), ZIndex = 5,
	})

	-- ===== the timeline =====
	local started = os.clock()
	local shakeUntil = 0
	local base = center.Position
	local run = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local t = now - started
		if t > 1.6 then -- the sheen sweeps the title every 2 s once it is written
			sheen.Offset = Vector2.new(-1.2 + 2.4 * math.min(((t - 1.6) % 2) / 1.2, 1), 0)
		end
		if now < shakeUntil and not calm() then
			local k = (shakeUntil - now) / 0.35
			center.Position = base + UDim2.fromOffset(math.random(-7, 7) * k, math.random(-5, 5) * k)
		else
			center.Position = base
		end
	end)

	task.delay(0.3, function() -- the slash tears across
		sound("unboxShimmer")
		tween(slash, 0.35, { Size = UDim2.new(1.8, 0, 0, 150) }, Enum.EasingStyle.Quart)
		tween(hair, 0.28, { Size = UDim2.new(2, 0, 0, 2) }, Enum.EasingStyle.Quart)
	end)
	task.delay(0.75, function() -- the emblem STAMPS
		tween(stampScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, d in emblem:GetDescendants() do
			if d:IsA("UIStroke") then
				tween(d, 0.18, { Transparency = 0 })
			elseif d:IsA("Frame") and d.Name ~= "Ring" then
				tween(d, 0.18, { BackgroundTransparency = 0 })
			end
		end
		task.wait(0.18)
		sound("unboxLand")
		shakeUntil = os.clock() + 0.35
		worldStrike(player)
		glowStroke.Transparency = 0
		tween(glowRing, 0.6, { Size = UDim2.fromOffset(260, 260) })
		tween(glowStroke, 0.6, { Transparency = 1, Thickness = 1 })
	end)
	task.delay(1.15, function() -- the title types itself out, the rule draws under it
		local text = title.Text
		for i = 1, #text do
			title.MaxVisibleGraphemes = i
			task.wait(0.035)
		end
		title.MaxVisibleGraphemes = -1
		tween(rule, 0.5, { Size = UDim2.new(0.62, 0, 0, 1) })
	end)
	task.delay(1.9, function()
		sound("unboxReveal")
		tween(who, 0.5, { TextTransparency = 0, TextStrokeTransparency = 0.4 })
		task.wait(0.25)
		tween(entered, 0.5, { TextTransparency = 0.1 })
	end)

	task.delay(SHOW_SECONDS, function()
		local out = 0.6
		tween(grade, out, { Saturation = 0, Contrast = 0, Brightness = 0 }, Enum.EasingStyle.Quad)
		tween(dim, out, { BackgroundTransparency = 1 })
		for _, b in bars do
			tween(b, out, { Size = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quad)
		end
		tween(slash, out, { BackgroundTransparency = 1 })
		tween(hair, out, { BackgroundTransparency = 1 })
		tween(rule, out, { BackgroundTransparency = 1 })
		tween(title, out, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(who, out, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(entered, out, { TextTransparency = 1 })
		for _, d in emblem:GetDescendants() do
			if d:IsA("UIStroke") then
				tween(d, out, { Transparency = 1 })
			elseif d:IsA("Frame") and d.Name ~= "Ring" then
				tween(d, out, { BackgroundTransparency = 1 })
			end
		end
		task.wait(out + 0.05)
		run:Disconnect()
		grade:Destroy()
		screen:Destroy()
		busy = false
		local nextOne = table.remove(queue, 1)
		if nextOne and nextOne.Parent then
			busy = true
			show(nextOne)
		end
	end)
	log("entrance for", name)
end

local function play(player: Player)
	if shown[player.UserId] then
		return
	end
	shown[player.UserId] = true
	-- wait until the title screen is gone (the joining player sees it first) and the character is in the world
	local menu = others.MainMenuController
	if player == LOCAL_PLAYER and menu and menu.IsOpen then
		-- your own entrance: the menu only opens after the loading screen, so first wait for it to OPEN (up to 30 s), then to close
		for _ = 1, 60 do
			if menu.IsOpen() then
				break
			end
			task.wait(0.5)
		end
	end
	for _ = 1, 600 do
		if not (menu and menu.IsOpen and menu.IsOpen()) and player.Character then
			break
		end
		task.wait(0.5)
	end
	task.wait(0.6) -- let the menu finish fading out
	if player.Parent == nil then
		return
	end
	if busy then
		table.insert(queue, player)
		return
	end
	busy = true
	show(player)
end

-- A player who joins AFTER you: wait (up to 30 s) for the server to publish their title, then play if they wear The Architect.
local function watch(player: Player)
	if player.UserId == Alas.UserId then
		return -- Ace has the ALAS logo instead (AlasArrivalController): one entrance, not two
	end
	task.spawn(function()
		for _ = 1, 60 do
			if player.Parent == nil then
				return
			end
			if isArchitect(player) then
				play(player)
				return
			end
			task.wait(0.5)
		end
	end)
end

function ArchitectArrivalController.Init(controllers)
	others = controllers
end

function ArchitectArrivalController.Start()
	-- you: your own entrance when you join
	watch(LOCAL_PLAYER)
	-- everyone already here when you joined: no replay
	for _, p in Players:GetPlayers() do
		if p ~= LOCAL_PLAYER then
			shown[p.UserId] = true
		end
	end
	Players.PlayerAdded:Connect(watch)
	log("ready")
end

-- Studio test hook: replay the entrance for a player (DevTools / command bar on the client).
function ArchitectArrivalController.Preview(player: Player?)
	local p = player or LOCAL_PLAYER
	shown[p.UserId] = nil
	task.spawn(play, p)
end

return ArchitectArrivalController
