-- IntroController.luau (StarterPlayerScripts.Client.Controllers.IntroController)
-- Purpose: the new-player intro "The Last Lantern" on screen (docs/24). Runs only while intro.done == false (brand-new saves):
--   the movie cut (2026-12-12): sky + boat (IntroCinematic) -> the pier, Lola Idang hands over the dusty lantern -> a walk
--   through the dark town to her stall on the plaza -> restore it there (real minigames) -> hold to set it on the Puso ng
--   Bayan -> the town lights up, my name on my sign -> sunrise at my shop door, Lola's key -> the tutorial takes over.
-- Black bars = I watch (controls locked, lines as subtitles); no bars = I play.
-- The dark town is THIS client only (LightingController.SetBlackout + a colour grade); everyone else sees the normal town.
-- The server checks every beat (IntroService, RequestIntroBeat) and keeps the one lit lantern on the pedestal for everyone.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes, Shared.Config.Intro, Shared.Config.Items, ClientState, NpcKit,
-- LightingController (SetBlackout), RestorationController (RequestStartRestore), MainMenuController (IsOpen), HudController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Intro = require(Shared:WaitForChild("Config"):WaitForChild("Intro"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local NpcKit = require(script.Parent.Parent:WaitForChild("NpcKit"))
local IntroCinematic = require(script.Parent.Parent:WaitForChild("IntroCinematic"))
local IntroStage = require(script.Parent.Parent:WaitForChild("IntroStage"))
local releaseTown: ((number?) -> ())? = nil -- people and vehicles come back (set by run)
local sunrise: ((number?) -> ())? = nil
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
-- the movie bars (docs/24 movie cut): bars on = you watch, bars off = you play. Lines go in the bottom bar meanwhile.
local BAR = 0.11
local barTop: Frame? = nil
local barBottom: Frame? = nil
local subtitle: TextLabel? = nil
local cinema = false

local function bars(on: boolean, seconds: number?)
	cinema = on
	local size = UDim2.fromScale(1, if on then BAR else 0)
	for _, bar in { barTop, barBottom } do
		if bar then
			if (seconds or 0.6) <= 0 then
				bar.Size = size
			else
				tween(bar, seconds or 0.6, { Size = size })
			end
		end
	end
end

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

-- Lola's lines: tap anywhere (or wait) to go on. While the movie bars are up they are subtitles in the bottom bar,
-- otherwise the cream card.
local function say(speaker: string, lines: { string })
	if card == nil or screen == nil then
		return
	end
	local movie = cinema and subtitle ~= nil
	local name = card:FindFirstChild("Name") :: TextLabel
	local text = (if movie then subtitle else card:FindFirstChild("Text")) :: TextLabel
	local tap = screen:FindFirstChild("Tap") :: TextButton
	name.Text = speaker
	card.Visible = not movie
	tap.Visible = true
	for _, line in lines do
		if finished() then
			break
		end
		-- the speaker's name is shown at once, only the line types out
		local skip = if movie then (utf8.len(speaker) or #speaker) + 3 else 0
		text.Text = if movie then `<font color="#FFC85A"><b>{speaker}</b></font>   {line}` else line
		text.MaxVisibleGraphemes = skip
		local tapped = false
		local conn = tap.Activated:Connect(function()
			tapped = true
		end)
		local total = skip + (utf8.len(line) or #line)
		for i = skip + 1, total do -- types out; a tap shows the rest at once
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
	if subtitle then
		subtitle.Text = ""
	end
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
	for _, top in { true, false } do
		local bar = make("Frame", gui, {
			Name = if top then "BarTop" else "BarBottom", AnchorPoint = Vector2.new(0, if top then 0 else 1),
			Position = UDim2.fromScale(0, if top then 0 else 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0),
			ClipsDescendants = true, ZIndex = 18,
		})
		if top then
			barTop = bar
		else
			barBottom = bar
		end
	end
	subtitle = make("TextLabel", barBottom, {
		Name = "Subtitle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.84),
		BackgroundTransparency = 1, Text = "", RichText = true, TextScaled = true, TextWrapped = true, TextColor3 = CREAM,
		FontFace = FONT, ZIndex = 19,
	})
	make("UITextSizeConstraint", subtitle, { MaxTextSize = 22, MinTextSize = 11 })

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
	if sunrise ~= nil or Lighting.ClockTime < 6.5 or Lighting.ClockTime > 17.5 then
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
-- holdSeconds: press AND HOLD (a gold fill grows); letting go early cancels. Used to light the pedestal ("you lit it").
local function actionButton(part: BasePart, text: string, range: number, onPress: () -> (), holdSeconds: number?): { Destroy: (any) -> () }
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
	-- hold mode: a fill bar under the text; reaching the end presses
	local fill = if holdSeconds then make("Frame", button, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 240, 200),
		BackgroundTransparency = 0.35, ZIndex = 15 }) else nil
	if fill then
		make("UICorner", fill, { CornerRadius = UDim.new(1, 0) })
	end
	local holding = 0
	local function holdStart()
		if not (fill and holdSeconds) or not button.Visible then
			return
		end
		holding += 1
		local mine = holding
		fill.Size = UDim2.fromScale(0, 1)
		TweenService:Create(fill, TweenInfo.new(holdSeconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
		task.delay(holdSeconds, function()
			if holding == mine and button.Parent then
				holding += 1
				press()
			end
		end)
	end
	local function holdEnd()
		if fill then
			holding += 1
			TweenService:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(0, 1) }):Play()
		end
	end
	local conns = {
		if fill then button.MouseButton1Down:Connect(holdStart) else button.Activated:Connect(press),
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and input.KeyCode == Enum.KeyCode.E then
				if fill then
					holdStart()
				else
					press()
				end
			end
		end),
		UserInputService.InputEnded:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				holdEnd()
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
local fovWas: number? = nil -- the player's own field of view, put back with the camera (close-ups narrow it)

-- scripted camera for a shot; other scripts (loading screen, camera helpers) switch it back to Custom, so hold it
local function takeCamera()
	local cam = camera()
	if cameraHold == nil and fovWas == nil then
		fovWas = cam.FieldOfView
	end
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
	if fovWas then
		cam.FieldOfView = fovWas
		fovWas = nil
	end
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

-- ===== movie helpers (docs/24 movie cut): a locked player, walking by script, Lola, the lantern in my hand, camera =====

local UP = Vector3.new(0, 1, 0)

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, 1)
end

local function myHumanoid(): Humanoid?
	local character = LOCAL_PLAYER.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- No walking, no jumping, no sprint keys while a scene plays (the same trick as the cashier / edit mode: speed 0, and
-- every player action sunk). Returns the undo; it is also in cleanups, so a skip or an error never leaves me frozen.
-- unlockControls() undoes the current lock from any scene.
local currentUnlock: (() -> ())? = nil

local function unlockControls()
	local undo = currentUnlock
	currentUnlock = nil
	if undo then
		undo()
	end
end

local function lockControls(): () -> ()
	if currentUnlock then
		return currentUnlock
	end
	local humanoid = myHumanoid()
	local walk = if humanoid and humanoid.WalkSpeed > 0 then humanoid.WalkSpeed else 16
	local jumpHeight = humanoid and humanoid.JumpHeight
	local jumpPower = humanoid and humanoid.JumpPower
	if humanoid then
		humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = 0, 0, 0
	end
	ContextActionService:BindActionAtPriority("IntroLock", function()
		return Enum.ContextActionResult.Sink
	end, false, 3000, table.unpack(Enum.PlayerActions:GetEnumItems()))
	local undone = false
	local function unlock()
		if undone then
			return
		end
		undone = true
		currentUnlock = nil -- only one lock at a time
		ContextActionService:UnbindAction("IntroLock")
		local h = myHumanoid()
		if h then
			h.WalkSpeed = walk
			if jumpHeight then
				h.JumpHeight = jumpHeight
			end
			if jumpPower then
				h.JumpPower = jumpPower
			end
		end
	end
	table.insert(cleanups, unlock)
	currentUnlock = unlock
	return unlock
end

-- Lola's stall on the plaza (Config Intro.StallPath; built by tools/studio/BuildIntroSet.luau)
local function lolaStall(): Instance?
	local node: Instance? = workspace
	for _, name in Intro.StallPath do
		node = node and (node:FindFirstChild(name) or node:WaitForChild(name, 10))
	end
	return node
end

local lola: any = nil -- Lola Idang's body (NpcKit), alive from the pier to the shop door

-- The ground under (x, z), searched from a little above `nearY` (so trees, roofs and canopies above are skipped).
local function groundAt(x: number, z: number, nearY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	if LOCAL_PLAYER.Character then
		table.insert(ignore, LOCAL_PLAYER.Character)
	end
	if lola then
		table.insert(ignore, lola.model)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(x, nearY + 8, z), Vector3.new(0, -30, 0), params)
	return if hit then hit.Position else Vector3.new(x, nearY, z)
end

-- My character walks the points (scripted, at `speed`), then stands still again. Never hangs: each leg has a deadline,
-- and if I got stuck I am put on the last point.
local function autoWalk(points: { Vector3 }, speed: number)
	local humanoid = myHumanoid()
	local r = root()
	if not (humanoid and r) or #points == 0 then
		return
	end
	humanoid.WalkSpeed = speed
	for _, p in points do
		if finished() then
			break
		end
		humanoid:MoveTo(p)
		local deadline = os.clock() + (r.Position - p).Magnitude / speed + 2
		while os.clock() < deadline and not finished() do
			if Vector3.new(r.Position.X - p.X, 0, r.Position.Z - p.Z).Magnitude < 1.3 then
				break
			end
			task.wait()
		end
	end
	humanoid.WalkSpeed = 0
	humanoid:Move(Vector3.zero)
	local last = points[#points]
	if not finished() and Vector3.new(r.Position.X - last.X, 0, r.Position.Z - last.Z).Magnitude > 4 then
		teleport(CFrame.lookAt(last + Vector3.new(0, 3, 0), last + Vector3.new(0, 3, 0) + flat(last - r.Position)))
	end
end

-- Turns my character to face a point (no walking).
local function face(point: Vector3)
	local r = root()
	if r then
		r.CFrame = CFrame.lookAt(r.Position, Vector3.new(point.X, r.Position.Y, point.Z))
	end
end

local function makeLola(at: CFrame): boolean
	if lola and lola.model.Parent then
		return true
	end
	if not NpcKit.LoadLooks() then
		return false
	end
	local person = table.clone(Intro.Lola) :: any
	person.lines = {}
	local body = NpcKit.MakeBody(person)
	if body == nil then
		return false
	end
	body.model:SetAttribute("IntroKeep", true)
	body.model:PivotTo(at * CFrame.new(0, body.rootOffset, 0))
	body.model.Parent = workspace
	NpcKit.Play(body, "idle")
	NpcKit.SetTag(body, true)
	lola = body
	table.insert(cleanups, function()
		body.model:Destroy()
		lola = nil
	end)
	return true
end

-- Puts Lola with her feet on `ground`, facing `toward`.
local function placeLola(ground: Vector3, toward: Vector3)
	if lola then
		lola.model:PivotTo(CFrame.lookAt(ground, ground + flat(toward - ground)) * CFrame.new(0, lola.rootOffset, 0))
	end
end

-- Lola walks the points (feet follow the ground), in the background. Returns wait(timeout?) for the end of her walk.
local function lolaTo(points: { Vector3 }, speed: number): (number?) -> ()
	local body = lola
	local done = body == nil
	if body then
		task.spawn(function()
			body.person.walk = speed -- the walk animation's pace follows this
			NpcKit.Play(body, "walk")
			for _, target in points do
				local start = body.model:GetPivot().Position - Vector3.new(0, body.rootOffset, 0)
				local dir = flat(target - start)
				local seconds = math.max((target - start).Magnitude / speed, 0.05)
				local t0 = os.clock()
				while not finished() and body.model.Parent do
					local k = math.clamp((os.clock() - t0) / seconds, 0, 1)
					local p = start:Lerp(target, k)
					local feet = groundAt(p.X, p.Z, math.max(start.Y, target.Y))
					body.model:PivotTo(CFrame.lookAt(feet, feet + dir) * CFrame.new(0, body.rootOffset, 0))
					if k >= 1 then
						break
					end
					RunService.Heartbeat:Wait()
				end
			end
			NpcKit.Play(body, "idle")
			done = true
		end)
	end
	return function(timeout: number?)
		local deadline = os.clock() + (timeout or 15)
		while not done and os.clock() < deadline and not finished() do
			task.wait()
		end
	end
end

local function headOf(model: Instance?): Vector3?
	local head = model and model:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position else nil
end

-- the lantern in my right hand (this client only): a dying ember on the pier, brighter with every restore step
type Held = { model: Model, light: PointLight?, flame: BasePart?, glow: number, conn: RBXScriptConnection }
local held: Held? = nil

local function dropLantern()
	if held then
		held.conn:Disconnect()
		held.model:Destroy()
		held = nil
	end
end

local function sizeLantern(prop: Model, height: number)
	local _, size = prop:GetBoundingBox()
	if size.Y > 0.05 then
		prop:ScaleTo(prop:GetScale() * height / size.Y)
	end
end

local function holdLantern(glow: number)
	dropLantern()
	local character = LOCAL_PLAYER.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local prop = LanternProp.Build(Intro.ItemId)
	prop.Name = "IntroHeldLantern"
	sizeLantern(prop, 1.3)
	LanternProp.PlaceAt(prop, CFrame.new(hand.Position - Vector3.new(0, hand.Size.Y / 2 + 1.35, 0)))
	for _, d in prop:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, false, true, false
			make("WeldConstraint", d, { Part0 = hand, Part1 = d })
		end
	end
	prop.Parent = character
	local light = prop:FindFirstChild("LanternLight", true)
	local flame = prop:FindFirstChild("Flame", true)
	local state: Held = {
		model = prop, light = if light and light:IsA("PointLight") then light else nil,
		flame = if flame and flame:IsA("BasePart") then flame else nil, glow = glow, conn = nil :: any,
	}
	-- an ember flickers; a lit lantern burns steady
	state.conn = RunService.Heartbeat:Connect(function()
		local k = state.glow
		local flicker = 1 - (1 - k) * 0.45 * (0.5 + 0.5 * math.noise(os.clock() * 6, 3))
		if state.light then
			state.light.Brightness = (0.35 + 2.4 * k) * flicker
			state.light.Range = 7 + 11 * k
		end
		if state.flame then
			state.flame.Color = Color3.fromRGB(150, 70, 30):Lerp(GOLD, k)
		end
	end)
	held = state
	table.insert(cleanups, dropLantern)
end

local function lanternGlow(k: number)
	if held then
		held.glow = math.clamp(k, 0, 1)
	end
end

-- a camera cut (instant), and a camera that follows a moving shot every frame (returns stop)
local function cut(eye: Vector3, look: Vector3, fov: number?)
	local cam = camera()
	cam.CFrame = CFrame.lookAt(eye, look)
	if fov then
		cam.FieldOfView = fov
	end
end

local followCount = 0
local function follow(shot: () -> (Vector3, Vector3), ease: number?): () -> ()
	followCount += 1
	local name = "IntroFollow" .. followCount
	local cam = camera()
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 2, function(dt)
		local ok, eye, look = pcall(shot)
		if ok and eye and look then
			cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(eye, look), math.clamp(dt * (ease or 4), 0, 1))
		end
	end)
	local stopped = false
	local function stop()
		if not stopped then
			stopped = true
			RunService:UnbindFromRenderStep(name)
		end
	end
	table.insert(cleanups, stop)
	return stop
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
	hideScreens()
	takeCamera()
	bars(true, 0) -- the shot has its own bars; mine stay up after it, so the pier follows with no jump
	IntroCinematic.Play(screen, fadeFrame, finished)
	report(Intro.Beat.Sea)
	waitBeat(Intro.Beat.Sea)
