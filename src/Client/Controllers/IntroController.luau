-- IntroController.luau (StarterPlayerScripts.Client.Controllers.IntroController)
-- Purpose: the new-player intro "The Last Lantern" on screen (docs/24). Runs only while intro.done == false (brand-new saves):
--   opening words -> the pier, Lola Idang gives the dusty lantern -> the empty shop's workbench, restore it (real minigames)
--   -> the plaza, place it on the Puso ng Bayan -> the town lights up -> welcome home, the tutorial takes over.
-- The dark town is THIS client only (LightingController.SetBlackout + a colour grade); everyone else sees the normal town.
-- The server checks every beat (IntroService, RequestIntroBeat). Built in steps: the sea opening, reflection, light wave and
-- name sign, Collection #001 card and torn page are all here; the lantern above the counter is IntroService's.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes, Shared.Config.Intro, Shared.Config.Items, ClientState, NpcKit,
-- LightingController (SetBlackout), RestorationController (RequestStartRestore), MainMenuController (IsOpen), HudController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Intro = require(Shared:WaitForChild("Config"):WaitForChild("Intro"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local NpcKit = require(script.Parent.Parent:WaitForChild("NpcKit"))
local LanternProp = require(Shared:WaitForChild("LanternProp"))

local IntroController = {}
local DEBUG = RunService:IsStudio()
local LOCAL_PLAYER = Players.LocalPlayer

local INK = Color3.fromRGB(28, 22, 18)
local CREAM = Color3.fromRGB(255, 246, 228)
local GOLD = Color3.fromRGB(255, 200, 90)
local FONT = Font.fromEnum(Enum.Font.GothamMedium)
local FONT_BOLD = Font.fromEnum(Enum.Font.GothamBold)
local SERIF = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)

local others: { [string]: any } = {}
local active = false
local cleanups: { () -> () } = {}
local screen: ScreenGui? = nil

local function log(...)
	if DEBUG then
		print("[IntroController]", ...)
	end
end

local function tween(object: Instance, seconds: number, props: { [string]: any }): Tween
	local t = TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function make(className: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(className)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function introState(): { [string]: any }
	local s = ClientState.Get("intro")
	return if type(s) == "table" then s else { done = true, beat = 0 }
end

local function finished(): boolean
	return not active or introState().done == true
end

-- waits until the server saved beat >= n (it checks every beat). false if the intro ended or it took too long.
local function waitBeat(n: number, timeout: number?): boolean
	local deadline = os.clock() + (timeout or 10)
	while os.clock() < deadline do
		if finished() then
			return false
		end
		if (tonumber(introState().beat) or 0) >= n then
			return true
		end
		task.wait(0.2)
	end
	return false
end

local function report(beat: number)
	Remotes.RequestIntroBeat:FireServer(beat)
	log("beat", beat)
end

local function root(): BasePart?
	local character = LOCAL_PLAYER.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function myLantern(): (string?, any)
	local inventory = ClientState.Get("inventory")
	for uid, item in (type(inventory) == "table" and inventory or {}) do
		if type(item) == "table" and item.itemId == Intro.ItemId then
			return uid, item
		end
	end
	return nil, nil
end

local function myPlot(): Instance?
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (plots and plots:GetChildren() or {}) do
		if plot:GetAttribute("OwnerUserId") == LOCAL_PLAYER.UserId then
			return plot
		end
	end
	return nil
end

local function partOf(inst: Instance?): BasePart?
	if inst == nil then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function introFolder(): Instance?
	return workspace:FindFirstChild("Intro") or workspace:WaitForChild("Intro", 10)
end

local function pedestal(): Model?
	local node: Instance? = workspace
	for _, name in Intro.PedestalPath do
		node = node and (node:FindFirstChild(name) or node:WaitForChild(name, 10))
	end
	return if node and node:IsA("Model") then node else nil
end

-- ===== screen pieces =====

local fadeFrame: Frame? = nil
local objective: TextLabel? = nil
local card: Frame? = nil

local function fade(to: number, seconds: number)
	if fadeFrame then
		tween(fadeFrame, seconds, { BackgroundTransparency = to })
		task.wait(seconds)
	end
end

local function setObjective(text: string?)
	if objective then
		objective.Visible = text ~= nil
		objective.Text = text or ""
	end
end

-- Lola's lines at the bottom: tap anywhere (or wait) to go on.
local function say(speaker: string, lines: { string })
	if card == nil or screen == nil then
		return
	end
	local name = card:FindFirstChild("Name") :: TextLabel
	local text = card:FindFirstChild("Text") :: TextLabel
	local tap = screen:FindFirstChild("Tap") :: TextButton
	name.Text = speaker
	card.Visible = true
	tap.Visible = true
	for _, line in lines do
		if finished() then
			break
		end
		text.Text = line
		text.MaxVisibleGraphemes = 0
		local tapped = false
		local conn = tap.Activated:Connect(function()
			tapped = true
		end)
		local total = utf8.len(line) or #line
		for i = 1, total do -- types out; a tap shows the rest at once
			if tapped then
				break
			end
			text.MaxVisibleGraphemes = i
			task.wait(0.022)
		end
		text.MaxVisibleGraphemes = -1
		tapped = false
		local waitUntil = os.clock() + math.max(3, total * 0.06)
		while not tapped and os.clock() < waitUntil and not finished() do
			task.wait(0.05)
		end
		conn:Disconnect()
	end
	card.Visible = false
	tap.Visible = false
end

local function buildScreen()
	local gui = make("ScreenGui", LOCAL_PLAYER:WaitForChild("PlayerGui"), {
		Name = "Intro", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 40, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	screen = gui
	table.insert(cleanups, function()
		gui:Destroy()
		screen = nil
	end)
	fadeFrame = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 20 })

	objective = make("TextLabel", gui, {
		-- 84 px: a clear gap under the Day / Invite chips (same line as the tutorial card)
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(420, 40),
		BackgroundColor3 = INK, BackgroundTransparency = 0.25, TextColor3 = GOLD, FontFace = FONT_BOLD, TextSize = 20,
		Text = "", Visible = false, ZIndex = 5,
	})
	make("UICorner", objective, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", objective, { Color = GOLD, Transparency = 0.5, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

	-- full-screen tap catcher for the dialogue (under the card, over the world)
	make("TextButton", gui, { Name = "Tap", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Visible = false, ZIndex = 6 })
	local c = make("Frame", gui, {
		-- named "Dialogue", not "Card": HudSkinController re-skins any screen's "Card" as a dark window
		Name = "Dialogue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.new(0.9, 0, 0, 110),
		BackgroundColor3 = CREAM, BackgroundTransparency = 0.04, Visible = false, ZIndex = 7,
	})
	make("UISizeConstraint", c, { MaxSize = Vector2.new(720, 130) })
	make("UICorner", c, { CornerRadius = UDim.new(0, 16) })
	make("UIStroke", c, { Color = Color3.fromRGB(150, 110, 70), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("TextLabel", c, {
		Name = "Name", Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 24), BackgroundTransparency = 1,
		TextColor3 = Color3.fromRGB(150, 90, 40), FontFace = FONT_BOLD, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8,
	})
	make("TextLabel", c, {
		Name = "Text", Position = UDim2.fromOffset(18, 38), Size = UDim2.new(1, -36, 1, -48), BackgroundTransparency = 1,
		TextColor3 = INK, FontFace = FONT, TextSize = 19, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 8,
	})
	make("TextLabel", c, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -8), Size = UDim2.fromOffset(120, 16), BackgroundTransparency = 1,
		Text = "tap to continue", TextColor3 = Color3.fromRGB(150, 120, 90), FontFace = FONT, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 8,
	})
	card = c

	-- Skip: hold for 1.5 s (so a stray tap never skips the story)
	local skip = make("TextButton", gui, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(150, 36),
		BackgroundColor3 = INK, BackgroundTransparency = 0.45, Text = "Hold to skip intro", TextColor3 = CREAM,
		FontFace = FONT, TextSize = 14, AutoButtonColor = false, ZIndex = 21,
	})
	make("UICorner", skip, { CornerRadius = UDim.new(1, 0) })
	local bar = make("Frame", skip, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 0.5, ZIndex = 21 })
	make("UICorner", bar, { CornerRadius = UDim.new(1, 0) })
	local holding = 0
	skip.MouseButton1Down:Connect(function()
		holding += 1
		local mine = holding
		tween(bar, 1.5, { Size = UDim2.fromScale(1, 1) })
		task.delay(1.5, function()
			if holding == mine and active then
				report(Intro.Beat.Skip)
				log("skipped")
			end
		end)
	end)
	local function release()
		holding += 1
		tween(bar, 0.2, { Size = UDim2.fromScale(0, 1) })
	end
	skip.MouseButton1Up:Connect(release)
	skip.MouseLeave:Connect(release)
