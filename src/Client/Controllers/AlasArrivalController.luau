-- AlasArrivalController.luau (StarterPlayerScripts.Client.Controllers.AlasArrivalController)
-- Purpose: the "Alas, the Architect" join logo (AlasArrived { userId }). Look "B · Signature" from Figma: the world drops to
-- black and white, the signature writes itself in ink, an underline swipes, and live film grain sits on top. A black ink
-- aura stays on Alas's character. Same on-screen size as the Founder card. Reduce effects: logo only, no grain or aura.
-- Never takes input. Owner: Dev 1 (Ace). Depends on: Shared.Remotes, Shared.Config.Alas, ClientState, SoundController,
-- MainMenuController (IsOpen).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Alas = require(Shared:WaitForChild("Config"):WaitForChild("Alas"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local AlasArrivalController = {}
local DEBUG = RunService:IsStudio()

local CREAM = Color3.fromRGB(244, 238, 226)
local INK = Color3.fromRGB(11, 9, 7)
-- fallbacks while the Figma images are not uploaded yet
local SIGNATURE_FONT = Font.fromEnum(Enum.Font.Kalam)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
local CAPTION_FONT = Font.fromEnum(Enum.Font.RobotoMono)

-- layout inside the 560 x 380 card
local SIG_SIZE = Vector2.new(470, 199) -- keeps the PNG's 1042 x 441 shape
local SIG_LEFT, SIG_Y = 280 - 235, 118
local LINE_SIZE = Vector2.new(330, 18)
local LINE_Y = 232
local TITLE_SIZE = Vector2.new(176, 30)
local TITLE_Y = 266
local CAPTION_Y = 306

local others: { [string]: any } = {}
local showing = false

local function log(...)
	if DEBUG then
		print("[AlasArrivalController]", ...)
	end
end

local function calm(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function tween(object: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function play(name: string)
	local sounds = others.SoundController
	if sounds and sounds.Play then
		pcall(sounds.Play, name)
	end
end

local function make(className: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(className)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
		o.BackgroundTransparency = 1
		o.Active = false
	end
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

-- the uploaded image if there is one, else the same words in a Roblox font
local function art(parent: Instance, imageId: number, size: Vector2, words: string, font: Font, props: { [string]: any }): GuiObject
	local piece
	if imageId and imageId > 0 then
		piece = make("ImageLabel", parent, { Image = "rbxassetid://" .. imageId, ImageColor3 = CREAM, ScaleType = Enum.ScaleType.Fit })
	else
		piece = make("TextLabel", parent, { Text = words, FontFace = font, TextColor3 = CREAM, TextScaled = true })
	end
	piece.Size = UDim2.fromOffset(size.X, size.Y)
	for k, v in props do
		(piece :: any)[k] = v
	end
	return piece
end

local function fade(piece: GuiObject, seconds: number, to: number)
	if piece:IsA("ImageLabel") then
		tween(piece, seconds, { ImageTransparency = to })
	elseif piece:IsA("TextLabel") then
		tween(piece, seconds, { TextTransparency = to })
	end
end

-- a few drops of ink flicked off the pen
local function splatter(parent: Instance, at: Vector2, count: number)
	local rng = Random.new()
	for _ = 1, count do
		local r = rng:NextInteger(2, 5)
		local drop = make("Frame", parent, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(r, r),
			BackgroundColor3 = CREAM, BackgroundTransparency = 0.1, ZIndex = 6,
		})
		make("UICorner", drop, { CornerRadius = UDim.new(1, 0) })
		local to = at + Vector2.new(rng:NextNumber(8, 46), rng:NextNumber(-22, 22))
		tween(drop, 0.25, { Position = UDim2.fromOffset(to.X, to.Y) }, Enum.EasingStyle.Quad)
		task.delay(1.6, function()
			tween(drop, 1, { BackgroundTransparency = 1 })
		end)
	end
end

-- ===== In the world: black ink smoke and cream embers on Alas =====
local function aura(userId: number)
	if calm() then
		return
	end
	local owner = Players:GetPlayerByUserId(userId)
	local character = owner and owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and root and root:IsA("BasePart")) then
		return
	end

	local outline = make("Highlight", character, {
		Name = "AlasOutline", FillTransparency = 1, OutlineColor = CREAM, OutlineTransparency = 0.25,
		DepthMode = Enum.HighlightDepthMode.Occluded,
	})
	local smoke = make("ParticleEmitter", root, {
		Name = "AlasInk", Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(INK),
		LightEmission = 0, LightInfluence = 0, Rate = 20, Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(0.6, 1.6),
		SpreadAngle = Vector2.new(180, 30), Acceleration = Vector3.new(0, 1.8, 0), RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 4.2) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(1, 1),
		}),
	})
	local embers = make("ParticleEmitter", root, {
		Name = "AlasEmbers", Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(CREAM),
		LightEmission = 0.5, Rate = 8, Lifetime = NumberRange.new(2, 3.2), Speed = NumberRange.new(0.4, 1.2),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 1.2, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) }),
	})

	-- an ink stain that spreads under the feet, then a thin cream ring
	local feet = root.Position - Vector3.new(0, 2.9, 0)
	local function disc(color: Color3, material: Enum.Material, from: number, to: number, seconds: number, startAlpha: number)
		local part = make("Part", workspace, {
			Name = "AlasStain", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false,
			CanTouch = false, CastShadow = false, Material = material, Color = color, Transparency = startAlpha,
			Size = Vector3.new(0.05, from, from), CFrame = CFrame.new(feet) * CFrame.Angles(0, 0, math.rad(90)),
		})
		tween(part, seconds, { Size = Vector3.new(0.05, to, to) }, Enum.EasingStyle.Quart)
		task.delay(seconds * 0.6, function()
			tween(part, seconds, { Transparency = 1 })
		end)
		task.delay(seconds * 1.7, function()
			part:Destroy()
		end)
	end
	disc(INK, Enum.Material.SmoothPlastic, 1, 11, 1.4, 0.15)
	task.delay(0.15, function()
		disc(CREAM, Enum.Material.ForceField, 2, 26, 1.1, 0)
	end)

	task.delay(Alas.AuraSeconds, function()
		smoke.Enabled = false
		embers.Enabled = false
		tween(outline, 1.5, { OutlineTransparency = 1 })
		task.wait(3)
		outline:Destroy()
		smoke:Destroy()
		embers:Destroy()
	end)