end

-- Scene 3 insert shot: Lola's hands pass the rusty lantern into mine (a side view at hand height), then I hold it.
local function handOver()
	local me = root()
	local her = lola and lola.model.PrimaryPart
	if not (me and her) then
		holdLantern(0.15)
		return
	end
	local toMe = flat(me.Position - her.Position)
	local mid = (me.Position + her.Position) / 2
	cut(mid + toMe:Cross(UP) * 5.5 + Vector3.new(0, 0.4, 0), mid + Vector3.new(0, -0.2, 0), 32)
	local prop = LanternProp.Build(Intro.ItemId)
	sizeLantern(prop, 1.3)
	local light = prop:FindFirstChild("LanternLight", true)
	if light and light:IsA("PointLight") then
		light.Brightness = 0.4 -- an ember: it barely glows yet
	end
	local from = her.Position + toMe * 1.1 - Vector3.new(0, 1.4, 0)
	local to = me.Position - toMe * 1.1 - Vector3.new(0, 1.4, 0)
	LanternProp.PlaceAt(prop, CFrame.new(from))
	prop.Parent = workspace
	NpcKit.Emote(lola, "point")
	local t0, seconds = os.clock(), 1.5
	while not finished() do
		local k = math.clamp((os.clock() - t0) / seconds, 0, 1)
		local eased = k * k * (3 - 2 * k)
		LanternProp.PlaceAt(prop, CFrame.new(from:Lerp(to, eased) + Vector3.new(0, math.sin(eased * math.pi) * 0.35, 0)))
		if k >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	prop:Destroy()
	holdLantern(0.15)
	task.wait(0.4)
