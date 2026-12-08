-- PlaytimeController.luau (StarterPlayerScripts.Client.Controllers.PlaytimeController)
-- Purpose: the Playtime Menu cell (red dot on it and on the Menu tile while a reward waits) and the "PLAYTIME REWARDS"
-- window: today's minutes, 6 reward cards (claimed / ready to claim / minutes to go, the last one in gold), a CLAIM button
-- on each ready card (RequestClaimPlaytimeReward), and a footer: potions you earn go to Inventory -> Items (drunk there,
-- PerksPanel) with a MY POTIONS button that opens that tab. A toast says when a new reward is ready. Sean 2026-12-08 (Ace OK).
-- Look: the Figma "Main HUD — Windows" style (WindowKit shell, cards, chunky buttons) at the 560 x 280 design size.
-- Owner: Dev 3 (Sean). Depends on: Shared.PlaytimeRules + Config.Playtime / Potions / Crates (same rules as the server),
-- Shared.Daily (crateFor), Config.UiSkin, Shared.Remotes, ClientState (playtime, potions, level), WindowKit + HudKit,
-- HUD.LeftButtons, the Player attributes DF_PlaytimeSeconds / DF_PlaytimeDay (PlaytimeService). The server decides
-- everything; this only shows and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlaytimeRules = require(Shared:WaitForChild("PlaytimeRules"))
local Daily = require(Shared:WaitForChild("Daily"))
local Playtime = require(Config:WaitForChild("Playtime"))
local Potions = require(Config:WaitForChild("Potions"))
local Crates = require(Config:WaitForChild("Crates"))
local Skin = require(Config:WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local PlaytimeController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN = Vector2.new(560, 280) -- px, like the other Figma windows
local CARD_GAP = 8
local CARD_W = (DESIGN.X - 32 - (#Playtime.Rewards - 1) * CARD_GAP) / #Playtime.Rewards
local CARDS_Y, CARD_H = 82, 142
local FOOTER_Y = CARDS_Y + CARD_H + 12
local GREEN = Color3.fromRGB(110, 214, 120)
local TEAL = Color3.fromRGB(46, 196, 120)
local CLICK_COOLDOWN = 0.5

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local ui: { [string]: any } = {}
local dots: { GuiObject } = {}
local lastClick = 0
local lastReady = -1 -- for the "reward ready" toast
-- the server sends today's seconds every few seconds; between updates we count on from when the last one arrived
local baseSeconds, baseClock = 0, os.clock()

local function log(...)
	if DEBUG then
		print("[PlaytimeController]", ...)
	end
end

local function notify(text: string)
	local hud = others.HudController
	if hud and hud.Notify then
		hud.Notify("Info", text)
	end
end

local function secondsToday(): number
	if player:GetAttribute("DF_PlaytimeSeconds") == nil then
		return 0
	end
	return math.min(baseSeconds + (os.clock() - baseClock), Playtime.DaySeconds)
end

local function claimedToday(): { [string]: boolean }
	local saved = ClientState.Get("playtime")
	local day = player:GetAttribute("DF_PlaytimeDay")
	if type(saved) ~= "table" or saved.day ~= day or type(saved.claimed) ~= "table" then
		return {}
	end
	return saved.claimed
end

local function readyCount(): number
	if player:GetAttribute("DF_PlaytimeSeconds") == nil then
		return 0 -- not loaded yet
	end
	return PlaytimeRules.readyCount(secondsToday(), claimedToday(), Playtime)
end

local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s % 3600) // 60
	if h > 0 then
		return `{h}h {m}m`
	end
	if m > 0 then
		return `{m}m {s % 60}s`
	end
	return `{s}s`
end

local function secondsToNextDay(): number
	local now = workspace:GetServerTimeNow()
	return Playtime.DaySeconds - (now % Playtime.DaySeconds)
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

-- What a reward looks like on its card: medallion art or emoji, medallion colour, big line, small line.
local function rewardFace(reward: { [string]: any }): (string?, string?, Color3, string, string)
	local level = tonumber(ClientState.Get("level")) or 1
	if reward.potion and Potions.Kinds[reward.potion] then
		local potion = Potions.Kinds[reward.potion]
		return nil, potion.icon, potion.color, string.gsub(potion.name, " Potion$", ""), "potion"
	end
	local cash = PlaytimeRules.cashFor(reward, level)
	if reward.crate then
		local crateId = Daily.crateFor(reward.crate, level, Crates)
		local crate = crateId and Crates[crateId]
		local name = if crate and crate.name then string.gsub(crate.name, " Crate$", "") else "Mystery"
		return "Crate", nil, Color3.fromRGB(31, 194, 165), name, if cash > 0 then `+ ${cash}` else "crate"
	end
	return "Cash", nil, C.gold, `${cash}`, "cash"
end

-- ===== red dots on the HUD =====

local function addDot(target: GuiObject)
	local dot = make("Frame", {
		Name = "PlaytimeDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(235, 64, 52), BorderSizePixel = 0, ZIndex = 20, Visible = false,
	}, target)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	make("UIStroke", { Color = C.ink, Thickness = 2 }, dot)
	table.insert(dots, dot)
end

local function updateDots()
	local show = readyCount() > 0
	for _, dot in dots do
		dot.Visible = show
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

local function medallion(parent: Instance, art: string?, emoji: string?, color: Color3, y: number)
	local m = make("Frame", {
		Name = "Medallion", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 4,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, m)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, m)
	if art then
		make("ImageLabel", {
			Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 1, Image = Skin.Art(art), ScaleType = Enum.ScaleType.Fit, ZIndex = 5,
		}, m)
	else
		label(m, { Name = "Emoji", Text = emoji or "?", MaxText = 22, ZIndex = 5, Size = UDim2.fromScale(1, 1) })
	end
	return m
end

local function claim(index: number)
	if os.clock() - lastClick < CLICK_COOLDOWN then
		return
	end
	lastClick = os.clock()
	Remotes.RequestClaimPlaytimeReward:FireServer(index)
end

-- One reward card. state: "claimed" | "ready" | "later".
local function buildCard(i: number, reward: { [string]: any }, state: string, seconds: number): Frame
	local big = reward.big == true
	local fill = if state == "ready" then Color3.fromRGB(112, 76, 50) elseif big then Color3.fromRGB(96, 66, 34) else C.walnutLight
	local card = make("Frame", {
		Name = "Reward" .. i, Position = UDim2.fromOffset(16 + (i - 1) * (CARD_W + CARD_GAP), CARDS_Y), Size = UDim2.fromOffset(CARD_W, CARD_H),
		BackgroundColor3 = fill, ZIndex = 3,
	}, ui.cards)
	WindowKit.Card(card, fill, 12)
	local stroke = card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if state == "ready" then C.gold elseif state == "claimed" then GREEN elseif big then C.accentDim else C.ink
		stroke.Thickness = if state == "ready" then 3.5 else 2.5
	end
	local band = make("Frame", {
		Name = "Band", BackgroundColor3 = if state == "ready" then C.gold elseif big then C.accentDim else C.ink, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 22), ZIndex = 4,
	}, card)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, band)
	label(band, {
		Name = "Minutes", Text = if big then `{reward.minutes} MIN ★` else `{reward.minutes} MIN`, FontFace = Skin.FONT_TITLE, MaxText = 14,
		ZIndex = 5, TextColor3 = if state == "ready" then C.ink else C.cream, Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4),
	})

	local art, emoji, color, main, small = rewardFace(reward)
	medallion(card, art, emoji, color, 28)
	label(card, {
		Name = "Main", Text = main, FontFace = Skin.FONT_NUMBER, MaxText = 16, ZIndex = 4, TextColor3 = if art == "Cash" then C.gold else C.cream,
		Position = UDim2.fromOffset(4, 72), Size = UDim2.new(1, -8, 0, 20),
	})
	label(card, {
		Name = "Small", Text = small, FontFace = Skin.FONT_BODY, MaxText = 12, ZIndex = 4, TextColor3 = C.textDim,
		Position = UDim2.fromOffset(4, 92), Size = UDim2.new(1, -8, 0, 15),
	})
	if state == "ready" then
		local b = make("TextButton", {
			Name = "Claim", Text = "CLAIM", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.new(1, -12, 0, 26),
			BackgroundColor3 = WindowKit.BUTTON.Gold.face, ZIndex = 5,
		}, card)
		WindowKit.Chunky(b, WindowKit.BUTTON.Gold, 14, 8)
		b.Activated:Connect(function()
			claim(i)
		end)
	elseif state == "later" then
		label(card, {
			Name = "Left", Text = `in {clock(reward.minutes * 60 - seconds)}`, FontFace = Skin.FONT_NUMBER, MaxText = 13, ZIndex = 4,
			TextColor3 = C.textDim, Position = UDim2.fromOffset(4, 113), Size = UDim2.new(1, -8, 0, 18),
		})
	else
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