end

-- ===== On screen =====
local function show(userId: number)
	if showing then
		return
	end
	showing = true
	local quiet = calm()
	local images = Alas.Images or {}
	local alive: { RBXScriptConnection } = {}

	local screen = make("ScreenGui", Players.LocalPlayer:WaitForChild("PlayerGui"), {
		Name = "AlasArrival", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 61,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	-- the world drops to black and white, like old film
	local grade = make("ColorCorrectionEffect", Lighting, { Name = "AlasGrade" })
	tween(grade, 0.5, { Saturation = -1, Contrast = 0.22, Brightness = -0.06, TintColor = Color3.fromRGB(255, 246, 232) })
	local dim = make("Frame", screen, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK })
	tween(dim, 0.5, { BackgroundTransparency = 0.34 })
	local bars = {}
	for _, top in { true, false } do
		local bar = make("Frame", screen, {
			AnchorPoint = Vector2.new(0, if top then 0 else 1), Position = UDim2.fromScale(0, if top then 0 else 1),
			Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, ZIndex = 2,
		})
		tween(bar, 0.5, { Size = UDim2.fromScale(1, 0.1) })
		table.insert(bars, bar)
	end

	local card = make("Frame", screen, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 380), ZIndex = 3,
	}) -- the Founder card's size
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local fit = math.clamp(math.min(view.X / 700, view.Y / 520), 0.55, 1.2)
	local scale = make("UIScale", card, { Scale = fit * 0.97 })
	tween(scale, Alas.ShowSeconds, { Scale = fit * 1.04 }, Enum.EasingStyle.Linear) -- a slow push-in

	-- live film grain and a hand-cranked wobble (24 and 12 frames a second)
	local grain
	if not quiet and (images.Grain or 0) > 0 then
		grain = make("ImageLabel", screen, {
			Size = UDim2.new(1, 256, 1, 256), Image = "rbxassetid://" .. images.Grain, ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(256, 256), ImageTransparency = 0.82, ZIndex = 10,
		})
	end
	if not quiet then
		local rng = Random.new()
		local clock, frameCount = 0, 0
		table.insert(alive, RunService.RenderStepped:Connect(function(dt)
			clock += dt
			if clock < 1 / 24 then
				return
			end
			clock = 0
			frameCount += 1
			if grain then
				grain.Position = UDim2.fromOffset(-rng:NextInteger(0, 255), -rng:NextInteger(0, 255))
			end
			if frameCount % 2 == 0 then
				card.Position = UDim2.new(0.5, rng:NextInteger(-1, 1), 0.5, rng:NextInteger(-1, 1))
				dim.BackgroundTransparency = 0.34 + rng:NextNumber(-0.025, 0.025)
			end
		end))
	end
	task.wait(0.45)

	-- 1. the signature writes itself, left to right, at a hand's uneven pace
	local pen = make("Frame", card, {
		Position = UDim2.fromOffset(SIG_LEFT, SIG_Y - SIG_SIZE.Y / 2), Size = UDim2.fromOffset(0, SIG_SIZE.Y),
		ClipsDescendants = true, ZIndex = 4,
	})
	local wet = art(pen, images.Signature, SIG_SIZE * 1.03, Alas.Signature, SIGNATURE_FONT, {
		Position = UDim2.fromOffset(-SIG_SIZE.X * 0.015, -SIG_SIZE.Y * 0.015), ZIndex = 4,
	})
	fade(wet, 0, 0.55) -- a soft halo of wet ink that dries away
	local signature = art(pen, images.Signature, SIG_SIZE, Alas.Signature, SIGNATURE_FONT, { ZIndex = 5 })
	-- the PNG is cropped flat at the start of the A's tail: fade that end so it reads as a pen stroke
	for _, ink in { wet, signature } do
		make("UIGradient", ink, {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.07, 0), NumberSequenceKeypoint.new(1, 0),
			}),
		})
	end
	local nib = make("Frame", card, {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = CREAM, BackgroundTransparency = 0.1, ZIndex = 6,
	})
	make("UICorner", nib, { CornerRadius = UDim.new(1, 0) })
	table.insert(alive, RunService.RenderStepped:Connect(function()
		local w = pen.AbsoluteSize.X / math.max(scale.Scale, 0.01)
		local p = w / SIG_SIZE.X
		nib.Position = UDim2.fromOffset(SIG_LEFT + w, SIG_Y + math.sin(p * math.pi * 6) * 34 * (1 - p * 0.5))
	end))
	play("alasImpact")
	for _, step in { { 0.3, 0.42 }, { 0.55, 0.32 }, { 0.8, 0.3 }, { 1, 0.3 } } do
		tween(pen, step[2], { Size = UDim2.fromOffset(SIG_SIZE.X * step[1], SIG_SIZE.Y) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		task.wait(step[2])
	end
	tween(nib, 0.2, { BackgroundTransparency = 1 })
	if not quiet then
		splatter(card, Vector2.new(SIG_LEFT + SIG_SIZE.X - 10, SIG_Y + 20), 6)
	end
	fade(wet, 1.4, 1)

	-- 2. the underline swipes under it
	task.wait(0.12)
	play("alasSlash")
	local swipe = make("Frame", card, {
		Position = UDim2.fromOffset(280 - LINE_SIZE.X / 2, LINE_Y - LINE_SIZE.Y / 2), Size = UDim2.fromOffset(0, LINE_SIZE.Y),
		ClipsDescendants = true, ZIndex = 4,
	})
	if (images.Underline or 0) > 0 then
		art(swipe, images.Underline, LINE_SIZE, "", CAPTION_FONT, { ZIndex = 4 })
	else
		make("Frame", swipe, {
			Position = UDim2.fromOffset(0, LINE_SIZE.Y / 2 - 1), Size = UDim2.fromOffset(LINE_SIZE.X, 2), BackgroundColor3 = CREAM,
			BackgroundTransparency = 0.1, ZIndex = 4,
		})
	end
	tween(swipe, 0.28, { Size = UDim2.fromOffset(LINE_SIZE.X, LINE_SIZE.Y) }, Enum.EasingStyle.Exponential)
	task.wait(0.3)

	-- 3. "the Architect" rises in, then the caption types itself
	local title = art(card, images.Title, TITLE_SIZE, Alas.Title, TITLE_FONT, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(280, TITLE_Y + 10), ZIndex = 5,
	})
	fade(title, 0, 1)
	fade(title, 0.6, 0)
	tween(title, 0.6, { Position = UDim2.fromOffset(280, TITLE_Y) })
	task.wait(0.45)
	local caption = make("TextLabel", card, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(280, CAPTION_Y), Size = UDim2.fromOffset(520, 16),
		Text = (string.gsub(Alas.Line, "(.)", "%1 ")), FontFace = CAPTION_FONT, TextSize = 12, TextColor3 = CREAM,
		TextTransparency = 0.45, MaxVisibleGraphemes = 0, ZIndex = 5,
	})
	play("alasGlint")
	local total = utf8.len(caption.Text) or #caption.Text
	for i = 1, total, 2 do
		caption.MaxVisibleGraphemes = i + 1
		task.wait(0.025)
	end
	caption.MaxVisibleGraphemes = -1
	if not quiet then
		aura(userId)
	end

	-- 4. hold, then the ink fades and the colour comes back
	task.wait(math.max(Alas.ShowSeconds - 3.6, 1))
	tween(grade, 0.6, { Saturation = 0, Contrast = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	tween(dim, 0.6, { BackgroundTransparency = 1 })
	for _, bar in bars do
		tween(bar, 0.5, { Size = UDim2.fromScale(1, 0) })
	end
	for _, d in card:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.5, { TextTransparency = 1 })
		elseif d:IsA("ImageLabel") then
			tween(d, 0.5, { ImageTransparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, 0.5, { BackgroundTransparency = 1 })
		end
	end
	if grain then
		tween(grain, 0.6, { ImageTransparency = 1 })
	end
	task.wait(0.65)
	for _, c in alive do
		c:Disconnect()
	end
	grade:Destroy()
	screen:Destroy()
	showing = false
	log("shown", signature.ClassName)
end

function AlasArrivalController.Init(controllers)
	others = controllers
end

function AlasArrivalController.Start()
	Remotes.AlasArrived.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or type(payload.userId) ~= "number" then
			return
		end
		task.spawn(function()
			local menu = others.MainMenuController
			for _ = 1, 60 do -- wait until the title screen is gone
				if not (menu and menu.IsOpen and menu.IsOpen()) then
					break
				end
				task.wait(0.5)
			end
			show(payload.userId)
			log("welcomed Alas")
		end)
	end)
	log("ready")
end

return AlasArrivalController
