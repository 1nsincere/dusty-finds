-- TutorialController.luau (StarterPlayerScripts.Client.Controllers.TutorialController)
-- Purpose: the new-player tutorial, Tutorial 3.0 "Lola shows you the ropes" (docs/24 section 9; 2.0 was Sean + Ace 2026-11-29).
-- Starts when the intro ends. A dark gold-edged card under the top chips says the step ("STEP 2 OF 6 · RESTORE YOUR FIND") and
-- the ONE small thing to do now ("Tap the item you just found"); a checklist folds out of it. GuideKit shows where: gold
-- footprints on the floor, an outline + arrow on the object, and inside windows a spotlight on the exact button with the hint
-- beside it. Lola (from the intro) says one short line when each step starts.
-- What counts as done is still Shared.Tutorial (saved data); sub-steps are worked out here from what's open and where I stand,
-- so they never get stuck: doing the next thing directly just moves on. A returning player resumes where they left off.
-- Layout (Ace 2026-12-08): while any window is open the card and Lola step aside (the hint sits beside the button instead).
-- Settings -> "Replay tutorial" (Replay) walks through the steps with Next / Close: hints only, no reward, nothing saved.
-- Owner: Dev 3 (Sean). Depends on: Shared.Tutorial, Shared.Remotes (RequestTutorialStep), Config.Items (story items),
-- ClientState, GuideKit, StarterGui.Tutorial (the ScreenGui; its old Hint stays hidden), Workspace.Plots (my plot),
-- the Warehouse SupplyCounter, HUD tiles Travel / Upgrades, PlayerGui.Inventory / Travel / Supply / Upgrades windows
-- (cards tagged Uid / ReadyToBuy), Restoration.Hint, MainMenuController.IsOpen, InventoryController.IsOpen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Tutorial = require(Shared:WaitForChild("Tutorial"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local GuideKit = require(script.Parent.Parent:WaitForChild("GuideKit"))

local TutorialController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local LOCAL_PLAYER = Players.LocalPlayer
local FINISH_SECONDS = 7
local NEAR_BENCH, NEAR_SHELF, NEAR_BOX, NEAR_TILL, NEAR_SUPPLY = 9, 7, 9, 9, 11
local AT_WAREHOUSE = 90 -- studs from the supply counter: "I'm at the Warehouse"

local INK = Color3.fromRGB(28, 22, 18)
local INK_LIGHT = Color3.fromRGB(52, 40, 30)
local CREAM = Color3.fromRGB(255, 246, 228)
local GOLD = Color3.fromRGB(255, 200, 90)
local DIM = Color3.fromRGB(150, 128, 104)
local GREEN = Color3.fromRGB(120, 210, 140)
local FONT = Font.fromEnum(Enum.Font.GothamMedium)
local FONT_BOLD = Font.fromEnum(Enum.Font.GothamBold)

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local myPlot: Instance? = nil
local reported = 0 -- highest step index already sent to the server this session
local finishing = false
local finished = false -- done or skipped (this session); the saved tutorial.done covers later sessions
local restoring = false
local welcomeOpen = false
local replayIndex: number? = nil -- Replay mode: the step being shown (nil = normal tutorial)

-- what is on screen now (to pop / speak only on changes)
local shownStep = 0
local shownSub = ""
local pendingLola: string? = nil
local checklistOpen = false
local checklistAutoClose = 0
local drawnKey = "" -- "step:sub" last drawn on the card

-- card parts (built in code)
local card: Frame? = nil
local cardStep: TextLabel? = nil
local cardText: TextLabel? = nil
local cardDots: Frame? = nil
local cardSkip: TextButton? = nil
local cardNext: TextButton? = nil
local cardList: TextButton? = nil
local checklist: Frame? = nil
local welcome: Frame? = nil

local function log(...)
	if DEBUG then
		print("[TutorialController]", ...)
	end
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

local function sound(name: string)
	local s = others.SoundController
	if s and s.Play then
		pcall(s.Play, name)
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

-- The new-player intro (docs/24, IntroController) runs first: the tutorial stays hidden until intro.done.
local function introRunning(): boolean
	local intro = ClientState.Get("intro")
	return type(intro) == "table" and intro.done ~= true
end

local function isStory(itemId: any): boolean
	local def = type(itemId) == "string" and Items[itemId]
	return type(def) == "table" and def.story == true
end

-- ===== World targets =====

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

local function myCounter(): Instance?
	local plot = myPlot
	if plot == nil then
		return nil
	end
	local props = plot:FindFirstChild("ShopProps")
	return (props and props:FindFirstChild("CashCounter")) or plot:FindFirstChild("Counter")
end

-- The world spot for a step (Replay uses this), or nil for a HUD-only step.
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
		return partOf(myCounter())
	end
	return nil
end

-- Flat distance from me to a part (height ignored: stairs and tall shelves don't count against you).
local function distanceTo(part: BasePart?): number
	local character = LOCAL_PLAYER.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if part == nil or not (root and root:IsA("BasePart")) then
		return math.huge
	end
	local d = part.Position - root.Position
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

-- ===== UI targets =====

local function playerGui(): Instance?
	return LOCAL_PLAYER:FindFirstChild("PlayerGui")
end

local function visibleChain(object: Instance?): boolean
	local node = object
	while node and not node:IsA("ScreenGui") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: ScreenGui).Enabled
end

-- An open window or popup anywhere (Inventory, Upgrades, Supply, Travel, Collection, Settings, the event info card at the
-- top, the carolers' card at the bottom...): the card and Lola step aside so nothing ever sits on top of each other.
-- "Window" and "Card" are the house names for windows (HudSkinController skins those); EventInfo is the event popup.
local OWN = { Tutorial = true, TutorialGuide = true, TutorialSpotlight = true, Intro = true }
local POPUP = { Window = true, Card = true, EventInfo = true, DetailsCard = true }
local function anyWindowOpen(): boolean
	local pg = playerGui()
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	for _, screen in (pg and pg:GetChildren() or {}) do
		if screen:IsA("ScreenGui") and screen.Enabled and not OWN[screen.Name] then
			for _, child in screen:GetChildren() do
				if POPUP[child.Name] and child:IsA("GuiObject") and child.Visible
					and child.AbsolutePosition.Y < view.Y and child.AbsolutePosition.Y + child.AbsoluteSize.Y > 0 then -- on screen, not parked below it
					return true
				end
			end
		end
	end
	return false
end

local function windowOf(screenName: string): GuiObject?
	local pg = playerGui()
	local screen = pg and pg:FindFirstChild(screenName)
	local window = screen and screen:FindFirstChild("Window")
	if window and window:IsA("GuiObject") and visibleChain(window) then
		return window
	end
	return nil
end

local function findHudTile(name: string): GuiObject?
	local pg = playerGui()
	for _, screenName in { "HUD", "HudTop" } do
		local screen = pg and pg:FindFirstChild(screenName)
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

-- The Inventory card of the first item in `states` (story items skipped), for the spotlight.
local function inventoryCard(window: GuiObject, states: { [string]: boolean }): GuiObject?
	local grid = window:FindFirstChild("Grid")
	local best: GuiObject? = nil
	for _, c in (grid and grid:GetChildren() or {}) do
		local uid = c:IsA("GuiObject") and c:GetAttribute("Uid")
		if type(uid) == "string" and c.Visible then
			local item = ClientState.Get("inventory." .. uid)
			if type(item) == "table" and states[item.state] and not isStory(item.itemId) then
				if best == nil or (c :: GuiObject).LayoutOrder < best.LayoutOrder then
					best = c :: GuiObject
				end
			end
		end
	end
	return best
end

local function detailsButton(window: GuiObject, name: string): GuiObject?
	local details = window:FindFirstChild("Details")
	local button = details and details:FindFirstChild(name)
	if button and button:IsA("GuiObject") and visibleChain(button) then
		return button
	end
	return nil
end

local function firstButton(root: Instance, name: string, filter: ((Instance) -> boolean)?): GuiObject?
	local best: GuiObject? = nil
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") and d.Name == name and visibleChain(d) and (filter == nil or filter(d)) then
			if best == nil or d.AbsolutePosition.Y < best.AbsolutePosition.Y
				or (d.AbsolutePosition.Y == best.AbsolutePosition.Y and d.AbsolutePosition.X < best.AbsolutePosition.X) then
				best = d
			end
		end
	end
	return best
end

-- ===== Which sub-step am I on? (worked out fresh every time: never stuck, never out of order) =====

type Guide = { sub: string, world: BasePart?, ui: GuiObject?, dim: boolean? }

local RESOLVE: { [string]: () -> Guide } = {}

RESOLVE.opened = function()
	local box = targetPart("DeliveryPoint")
	if distanceTo(box) > NEAR_BOX then
		return { sub = "walk", world = box }
	end
	return { sub = "open", world = box }
end

RESOLVE.restored = function()
	if restoring then
		return { sub = "play" }
	end
	local window = windowOf("Inventory")
	if window then
		local restore = detailsButton(window, "RestoreButton")
		if restore then
			return { sub = "press", ui = restore, dim = true }
		end
		return { sub = "pick", ui = inventoryCard(window, { Dirty = true, InProgress = true }), dim = true }
	end
	local bench = targetPart("Bench")
	if distanceTo(bench) > NEAR_BENCH then
		return { sub = "walk", world = bench }
	end
	return { sub = "use", world = bench }
end

RESOLVE.displayed = function()
	local window = windowOf("Inventory")
	if window then
		local place = detailsButton(window, "PlaceButton")
		if place then
			return { sub = "press", ui = place, dim = true }
		end
		return { sub = "pick", ui = inventoryCard(window, { Restored = true }), dim = true }
	end
	local shelf = targetPart("EmptyShelf")
	if distanceTo(shelf) > NEAR_SHELF then
		return { sub = "walk", world = shelf }
	end
	return { sub = "use", world = shelf }
end

RESOLVE.sold = function()
	local counter = myCounter()
	local checkout = counter and counter:FindFirstChild("CheckoutPrompt")
	local till = partOf(counter)
	if checkout and checkout:IsA("ProximityPrompt") and checkout.Enabled then
		if distanceTo(till) > NEAR_TILL then
			return { sub = "go", world = till }
		end
		return { sub = "checkout", world = till }
	end
	return { sub = "wait" }
end

RESOLVE.bought = function()
	local supply = windowOf("Supply")
	if supply then
		return { sub = "buy", ui = firstButton(supply, "BuyButton"), dim = true }
	end
	local counter = supplyCounter()
	local d = distanceTo(counter)
	if d < AT_WAREHOUSE then
		return { sub = if d > NEAR_SUPPLY then "walk" else "open", world = counter }
	end
	local travel = windowOf("Travel")
	if travel then
		local list = travel:FindFirstChild("List")
		local row = list and list:FindFirstChild("Warehouse")
		return { sub = "warehouse", ui = if row and row:IsA("GuiObject") then row else nil, dim = true }
	end
	return { sub = "travel", ui = findHudTile("Travel") }
end

RESOLVE.upgraded = function()
	local window = windowOf("Upgrades")
	if window then
		local buy = firstButton(window, "BuyButton", function(button)
			local node = button.Parent
			while node and node ~= window do
				if node:GetAttribute("ReadyToBuy") ~= nil then
					return node:GetAttribute("ReadyToBuy") == true
				end
				node = node.Parent
			end
			return false
		end)
		if buy then
			return { sub = "buy", ui = buy, dim = true }
		end
		return { sub = "earn" }
	end
	return { sub = "open", ui = findHudTile("Upgrades") }
end

-- ===== The card (under the Day / Invite chips) + the checklist that folds out of it =====

local function corner(parent: Instance, radius: number)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end

local function buildCard(screen: ScreenGui)
	local frame = make("Frame", screen, {
		Name = "TutorialCard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(460, 80),
		BackgroundColor3 = INK, BackgroundTransparency = 0, Visible = false, ZIndex = 5, -- solid: world signs showed through
	})
	corner(frame, 18)
	make("UIStroke", frame, { Color = GOLD, Thickness = 2, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local scale = make("UIScale", frame, {})
	local function fit()
		local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(view.X / 900, view.Y / 620), 0.6, 1.05)
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	cardStep = make("TextLabel", frame, {
		Name = "Step", Position = UDim2.fromOffset(18, 9), Size = UDim2.new(1, -110, 0, 16), BackgroundTransparency = 1,
		FontFace = FONT_BOLD, TextSize = 13, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Text = "",
	})
	cardText = make("TextLabel", frame, {
		Name = "Text", Position = UDim2.fromOffset(18, 27), Size = UDim2.new(1, -110, 0, 30), BackgroundTransparency = 1,
		FontFace = FONT_BOLD, TextSize = 20, TextColor3 = CREAM, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true,
		TextWrapped = true, ZIndex = 6, Text = "",
	})
	make("UITextSizeConstraint", cardText, { MaxTextSize = 20, MinTextSize = 13 })
	local dots = make("Frame", frame, { Name = "Dots", BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 62), Size = UDim2.fromOffset(200, 8), ZIndex = 6 })
	make("UIListLayout", dots, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center })
	cardDots = dots
	cardSkip = make("TextButton", frame, {
		Name = "Skip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(78, 22),
		BackgroundColor3 = INK_LIGHT, FontFace = FONT, TextSize = 13, TextColor3 = DIM, Text = "Skip", ZIndex = 6, AutoButtonColor = true,
	})
	corner(cardSkip, 11)
	cardList = make("TextButton", frame, {
		Name = "List", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -9), Size = UDim2.fromOffset(78, 30),
		BackgroundColor3 = INK_LIGHT, FontFace = FONT_BOLD, TextSize = 14, TextColor3 = GOLD, Text = "1/6 ▼", ZIndex = 6, AutoButtonColor = true,
	})
	corner(cardList, 12)
	make("UIStroke", cardList, { Color = GOLD, Transparency = 0.6, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	cardNext = make("TextButton", frame, {
		Name = "Next", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -9), Size = UDim2.fromOffset(92, 30),
		BackgroundColor3 = GOLD, FontFace = FONT_BOLD, TextSize = 15, TextColor3 = INK, Text = "Next ▶", ZIndex = 7, Visible = false,
	})
	corner(cardNext, 12)

	-- the checklist: hangs under the card, same width; folded by default (tap ☰), opens by itself for a moment on each tick
	local list = make("Frame", frame, {
		Name = "Checklist", Position = UDim2.new(0, 0, 1, 6), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = INK, BackgroundTransparency = 0.12, Visible = false, ZIndex = 5,
	})
	corner(list, 14)
	make("UIStroke", list, { Color = GOLD, Thickness = 1.5, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("UIPadding", list, { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) })
	make("UIListLayout", list, { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder })
	for i, step in Tutorial.Steps do
		make("TextLabel", list, {
			Name = "Row" .. i, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, FontFace = FONT, TextSize = 15,
			TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 6, RichText = true,
		})
	end
	make("TextLabel", list, {
		Name = "Reward", LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, FontFace = FONT_BOLD, TextSize = 14,
		TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = Tutorial.RewardLine, ZIndex = 6,
	})
	checklist = list
	card = frame

	cardList.Activated:Connect(function()
		checklistOpen = not checklistOpen
		checklistAutoClose = 0
		sound("click")
		if checklist then
			checklist.Visible = checklistOpen
		end
	end)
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
	if total <= 1 then
		return
	end
	for i = 1, total do
		local dot = make("Frame", dots, {
			Size = if i == current then UDim2.fromOffset(20, 7) else UDim2.fromOffset(7, 7),
			BackgroundColor3 = if i < current then GOLD elseif i == current then CREAM else INK_LIGHT, ZIndex = 7,
		})
		corner(dot, 4)
	end
end

local function drawChecklist(current: number)
	local list = checklist
	if list == nil then
		return
	end
	for i, step in Tutorial.Steps do
		local row = list:FindFirstChild("Row" .. i) :: TextLabel
		if i < current then
			row.Text = `✓  <s>{step.title}</s>`
			row.TextColor3 = GREEN
		elseif i == current then
			row.Text = `▶  <b>{step.icon} {step.title}</b>`
			row.TextColor3 = CREAM
		else
			row.Text = `○  {step.title}`
			row.TextColor3 = DIM
		end
	end
	if cardList then
		-- "▼" / "▲" (the ☰ glyph is missing from Gotham and drew an empty box)
		cardList.Text = `{math.min(current, #Tutorial.Steps)}/{#Tutorial.Steps} {if checklistOpen then "▲" else "▼"}`
	end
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
	GuideKit.Clear()
	shownStep, shownSub, drawnKey = 0, "", ""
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
	local emitter = make("ParticleEmitter", root, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 100)),
			ColorSequenceKeypoint.new(0.5, GOLD),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 200, 255)),
		}),
		LightEmission = 0.7, Rate = 0, Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, -12, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) }),
	})
	emitter:Emit(80)
	task.delay(2.5, function()
		emitter:Destroy()
	end)
