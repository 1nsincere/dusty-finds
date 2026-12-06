-- TutorialController.luau (StarterPlayerScripts.Client.Controllers.TutorialController)
-- Purpose: the new-player tutorial (Tutorial 2.0, Sean + Ace OK 2026-11-29). A welcome card on the very first join, then ONE step at a
-- time on a card at the top ("STEP 2 OF 6", icon, short line, progress dots) with a bouncing arrow over the place to go, a glowing
-- trail from me to it, and a glowing HUD button for the steps done in a window (Travel -> Warehouse for crates, Upgrades). The step
-- shown is always the first one not done in my saved data (Shared.Tutorial), so it moves on by itself when I really do it, and a
-- returning player resumes where they left off. When all are done the server pays the reward once (TutorialService).
-- Settings -> "Replay tutorial" (Replay) walks through the same cards with Next / Close: hints only, no reward, nothing saved.
-- Owner: Dev 3 (Sean). Depends on: Shared.Tutorial, Shared.Remotes (RequestTutorialStep), ClientState (inventory, collection, stats,
-- upgrades, tutorial, settings), StarterGui.Tutorial (the ScreenGui; its old Hint stays hidden), Workspace.Plots (my plot), the
-- Warehouse SupplyCounter, HUD tiles named Travel / Upgrades, Restoration.Hint (hide while restoring), MainMenuController.IsOpen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Tutorial = require(Shared:WaitForChild("Tutorial"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local TutorialController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local LOCAL_PLAYER = Players.LocalPlayer
local FINISH_SECONDS = 7
local ARROW_HEIGHT = 4 -- studs above the target
local ARROW_BOUNCE = 1 -- studs up and down

local WALNUT = Color3.fromRGB(58, 38, 24)
local WALNUT_LIGHT = Color3.fromRGB(84, 56, 34)
local CREAM = Color3.fromRGB(255, 244, 222)
local GOLD = Color3.fromRGB(242, 193, 78)
local DIM = Color3.fromRGB(150, 128, 104)

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local myPlot: Instance? = nil
local arrow: BillboardGui? = nil
local arrowTween: Tween? = nil
local reported = 0 -- highest step index already sent to the server this session
local finishing = false
local finished = false -- done or skipped (this session); the saved tutorial.done covers later sessions
local restoring = false
local welcomeOpen = false
local replayIndex: number? = nil -- Replay mode: the step being shown (nil = normal tutorial)

-- card parts (built in code)
local card: Frame? = nil
local cardStep: TextLabel? = nil
local cardText: TextLabel? = nil
local cardDots: Frame? = nil
local cardSkip: TextButton? = nil
local cardNext: TextButton? = nil
local welcome: Frame? = nil

local function log(...)
	if DEBUG then
		print("[TutorialController]", ...)
	end
end

local function myData()
	return {
		inventory = ClientState.Get("inventory"),
		collection = ClientState.Get("collection"),
		stats = ClientState.Get("stats"),
		upgrades = ClientState.Get("upgrades"),
	}
end

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function menuOpen(): boolean
	local menu = others.MainMenuController
	return menu ~= nil and menu.IsOpen ~= nil and menu.IsOpen() == true
end

-- ===== Targets =====

local function partOf(instance: Instance?): BasePart?
	if instance == nil then
		return nil
	end
	if instance:IsA("BasePart") then
		return instance
	end
	if instance:IsA("Model") and instance.PrimaryPart then
		return instance.PrimaryPart
	end
	return instance:FindFirstChildWhichIsA("BasePart", true)
end

local function firstEmptyShelf(plot: Instance): BasePart?
	local slots = plot:FindFirstChild("DisplaySlots")
	local best: BasePart? = nil
	local bestIndex = math.huge
	for _, slot in (slots and slots:GetChildren() or {}) do
		if slot:IsA("BasePart") and slot:GetAttribute("Enabled") ~= false and slot:GetAttribute("ItemId") == nil then
			local index = tonumber(slot:GetAttribute("SlotIndex")) or tonumber(string.match(slot.Name, "%d+")) or 99
			if index < bestIndex then
				best, bestIndex = slot, index
			end
		end
	end
	return best
end

local function supplyCounter(): BasePart?
	local env = workspace:FindFirstChild("Environment")
	local districts = env and env:FindFirstChild("Districts")
	local warehouse = districts and districts:FindFirstChild("Warehouse")
	return partOf(warehouse and warehouse:FindFirstChild("SupplyCounter"))
end

-- The world spot for a step (arrow + trail), or nil for a HUD-only step.
local function targetPart(target: string): BasePart?
	local plot = myPlot
	if target == "SupplyButton" then
		return supplyCounter()
	end
	if plot == nil then
		return nil
	end
	if target == "DeliveryPoint" then
		return partOf(plot:FindFirstChild("DeliveryPoint"))
	elseif target == "Bench" then
		local benches = plot:FindFirstChild("Benches")
		return partOf(benches and (benches:FindFirstChild("Bench1") or benches:FindFirstChildWhichIsA("Instance")))
	elseif target == "EmptyShelf" then
		return firstEmptyShelf(plot)
	elseif target == "Counter" then
		local props = plot:FindFirstChild("ShopProps")
		return partOf(props and props:FindFirstChild("CashCounter")) or partOf(plot:FindFirstChild("Counter"))
	end
	return nil
end

-- The HUD tile to glow for a step: crates are bought at the Warehouse (Travel), upgrades in the Upgrades window.
local HUD_TILE = { SupplyButton = "Travel", UpgradesButton = "Upgrades" }

-- ===== Arrow + trail =====

local beam: Beam? = nil
local beamFrom: Attachment? = nil
local beamTo: Attachment? = nil

local function hideArrow()
	if arrowTween then
		arrowTween:Cancel()
		arrowTween = nil
	end
	if arrow then
		arrow.Enabled = false
		arrow.Adornee = nil
	end
	if beam then
		beam.Enabled = false
	end
end

local function showTrail(part: BasePart)
	local character = LOCAL_PLAYER.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	if beamFrom == nil or beamFrom.Parent ~= root then
		if beamFrom then
			beamFrom:Destroy()
		end
		beamFrom = Instance.new("Attachment")
		beamFrom.Name = "TutorialTrailFrom"
		beamFrom.Position = Vector3.new(0, -2.2, 0) -- near my feet
		beamFrom.Parent = root
	end
	if beamTo == nil then
		beamTo = Instance.new("Attachment")
		beamTo.Name = "TutorialTrailTo"
	end
	beamTo.Parent = part
	beamTo.WorldPosition = part.Position
	if beam == nil then
		beam = Instance.new("Beam")
		beam.Name = "TutorialTrail"
		beam.FaceCamera = true
		beam.Width0 = 0.6
		beam.Width1 = 0.9
		beam.LightEmission = 0.8
		beam.LightInfluence = 0
		beam.Segments = 12
		beam.Color = ColorSequence.new(UiTheme.Coral, GOLD)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.25, 0.35),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		beam.Parent = workspace.Terrain -- client-only: never replicates to others
	end
	beam.Attachment0 = beamFrom
	beam.Attachment1 = beamTo
	beam.Enabled = true
end

local function showArrow(part: BasePart)
	if arrow == nil then
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "TutorialArrow"
		billboard.Size = UDim2.fromOffset(64, 64)
		billboard.AlwaysOnTop = false -- every target is in plain view; an always-on-top arrow did not show in testing
		billboard.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "▼" -- a plain triangle: the ⬇️ emoji drew nothing in a BillboardGui
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = UiTheme.Coral
		label.TextStrokeTransparency = 0.3
		label.TextStrokeColor3 = Color3.new(1, 1, 1)
		label.Parent = billboard
		billboard.Parent = LOCAL_PLAYER:WaitForChild("PlayerGui")
		arrow = billboard
	end
	showTrail(part)
	local billboard = arrow :: BillboardGui
	if billboard.Adornee == part and billboard.Enabled then
		return
	end
	if arrowTween then
		arrowTween:Cancel()
		arrowTween = nil
	end
	billboard.Adornee = part
	billboard.StudsOffsetWorldSpace = Vector3.new(0, ARROW_HEIGHT, 0)
	billboard.Enabled = true
	if not reduceEffects() then
		arrowTween = TweenService:Create(
			billboard,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ StudsOffsetWorldSpace = Vector3.new(0, ARROW_HEIGHT + ARROW_BOUNCE, 0) }
		)
		arrowTween:Play()
	end