end

-- ===== the dark town (this client only) =====

local function darken()
	local grade = make("ColorCorrectionEffect", Lighting, { Name = "IntroDark" })
	-- at night the sky is already dark: only drain the colour, or the screen goes pitch black
	local look = table.clone(Intro.Dark)
	if Lighting.ClockTime < 6.5 or Lighting.ClockTime > 17.5 then
		look.Brightness = Intro.DarkAtNightBrightness
	end
	tween(grade, 1.5, look)
	local lighting = others.LightingController
	if lighting and lighting.SetBlackout then
		lighting.SetBlackout(true)
	end
	table.insert(cleanups, function()
		if lighting and lighting.SetBlackout then
			lighting.SetBlackout(false)
		end
		tween(grade, 2, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
		task.delay(2.1, function()
			grade:Destroy()
		end)
	end)
end

-- ===== a gold guide trail from my feet to a target =====

local function guide(target: BasePart?): () -> ()
	if target == nil then
		return function() end
	end
	local holder = make("Attachment", target, { Name = "IntroGuideEnd", Position = Vector3.new(0, 2, 0) })
	local beam: Beam? = nil
	local function attach()
		if beam then
			beam:Destroy()
		end
		local r = root()
		if r == nil then
			return
		end
		local start = make("Attachment", r, { Name = "IntroGuideStart", Position = Vector3.new(0, -2.5, 0) })
		beam = make("Beam", r, {
			Attachment0 = start, Attachment1 = holder, Color = ColorSequence.new(GOLD), LightEmission = 1, LightInfluence = 0,
			Width0 = 0.7, Width1 = 0.7, FaceCamera = true, Segments = 20,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.2) }),
		})
	end
	attach()
	local conn = LOCAL_PLAYER.CharacterAdded:Connect(function()
		task.wait(1)
		attach()
	end)
	return function()
		conn:Disconnect()
		if beam then
			beam:Destroy()
		end
		local r = root()
		local s = r and r:FindFirstChild("IntroGuideStart")
		if s then
			s:Destroy()
		end
		holder:Destroy()
	end
end

