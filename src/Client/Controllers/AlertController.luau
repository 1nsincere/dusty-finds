-- AlertController.luau (StarterPlayerScripts.Client.Controllers.AlertController)
-- Purpose: the T4 "takeover" notifications (docs/19 §3.4): moments that must not be missed get one card in the middle of
-- the upper screen for a few seconds (tap to close). Robber (Notify kind "Robber"): a Tanod notice, BABALA!, stamped URGENT,
-- a slow red edge pulse and an arrow chip that points to MY shop while I am away from it. Don Kritiko (kind "Critic"): an
-- engraved invitation with a wax seal. Last orders of a mini event (Workspace EventPhase = "LastOrders"): an Event plate in
-- the dock and a soft tick for the last 10 seconds. The server decides when; this only draws.
-- Same family as the rest: cream paper, ink outline, a coloured lip; titles in Merriweather, text in Nunito.
-- Reduce effects: no pulse, no stamp thump, just a fade. Nothing flashes faster than twice a second.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes (Notify), Shared.Config (Notifications, Events, UiSkin), HudKit,
-- NotificationDock (history + the last-orders plate), ClientState (settings), SoundController (optional), Workspace.Plots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local N = require(Config:WaitForChild("Notifications"))
local Events = require(Config:WaitForChild("Events"))
local Skin = require(Config:WaitForChild("UiSkin"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local NotificationDock = require(script.Parent.Parent:WaitForChild("NotificationDock"))

local AlertController = {}
local DEBUG = RunService:IsStudio()

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN_HEIGHT = 720
local CARD_TOP = 96 -- design px from the top (under the HUD's top row)
local PAPER = Color3.fromRGB(251, 240, 216)
local RED = Color3.fromRGB(200, 54, 47)
local WINE = Color3.fromRGB(122, 22, 50)
local GOLD_LINE = Color3.fromRGB(201, 162, 74)
local ARROW_SECONDS = 25 -- how long the "your shop" arrow stays (or until I am back)
local HOME_RADIUS = 30 -- studs: closer than this to my shop = home, the arrow goes
local TICK_FROM = 10 -- last orders: tick for the last 10 seconds

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local current: CanvasGroup? = nil
local edge: Frame? = nil
local edgeTween: Tween? = nil
local arrowChip: Frame? = nil
local arrowConn: RBXScriptConnection? = nil

local function log(...)
	if DEBUG then
		print("[AlertController]", ...)
	end
end

local function playSound(name: string?)
	local sounds = others.SoundController
	if name and sounds and sounds.Play then
		pcall(sounds.Play, name)
	end
end

local function reduced(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.TextWrapped = true
	props.Size = props.Size or UDim2.new(1, 0, 0, 0)
	props.AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.Y
	return make("TextLabel", props, parent) :: TextLabel
end

local function myPlot(): Instance?
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (plots and plots:GetChildren() or {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot
		end
	end
	return nil
end

-- ===== the card frame (one shape for every takeover) =====

local function closeCurrent()
	local card = current
	current = nil
	if card and card.Parent then
		local out = TweenService:Create(card, TweenInfo.new(0.25), { GroupTransparency = 1 })
		out:Play()
		out.Completed:Once(function()
			card:Destroy()
		end)
	end
end

-- A paper card in a CanvasGroup (fades as one). Returns the group and the paper to fill.
local function newCard(width: number, lipColor: Color3, tilt: number): (CanvasGroup, Frame)
	closeCurrent()
	local group = make("CanvasGroup", {
		Name = "Takeover", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, GroupTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, CARD_TOP), Size = UDim2.fromOffset(width + 8, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Rotation = tilt, ZIndex = 10,
	}, gui) :: CanvasGroup
	make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 12) }, group)
	local lip = make("Frame", {
		Name = "Lip", BackgroundColor3 = lipColor, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -4, 1, 12),
		Size = UDim2.new(1, 8, 0, 40),
	}, group)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, lip)
	local paper = make("Frame", {
		Name = "Paper", BackgroundColor3 = PAPER, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 2,
	}, group) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, paper)
	make("UIStroke", { Color = C.ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, paper)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder }, paper)
	-- tap anywhere on it to close
	local close = make("TextButton", { Name = "Close", BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 50, AutoButtonColor = false }, group)
	close.Activated:Connect(function()
		if current == group then
			closeCurrent()
		end
	end)
	current = group
	-- toasts / plates step aside until this card is gone (at most the longest takeover: robber, TIERS[4] + 1.5 s, + its fade)
	NotificationDock.YieldTo(group, "takeover", N.TIERS[4].seconds + 2)
	return group, paper
end

