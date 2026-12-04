-- FounderArrivalController.luau (StarterPlayerScripts.Client.Controllers.FounderArrivalController)
-- Purpose: the grand welcome when the Founder joins the server (Sean, 2026-11-29). The server checks the team-group role and fires
-- FounderArrived { userId, name } to everyone (GroupRewardService). For about 7 s every player sees: the screen dims, golden rays
-- turn behind a big bouncing crown, "THE FOUNDER HAS ARRIVED" with a sweeping gold shine, the Founder's avatar in a gold ring and
-- their name, confetti falling, a royal fanfare (SFX.founderFanfare); in the world a golden light pillar + sparkle burst rises on the
-- Founder. Reduce effects: no rays, no confetti, no pillar (the card and fanfare stay). Never takes input; client only.
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes (FounderArrived), ClientState (settings.reduceEffects), SoundController (Play),
-- MainMenuController (IsOpen: wait until the title screen is gone).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local FounderArrivalController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local LOCAL_PLAYER = Players.LocalPlayer
local SHOW_SECONDS = 7
local GOLD = Color3.fromRGB(242, 193, 78)
local GOLD_DEEP = Color3.fromRGB(196, 136, 30)
local CHAMPAGNE = Color3.fromRGB(255, 240, 196)
local INK = Color3.fromRGB(40, 24, 8)
local TITLE_FONT = Font.fromEnum(Enum.Font:FromName("Michroma") or Enum.Font.GothamBlack)
local SUB_FONT = Font.fromEnum(Enum.Font:FromName("Fondamento") or Enum.Font.GothamMedium)

local others: { [string]: any } = {}
local showing = false

local function log(...)
	if DEBUG then
		print("[FounderArrivalController]", ...)
	end
end