end

-- ===== Glowing HUD tile =====

local glowFrame: Frame? = nil
local glowTween: Tween? = nil
local glowName: string? = nil -- the tile glowing now (refresh runs often: only rebuild when it changes)

local function findHudTile(name: string): GuiObject?
	local playerGui = LOCAL_PLAYER:FindFirstChild("PlayerGui")
	if playerGui == nil then
		return nil
	end
	for _, screenName in { "HUD", "HudTop" } do
		local screen = playerGui:FindFirstChild(screenName)
		if screen then
			for _, d in screen:GetDescendants() do
				if d:IsA("GuiButton") and d.Name == name and d.Visible then
					return d
				end
			end
		end
	end
	return nil
end

local function glowTile(name: string?)
	if name == glowName and (name == nil or (glowFrame and glowFrame.Parent)) then
		return
	end
	glowName = name
	if glowTween then
		glowTween:Cancel()
		glowTween = nil
	end
	if glowFrame then
		glowFrame:Destroy()
		glowFrame = nil
	end
	local tile = name and findHudTile(name)
	if tile == nil then
		return
	end
	local frame = Instance.new("Frame")
	frame.Name = "TutorialGlow"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(1, 10, 1, 10)
	frame.ZIndex = 50
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.Coral
	stroke.Thickness = 4
	stroke.Parent = frame
	frame.Parent = tile
	glowFrame = frame
	if not reduceEffects() then
		glowTween = TweenService:Create(stroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.7 })
		glowTween:Play()
	end