-- A big gold action button that appears while I stand within `range` of `part` (tap it, click it or press E).
-- Not a ProximityPrompt: inside the shop the bench's own prompt and the engine's one-per-key rule hid ours.
local function actionButton(part: BasePart, text: string, range: number, onPress: () -> ()): { Destroy: (any) -> () }
	local button = make("TextButton", screen, {
		Name = "IntroAction", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(300, 64),
		BackgroundColor3 = GOLD, Text = "", AutoButtonColor = true, Visible = false, ZIndex = 15,
	})
	make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", button, { Color = Color3.fromRGB(120, 70, 20), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("TextLabel", button, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text, TextColor3 = INK,
		FontFace = FONT_BOLD, TextSize = 24, ZIndex = 16 })
	local keyHint = make("TextLabel", button, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = INK, Text = "E", TextColor3 = GOLD, FontFace = FONT_BOLD, TextSize = 18, ZIndex = 16,
		Visible = not UserInputService.TouchEnabled })
	make("UICorner", keyHint, { CornerRadius = UDim.new(1, 0) })
	local scale = make("UIScale", button, {})
	local last = 0
	local function press()
		if button.Visible and os.clock() - last > 0.8 then
			last = os.clock()
			onPress()
		end
	end
	local conns = {
		button.Activated:Connect(press),
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and input.KeyCode == Enum.KeyCode.E then
				press()
			end
		end),
		RunService.Heartbeat:Connect(function()
			local r = root()
			local near = r ~= nil and part.Parent ~= nil and (r.Position - part.Position).Magnitude <= range
			-- hidden while a minigame or camera shot owns the screen (they use a scripted camera)
			button.Visible = near and workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable
			scale.Scale = 1 + math.sin(os.clock() * 4) * 0.04 -- a gentle pulse: "press me"
		end),
	}
	return {
		Destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			button:Destroy()
		end,
	}
end

local function teleport(cf: CFrame)
	local character = LOCAL_PLAYER.Character or LOCAL_PLAYER.CharacterAdded:Wait()
	local r = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	-- a seated character is welded to the seat: its moves never reach the server (the pedestal check then says tooFar)
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
		humanoid.Jump = true
		local deadline = os.clock() + 2
		while humanoid.SeatPart and os.clock() < deadline do
			task.wait(0.05)
		end
	end
	if r then
		character:PivotTo(cf + Vector3.new(0, 1, 0))
	end
end

-- ===== cinematic helpers =====

local hiddenScreens: { [ScreenGui]: boolean } = {}

-- every other screen off for a camera shot (HUD, toasts); showScreens puts back exactly those
local function hideScreens()
	for _, g in LOCAL_PLAYER:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g ~= screen and g.Enabled then
			hiddenScreens[g] = true
			g.Enabled = false
		end
	end
end

local function showScreens()
	for g in hiddenScreens do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenScreens)
end

local function camera(): Camera
	return workspace.CurrentCamera
end

local cameraHold: RBXScriptConnection? = nil

-- scripted camera for a shot; other scripts (loading screen, camera helpers) switch it back to Custom, so hold it
local function takeCamera()
	local cam = camera()
	cam.CameraType = Enum.CameraType.Scriptable
	if cameraHold then
		cameraHold:Disconnect()
	end
	cameraHold = cam:GetPropertyChangedSignal("CameraType"):Connect(function()
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
	end)
end

local function giveCameraBack()
	if cameraHold then
		cameraHold:Disconnect()
		cameraHold = nil
	end
	local cam = camera()
	cam.CameraType = Enum.CameraType.Custom
	local character = LOCAL_PLAYER.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		cam.CameraSubject = humanoid
	end
end

local function moveCamera(to: CFrame, seconds: number, style: Enum.EasingStyle?)
	TweenService:Create(camera(), TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = to }):Play()
end

-- a still copy of my avatar (anchored, no scripts), standing with its feet at `feet`
local function avatarCopy(feet: CFrame): Model?
	local character = LOCAL_PLAYER.Character
	if character == nil then
		return nil
	end
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if copy == nil then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local rootPart = copy:FindFirstChild("HumanoidRootPart")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local height = if humanoid and rootPart and rootPart:IsA("BasePart") then humanoid.HipHeight + rootPart.Size.Y / 2 else 3
	copy:PivotTo(feet * CFrame.new(0, height, 0))
	copy.Name = "IntroAvatar"
	return copy
end

local function sound(name: string)
	local sc = others.SoundController
	if sc and sc.Play then
		pcall(sc.Play, name)
	end
end

-- ===== beat 1: the sea (a small boat with my own avatar glides to the pier; the town's last glow goes out) =====

local function buildBoat(): Model
	local S = Intro.Sea
	local boat = Instance.new("Model")
	boat.Name = "IntroBoat"
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, color, material
		p.Shape = shape or Enum.PartType.Block
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.CFrame = offset
		p.Parent = boat
		return p
	end
	local wood, dark = Color3.fromRGB(122, 84, 54), Color3.fromRGB(70, 46, 30)
	local hull = piece("Hull", Vector3.new(4.6, 1.4, 11), CFrame.new(0, 0.5, 0), wood, Enum.Material.WoodPlanks)
	piece("Bow", Vector3.new(4.6, 1.4, 3), CFrame.new(0, 0.5, 6.9) * CFrame.Angles(0, math.rad(180), 0), wood, Enum.Material.WoodPlanks, Enum.PartType.Wedge)
	piece("RimL", Vector3.new(0.3, 0.4, 11), CFrame.new(-2.3, 1.35, 0), dark, Enum.Material.Wood)
	piece("RimR", Vector3.new(0.3, 0.4, 11), CFrame.new(2.3, 1.35, 0), dark, Enum.Material.Wood)
	piece("Seat", Vector3.new(4.2, 0.3, 1.4), CFrame.new(0, 1.35, -3), dark, Enum.Material.Wood)
	piece("Post", Vector3.new(0.25, 3.6, 0.25), CFrame.new(0, 3, 5.2), dark, Enum.Material.Wood)
	local lamp = piece("Lamp", Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 4.9, 5.2), Color3.fromRGB(120, 110, 95), Enum.Material.Glass)
	lamp.Transparency = 0.3
	-- a soft lamp on the bow so the boat and my avatar read even on a dark night
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(255, 214, 150), 2, 26, false
	light.Parent = lamp
	boat.PrimaryPart = hull
	-- my avatar stands in the middle, facing the town
	local me = avatarCopy(CFrame.new(0, 1.2, 0.5))
	if me then
		me.Parent = boat
	end
	boat:PivotTo(CFrame.new(S.from))
	return boat
