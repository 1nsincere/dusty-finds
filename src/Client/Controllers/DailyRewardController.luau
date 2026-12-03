-- DailyRewardController.luau (StarterPlayerScripts.Client.Controllers.DailyRewardController)
-- Purpose: the Daily reward button (a cell in the HUD Menu, with a red dot on it and on the Menu tile while today's reward
-- waits) and the "DAILY REWARDS" window: a streak pill, 7 day cards (claimed / today / coming up, Day 7 in gold), a live
-- countdown to the next day and a chunky Claim button (RequestClaimDaily). Opens by itself once per session when a reward
-- waits (not during the title menu or the tutorial).
-- Look (Sean, 2026-11-28): the Figma "Main HUD — Windows" style (WindowKit shell, cards, chunky buttons), drawn at the
-- 560 x 325 design size and scaled to the screen by WindowKit.Fit, like Supply and Inventory.
-- Owner: Dev 3 (Sean). Depends on: Shared.Daily + Config.DailyRewards (same rules as the server), Config.Crates (names),
-- Config.UiSkin (colours, fonts, art), Shared.Remotes (RequestClaimDaily), ClientState (daily, level, tutorial),
-- WindowKit + HudKit (look), HUD.LeftButtons. The server decides everything (DailyRewardService); this only shows and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Daily = require(Shared:WaitForChild("Daily"))
local DailyRewards = require(Shared:WaitForChild("Config"):WaitForChild("DailyRewards"))
local Crates = require(Shared:WaitForChild("Config"):WaitForChild("Crates"))
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local DailyRewardController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN = Vector2.new(560, 325) -- px, like the other Figma windows
local CARD_W, CARD_H, CARD_GAP = 70, 150, 6
local CARDS_Y = 84
local PINK = Color3.fromRGB(255, 92, 140)
local GREEN = Color3.fromRGB(110, 214, 120)
local CLAIM_COOLDOWN = 1.5 -- the server allows one claim a second; this just stops double taps

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local ui: { [string]: any } = {}
local dots: { GuiObject } = {}
local lastClaimClick = 0
local lastStreakSeen: number? = nil -- to play the "claimed!" pop on the card that was just claimed

local function log(...)
	if DEBUG then
		print("[DailyRewardController]", ...)
	end
end

-- Same rules as the server, on the server's clock (workspace:GetServerTimeNow is close to the server's os.time).
local function status(): (boolean, number)
	local canClaim, dayIndex = Daily.status(ClientState.Get("daily"), workspace:GetServerTimeNow(), DailyRewards)
	return canClaim, dayIndex
end

local function secondsToNextDay(): number
	local now = workspace:GetServerTimeNow()
	return DailyRewards.DaySeconds - (now % DailyRewards.DaySeconds)
end

local function countdown(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s % 3600) // 60
	if h > 0 then
		return `{h}h {m}m`
	end
	return `{m}m {s % 60}s`
end

-- What a day looks like on its card: icon, big line, small line. A locked crate shows the crate the player really gets.
local function rewardFace(reward: { [string]: any }): (string, string, string)
	if reward.crate then
		local level = tonumber(ClientState.Get("level")) or 1
		local crateId = Daily.crateFor(reward.crate, level, Crates)
		local crate = crateId and Crates[crateId]
		local name = if crate and crate.name then string.gsub(crate.name, " Crate$", "") else "Mystery"
		local extra = if reward.cash and reward.cash > 0 then `+ ${reward.cash}` else "crate"
		return "Crate", name, extra
	end
	local small = if reward.xp and reward.xp > 0 then `+{reward.xp} XP` else "cash"
	return "Cash", `${reward.cash or 0}`, small
end

-- A text label. props.MaxText (not a real property) caps the scaled text size.
local function label(parent: Instance, props: { [string]: any }): TextLabel
	local maxText = props.MaxText or 18
	props.MaxText = nil
	props.BackgroundTransparency = 1
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	props.FontFace = props.FontFace or Skin.FONT_TEXT
	props.TextColor3 = props.TextColor3 or C.text
	local l = make("TextLabel", props, parent)
	if props.TextScaled then
		make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 7 }, l)
	end
	return l
end

-- ===== red dots on the HUD =====

local function addDot(target: GuiObject)
	local dot = make("Frame", {
		Name = "DailyDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(235, 64, 52), BorderSizePixel = 0, ZIndex = 20, Visible = false,
	}, target)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	make("UIStroke", { Color = C.ink, Thickness = 2 }, dot)
	table.insert(dots, dot)
end

local function updateDots()
	local canClaim = status()
	for _, dot in dots do
		dot.Visible = canClaim
	end
end

-- ===== the window =====