end

-- ===== Showing a step =====

-- Lola speaks only when nothing is open over the world (else she waits for the window to close).
local function lolaSay(text: string?)
	if text == nil then
		return
	end
	if anyWindowOpen() or restoring then
		pendingLola = text
	else
		pendingLola = nil
		GuideKit.Lola(text)
	end
end

local function showGuide(index: number, guide: Guide)
	local step = Tutorial.Steps[index]
	local total = #Tutorial.Steps
	local window = anyWindowOpen()
	local hint = Tutorial.SubHint(step, guide.sub)
	local subIndex = Tutorial.SubIndex(step, guide.sub)

	if card and cardStep and cardText then
		card.Visible = not restoring and not welcomeOpen and not window
		cardStep.Text = `STEP {index} OF {total}  ·  {string.upper(step.title)}`
		cardText.Text = `{step.icon}  {hint}`
		local key = `{index}:{subIndex}`
		if key ~= drawnKey then -- redraw dots / checklist only when something changed (this runs every 0.3 s)
			drawnKey = key
			drawDots(subIndex, #(step.subSteps or {}))
			drawChecklist(index)
		end
		cardNext.Visible = false
		cardList.Visible = true
		cardSkip.Text = "Skip"
		cardSkip.Visible = true
	end
	if checklist then
		local auto = os.clock() < checklistAutoClose
		checklist.Visible = (checklistOpen or auto) and not window
	end

	-- the guide: world (footprints + outline) or UI (spotlight + hint beside it); never both fighting for attention
	GuideKit.SetCalm(reduceEffects())
	if restoring then
		GuideKit.Clear()
	elseif guide.ui then
		GuideKit.Path(nil)
		GuideKit.Mark(nil)
		GuideKit.Spotlight(guide.ui, hint, guide.dim)
	else
		GuideKit.Spotlight(nil)
		GuideKit.Path(guide.world)
		GuideKit.Mark(guide.world)
	end
	if window or restoring then
		GuideKit.QuietLola()
	elseif pendingLola then
		local text = pendingLola
		pendingLola = nil
		GuideKit.Lola(text)
	else
		GuideKit.ResumeLola() -- finish a line a popup interrupted
	end

	-- feedback on progress: a new step = chime + Lola + checklist tick; a new sub-step = a little bounce
	if index ~= shownStep then
		if shownStep ~= 0 and index > shownStep then
			sound("notifyEpic")
			checklistAutoClose = os.clock() + 3.5
		end
		shownStep, shownSub = index, guide.sub
		lolaSay(step.lola)
		GuideKit.Pop(cardText)
		log("step", index, step.id, guide.sub)
	elseif guide.sub ~= shownSub then
		local before = Tutorial.SubIndex(step, shownSub)
		shownSub = guide.sub
		if subIndex > before then
			sound("notifyGood")
			GuideKit.Pop(cardText)
		end
		log("sub-step", step.id, guide.sub)
	end
end

local function showReplay(index: number)
	local step = Tutorial.Steps[index]
	local total = #Tutorial.Steps
	if card and cardStep and cardText then
		card.Visible = not anyWindowOpen()
		cardStep.Text = `REPLAY · STEP {index} OF {total}  ·  {string.upper(step.title)}`
		cardText.Text = `{step.icon}  {step.hint}`
		drawDots(index, total)
		cardNext.Visible = true
		cardNext.Text = if index >= total then "Done ✓" else "Next ▶"
		cardList.Visible = false
		cardSkip.Text = "Close"
	end
	if checklist then
		checklist.Visible = false
	end
	GuideKit.Spotlight(nil)
	local part = targetPart(step.target)
	GuideKit.Path(part)
	GuideKit.Mark(part)
	if index ~= shownStep then
		shownStep = index
		lolaSay(step.lola)
	end
end

local function refresh()
	if gui == nil then
		return
	end
	if introRunning() and not replayIndex then
		hideCard()
		GuideKit.Clear()
		return
	end
	if replayIndex then
		showReplay(replayIndex)
		return
	end
	if finishing then
		-- the "ALL DONE" card + Lola's thanks wait for any open popup to close (never on top of it)
		local window = anyWindowOpen()
		if card then
			card.Visible = not window
		end
		if checklist then
			checklist.Visible = not window
		end
		if not window and pendingLola then
			local text = pendingLola
			pendingLola = nil
			GuideKit.Lola(text)
		elseif window then
			GuideKit.QuietLola()
		else
			GuideKit.ResumeLola()
		end
		return
	end
	if finished then
		return
	end
	local saved = ClientState.Get("tutorial")
	if type(saved) == "table" and saved.done == true then
		stopTutorial()
		return
	end
	if menuOpen() or welcomeOpen then
		hideCard()
		GuideKit.Clear()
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
		GuideKit.Path(nil)
		GuideKit.Mark(nil)
		GuideKit.Spotlight(nil)
		if card and cardStep and cardText then
			card.Visible = not anyWindowOpen()
			cardStep.Text = "ALL DONE!"
			cardText.Text = Tutorial.FinishHint
			drawDots(0, 0)
			drawChecklist(#Tutorial.Steps + 1)
			cardSkip.Visible = false
			cardList.Visible = false
		end
		if checklist then
			checklist.Visible = card ~= nil and card.Visible
		end
		sound("levelUp")
		lolaSay(Tutorial.FinishLola)
		confetti()
		Remotes.RequestTutorialStep:FireServer("done")
		log("finished")
		task.delay(FINISH_SECONDS, function()
			stopTutorial()
		end)
		return
	end
	local resolve = RESOLVE[Tutorial.Steps[index].id]
	showGuide(index, if resolve then resolve() else { sub = "" })
end

-- ===== Welcome card (first join of a player who did NOT see the intro) =====

local function showWelcome(screen: ScreenGui)
	welcomeOpen = true
	hideCard()
	local dim = make("Frame", screen, {
		Name = "WelcomeDim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 20,
	})
	local box = make("Frame", dim, {
		Name = "Welcome", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 250),
		BackgroundColor3 = INK, ZIndex = 21,
	})
	corner(box, 18)
	make("UIStroke", box, { Color = GOLD, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	make("UIScale", box, { Scale = math.clamp(math.min(view.X / 900, view.Y / 620), 0.6, 1.05) })
	make("TextLabel", box, { Text = "🔍", Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, TextScaled = true, ZIndex = 22 })
	make("TextLabel", box, {
		Text = Tutorial.Welcome.title, Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 0, 32), BackgroundTransparency = 1,
		FontFace = FONT_BOLD, TextSize = 26, TextColor3 = GOLD, ZIndex = 22,
	})
	make("TextLabel", box, {
		Text = Tutorial.Welcome.text, FontFace = FONT, TextSize = 17, TextWrapped = true, TextColor3 = CREAM, BackgroundTransparency = 1,
		Position = UDim2.fromOffset(28, 100), Size = UDim2.new(1, -56, 0, 56), ZIndex = 22,
	})
	local go = make("TextButton", box, {
		Text = "Let's go!", Position = UDim2.new(0.5, -150, 1, -64), Size = UDim2.fromOffset(180, 44), BackgroundColor3 = GOLD,
		FontFace = FONT_BOLD, TextSize = 20, TextColor3 = INK, ZIndex = 22,
	})
	corner(go, 14)
	local skip = make("TextButton", box, {
		Text = "Skip tutorial", Position = UDim2.new(0.5, 42, 1, -58), Size = UDim2.fromOffset(108, 32), BackgroundColor3 = INK_LIGHT,
		FontFace = FONT, TextSize = 14, TextColor3 = DIM, ZIndex = 22,
	})
	corner(skip, 12)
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

-- ===== Replay (Settings -> Replay tutorial): the same steps with Next / Close, no saving, no reward =====

function TutorialController.Replay()
	if gui == nil then
		return
	end
	finishing = false
	replayIndex = 1
	shownStep = 0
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
		local pg = LOCAL_PLAYER:WaitForChild("PlayerGui")
		gui = pg:WaitForChild("Tutorial", 10) :: ScreenGui?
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
			sound("click")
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
			sound("click")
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
			warn("[TutorialController] no plot is mine: tutorial footprints are off")
		end

		-- The Restoration screen has its own hint: step aside while it is open.
		local restorationGui = pg:WaitForChild("Restoration", 10)
		local restoreHint = restorationGui and restorationGui:FindFirstChild("Hint")
		if restoreHint and restoreHint:IsA("GuiObject") then
			restoreHint:GetPropertyChangedSignal("Visible"):Connect(function()
				restoring = restoreHint.Visible
				if restoring then
					hideCard()
					GuideKit.Clear()
				end
				refresh()
			end)
		end

		for _, prefix in { "inventory", "collection", "stats", "upgrades", "tutorial", "intro" } do
			ClientState.OnChanged(prefix, refresh)
		end
		LOCAL_PLAYER.CharacterAdded:Connect(function()
			task.wait(1)
			refresh() -- the footprints start at my feet: re-plan from the new body
		end)

		-- the title screen first, then the intro (docs/24), then the tutorial
		while menuOpen() or introRunning() do
			task.wait(0.5)
		end
		local saved = ClientState.Get("tutorial")
		local intro = ClientState.Get("intro")
		local sawIntro = type(intro) == "table" and intro.lanternGiven == true
		local brandNew = type(saved) == "table" and saved.done ~= true and (tonumber(saved.step) or 0) == 0
			and Tutorial.CurrentStep(myData()) == 1
		if brandNew and not sawIntro then
			showWelcome(gui) -- players who saw the intro already know the story: Lola carries on instead
		end
		refresh()
		-- Sub-steps follow where I stand and which window is open, so check often (cheap: the guide only redraws on change).
		task.spawn(function()
			while gui and gui.Parent do
				task.wait(0.3)
				if not finished or replayIndex or finishing then
					refresh()
				end
			end
		end)
		log("ready, step", Tutorial.CurrentStep(myData()))
	end)
end

return TutorialController