end

local function seaShot()
	local S = Intro.Sea
	hideScreens()
	takeCamera()
	local boat = buildBoat()
	boat.Parent = workspace
	table.insert(cleanups, function()
		boat:Destroy()
	end)
	-- the town's last light, far ahead: a soft gold glow that flickers and dies
	local glowAnchor = make("Part", workspace, {
		Name = "IntroTownGlow", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1,
		Size = Vector3.one, Position = S.townGlow,
	})
	table.insert(cleanups, function()
		glowAnchor:Destroy()
	end)
	local bb = make("BillboardGui", glowAnchor, { Size = UDim2.fromScale(70, 70), LightInfluence = 0, AlwaysOnTop = false, MaxDistance = 2000 })
	local glow = make("Frame", bb, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 0.15 })
	make("UICorner", glow, { CornerRadius = UDim.new(1, 0) })
	make("UIGradient", glow, { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.65, 0.55), NumberSequenceKeypoint.new(1, 1),
	}) })

	local start = os.clock()
	local seconds = S.seconds
	local bob = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - start) / seconds, 0, 1)
		local eased = 1 - (1 - k) ^ 2 -- slows down as it reaches the pier
		local pos = S.from:Lerp(S.to, eased)
		local t = os.clock()
		boat:PivotTo(CFrame.new(pos + Vector3.new(0, math.sin(t * 1.6) * 0.25, 0)) * CFrame.Angles(math.sin(t * 1.1) * 0.03, 0, math.sin(t * 1.3) * 0.04))
	end)
	table.insert(cleanups, function()
		bob:Disconnect()
	end)

	-- shot 1: low and wide from the side as it glides in from the open sea
	local cam = camera()
	cam.CFrame = CFrame.lookAt(S.from + Vector3.new(26, 7, 14), S.from + Vector3.new(0, 2, 10))
	fade(1, 1)
	moveCamera(CFrame.lookAt(S.from + Vector3.new(22, 9, 60), S.from + Vector3.new(0, 2, 70)), seconds * 0.4)
	task.wait(seconds * 0.4)
	if finished() then return end
	-- shot 2: over my shoulder toward the town: the glow flickers... and goes out
	local now = boat:GetPivot().Position
	cam.CFrame = CFrame.lookAt(now + Vector3.new(-3, 7, -12), S.townGlow)
	moveCamera(CFrame.lookAt(now + Vector3.new(-3, 6, 10), S.townGlow), seconds * 0.45)
	task.wait(seconds * 0.12)
	for _, t in { 0.6, 0.1, 0.8, 0.3, 1 } do
		glow.BackgroundTransparency = t
		task.wait(0.18)
	end
	tween(glow, 0.8, { BackgroundTransparency = 1 })
	task.wait(seconds * 0.33)
	sound("plateRelic")
	fade(0, 0.9)
	bob:Disconnect()
	boat:Destroy()
	glowAnchor:Destroy()
	giveCameraBack()
	showScreens()
end

-- ===== beat 3, Wow 1: the polished glass shows my own face (a round ViewportFrame with a copy of my avatar) =====

local function reflection(): () -> ()
	if screen == nil then
		return function() end
	end
	sound("plateSecret")
	local glass = make("Frame", screen, {
		Name = "Reflection", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Color3.fromRGB(255, 236, 190), BackgroundTransparency = 0, ZIndex = 9,
	})
	make("UIAspectRatioConstraint", glass, {})
	make("UICorner", glass, { CornerRadius = UDim.new(1, 0) })
	local ring = make("UIStroke", glass, { Color = Color3.fromRGB(184, 137, 58), Thickness = 8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local view = make("ViewportFrame", glass, {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(255, 220, 160),
		LightColor = Color3.fromRGB(255, 210, 140), LightDirection = Vector3.new(-0.3, -0.4, -1), ImageTransparency = 1, ZIndex = 10,
	})
	make("UICorner", view, { CornerRadius = UDim.new(1, 0) })
	local copy = avatarCopy(CFrame.new(0, 0, 0))
	local viewCam = make("Camera", view, {})
	view.CurrentCamera = viewCam
	if copy then
		-- a WorldModel keeps layered clothes and accessories rendering in the viewport
		local world = make("WorldModel", view, {})
		copy.Parent = world
		local head = copy:FindFirstChild("Head")
		local face = if head and head:IsA("BasePart") then head.Position else copy:GetPivot().Position + Vector3.new(0, 1.5, 0)
		viewCam.FieldOfView = 30
		-- a character's front faces its LookVector (-Z here), so the camera waits on -Z
		viewCam.CFrame = CFrame.lookAt(face + Vector3.new(0, 0.2, -6), face)
		TweenService:Create(viewCam, TweenInfo.new(7, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(face + Vector3.new(0, 0.1, -4.2), face) }):Play()
	end
	-- a warm haze over the glass, like an old reflection
	local haze = make("Frame", glass, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, BackgroundTransparency = 0.7, ZIndex = 11 })
	make("UICorner", haze, { CornerRadius = UDim.new(1, 0) })
	make("UIGradient", haze, { Rotation = 35, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.55, 0.6), NumberSequenceKeypoint.new(1, 1),
	}) })
	tween(glass, 0.8, { Size = UDim2.fromOffset(300, 300) })
	tween(glass, 1.6, { BackgroundColor3 = Color3.fromRGB(40, 30, 22) })
	tween(view, 2.2, { ImageTransparency = 0 })
	return function()
		tween(glass, 0.5, { Size = UDim2.fromOffset(0, 0) })
		tween(ring, 0.5, { Transparency = 1 })
		task.delay(0.55, function()
			glass:Destroy()
		end)
	end