end

-- ===== The step card =====

local function makeText(parent: Instance, props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = CREAM
	label.TextScaled = true
	for k, v in props do
		(label :: any)[k] = v
	end
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, text: string, color: Color3, props: { [string]: any }): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = color
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(40, 26, 14)
	button.TextScaled = true
	button.Text = text
	button.AutoButtonColor = true
	for k, v in props do
		(button :: any)[k] = v
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = button
	button.Parent = parent
	return button
end

local function panel(parent: Instance, props: { [string]: any }): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = WALNUT
	frame.BorderSizePixel = 0
	for k, v in props do
		(frame :: any)[k] = v
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2.5
	stroke.Transparency = 0.15
	stroke.Parent = frame
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 190, 180))
	shade.Parent = frame
	frame.Parent = parent
	return frame
end

local function buildCard(screen: ScreenGui)
	-- top centre, under the Day / Invite chips; scales down on small screens
	local frame = panel(screen, {
		Name = "TutorialCard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 86), Size = UDim2.fromOffset(440, 96),
		Visible = false, ZIndex = 5,
	})
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local function fit()
		local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(view.X / 900, view.Y / 620), 0.62, 1.1)
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	cardStep = makeText(frame, { Name = "Step", Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -120, 0, 16), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	cardText = makeText(frame, { Name = "Text", Position = UDim2.fromOffset(16, 28), Size = UDim2.new(1, -32, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, ZIndex = 6 })
	local dots = Instance.new("Frame")
	dots.Name = "Dots"
	dots.BackgroundTransparency = 1
	dots.Position = UDim2.fromOffset(16, 72)
	dots.Size = UDim2.fromOffset(200, 12)
	dots.ZIndex = 6
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = dots
	dots.Parent = frame
	cardDots = dots
	cardSkip = makeButton(frame, "Skip", Color3.fromRGB(200, 186, 168), {
		Name = "Skip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(64, 24), ZIndex = 6,
	})
	cardNext = makeButton(frame, "Next ▶", GOLD, {
		Name = "Next", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8), Size = UDim2.fromOffset(92, 28), ZIndex = 6, Visible = false,
	})
	card = frame
end

local function drawDots(current: number, total: number)
	local dots = cardDots
	if dots == nil then
		return
	end
	for _, child in dots:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i = 1, total do
		local dot = Instance.new("Frame")
		dot.Size = if i == current then UDim2.fromOffset(22, 10) else UDim2.fromOffset(10, 10)
		dot.BackgroundColor3 = if i < current then GOLD elseif i == current then UiTheme.Coral else DIM
		dot.BorderSizePixel = 0
		dot.ZIndex = 7
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = dot
		dot.Parent = dots
	end
end

local function showCard(stepLine: string, text: string, current: number, total: number, replay: boolean)
	if card == nil then
		return
	end
	card.Visible = not restoring and not welcomeOpen
	cardStep.Text = stepLine
	cardText.Text = text
	drawDots(current, total)
	cardNext.Visible = replay
	cardNext.Text = if replay and current >= total then "Done ✓" else "Next ▶"
	cardSkip.Text = if replay then "Close" else "Skip"
end

local function hideCard()
	if card then
		card.Visible = false
	end
end

local function stopTutorial()
	finished = true
	finishing = false
	replayIndex = nil
	hideCard()
	hideArrow()
	glowTile(nil)
end

-- ===== Finish: a little celebration (the server pays the reward and says so) =====

local function confetti()
	if reduceEffects() then
		return
	end
	local root = LOCAL_PLAYER.Character and LOCAL_PLAYER.Character:FindFirstChild("HumanoidRootPart")
	if root == nil then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, UiTheme.Coral),
		ColorSequenceKeypoint.new(0.5, GOLD),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 200, 255)),
	})
	emitter.LightEmission = 0.7
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(1.2, 2)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, -12, 0)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	emitter.Parent = root
	emitter:Emit(80)
	task.delay(2.5, function()
		emitter:Destroy()
	end)