local function pop(target: GuiObject, from: number)
	if HudKit.Reduced() then
		return
	end
	local scale = target:FindFirstChildOfClass("UIScale") or make("UIScale", {}, target)
	scale.Scale = from
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function buildCard(i: number, reward: { [string]: any }, state: string): Frame
	local big = reward.big == true
	local fill = if state == "today" then Color3.fromRGB(112, 76, 50) elseif big then Color3.fromRGB(96, 66, 34) else C.walnutLight
	local card = make("Frame", {
		Name = "Day" .. i, Position = UDim2.fromOffset(16 + (i - 1) * (CARD_W + CARD_GAP), CARDS_Y), Size = UDim2.fromOffset(CARD_W, CARD_H),
		BackgroundColor3 = fill, ZIndex = 3,
	}, ui.cards)
	WindowKit.Card(card, fill, 12)
	local stroke = card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if state == "today" then C.gold elseif state == "claimed" then GREEN elseif big then C.accentDim else C.ink
		stroke.Thickness = if state == "today" then 3.5 else 2.5
	end

	-- header band: DAY n (Day 7 gets a star)
	local band = make("Frame", {
		Name = "Band", BackgroundColor3 = if state == "today" then C.gold elseif big then C.accentDim else C.ink, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 22), ZIndex = 4,
	}, card)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, band)
	label(band, {
		Name = "Day", Text = if big then `DAY {i} ★` else `DAY {i}`, FontFace = Skin.FONT_TITLE, MaxText = 14, ZIndex = 5,
		TextColor3 = if state == "today" then C.ink else C.cream, Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4),
	})

	local art, main, small = rewardFace(reward)
	local medallion = make("Frame", {
		Name = "Medallion", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(42, 42),
		BackgroundColor3 = if art == "Crate" then Color3.fromRGB(31, 194, 165) else C.gold, BorderSizePixel = 0, ZIndex = 4,
	}, card)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, medallion)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, medallion)
	make("ImageLabel", {
		Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 1, Image = Skin.Art(art), ScaleType = Enum.ScaleType.Fit, ZIndex = 5,
	}, medallion)
	label(card, {
		Name = "Main", Text = main, FontFace = Skin.FONT_NUMBER, MaxText = 17, ZIndex = 4, TextColor3 = if art == "Cash" then C.gold else C.cream,
		Position = UDim2.fromOffset(4, 78), Size = UDim2.new(1, -8, 0, 22),
	})
	label(card, {
		Name = "Small", Text = small, FontFace = Skin.FONT_BODY, MaxText = 12, ZIndex = 4, TextColor3 = C.textDim,
		Position = UDim2.fromOffset(4, 100), Size = UDim2.new(1, -8, 0, 16),
	})
	if state == "today" then
		local chip = label(card, {
			Name = "Today", Text = "TODAY", FontFace = Skin.FONT_TITLE, MaxText = 11, ZIndex = 5, TextScaled = false, TextSize = 11,
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 122), Size = UDim2.fromOffset(40, 22),
		})
		WindowKit.Badge(chip, C.gold, 11) -- grows to fit the text (AutomaticSize X)
		chip.AnchorPoint = Vector2.new(0.5, 0)
		chip.Position = UDim2.new(0.5, 0, 0, 122)
	end
	if state == "claimed" then
		-- dim the card and stamp a green tick on it
		local shade = make("Frame", {
			Name = "ClaimedShade", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1), ZIndex = 6,
		}, card)
		make("UICorner", { CornerRadius = UDim.new(0, 12) }, shade)
		local tick = make("Frame", {
			Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40),
			BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 7,
		}, card)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, tick)
		make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tick)
		label(tick, { Name = "Mark", Text = "✓", FontFace = Skin.FONT_TITLE, MaxText = 26, TextColor3 = C.ink, ZIndex = 8, Size = UDim2.fromScale(1, 1) })
	end
	return card
end

local function updateTimer()
	if gui == nil or not gui.Enabled then
		return
	end
	local canClaim, dayIndex = status()
	local left = countdown(secondsToNextDay())
	if ui.hint then
		ui.hint.Text = if canClaim then `Claim within {left} or your streak goes back to Day 1!` else `Next reward in {left}. See you tomorrow!`
	end
	if ui.claim then
		ui.claim.Text = if canClaim then `CLAIM DAY {dayIndex}` else `NEXT IN {left}`
	end
end

local function render()
	if gui == nil then
		return
	end
	for _, c in ui.cards:GetChildren() do
		c:Destroy()
	end
	local canClaim, dayIndex = status()
	local claimedCount = if canClaim then dayIndex - 1 else dayIndex
	for i, reward in DailyRewards.Days do
		local state = if i <= claimedCount then "claimed" elseif i == dayIndex and canClaim then "today" else "later"
		local card = buildCard(i, reward, state)
		if state == "claimed" and i == claimedCount and lastStreakSeen ~= nil and lastStreakSeen ~= claimedCount and not canClaim then
			pop(card, 1.25) -- just claimed: the card bounces in with its tick
		end
	end
	lastStreakSeen = claimedCount
	ui.streak.Text = `🔥 STREAK  {claimedCount} / {#DailyRewards.Days}`
	WindowKit.Chunky(ui.claim, if canClaim then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Disabled, 18, 13)
	ui.claim.Active = canClaim
	updateTimer()
end

function DailyRewardController.Close()
	if gui then
		gui.Enabled = false
	end
end