local function present(group: CanvasGroup, seconds: number)
	TweenService:Create(group, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
	if not reduced() then
		-- pinned up: it drops a little and settles at its slight tilt
		local tilt = group.Rotation
		group.Position = UDim2.new(0.5, 0, 0, CARD_TOP - 34)
		group.Rotation = tilt - 5
		TweenService:Create(group, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, CARD_TOP), Rotation = tilt }):Play()
	end
	task.delay(seconds, function()
		if current == group then
			closeCurrent()
		end
	end)
end

-- a slow red pulse round the screen edge (period 1.4 s: under the "no faster than twice a second" rule)
local function pulseEdge(color: Color3, seconds: number)
	if edge == nil or reduced() then
		return
	end
	local frame = edge :: Frame
	frame.BackgroundColor3 = color
	for _, gradient in frame:GetChildren() do
		if gradient:IsA("Frame") then
			gradient.BackgroundColor3 = color
		end
	end
	frame.Visible = true
	if edgeTween then
		edgeTween:Cancel()
	end
	local value = frame:FindFirstChild("Level") :: NumberValue
	value.Value = 1
	edgeTween = TweenService:Create(value, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, math.floor(seconds / 1.4), true), { Value = 0.45 })
	edgeTween:Play()
	task.delay(seconds + 0.2, function()
		if edgeTween then
			edgeTween:Cancel()
		end
		TweenService:Create(value, TweenInfo.new(0.6), { Value = 1 }):Play()
	end)
end

-- ===== the "your shop" arrow (robber) =====

local function stopArrow()
	if arrowConn then
		arrowConn:Disconnect()
		arrowConn = nil
	end
	if arrowChip then
		arrowChip:Destroy()
		arrowChip = nil
	end
end

local function startArrow()
	stopArrow()
	local plot = myPlot()
	if plot == nil or gui == nil then
		return
	end
	local chip = make("Frame", {
		Name = "ShopArrow", AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = C.walnut, BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(0, 50), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5,
	}, gui) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 25) }, chip)
	make("UIStroke", { Color = C.cream, Transparency = 0.3, Thickness = 2 }, chip)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 18) }, chip)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, chip)
	local arrow = make("TextLabel", {
		Name = "Arrow", BackgroundColor3 = RED, Size = UDim2.fromOffset(34, 34), Text = "↑", TextColor3 = C.cream, TextSize = 24,
		FontFace = N.FONT_HEAVY, LayoutOrder = 1,
	}, chip) :: TextLabel
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, arrow)
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, arrow)
	local column = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2 }, chip)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder }, column)
	label(column, { Text = "Your shop", TextColor3 = C.cream, FontFace = N.FONT_HEAVY, TextSize = 16, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), LayoutOrder = 1 })
	local distance = label(column, { Text = "", TextColor3 = C.textDim, FontFace = N.FONT_BODY, TextSize = 12, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), LayoutOrder = 2 })
	arrowChip = chip

	local stopAt = os.clock() + ARROW_SECONDS
	arrowConn = RunService.RenderStepped:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = workspace.CurrentCamera
		if os.clock() > stopAt or root == nil or camera == nil or plot.Parent == nil then
			stopArrow()
			return
		end
		local target = plot:GetPivot().Position
		local offset = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
		if offset.Magnitude < HOME_RADIUS then
			stopArrow()
			return
		end
		-- the arrow turns with the camera: straight up = walk ahead
		local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
		if look.Magnitude > 0.01 then
			local a = math.atan2(look.X, look.Z)
			local b = math.atan2(offset.X, offset.Z)
			arrow.Rotation = math.deg(a - b)
		end
		distance.Text = `{math.floor(offset.Magnitude)} studs this way`
	end)
end

-- ===== the takeovers =====