end

-- ===== Steps =====

local function showStep(index: number, replay: boolean)
	local step = Tutorial.Steps[index]
	local total = #Tutorial.Steps
	showCard(`STEP {index} OF {total}`, `{step.icon}  {step.hint}`, index, total, replay)
	glowTile(HUD_TILE[step.target])
	local part = targetPart(step.target)
	if part and not restoring then
		showArrow(part)
	else
		hideArrow()
	end
end

local function refresh()
	if gui == nil then
		return
	end
	if replayIndex then
		showStep(replayIndex, true)
		return
	end
	if finished or finishing then
		return
	end
	local saved = ClientState.Get("tutorial")
	if type(saved) == "table" and saved.done == true then
		stopTutorial()
		return
	end
	if menuOpen() or welcomeOpen then
		hideCard()
		hideArrow()
		return
	end
	local data = myData()
	local index = Tutorial.CurrentStep(data)

	-- Tell the server about steps finished since last time (it re-checks them against my real data).
	if index - 1 > reported then
		reported = index - 1
		if reported >= 1 then
			Remotes.RequestTutorialStep:FireServer(Tutorial.Steps[reported].id)
		end
	end

	if index > #Tutorial.Steps then
		-- All done: celebrate, then save "done" (the server checks every step and pays the reward once).
		finishing = true
		hideArrow()
		glowTile(nil)
		showCard("ALL DONE!", Tutorial.FinishHint, #Tutorial.Steps + 1, #Tutorial.Steps, false)
		if cardSkip then
			cardSkip.Visible = false
		end
		confetti()
		Remotes.RequestTutorialStep:FireServer("done")
		log("finished")
		task.delay(FINISH_SECONDS, function()
			stopTutorial()
		end)
		return
	end
	showStep(index, false)
end

-- ===== Welcome card (first join only) =====

local function showWelcome(screen: ScreenGui)
	welcomeOpen = true
	hideCard()
	local dim = Instance.new("Frame")
	dim.Name = "WelcomeDim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.ZIndex = 20
	dim.Parent = screen
	local box = panel(dim, { Name = "Welcome", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 250), ZIndex = 21 })
	local scale = Instance.new("UIScale")
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(view.X / 900, view.Y / 620), 0.62, 1.1)
	scale.Parent = box
	makeText(box, { Text = "🔍", Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 44), ZIndex = 22 })
	makeText(box, { Text = Tutorial.Welcome.title, Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 0, 34), TextColor3 = GOLD, ZIndex = 22 })
	makeText(box, {
		Text = Tutorial.Welcome.text, Font = Enum.Font.GothamMedium, TextWrapped = true,
		Position = UDim2.fromOffset(28, 102), Size = UDim2.new(1, -56, 0, 56), ZIndex = 22,
	})
	local go = makeButton(box, "Let's go!", GOLD, { Position = UDim2.new(0.5, -150, 1, -66), Size = UDim2.fromOffset(180, 46), ZIndex = 22 })
	local skip = makeButton(box, "Skip tutorial", Color3.fromRGB(200, 186, 168), { Position = UDim2.new(0.5, 42, 1, -60), Size = UDim2.fromOffset(108, 34), ZIndex = 22 })
	welcome = dim
	local function close()
		welcomeOpen = false
		dim:Destroy()
		welcome = nil
	end
	go.Activated:Connect(function()
		close()
		refresh()
	end)
	skip.Activated:Connect(function()
		close()
		Remotes.RequestTutorialStep:FireServer("skip")
		log("skipped from the welcome card")
		stopTutorial()
	end)