end

-- ===== the beats =====

local function opening()
	if screen == nil then
		return
	end
	fadeFrame.BackgroundTransparency = 0
	for _, line in Intro.Lines.Opening do
		local label = make("TextLabel", screen, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 50),
			BackgroundTransparency = 1, Text = line, TextColor3 = CREAM, FontFace = SERIF, TextSize = 30, TextTransparency = 1, ZIndex = 22,
		})
		tween(label, 0.8, { TextTransparency = 0 })
		task.wait(2)
		tween(label, 0.6, { TextTransparency = 1 })
		task.wait(0.7)
		label:Destroy()
	end
	if not finished() then
		pcall(seaShot)
	end
	report(Intro.Beat.Sea)
	waitBeat(Intro.Beat.Sea)
end

local function pier()
	local folder = introFolder()
	local arrival = folder and partOf(folder:FindFirstChild(Intro.PierArrival))
	local spot = folder and partOf(folder:FindFirstChild(Intro.LolaSpot))
	if arrival then
		teleport(arrival.CFrame)
	end
	-- Lola waits at the land end of the pier
	local lola = nil
	if spot and NpcKit.LoadLooks() then
		local person = table.clone(Intro.Lola) :: any
		person.lines = {}
		lola = NpcKit.MakeBody(person)
		if lola then
			-- LolaSpot sits 3 studs above the pier deck (BuildIntroSet): feet on the deck, root rootOffset above them
			lola.model:PivotTo(spot.CFrame * CFrame.new(0, lola.rootOffset - 3, 0))
			lola.model.Parent = workspace
			NpcKit.Play(lola, "idle")
			NpcKit.SetTag(lola, true)
			table.insert(cleanups, function()
				lola.model:Destroy()
			end)
		end
	end
	fade(1, 1.2)
	task.wait(0.6)
	if lola then
		NpcKit.Emote(lola, "wave")
	end
	say(Intro.Lola.name, Intro.Lines.Pier)
	report(Intro.Beat.Pier) -- the server hands over the lantern
	local hud = others.HudController
	if waitBeat(Intro.Beat.Pier) and hud and hud.Notify then
		pcall(hud.Notify, "Info", "🏮 You got The Last Lantern")
	end
	say(Intro.Lola.name, { Intro.Lines.ToShop })
end

local function restore()
	local plot = myPlot()
	local benches = plot and plot:FindFirstChild("Benches")
	local bench = partOf(benches and (benches:FindFirstChild("Bench1") or benches:FindFirstChildWhichIsA("Instance")))
	if bench == nil then
		warn("[IntroController] no workbench in my shop: finishing the intro quietly")
		report(Intro.Beat.Skip)
		return
	end
	-- walking across the whole dark town is too long: fade and arrive at the shop
	fade(0, 0.8)
	local stand = bench.Position + bench.CFrame.LookVector * 5 + Vector3.new(0, 3, 0)
	teleport(CFrame.lookAt(stand, Vector3.new(bench.Position.X, stand.Y, bench.Position.Z)))
	-- the camera would stay where it was (by the pier) and swing through the shop's furniture: put it behind me, facing the bench
	camera().CFrame = CFrame.lookAt(stand + bench.CFrame.LookVector * 7 + Vector3.new(0, 4, 0), bench.Position)
	task.wait(0.4)
	fade(1, 0.8)
	setObjective("Restore the lantern at the workbench")
	local stopGuide = guide(bench)
	local prompt = actionButton(bench, "Restore the lantern", 12, function()
		local uid, item = myLantern()
		if uid and item and (item.state == "Dirty" or item.state == "InProgress") then
			others.RestorationController.RequestStartRestore(uid)
		end
	end)
	say(Intro.Lola.name, { Intro.Lines.AtBench })
	while not finished() do
		local _, item = myLantern()
		if item and (item.state == "Restored" or item.state == "Displayed" or item.state == "Exhibited") then
			break
		end
		task.wait(0.4)
	end
	prompt:Destroy()
	stopGuide()
	setObjective(nil)
	if finished() then
		return
	end
	task.wait(1.2)
	local closeReflection = reflection()
	say(Intro.Lola.name, { Intro.Lines.Reflection })
	closeReflection()
	report(Intro.Beat.Restored)
	waitBeat(Intro.Beat.Restored)
end