local function calm(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function tween(object: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Active = false
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- ===== In the world: a golden light pillar + sparkle burst on the Founder =====
local function worldBurst(userId: number)
	if calm() then
		return
	end
	local founder = Players:GetPlayerByUserId(userId)
	local root = founder and founder.Character and founder.Character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local base = root.Position - Vector3.new(0, 3, 0)
	local pillar = Instance.new("Part")
	pillar.Name = "FounderPillar"
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.CanTouch = false
	pillar.CastShadow = false
	pillar.Material = Enum.Material.Neon
	pillar.Color = GOLD
	pillar.Transparency = 1
	pillar.Size = Vector3.new(60, 1, 1)
	pillar.CFrame = CFrame.new(base + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90))
	pillar.Parent = workspace
	tween(pillar, 0.6, { Size = Vector3.new(60, 7, 7), Transparency = 0.55 })
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Brightness = 3
	light.Range = 24
	light.Parent = pillar
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(Color3.new(1, 1, 1), GOLD)
	sparkles.LightEmission = 1
	sparkles.Rate = 0
	sparkles.Lifetime = NumberRange.new(1.5, 2.5)
	sparkles.Speed = NumberRange.new(12, 22)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Acceleration = Vector3.new(0, -8, 0)
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Parent = root
	sparkles:Emit(120)
	task.delay(SHOW_SECONDS - 1.5, function()
		tween(pillar, 1.2, { Size = Vector3.new(60, 0.5, 0.5), Transparency = 1 }).Completed:Wait()
		pillar:Destroy()
	end)
	task.delay(3, function()
		sparkles:Destroy()
	end)
end

-- ===== On screen =====
local function confetti(screen: ScreenGui)
	local colors = { GOLD, CHAMPAGNE, Color3.fromRGB(255, 120, 150), Color3.fromRGB(110, 200, 255), Color3.fromRGB(255, 255, 255) }
	local rng = Random.new()
	for _ = 1, 70 do
		local piece = Instance.new("Frame")
		piece.BorderSizePixel = 0
		piece.Active = false
		piece.BackgroundColor3 = colors[rng:NextInteger(1, #colors)]
		piece.Size = UDim2.fromOffset(rng:NextInteger(6, 12), rng:NextInteger(10, 18))
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		local x = rng:NextNumber(0, 1)
		piece.Position = UDim2.fromScale(x, -0.05 - rng:NextNumber(0, 0.3))
		piece.Rotation = rng:NextNumber(0, 360)
		piece.ZIndex = 9
		piece.Parent = screen
		local fall = rng:NextNumber(2.6, 4.2)
		tween(piece, fall, {
			Position = UDim2.fromScale(x + rng:NextNumber(-0.12, 0.12), 1.1),
			Rotation = piece.Rotation + rng:NextNumber(-540, 540),
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		task.delay(fall + 0.1, function()
			piece:Destroy()
		end)
	end
end

local function show(payload: any)
	if type(payload) ~= "table" or type(payload.userId) ~= "number" or showing then
		return
	end
	showing = true
	local name = if type(payload.name) == "string" then payload.name else "The Founder"
	local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "FounderArrival"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 60
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui

	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.Active = false
	dim.Parent = screen
	tween(dim, 0.5, { BackgroundTransparency = 0.45 })

	local center = Instance.new("Frame")
	center.BackgroundTransparency = 1
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.46)
	center.Size = UDim2.fromOffset(560, 380)
	center.Active = false
	center.Parent = screen
	local scale = Instance.new("UIScale")
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local fit = math.clamp(math.min(view.X / 700, view.Y / 520), 0.55, 1.2)
	scale.Scale = fit * 0.6
	scale.Parent = center
	tween(scale, 0.7, { Scale = fit }, Enum.EasingStyle.Back)

	-- golden rays turning behind the crown (8 thin wedges)
	local rays: Frame? = nil
	if not calm() then
		local ring = Instance.new("Frame")
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.2)
		ring.Size = UDim2.fromOffset(520, 520)
		ring.Active = false
		ring.Parent = center
		for i = 1, 8 do
			local ray = Instance.new("Frame")
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = UDim2.fromScale(0.5, 0.5)
			ray.Size = UDim2.new(0, 26, 1, 0)
			ray.Rotation = i * 22.5
			ray.BackgroundColor3 = GOLD
			ray.BorderSizePixel = 0
			ray.Active = false
			local fade = Instance.new("UIGradient")
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(0.5, 0.25),
				NumberSequenceKeypoint.new(0.65, 0.55), NumberSequenceKeypoint.new(1, 1),
			})
			fade.Parent = ray
			ray.Parent = ring
		end
		rays = ring
	end

	local crown = label(center, { Text = "👑", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(150, 150), ZIndex = 3 })
	crown.Rotation = -12
	tween(crown, 0.9, { Rotation = 0 }, Enum.EasingStyle.Elastic)

	local headline = label(center, {
		Text = "THE FOUNDER HAS ARRIVED", FontFace = TITLE_FONT, TextColor3 = CHAMPAGNE, TextStrokeColor3 = INK, TextStrokeTransparency = 0.3,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.new(1, 0, 0, 52), ZIndex = 3,
	})
	local sheen = Instance.new("UIGradient")
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, GOLD_DEEP), ColorSequenceKeypoint.new(0.42, GOLD), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.58, GOLD), ColorSequenceKeypoint.new(1, GOLD_DEEP),
	})
	sheen.Parent = headline

	-- the founder's avatar in a gold ring + their name
	local pic = Instance.new("ImageLabel")
	pic.AnchorPoint = Vector2.new(0.5, 0)
	pic.Position = UDim2.fromScale(0.5, 0.6)
	pic.Size = UDim2.fromOffset(84, 84)
	pic.BackgroundColor3 = Color3.fromRGB(60, 40, 20)
	pic.ZIndex = 3
	pic.Active = false
	local picCorner = Instance.new("UICorner")
	picCorner.CornerRadius = UDim.new(1, 0)
	picCorner.Parent = pic
	local picRing = Instance.new("UIStroke")
	picRing.Color = GOLD
	picRing.Thickness = 4
	picRing.Parent = pic
	pic.Parent = center
	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(payload.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and pic.Parent then
			pic.Image = url
		end
	end)
	label(center, {
		Text = name, FontFace = SUB_FONT, TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = INK, TextStrokeTransparency = 0.4,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.new(1, 0, 0, 40), ZIndex = 3,
	})
	label(center, {
		Text = "— Welcome, creator of Dusty Finds —", Font = Enum.Font.GothamMedium, TextColor3 = CHAMPAGNE,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.96), Size = UDim2.new(1, 0, 0, 20), ZIndex = 3,
	})

	local sounds = others.SoundController
	if sounds and sounds.Play then
		pcall(sounds.Play, "founderFanfare")
	end
	if not calm() then
		confetti(screen)
	end
	worldBurst(payload.userId)

	local started = os.clock()
	local spin = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if rays then
			rays.Rotation = t * 25
		end
		sheen.Offset = Vector2.new(-1.2 + 2.4 * ((t % 2) / 2), 0)
		crown.Position = UDim2.new(0.5, 0, 0.2, math.sin(t * 3) * 6)
	end)

	task.delay(SHOW_SECONDS, function()
		tween(dim, 0.6, { BackgroundTransparency = 1 })
		tween(scale, 0.5, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In).Completed:Wait()
		spin:Disconnect()
		screen:Destroy()
		showing = false
	end)
	log("welcomed the Founder:", name)
end

function FounderArrivalController.Init(controllers)
	others = controllers
end

function FounderArrivalController.Start()
	Remotes.FounderArrived.OnClientEvent:Connect(function(payload)
		task.spawn(function()
			-- wait until the title screen is gone (a joining player sees it right after)
			local menu = others.MainMenuController
			for _ = 1, 60 do
				if not (menu and menu.IsOpen and menu.IsOpen()) then
					break
				end
				task.wait(0.5)
			end
			show(payload)
		end)
	end)
	log("ready")
end

return FounderArrivalController