local function updateTimes()
	if gui == nil or not gui.Enabled then
		return
	end
	local seconds = secondsToday()
	ui.today.Text = `⏰ TODAY  {clock(seconds)}`
	ui.hint.Text = `New day (rewards start again) in {clock(secondsToNextDay())}`
	for i, reward in Playtime.Rewards do
		local card = ui.cards:FindFirstChild("Reward" .. i)
		local left = card and card:FindFirstChild("Left")
		if left then
			left.Text = `in {clock(reward.minutes * 60 - seconds)}`
		end
	end
end

local lastStates: { [number]: string } = {}

local function render()
	if gui == nil then
		return
	end
	for _, c in ui.cards:GetChildren() do
		c:Destroy()
	end
	local seconds = secondsToday()
	local claimed = claimedToday()
	for i, reward in Playtime.Rewards do
		local state = if claimed[tostring(i)] then "claimed" elseif seconds >= reward.minutes * 60 then "ready" else "later"
		local card = buildCard(i, reward, state, seconds)
		if lastStates[i] ~= nil and lastStates[i] ~= state then
			pop(card, if state == "claimed" then 1.25 else 1.12)
		end
		lastStates[i] = state
	end
	local bag = ClientState.Get("potions")
	local held = 0
	for _, kind in Potions.ORDER do
		held += if type(bag) == "table" then tonumber(bag[kind]) or 0 else 0
	end
	ui.potionCount.Text = if held > 0 then `MY POTIONS ({held})` else "MY POTIONS"
	updateTimes()