end

-- Scene 3, the pier (movie cut): bars up, I can't move. A wide shot as I walk up to Lola, then close-ups (over my
-- shoulder on her, her side on me), the hand-over insert, and her "to the plaza".
local function pier()
	local folder = introFolder()
	local arrival = folder and partOf(folder:FindFirstChild(Intro.PierArrival))
	local spot = folder and partOf(folder:FindFirstChild(Intro.LolaSpot))
	lockControls()
	takeCamera()
	bars(true, 0)
	if arrival then
		teleport(arrival.CFrame)
	end
	-- LolaSpot sits 3 studs above the pier deck (BuildIntroSet): her feet go on the deck
	if spot then
		makeLola(spot.CFrame * CFrame.new(0, -3, 0))
	end
	local r = root()
	if not (arrival and spot and lola and r) then -- something is missing in the map: the plain version, never stuck
		fade(1, 1.2)
		say(Intro.Lola.name, Intro.Lines.Pier)
		report(Intro.Beat.Pier)
		waitBeat(Intro.Beat.Pier)
		holdLantern(0.15)
		say(Intro.Lola.name, { Intro.Lines.ToShop })
		return
	end
	local towards = flat(spot.Position - arrival.Position)
	local right = towards:Cross(UP) -- my right as I walk up the pier
	local herFeet = spot.Position - Vector3.new(0, 3, 0)

	-- shot 1: wide and low from the side; I step off the boat and walk up to her
	cut(r.Position + right * 9 - towards * 8 + Vector3.new(0, 3, 0), herFeet + Vector3.new(0, 2, 0), 50)
	local stop = follow(function()
		return r.Position + right * 9 - towards * 7 + Vector3.new(0, 3, 0), (r.Position + herFeet) / 2 + Vector3.new(0, 1.5, 0)
	end, 2.5)
	task.spawn(fade, 1, 1.2)
	local meet = groundAt(herFeet.X - towards.X * 5, herFeet.Z - towards.Z * 5, herFeet.Y)
	autoWalk({ meet }, 7)
	face(herFeet)
	stop()
	if finished() then
		return
	end
	NpcKit.Emote(lola, "wave")
	local humanoid = myHumanoid()
	if humanoid then
		pcall(humanoid.PlayEmote, humanoid, "wave")
	end
	task.wait(1)

	-- shots 2-4: over my shoulder on Lola / from her side on me (listening) / on Lola
	local character = LOCAL_PLAYER.Character
	local function onLola()
		local me, her = headOf(character), headOf(lola.model)
		if me and her then
			cut(me + flat(me - her) * 5 + right * 2.4 + Vector3.new(0, 0.9, 0), her, 34)
		end
	end
	local function onMe()
		local me, her = headOf(character), headOf(lola.model)
		if me and her then
			cut(her + flat(her - me) * 5 - right * 2.4 + Vector3.new(0, 0.9, 0), me, 34)
		end
	end
	local lines = Intro.Lines.Pier
	onLola()
	say(Intro.Lola.name, { lines[1] })
	onMe()
	say(Intro.Lola.name, { lines[2] })
	onLola()
	say(Intro.Lola.name, { lines[3] })
	if finished() then
		return
	end

	report(Intro.Beat.Pier) -- the server hands over the lantern
	waitBeat(Intro.Beat.Pier)
	handOver()
	say(Intro.Lola.name, { Intro.Lines.Hand })
	-- a two-shot, side on, for "to the plaza"
	local mid = (r.Position + lola.model:GetPivot().Position) / 2
	cut(mid + right * 8 + Vector3.new(0, 2.5, 0), mid + Vector3.new(0, 1.2, 0), 45)
	say(Intro.Lola.name, { Intro.Lines.ToShop })