-- the season today (the shortest matching date range wins: New Year inside Pasko), or the default
local function activeSeason(): { [string]: any }
	local now = os.date("*t")
	local today = now.month * 100 + now.day
	local best, bestLength = nil, math.huge
	for _, s in Intro.Seasons do
		local from = s.fromMonth * 100 + s.fromDay
		local to = s.toMonth * 100 + s.toDay
		local inside = if from <= to then today >= from and today <= to else today >= from or today <= to
		local length = if from <= to then to - from else (1231 - from) + to
		if inside and length < bestLength then
			best, bestLength = s, length
		end
	end
	return best or Intro.DefaultSeason
end

-- the lit lantern on the pedestal (this client; LanternProp = the real model or a stand-in until it is imported)
local function placeLantern(ped: Model): Model?
	local top = ped:FindFirstChild("Top")
	local socket = top and top:FindFirstChild("LanternSocket")
	if not (socket and socket:IsA("Attachment")) then
		return nil
	end
	local prop = LanternProp.Build(Intro.ItemId)
	prop.Name = "IntroLantern"
	LanternProp.PlaceAt(prop, socket.WorldCFrame)
	prop.Parent = workspace
	local sparks = make("ParticleEmitter", prop.PrimaryPart or prop:FindFirstChildWhichIsA("BasePart"), {
		Color = ColorSequence.new(GOLD), LightEmission = 1, Size = NumberSequence.new(0.18, 0), Lifetime = NumberRange.new(1.5, 2.5),
		Rate = 12, Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, 1.5, 0),
	})
	sparks.Enabled = true
	local glow = ped:FindFirstChild("HeartGlow")
	if glow and glow:IsA("BasePart") then
		glow.Material = Enum.Material.Neon
		glow.Color = GOLD
	end
	-- stays for this player until they leave (a keepsake); everyone sees the one above their counter (IntroService)
	return prop
end

-- a gold ring of light racing out across the plaza
local function shockwave(at: Vector3)
	local ring = make("Part", workspace, {
		Name = "IntroWave", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Material = Enum.Material.Neon, Color = GOLD, Transparency = 0.25, Size = Vector3.new(0.3, 2, 2),
		CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
	})
	TweenService:Create(ring, TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.3, 420, 420), Transparency = 1 }):Play()
	task.delay(2.7, function()
		ring:Destroy()
	end)
end