end

function PlaytimeController.Close()
	if gui then
		gui.Enabled = false
	end
end

-- Inventory -> Items, where potions are drunk (PerksPanel). Also used by the boost chips (PotionController).
function PlaytimeController.OpenPotions()
	local inventory = others.InventoryController
	if inventory and inventory.Open then
		PlaytimeController.Close()
		inventory.Open("Items")
	end
end

function PlaytimeController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = make("ScreenGui", { Name = "Playtime", ResetOnSpawn = false, Enabled = false, DisplayOrder = 20, IgnoreGuiInset = true })
	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundColor3 = C.walnut,
	}, screen)
	window:SetAttribute("DfFigma", true) -- WindowKit: draw only the shell, this controller does the rest
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -70, 0, 36),
		FontFace = Skin.FONT_TITLE, Text = "PLAYTIME REWARDS", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.panelTop, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(PlaytimeController.Close)
	WindowKit.Shell(window, { art = "Clock", color = TEAL })
	WindowKit.Fit(window, DESIGN.Y)

	local today = label(window, {
		Name = "Today", Text = "", FontFace = Skin.FONT_NUMBER, MaxText = 14, TextColor3 = C.gold, ZIndex = 3,
		Position = UDim2.fromOffset(16, 50), Size = UDim2.fromOffset(150, 24),
	})
	WindowKit.Pill(today)
	local hint = label(window, {
		Name = "Hint", Text = "", FontFace = Skin.FONT_BODY, MaxText = 13, TextColor3 = C.textDim, ZIndex = 3,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(176, 52), Size = UDim2.fromOffset(368, 20),
	})
	local cards = make("Frame", { Name = "Cards", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, window)
	-- footer: potions live in Inventory -> Items (the same place as everything else you own)
	label(window, {
		Name = "PotionHint", Text = "🧪 Potions you win go to Inventory → Items. Drink one there: 💰 +50% sales · ⚡ 2x XP.",
		FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(18, FOOTER_Y + 4), Size = UDim2.new(1, -196, 0, 26),
	})
	local potionButton = make("TextButton", {
		Name = "MyPotions", Text = "MY POTIONS", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, FOOTER_Y),
		Size = UDim2.fromOffset(160, 32), BackgroundColor3 = WindowKit.BUTTON.Gold.face, ZIndex = 4,
	}, window)
	WindowKit.Chunky(potionButton, WindowKit.BUTTON.Violet, 13, 8)
	potionButton.Activated:Connect(PlaytimeController.OpenPotions)

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	ui = { window = window, cards = cards, today = today, hint = hint, potionCount = potionButton }
end