end

-- Scene 4: through the dark town. Lola leads up the pier with only my lantern's ember for light (a side tracking
-- shot), a cut (bridgeWalk), then up the plaza's south bridge to her stall (a low shot behind me). I still can't steer.
local function pierWalk()
	local r = root()
	local W = Intro.Walk
	if not (r and lola) then
		return
	end
	local deckY = r.Position.Y - 3
	local lolaWait = lolaTo({ groundAt(W.pier[2].X, W.pier[2].Y, deckY) }, W.speed * 0.7)
	local ahead = flat(Vector3.new(W.pier[2].X, 0, W.pier[2].Y) - r.Position)
	local side = ahead:Cross(UP)
	local stop = follow(function()
		return r.Position - side * 9 - ahead * 2 + Vector3.new(0, 2.5, 0), r.Position + ahead * 4 + Vector3.new(0, 1.2, 0)
	end, 3)
	autoWalk({ groundAt(W.pier[1].X, W.pier[1].Y, deckY) }, W.speed * 0.7)
	lolaWait(5)
	fade(0, 0.7)
	stop()
end

-- Scene 4b (also where a rejoin after the pier starts, from black): up the plaza's south bridge to Lola's stall
local function bridgeWalk()
	local r = root()
	local W = Intro.Walk
	if r == nil then
		return
	end
	fadeFrame.BackgroundTransparency = 0
	lockControls()
	takeCamera()
	hideScreens()
	bars(true, 0)
	-- the cut: the foot of the plaza's south bridge
	local path = {}
	for i, xz in W.bridge do
		path[i] = groundAt(xz.X, xz.Y, if i == 1 then 18 else 22)
	end
	local stallPart = partOf(lolaStall())
	teleport(CFrame.lookAt(path[1] + Vector3.new(0, 3, 0), path[2] + Vector3.new(0, 3, 0)))
	if not makeLola(CFrame.new(path[1])) then
		fade(1, 0.7)
		return
	end
	if not held then
		holdLantern(0.15)
	end
	placeLola(path[1] + flat(path[2] - path[1]) * 5, path[2])
	-- Lola stops beside her cart, facing where I will stand
	-- (far enough out that she stays out of the restore close-up)
	local herSpot = if stallPart then groundAt(stallPart.Position.X - stallPart.CFrame.RightVector.X * 8 + stallPart.CFrame.LookVector.X * 2,
		stallPart.Position.Z - stallPart.CFrame.RightVector.Z * 8 + stallPart.CFrame.LookVector.Z * 2, 18)
		else path[#path] + Vector3.new(3, 0, 0)
	lolaWait = lolaTo({ path[2], path[3], herSpot }, W.speed * 0.75)
	local fwd = flat(path[2] - path[1])
	cut(r.Position - fwd * 9 + Vector3.new(0, 2.2, 0), r.Position + fwd * 8 + Vector3.new(0, 2.5, 0), 55)
	stop = follow(function()
		local f = flat(r.CFrame.LookVector)
		return r.Position - f * 9 + Vector3.new(0, 2.4, 0), r.Position + f * 8 + Vector3.new(0, 2.5, 0)
	end, 2)
	task.spawn(fade, 1, 0.7)
	local talking = true
	task.spawn(function()
		task.wait(0.8)
		say(Intro.Lola.name, { Intro.Lines.DarkWalk })
		talking = false
	end)
	autoWalk({ path[2], path[3], path[4] }, W.speed * 0.75)
	lolaWait(8)
	while talking and not finished() do -- one line at a time: the next scene talks too
		task.wait(0.1)
	end
	stop()
	if stallPart then
		face(stallPart.Position)
	end
	placeLola(herSpot, r.Position)
end

-- how far the lantern's restore is: 0 = not started, 1 = restored
local function lanternProgress(): number
	local _, item = myLantern()
	if item == nil then
		return 0
	end
	if item.state == "Restored" or item.state == "Displayed" or item.state == "Exhibited" then
		return 1
	end
	local steps = #(Items[Intro.ItemId] and Items[Intro.ItemId].recipe or { 1, 2, 3 })
	local done = if item.state == "InProgress" and type(item.stepIndex) == "number" then item.stepIndex - 1 else 0
	return math.clamp(done / math.max(steps, 1), 0, 1)
end

-- Scenes 5-6: the restore at Lola's stall. Bars off, my turn: the real minigames (the server checks every step at the
-- "IntroStall" bench). Every finished step makes my lantern and the stall's light brighter. Then the reflection close-up.
-- No stall in the map: the old version at my shop's bench.
local function restore()
	local stallPart = partOf(lolaStall())
	local bench = stallPart
	local benchName: string? = Intro.StallBench
	if bench == nil then
		local plot = myPlot()
		local benches = plot and plot:FindFirstChild("Benches")
		bench = partOf(benches and (benches:FindFirstChild("Bench1") or benches:FindFirstChildWhichIsA("Instance")))
		benchName = nil
		if bench == nil then
			warn("[IntroController] no stall and no workbench: finishing the intro quietly")
			report(Intro.Beat.Skip)
			return
		end
		fade(0, 0.8)
		local stand = bench.Position + bench.CFrame.LookVector * 5 + Vector3.new(0, 3, 0)
		teleport(CFrame.lookAt(stand, Vector3.new(bench.Position.X, stand.Y, bench.Position.Z)))
		camera().CFrame = CFrame.lookAt(stand + bench.CFrame.LookVector * 7 + Vector3.new(0, 4, 0), bench.Position)
		task.wait(0.4)
		fade(1, 0.8)
	else
		-- a last two-shot before the bars go: me at the cart, Lola beside it
		local r = root()
		if r then
			local front = flat(r.Position - stallPart.Position)
			cut(r.Position + front * 7 + front:Cross(UP) * 4 + Vector3.new(0, 3, 0), stallPart.Position + Vector3.new(0, 1.5, 0), 50)
		end
	end
	if not held then
		holdLantern(lanternProgress() * 0.85 + 0.15)
	end
	say(Intro.Lola.name, { Intro.Lines.AtBench })
	-- my turn: the bars slide away, the camera and my legs are mine again
	bars(false, 0.6)
	giveCameraBack()
	unlockControls()
	showScreens()
	setObjective(if benchName then "Restore the lantern at Lola's stall" else "Restore the lantern at the workbench")
	local stopGuide = guide(bench)
	local prompt = actionButton(bench :: BasePart, "Restore the lantern", 12, function()
		local uid, item = myLantern()
		if uid and item and (item.state == "Dirty" or item.state == "InProgress") then
			others.RestorationController.RequestStartRestore(uid, benchName)
		end
	end)
	local anchor = stallPart and stallPart:FindFirstChild("ItemAnchor")
	local stallLight = anchor and anchor:FindFirstChild("StallLight")
	while not finished() do
		local k = lanternProgress()
		lanternGlow(0.15 + 0.85 * k)
		if stallLight and stallLight:IsA("PointLight") then
			stallLight.Brightness = 3 * k
		end
		if k >= 1 then
			break
		end
		task.wait(0.3)
	end
	prompt:Destroy()
	stopGuide()
	setObjective(nil)
	if finished() then
		return
	end
	task.wait(1.2)
	-- the reflection: a close-up, so the bars come back for a moment
	lockControls()
	bars(true, 0.5)
	local closeReflection = reflection()
	say(Intro.Lola.name, { Intro.Lines.Reflection })
	closeReflection()
	sound("restored")
	bars(false, 0.5)
	unlockControls()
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
-- The server keeps ONE lit lantern on the pedestal for everyone (IntroService, Intro.PlazaLanternName). While my town is
-- dark it must not be there on MY screen: take it out locally (only this client), put it back when I place mine.
local hiddenPlazaLantern: Instance? = nil