function DailyRewardController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = make("ScreenGui", { Name = "DailyReward", ResetOnSpawn = false, Enabled = false, DisplayOrder = 20, IgnoreGuiInset = true })
	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundColor3 = C.walnut,
	}, screen)
	window:SetAttribute("DfFigma", true) -- WindowKit: draw only the shell, this controller does the rest
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -70, 0, 36),
		FontFace = Skin.FONT_TITLE, Text = "DAILY REWARDS", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.panelTop, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(DailyRewardController.Close)
	WindowKit.Shell(window, { art = "Crate", color = PINK })
	WindowKit.Fit(window, DESIGN.Y)

	-- streak pill + the countdown line
	local streak = label(window, {
		Name = "Streak", Text = "", FontFace = Skin.FONT_NUMBER, MaxText = 14, TextColor3 = C.gold, ZIndex = 3,
		Position = UDim2.fromOffset(16, 52), Size = UDim2.fromOffset(150, 24),
	})
	WindowKit.Pill(streak)
	local hint = label(window, {
		Name = "Hint", Text = "", FontFace = Skin.FONT_BODY, MaxText = 13, TextColor3 = C.textDim, ZIndex = 3,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(176, 54), Size = UDim2.fromOffset(368, 20),
	})

	local cards = make("Frame", { Name = "Cards", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, window)

	local claim = make("TextButton", {
		Name = "Claim", Text = "CLAIM", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, CARDS_Y + CARD_H + 14),
		Size = UDim2.fromOffset(240, 44), BackgroundColor3 = WindowKit.BUTTON.Gold.face, ZIndex = 3,
	}, window)
	WindowKit.Chunky(claim, WindowKit.BUTTON.Gold, 18, 13)
	claim.Activated:Connect(function()
		local canClaim = status()
		if not canClaim or os.clock() - lastClaimClick < CLAIM_COOLDOWN then
			return
		end
		lastClaimClick = os.clock()
		Remotes.RequestClaimDaily:FireServer()
	end)

	label(window, {
		Name = "Footer", Text = "Claim once a day · a new day starts at 00:00 UTC (8 AM PH) · miss a day = back to Day 1",
		FontFace = Skin.FONT_BODY, MaxText = 11, TextColor3 = C.textDim, ZIndex = 3,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -32, 0, 14),
	})

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	ui = { window = window, cards = cards, streak = streak, hint = hint, claim = claim }
end

function DailyRewardController.Open()
	if gui == nil then
		build()
	end
	-- one window at a time (like Settings / Visit / the Paint Bar)
	if others.ShopController and others.ShopController.CloseAll then
		others.ShopController.CloseAll()
	end
	if others.GroupRewardController and others.GroupRewardController.Close then
		others.GroupRewardController.Close()
	end
	render();
	(gui :: ScreenGui).Enabled = true
end

-- The Menu cell: a new button in HUD.LeftButtons named "Daily"; HudLayoutController turns it into a Menu cell (CELLS.Daily).
local function addHudButton()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 15)
	local column = hud and hud:WaitForChild("LeftButtons", 15)
	if column == nil then
		warn("[DailyRewardController] HUD.LeftButtons not found: no Daily button (the window still opens by itself)")
		return
	end
	if column:FindFirstChild("Daily") then
		return
	end
	local b = make("ImageButton", { Name = "Daily", Image = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 58) }, column)
	b.Activated:Connect(function()
		if DailyRewardController.IsOpen() then
			DailyRewardController.Close()
		else
			DailyRewardController.Open()
		end
	end)
	addDot(b)
	-- the Menu tile is made by HudLayoutController: a dot there too, so you see it without opening the Menu
	task.spawn(function()
		local menu = column:WaitForChild("Menu", 15)
		if menu and menu:IsA("GuiObject") then
			addDot(menu)
			updateDots()
		end
	end)
	updateDots()
end

function DailyRewardController.Init(controllers)
	others = controllers
end

function DailyRewardController.Start()
	ClientState.OnChanged("daily", function()
		updateDots()
		if DailyRewardController.IsOpen() then
			render()
		end
	end)
	ClientState.OnChanged("level", function()
		if DailyRewardController.IsOpen() then
			render() -- a level up can unlock the real crate of a crate day
		end
	end)
	task.spawn(addHudButton)

	-- the countdown ticks every second while the window is open; the day can flip at 00:00 UTC while people play
	task.spawn(function()
		local wasClaimable = status()
		while true do
			task.wait(1)
			updateTimer()
			local canClaim = status()
			if canClaim ~= wasClaimable then
				wasClaimable = canClaim
				updateDots()
				if DailyRewardController.IsOpen() then
					render()
				end
			end
		end
	end)

	-- open by itself once per session, after the title menu, never during the tutorial
	task.spawn(function()
		task.wait(4)
		local menu = others.MainMenuController
		while menu and menu.IsOpen and menu.IsOpen() do
			task.wait(1)
		end
		task.wait(1.5)
		if ClientState.Get("tutorial.done") == true and status() then
			DailyRewardController.Open()
			log("opened by itself: a reward is waiting")
		end
	end)
	log("ready")
end

return DailyRewardController