function PlaytimeController.Open()
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, PlaytimeController) -- one window at a time
	render();
	(gui :: ScreenGui).Enabled = true
end

-- The Menu cell: a new button in HUD.LeftButtons named "Playtime"; HudLayoutController turns it into a Menu cell (CELLS.Playtime).
local function addHudButton()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 15)
	local column = hud and hud:WaitForChild("LeftButtons", 15)
	if column == nil then
		warn("[PlaytimeController] HUD.LeftButtons not found: no Playtime button")
		return
	end
	if column:FindFirstChild("Playtime") then
		return
	end
	local b = make("ImageButton", { Name = "Playtime", Image = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 58) }, column)
	b.Activated:Connect(function()
		if PlaytimeController.IsOpen() then
			PlaytimeController.Close()
		else
			PlaytimeController.Open()
		end
	end)
	addDot(b)
	task.spawn(function()
		local menu = column:WaitForChild("Menu", 15)
		if menu and menu:IsA("GuiObject") then
			addDot(menu)
			updateDots()
		end
	end)
	updateDots()
end

function PlaytimeController.Init(controllers)
	others = controllers
end

function PlaytimeController.Start()
	local function onSeconds()
		local value = player:GetAttribute("DF_PlaytimeSeconds")
		if type(value) == "number" then
			baseSeconds, baseClock = value, os.clock()
		end
	end
	player:GetAttributeChangedSignal("DF_PlaytimeSeconds"):Connect(onSeconds)
	player:GetAttributeChangedSignal("DF_PlaytimeDay"):Connect(function()
		onSeconds()
		updateDots()
		if PlaytimeController.IsOpen() then
			render()
		end
	end)
	onSeconds()
	for _, prefix in { "playtime", "potions", "level" } do
		ClientState.OnChanged(prefix, function()
			updateDots()
			if PlaytimeController.IsOpen() then
				render()
			end
		end)
	end
	task.spawn(addHudButton)

	-- once a second: the clocks in the window, and a card turning ready (dot + toast)
	task.spawn(function()
		while true do
			task.wait(1)
			updateTimes()
			local ready = readyCount()
			if ready ~= lastReady then
				if lastReady >= 0 and ready > lastReady then
					notify("⏰ A playtime reward is ready! Open Menu → Playtime.")
				end
				lastReady = ready
				updateDots()
				if PlaytimeController.IsOpen() then
					render()
				end
			end
		end
	end)
	log("ready")
end

return PlaytimeController