-- Pasko / New Year: a few bursts above the plaza
local function fireworks(at: Vector3)
	local colors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 210, 90), Color3.fromRGB(120, 220, 140), Color3.fromRGB(140, 170, 255) }
	for i = 1, 7 do
		task.delay(i * 0.45, function()
			local p = make("Part", workspace, {
				Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one,
				Position = at + Vector3.new(math.random(-40, 40), math.random(35, 55), math.random(-40, 40)),
			})
			local fx = make("ParticleEmitter", p, {
				Color = ColorSequence.new(colors[(i % #colors) + 1]), LightEmission = 1, Size = NumberSequence.new(0.9, 0),
				Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(18, 26), SpreadAngle = Vector2.new(180, 180),
				Acceleration = Vector3.new(0, -12, 0), Drag = 2, Rate = 0,
			})
			fx:Emit(90)
			task.delay(2, function()
				p:Destroy()
			end)
		end)
	end
end

-- my shop's sign: hidden while the town is dark, written letter by letter after the wave (Wow 3). Local only.
local function signLabel(): TextLabel?
	local plot = myPlot()
	local sign = plot and plot:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("OwnerName")
	return if label and label:IsA("TextLabel") then label else nil
end

local function writeSign(label: TextLabel)
	local total = utf8.len(label.Text) or #label.Text
	for i = 1, total do
		label.MaxVisibleGraphemes = i
		task.wait(0.09)
	end
	label.MaxVisibleGraphemes = -1
end

-- a light orb flies from the pedestal to my shop; the camera follows and watches my name appear
local function orbToShop(from: Vector3)
	local label = signLabel()
	local sign = label and label:FindFirstAncestorWhichIsA("BasePart")
	if label == nil or sign == nil then
		return
	end
	local plot = myPlot()
	local floor = plot and partOf(plot:FindFirstChild("Floor"))
	local inside = if floor then floor.Position else (plot :: Model):GetPivot().Position
	local out = (sign.Position - inside) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.new(0, 0, -1)
	local viewFrom = sign.Position + out * 26 + Vector3.new(0, 5, 0)

	local orb = make("Part", workspace, {
		Name = "IntroOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Anchored = true, CanCollide = false,
		CanQuery = false, CanTouch = false, Material = Enum.Material.Neon, Color = GOLD, Position = from + Vector3.new(0, 6, 0),
	})
	make("PointLight", orb, { Color = GOLD, Brightness = 4, Range = 20 })
	local a0 = make("Attachment", orb, { Position = Vector3.new(0, 0.6, 0) })
	local a1 = make("Attachment", orb, { Position = Vector3.new(0, -0.6, 0) })
	make("Trail", orb, { Attachment0 = a0, Attachment1 = a1, Color = ColorSequence.new(GOLD), LightEmission = 1, Lifetime = 0.8,
		Transparency = NumberSequence.new(0, 1), FaceCamera = true })
	table.insert(cleanups, function()
		orb:Destroy()
	end)
	-- an arc over the roofs to the sign
	local startPos, endPos = orb.Position, sign.Position + out * 1.5
	local seconds = math.clamp((endPos - startPos).Magnitude / 70, 1.6, 4)
	local t0 = os.clock()
	local cam = camera()
	while true do
		local k = math.clamp((os.clock() - t0) / seconds, 0, 1)
		local pos = startPos:Lerp(endPos, k) + Vector3.new(0, math.sin(k * math.pi) * 40, 0)
		orb.Position = pos
		cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(pos + (startPos - endPos).Unit * 30 + Vector3.new(0, 14, 0), pos), 0.12)
		if k >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	sound("restored")
	tween(orb, 0.4, { Size = Vector3.new(6, 6, 6), Transparency = 1 })
	moveCamera(CFrame.lookAt(viewFrom, sign.Position), 1)
	task.wait(1)
	writeSign(label)
	task.wait(1.6)
end

local function plaza()
	local ped = pedestal()
	local column = ped and partOf(ped)
	if column == nil then
		warn("[IntroController] no Puso ng Bayan pedestal: finishing the intro quietly")
		report(Intro.Beat.Skip)
		return
	end
	say(Intro.Lola.name, { Intro.Lines.Walk })
	setObjective("Bring the lantern to the Puso ng Bayan")
	local stopGuide = guide(column)
	-- sparks drift from the lantern I carry
	local r = root()
	local carried = r and make("ParticleEmitter", r, {
		Name = "IntroSparks", Color = ColorSequence.new(GOLD), LightEmission = 1, Size = NumberSequence.new(0.2, 0),
		Lifetime = NumberRange.new(1, 1.8), Rate = 10, Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, 2, 0),
	})
	-- range a bit under the server's 12 so a press near the edge is never refused
	local prompt = actionButton(column, "Place the lantern", Intro.PedestalRange - 1.5, function()
		report(Intro.Beat.Placed) -- the server checks I really stand next to it
	end)
	local placed = false
	while not finished() and not placed do
		placed = (tonumber(introState().beat) or 0) >= Intro.Beat.Placed
		task.wait(0.25)
	end
	prompt:Destroy()
	stopGuide()
	if carried then
		carried:Destroy()
	end
	setObjective(nil)
	if not placed then
		return
	end

	-- Wow 2: the light wave
	local at = column.Position
	placeLantern(ped :: Model)
	hideScreens()
	takeCamera()
	local cam = camera()
	cam.CFrame = CFrame.lookAt(at + Vector3.new(0, 4, -14), at + Vector3.new(0, 3, 0))
	moveCamera(CFrame.lookAt(at + Vector3.new(0, 55, -75), at), 3.2)
	task.wait(0.4)
	sound("founderFanfare")
	shockwave(at + Vector3.new(0, 1, 0))
	local lighting = others.LightingController
	local waveSeconds = 2
	if lighting and lighting.Wave then
		waveSeconds = math.min(lighting.Wave(at, Intro.Wave.studsPerSecond, Intro.Wave.holdSeconds), 4)
	end
	local grade = Lighting:FindFirstChild("IntroDark")
	if grade then
		tween(grade, 2.5, { Brightness = 0.04, Contrast = 0.02, Saturation = 0.12, TintColor = Color3.fromRGB(255, 240, 215) })
	end
	local season = activeSeason()
	if season.id == "Pasko" or season.id == "NewYear" then
		fireworks(at)
	end
	task.wait(math.max(2.8, waveSeconds))
	-- Wow 3: the wave races to my shop and my name appears on the sign
	orbToShop(at)
	giveCameraBack()
	showScreens()
end

-- the last screen moments: Collection #001, then a torn page drifts down
local function collectionCard()
	if screen == nil then
		return
	end
	sound("notifyEpic")
	local card = make("Frame", screen, {
		Name = "Collection001", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(300, 360),
		BackgroundColor3 = CREAM, ZIndex = 12, Rotation = -4,
	})
	make("UICorner", card, { CornerRadius = UDim.new(0, 18) })
	make("UIStroke", card, { Color = Color3.fromRGB(184, 137, 58), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local scale = make("UIScale", card, { Scale = 0.2 })
	make("TextLabel", card, { Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, ZIndex = 13,
		Text = "COLLECTION #001", TextColor3 = Color3.fromRGB(150, 90, 40), FontFace = FONT_BOLD, TextSize = 18 })
	local view = make("ViewportFrame", card, { Position = UDim2.fromOffset(30, 44), Size = UDim2.fromOffset(240, 210),
		BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 180, 150), LightColor = Color3.fromRGB(255, 230, 190), ZIndex = 13 })
	local prop = LanternProp.Build(Intro.ItemId)
	prop.Parent = view
	local cf, size = prop:GetBoundingBox()
	local viewCam = make("Camera", view, { FieldOfView = 35 })
	view.CurrentCamera = viewCam
	local distance = math.max(size.X, size.Y, size.Z) * 2.3
	local spin = RunService.RenderStepped:Connect(function()
		local a = os.clock() * 0.8
		viewCam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(a) * distance, size.Y * 0.15, math.cos(a) * distance), cf.Position)
	end)
	make("TextLabel", card, { Position = UDim2.fromOffset(0, 262), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 13,
		Text = "The Last Lantern", TextColor3 = INK, FontFace = FONT_BOLD, TextSize = 24 })
	make("TextLabel", card, { Position = UDim2.fromOffset(16, 294), Size = UDim2.new(1, -32, 0, 50), BackgroundTransparency = 1, ZIndex = 13,
		Text = "“It once lit the whole town.”", TextColor3 = Color3.fromRGB(110, 90, 70), FontFace = SERIF, TextSize = 17, TextWrapped = true })
	TweenService:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	tween(card, 0.6, { Rotation = 2 })
	task.wait(3.6)
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
	task.wait(0.4)
	spin:Disconnect()
	card:Destroy()
end