local function hidePlazaLantern(ped: Instance)
	local function hide(child: Instance)
		if child.Name == Intro.PlazaLanternName and active and (tonumber(introState().beat) or 0) < Intro.Beat.Placed then
			hiddenPlazaLantern = child
			child.Parent = nil
		end
	end
	for _, child in ped:GetChildren() do
		hide(child)
	end
	local conn = ped.ChildAdded:Connect(function(child)
		task.defer(hide, child) -- (re-parenting inside ChildAdded itself is refused)
	end)
	table.insert(cleanups, function()
		conn:Disconnect()
		if hiddenPlazaLantern and hiddenPlazaLantern.Parent == nil and ped.Parent then
			hiddenPlazaLantern.Parent = ped
		end
	end)
end

local function placeLantern(ped: Model): Model?
	local top = ped:FindFirstChild("Top")
	local socket = top and top:FindFirstChild("LanternSocket")
	if not (socket and socket:IsA("Attachment")) then
		return nil
	end
	local prop: Model
	local shared = hiddenPlazaLantern
	if shared and shared:IsA("Model") then -- the town's lantern comes back: it IS mine now
		hiddenPlazaLantern = nil
		shared.Parent = ped
		prop = shared
	else -- no shared one (e.g. the server could not place it): a local one, as before
		prop = LanternProp.Build(Intro.ItemId)
		prop.Name = "IntroLantern"
		LanternProp.PlaceAt(prop, socket.WorldCFrame)
		prop.Parent = workspace
	end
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
	-- the one on the pedestal: lit for good (the lantern is Collection #001 now, not an inventory item)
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
	if not held then
		holdLantern(1)
	end
	lanternGlow(1)
	-- Scene 7: Lola walks over to the pedestal with me; I carry the lit lantern there myself and HOLD to set it in
	if lola == nil then
		local r0 = root()
		if r0 then
			makeLola(CFrame.new(groundAt(r0.Position.X + 3, r0.Position.Z, r0.Position.Y)))
		end
	end
	if lola then
		local side = column.CFrame.RightVector
		lolaTo({ groundAt(column.Position.X + side.X * 7, column.Position.Z + side.Z * 7 - 5, 18.5) }, Intro.Walk.speed * 0.7)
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
	local prompt = actionButton(column, "Hold to light the town", Intro.PedestalRange - 1.5, function()
		report(Intro.Beat.Placed) -- the server checks I really stand next to it
	end, Intro.HoldToPlace)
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

	-- Wow 2: the light wave (bars up again: watch)
	local at = column.Position
	lockControls()
	dropLantern()
	placeLantern(ped :: Model)
	hideScreens()
	takeCamera()
	bars(true, 0.5)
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
	if releaseTown then -- the town wakes: people step back out as the light reaches them
		task.delay(waveSeconds * 0.6, releaseTown, 2.5)
	end
	local season = activeSeason()
	if season.id == "Pasko" or season.id == "NewYear" then
		fireworks(at)
	end
	task.wait(math.max(2.8, waveSeconds))
	-- Wow 3: the wave races to my shop and my name appears on the sign
	orbToShop(at)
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

-- an old brass key (built from parts, this client only)
local function buildKey(): Model
	local key = Instance.new("Model")
	key.Name = "IntroKey"
	local brass = Color3.fromRGB(214, 168, 72)
	local function piece(name: string, size: Vector3, offset: CFrame, shape: Enum.PartType?)
		return make("Part", key, {
			Name = name, Size = size, CFrame = offset, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			Material = Enum.Material.Metal, Color = brass, Shape = shape or Enum.PartType.Block, CastShadow = false,
		})
	end
	key.PrimaryPart = piece("Bow", Vector3.new(0.12, 0.55, 0.55), CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	piece("Shaft", Vector3.new(0.1, 0.1, 0.9), CFrame.new(0, 0, -0.68))
	piece("Bit1", Vector3.new(0.1, 0.2, 0.1), CFrame.new(0, -0.14, -0.98))
	piece("Bit2", Vector3.new(0.1, 0.14, 0.1), CFrame.new(0, -0.11, -0.8))
	make("PointLight", key.PrimaryPart, { Color = GOLD, Brightness = 0.6, Range = 4 })
	return key
end

-- Scenes 10-11: sunrise. A cut to my shop's door with Lola beside me; she gives me the key (an insert shot), her last
-- lines, then the camera settles behind me and the bars slide away: the game is mine.
local function ending()
	if sunrise then
		local grade = Lighting:FindFirstChild("IntroDark") -- the warm wave filter washes out daylight
		if grade then
			tween(grade, 4, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
		end
		sunrise(4)
	end
	lockControls()
	takeCamera()
	hideScreens()
	bars(true, 0.4)
	local plot = myPlot()
	local path = plot and plot:FindFirstChild("CustomerPath")
	local door = partOf(path and path:FindFirstChild("Door"))
	local floor = plot and partOf(plot:FindFirstChild("Floor"))
	local r = root()
	if door and floor and r then
		fade(0, 0.6)
		local out = flat(door.Position - floor.Position)
		local standXZ = door.Position + out * 6
		local stand = groundAt(standXZ.X, standXZ.Z, door.Position.Y)
		teleport(CFrame.lookAt(stand + Vector3.new(0, 3, 0), stand + Vector3.new(0, 3, 0) - out))
		local right = (-out):Cross(UP)
		if not lola then
			makeLola(CFrame.new(stand))
		end
		local herXZ = stand + right * 4 + out * 1.5
		placeLola(groundAt(herXZ.X, herXZ.Z, stand.Y), stand)
		-- wide, low, from the street: the two of us in front of my shop in the morning light
		local doorTop = door.Position + Vector3.new(0, 4, 0)
		cut(stand + out * 18 - right * 6 + Vector3.new(0, 2, 0), doorTop, 50)
		task.wait(0.2)
		fade(1, 1)
		task.wait(1.2)

		-- the key: an insert shot from the side, her hand to mine
		local herRoot = lola and lola.model.PrimaryPart
		if herRoot and not finished() then
			local mid = (r.Position + herRoot.Position) / 2
			cut(mid + out * 5 + Vector3.new(0, 0.2, 0), mid - Vector3.new(0, 0.4, 0), 30)
			local key = buildKey()
			local from = herRoot.Position + flat(r.Position - herRoot.Position) * 1.1 - Vector3.new(0, 0.9, 0)
			local to = r.Position + flat(herRoot.Position - r.Position) * 1.1 - Vector3.new(0, 0.9, 0)
			key:PivotTo(CFrame.lookAt(from, from + right))
			key.Parent = workspace
			table.insert(cleanups, function()
				key:Destroy()
			end)
			NpcKit.Emote(lola, "point")
			local t0 = os.clock()
			while not finished() do
				local k = math.clamp((os.clock() - t0) / 1.4, 0, 1)
				local eased = k * k * (3 - 2 * k)
				key:PivotTo(CFrame.lookAt(from:Lerp(to, eased), from:Lerp(to, eased) + right) * CFrame.Angles(0, 0, eased * math.pi)
					+ Vector3.new(0, math.sin(eased * math.pi) * 0.3, 0))
				if k >= 1 then
					break
				end
				RunService.RenderStepped:Wait()
			end
			say(Intro.Lola.name, { Intro.Lines.Key })
			key:Destroy()
		end
		-- her last words, on her
		local her = headOf(lola and lola.model)
		local me = headOf(LOCAL_PLAYER.Character)
		if her and me then
			cut(me + flat(me - her) * 5 - out * 2.4 + Vector3.new(0, 0.9, 0), her, 34)
		end
		if lola then
			NpcKit.Emote(lola, "cheer")
		end
		say(Intro.Lola.name, { Intro.Lines.End, activeSeason().line })
		-- the camera swings round behind me, facing my door; then it is mine
		moveCamera(CFrame.lookAt(r.Position + out * 11 + Vector3.new(0, 4.5, 0), doorTop), 1.6)
	else
		say(Intro.Lola.name, { Intro.Lines.End, activeSeason().line })
	end
	bars(false, 0.8)
	task.wait(0.8)
	giveCameraBack()
	unlockControls()
	showScreens()
	if not finished() then
		collectionCard() -- the lantern is Collection #001 now
	end
	report(Intro.Beat.Done) -- the server records the lantern in the collection, and the tutorial takes over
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
		sunrise = IntroStage.NightFall()
		releaseTown = IntroStage.EmptyTown()
		table.insert(cleanups, function()
			sunrise(0)
			releaseTown(0)
		end)
		darken()
		task.spawn(function() -- the town's lit lantern is not on the pedestal yet (on my screen)
			local ped = pedestal()
			if ped and active then
				hidePlazaLantern(ped)
			end
		end)
	end
	table.insert(cleanups, IntroStage.HideHud())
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
			fadeFrame.BackgroundTransparency = 0 -- a rejoin before the restore starts from black (each scene fades in)
		end
		beat = tonumber(introState().beat) or 0
		if not finished() and beat < Intro.Beat.Pier then
			pier()
			if not finished() then
				pierWalk()
			end
		end
		-- (a rejoin after the pier starts here, from black; one mid-restore too, so it lands back at the stall)
		if not finished() and (tonumber(introState().beat) or 0) < Intro.Beat.Restored then
			bridgeWalk()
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