end

-- ===== Replay (Settings -> Replay tutorial): the same cards with Next / Close, no saving, no reward =====

function TutorialController.Replay()
	if gui == nil then
		return
	end
	finishing = false
	replayIndex = 1
	log("replay")
	refresh()
end

local function waitForMyPlot(): Instance?
	-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in; keep retrying.
	local plots = workspace:WaitForChild("Plots", 30)
	while plots == nil do
		task.wait(5)
		plots = workspace:WaitForChild("Plots", 30)
	end
	for _ = 1, 60 do
		for _, plot in plots:GetChildren() do
			if plot:GetAttribute("OwnerUserId") == LOCAL_PLAYER.UserId then
				return plot
			end
		end
		task.wait(0.5)
	end
	return nil
end

function TutorialController.Init(controllers)
	others = controllers
	log("Init")
end

function TutorialController.Start()
	log("Start")
	task.spawn(function()
		local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")
		gui = playerGui:WaitForChild("Tutorial", 10) :: ScreenGui?
		if gui == nil then
			warn("[TutorialController] PlayerGui.Tutorial not found: is StarterGui.Tutorial missing?")
			return
		end
		local oldHint = gui:FindFirstChild("Hint")
		if oldHint and oldHint:IsA("GuiObject") then
			oldHint.Visible = false -- the old bottom hint: replaced by the card (kept in Studio for the UI contract)
		end
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = math.max(gui.DisplayOrder, 6)
		buildCard(gui)
		cardSkip.Activated:Connect(function()
			if replayIndex then
				replayIndex = nil
				stopTutorial()
				finished = (ClientState.Get("tutorial") or {}).done == true
				refresh()
				return
			end
			if finished then
				return
			end
			Remotes.RequestTutorialStep:FireServer("skip")
			log("skipped")
			stopTutorial()
		end)
		cardNext.Activated:Connect(function()
			if replayIndex == nil then
				return
			end
			if replayIndex >= #Tutorial.Steps then
				replayIndex = nil
				stopTutorial()
				finished = (ClientState.Get("tutorial") or {}).done == true
				refresh()
			else
				replayIndex += 1
				refresh()
			end
		end)

		myPlot = waitForMyPlot()
		if myPlot == nil then
			warn("[TutorialController] no plot is mine: tutorial arrows are off")
		end

		-- The Restoration screen has its own hint: step aside while it is open.
		local restorationGui = playerGui:WaitForChild("Restoration", 10)
		local restoreHint = restorationGui and restorationGui:FindFirstChild("Hint")
		if restoreHint and restoreHint:IsA("GuiObject") then
			restoreHint:GetPropertyChangedSignal("Visible"):Connect(function()
				restoring = restoreHint.Visible
				if restoring then
					hideCard()
					hideArrow()
				end
				refresh()
			end)
		end

		for _, prefix in { "inventory", "collection", "stats", "upgrades", "tutorial" } do
			ClientState.OnChanged(prefix, refresh)
		end
		-- Shelves fill and empty without my data changing (customers buy): keep the shelf arrow on a free slot.
		local slots = myPlot and myPlot:FindFirstChild("DisplaySlots")
		for _, slot in (slots and slots:GetChildren() or {}) do
			slot:GetAttributeChangedSignal("ItemId"):Connect(refresh)
			slot:GetAttributeChangedSignal("Enabled"):Connect(refresh)
		end
		LOCAL_PLAYER.CharacterAdded:Connect(function()
			task.wait(1)
			refresh() -- the trail starts at my feet: re-attach it to the new body
		end)

		-- the title screen first, then (brand new players only) the welcome card
		while menuOpen() do
			task.wait(0.5)
		end
		local saved = ClientState.Get("tutorial")
		local brandNew = type(saved) == "table" and saved.done ~= true and (tonumber(saved.step) or 0) == 0
			and Tutorial.CurrentStep(myData()) == 1
		if brandNew then
			showWelcome(gui)
		end
		refresh()
		-- slow safety net: targets that appear later (the shelf arrow, the Warehouse streaming in) and HUD tiles built late
		task.spawn(function()
			while gui and gui.Parent do
				task.wait(3)
				if not finished or replayIndex then
					refresh()
				end
			end
		end)
		log("ready, step", Tutorial.CurrentStep(myData()))
	end)
end

return TutorialController