local function showRobber(text: string)
	local group, paper = newCard(600, Color3.fromRGB(122, 24, 20), -1.2)
	-- red header: BABALA! + who posted it
	local header = make("Frame", { Name = "Header", BackgroundColor3 = RED, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 1, ZIndex = 3 }, paper)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, header)
	make("UIPadding", { PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 20) }, header)
	label(header, {
		Text = "BABALA!", TextColor3 = C.cream, FontFace = N.FONT_PLATE, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, ZIndex = 4,
	})
	label(header, {
		Text = "TANOD NOTICE", TextColor3 = C.cream, FontFace = N.FONT_HEAVY, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextTransparency = 0.1, ZIndex = 4,
	})
	-- a hazard stripe under the header
	local stripe = make("Frame", { Name = "Stripe", BackgroundColor3 = C.gold, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 8), LayoutOrder = 2, ZIndex = 3, ClipsDescendants = true }, paper)
	for i = 0, 40 do
		make("Frame", { BackgroundColor3 = C.ink, BorderSizePixel = 0, Position = UDim2.fromOffset(i * 20, 0), Size = UDim2.fromOffset(10, 8), ZIndex = 4 }, stripe)
	end
	local body = make("Frame", { Name = "Body", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, ZIndex = 3 }, paper)
	make("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 150), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 18) }, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, body)
	local title, sub = NotificationDock._split(text)
	label(body, { Text = title, TextColor3 = C.ink, FontFace = N.FONT_PLATE, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1, ZIndex = 3 })
	label(body, { Text = sub, TextColor3 = Color3.fromRGB(90, 59, 40), FontFace = N.FONT_HEAVY, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Visible = sub ~= "", ZIndex = 3 })
	-- the URGENT stamp (thumps on)
	local stamp = make("TextLabel", {
		Name = "Stamp", AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = PAPER, BackgroundTransparency = 0.3, Position = UDim2.new(1, -24, 1, -30),
		Size = UDim2.fromOffset(120, 40), Rotation = -12, Text = "URGENT", TextColor3 = RED, FontFace = N.FONT_PLATE, TextSize = 22, ZIndex = 6,
	}, group) -- on the group, not the body: the body's list layout would move it
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, stamp)
	make("UIStroke", { Color = RED, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, stamp)
	if not reduced() then
		local scale = make("UIScale", { Scale = 1.9 }, stamp)
		stamp.TextTransparency = 1
		task.delay(0.45, function()
			TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			TweenService:Create(stamp, TweenInfo.new(0.15), { TextTransparency = 0 }):Play()
		end)
	end
	playSound("robberAlert")
	pulseEdge(RED, 6)
	present(group, N.TIERS[4].seconds + 1.5)
	startArrow()
end

local function showCritic(text: string)
	local group, paper = newCard(620, WINE, -0.6)
	-- body (no layout) holds the engraved double border, sized with the card, and the padded content
	local body = make("Frame", { Name = "Body", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 3 }, paper)
	local outer = make("Frame", { Name = "Border", BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 9), Size = UDim2.new(1, -18, 1, -18), ZIndex = 3 }, body)
	make("UIStroke", { Color = WINE, Thickness = 2 }, outer)
	local innerLine = make("Frame", { Name = "Border2", BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 15), Size = UDim2.new(1, -30, 1, -30), ZIndex = 3 }, body)
	make("UIStroke", { Color = GOLD_LINE, Thickness = 1 }, innerLine)
	local content = make("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, body)
	make("UIPadding", { PaddingLeft = UDim.new(0, 40), PaddingRight = UDim.new(0, 40), PaddingTop = UDim.new(0, 26), PaddingBottom = UDim.new(0, 28) }, content)
	local list = make("Frame", { Name = "List", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, content)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Center }, list)
	label(list, { Text = "THE CRITIC HAS ARRIVED", TextColor3 = Color3.fromRGB(154, 106, 30), FontFace = N.FONT_HEAVY, TextSize = 13, LayoutOrder = 1, ZIndex = 4 })
	label(list, { Text = "Don Kritiko", TextColor3 = WINE, FontFace = N.FONT_PLATE, TextSize = 44, LayoutOrder = 2, ZIndex = 4 })
	local title, sub = NotificationDock._split(text)
	label(list, { Text = title, TextColor3 = Color3.fromRGB(90, 59, 40), FontFace = N.FONT_HEAVY, TextSize = 17, LayoutOrder = 3, ZIndex = 4 })
	label(list, { Text = sub, TextColor3 = Color3.fromRGB(90, 59, 40), FontFace = N.FONT_BODY, TextSize = 15, LayoutOrder = 4, Visible = sub ~= "", ZIndex = 4 })
	-- the wax seal, pressed on after the card lands
	local seal = make("Frame", {
		Name = "Seal", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(143, 26, 54), Position = UDim2.new(1, -18, 1, -16),
		Size = UDim2.fromOffset(78, 78), ZIndex = 8,
	}, group)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, seal)
	make("UIStroke", { Color = Color3.fromRGB(106, 18, 40), Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, seal)
	make("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = Skin.Art("Star"), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40), ScaleType = Enum.ScaleType.Fit, ZIndex = 9,
	}, seal)
	if not reduced() then
		local scale = make("UIScale", { Scale = 1.7 }, seal)
		seal.BackgroundTransparency = 1
		task.delay(0.5, function()
			TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			TweenService:Create(seal, TweenInfo.new(0.15), { BackgroundTransparency = 0 }):Play()
		end)
	end
	playSound("criticArrive")
	task.delay(0.5, playSound, "plateCritic")
	present(group, N.TIERS[4].seconds + 1)
end