local function tornPage()
	if screen == nil then
		return
	end
	local page = make("Frame", screen, {
		Name = "TornPage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, -0.3), Size = UDim2.fromOffset(340, 200),
		BackgroundColor3 = Color3.fromRGB(236, 222, 190), Rotation = -18, ZIndex = 12,
	})
	make("UICorner", page, { CornerRadius = UDim.new(0, 4) })
	make("UIGradient", page, { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 180, 140)) })
	-- a ragged top edge: a few little cream notches
	for i = 0, 9 do
		local notch = make("Frame", page, { Position = UDim2.new(i / 10, 0, 0, -6), Size = UDim2.new(0.1, 0, 0, 6 + (i * 37 % 7)),
			BackgroundColor3 = Color3.fromRGB(236, 222, 190), ZIndex = 12 })
		notch.Rotation = (i % 2 == 0) and 8 or -8
	end
	make("TextLabel", page, { Position = UDim2.fromOffset(24, 30), Size = UDim2.new(1, -48, 1, -60), BackgroundTransparency = 1, ZIndex = 13,
		Text = Intro.Lines.TornPage, TextColor3 = Color3.fromRGB(70, 50, 35), FontFace = SERIF, TextSize = 24, TextWrapped = true })
	-- it drifts down, swaying like paper
	local t0 = os.clock()
	local seconds = 2.6
	while os.clock() - t0 < seconds do
		local k = (os.clock() - t0) / seconds
		local eased = 1 - (1 - k) ^ 3
		page.Position = UDim2.new(0.5, math.sin(k * math.pi * 3) * 60 * (1 - k), -0.3 + 0.75 * eased, 0)
		page.Rotation = -18 + 20 * eased + math.sin(k * math.pi * 4) * 6 * (1 - k)
		RunService.RenderStepped:Wait()
	end
	task.wait(3.2)
	tween(page, 0.6, { BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.6) })
	for _, d in page:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.5, { TextTransparency = 1 })
		elseif d:IsA("Frame") then
			tween(d, 0.5, { BackgroundTransparency = 1 })
		end
	end
	task.wait(0.65)
	page:Destroy()
end

local function ending()
	say(Intro.Lola.name, { Intro.Lines.End, activeSeason().line })
	if not finished() then
		collectionCard()
	end
	if not finished() then
		tornPage()
	end
	report(Intro.Beat.Done) -- the server hangs the lantern above my counter and the tutorial takes over
	waitBeat(Intro.LAST_BEAT, 6)
end

-- ===== run =====

local function cleanup()
	for i = #cleanups, 1, -1 do
		pcall(cleanups[i])
	end
	table.clear(cleanups)
	setObjective(nil)
	active = false
end

local function run()
	active = true
	buildScreen()
	if (tonumber(introState().beat) or 0) < Intro.Beat.Placed then -- the lantern is not on the pedestal yet: the town is dark
		darken()
	end
	-- whatever happens (skip, error, the server finishing it): camera, HUD and my shop sign come back
	table.insert(cleanups, function()
		giveCameraBack()
		showScreens()
		local label = signLabel()
		if label then
			label.MaxVisibleGraphemes = -1
		end
	end)
	task.spawn(function() -- my shop sign stays blank until the light wave writes my name (Wow 3)
		for _ = 1, 20 do
			local label = signLabel()
			if label then
				if active and (tonumber(introState().beat) or 0) < Intro.Beat.Placed then
					label.MaxVisibleGraphemes = 0
				end
				return
			end
			task.wait(0.5)
		end
	end)
	-- the server may finish it any time (skip, timeout): stop at once
	local conn = ClientState.OnChanged("intro", function()
		if introState().done == true and active then
			log("intro done (server)")
			cleanup()
		end
	end)
	table.insert(cleanups, function()
		conn:Disconnect()
	end)

	local ok, err = pcall(function()
		local beat = tonumber(introState().beat) or 0
		if beat < Intro.Beat.Sea then
			opening()
		elseif beat < Intro.Beat.Restored then
			fadeFrame.BackgroundTransparency = 0 -- a rejoin before the restore starts again at the pier (pier() fades in)
		end
		beat = tonumber(introState().beat) or 0
		if not finished() and beat < Intro.Beat.Restored then
			pier()
		end
		if not finished() and (tonumber(introState().beat) or 0) < Intro.Beat.Restored then
			restore()
		end
		if not finished() and (tonumber(introState().beat) or 0) < Intro.Beat.Placed then
			plaza()
		end
		if not finished() then
			ending()
		end
	end)
	if not ok then
		warn("[IntroController] the intro broke, finishing it quietly:", err)
		report(Intro.Beat.Skip)
	end
	cleanup()
	log("intro over")
end

function IntroController.IsActive(): boolean
	return active
end

function IntroController.Init(controllers)
	others = controllers
end

function IntroController.Start()
	task.spawn(function()
		while not ClientState.IsLoaded() do
			task.wait(0.5)
		end
		if introState().done == true then
			log("ready (intro already seen)")
			return
		end
		-- first visits get no title menu (MainMenuController skips it while intro.done is false); wait for the loading screen
		local loading = LOCAL_PLAYER:WaitForChild("PlayerGui"):FindFirstChild("LoadingScreen")
		local deadline = os.clock() + 40
		while loading and loading.Parent and os.clock() < deadline do
			task.wait(0.2)
		end
		local menu = others.MainMenuController
		while menu and menu.IsOpen and menu.IsOpen() do -- (a returning player replaying it in Studio) never under the menu
			task.wait(0.3)
		end
		log("starting at beat", introState().beat)
		run()
	end)
	log("ready")
end

return IntroController