-- ===== last orders (mini events) =====

local lastOrdersKey: string? = nil
local tickedAt = -1

local function eventsOn(): boolean
	return ClientState.Get("settings.notifyEvents") ~= false and ClientState.Get("settings.announcements") ~= false
end

local function onEventPhase()
	local phase = workspace:GetAttribute("EventPhase")
	local eventId = workspace:GetAttribute("EventId")
	if phase ~= "LastOrders" or type(eventId) ~= "string" then
		return
	end
	local key = eventId .. ":" .. tostring(workspace:GetAttribute("EventPhaseEndsAt"))
	if key == lastOrdersKey then
		return
	end
	lastOrdersKey = key
	local def = Events.List[eventId]
	if def and eventsOn() then
		local endsAt = workspace:GetAttribute("EventPhaseEndsAt")
		local left = if type(endsAt) == "number" then math.max(0, math.floor(endsAt - workspace:GetServerTimeNow())) else 0
		NotificationDock.Plate(`Last orders: {def.name}!\nIt ends in {left} seconds. Finish what you are doing.`, "Event")
	end
end

-- a soft tick each second for the last TICK_FROM seconds of an event
local function tickLoop()
	while true do
		task.wait(0.25)
		local phase = workspace:GetAttribute("EventPhase")
		local endsAt = workspace:GetAttribute("EventPhaseEndsAt")
		if (phase == "Active" or phase == "LastOrders") and type(endsAt) == "number" and eventsOn() then
			local left = math.ceil(endsAt - workspace:GetServerTimeNow())
			if left >= 1 and left <= TICK_FROM and left ~= tickedAt then
				tickedAt = left
				playSound("notifyTick")
			end
		end
	end
end

-- ===== lifecycle =====

-- Test hook (Studio command bar or DevTools notifytest): AlertController.Preview("Robber" | "Critic" | "LastOrders")
function AlertController.Preview(kind: string)
	if kind == "Robber" then
		showRobber("A sneaky visitor is near your shop! Hurry back, take out your Broom and bonk them 3 times!")
	elseif kind == "Critic" then
		showCritic("is at YOUR shop! Go greet him (+20 pts)!")
	elseif kind == "LastOrders" then
		NotificationDock.Plate("Last orders: Rush Hour!\nIt ends in 30 seconds. Finish what you are doing.", "Event")
	end
end

function AlertController.Init(controllers)
	others = controllers
end

function AlertController.Start()
	local screen = make("ScreenGui", {
		Name = "Alerts", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9, -- over the HUD + event card, under windows (10-20)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui")) :: ScreenGui
	gui = screen
	local scale = make("UIScale", {}, screen) :: UIScale
	local function fit()
		local camera = workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, DESIGN_HEIGHT)
		scale.Scale = math.clamp(math.min(size.Y / DESIGN_HEIGHT, size.X / 680), 0.6, 1.2)
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	-- the screen edge: 4 strips that fade inward, driven by one NumberValue (1 = invisible)
	local frame = make("Frame", { Name = "Edge", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 1 }, screen) :: Frame
	local level = make("NumberValue", { Name = "Level", Value = 1 }, frame) :: NumberValue
	local strips = {}
	for _, side in {
		{ pos = UDim2.fromScale(0, 0), size = UDim2.new(1, 0, 0, 90), rot = 90 },
		{ pos = UDim2.new(0, 0, 1, -90), size = UDim2.new(1, 0, 0, 90), rot = -90 },
		{ pos = UDim2.fromScale(0, 0), size = UDim2.new(0, 90, 1, 0), rot = 0 },
		{ pos = UDim2.new(1, -90, 0, 0), size = UDim2.new(0, 90, 1, 0), rot = 180 },
	} do
		local strip = make("Frame", { BackgroundColor3 = RED, BorderSizePixel = 0, Position = side.pos, Size = side.size, BackgroundTransparency = 1 }, frame)
		make("UIGradient", {
			Rotation = side.rot, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		}, strip)
		table.insert(strips, strip)
	end
	level.Changed:Connect(function(value)
		for _, strip in strips do
			strip.BackgroundTransparency = value
		end
		frame.Visible = value < 0.99
	end)
	edge = frame

	Remotes.Notify.OnClientEvent:Connect(function(kind, text)
		if type(text) ~= "string" or text == "" then
			return
		end
		text = string.sub(text, 1, 160)
		if kind == "Robber" then
			showRobber(text)
		elseif kind == "Critic" then
			showCritic(text)
		end
	end)
	workspace:GetAttributeChangedSignal("EventPhase"):Connect(function()
		task.defer(onEventPhase)
	end)
	task.spawn(tickLoop)
	log("ready")
end

return AlertController
