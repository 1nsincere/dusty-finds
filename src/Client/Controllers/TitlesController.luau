-- TitlesController.luau (StarterPlayerScripts.Client.Controllers.TitlesController)
-- Purpose: the "Titles" Menu cell (red dot while a milestone box waits) and the TITLES window (Sean, 2026-11-29): pick which
-- unlocked title to wear above your head and in the player list (RequestSetTitle; "Auto" = the newest one), see the locked
-- ones and the level they need, and claim milestone boxes (RequestClaimMilestone; the delivery spot must have room).
-- Look: the Figma window style (WindowKit shell, cards, chunky buttons) at a 560 x 325 design size, like the Group window.
-- Owner: Dev 3 (Sean). Depends on: Shared.Titles, Shared.Config (Titles, Crates, UiSkin), Shared.Remotes, ClientState
-- (level, titleChoice, milestonesClaimed, stats + collection for achievement titles), Shared.Achievements, WindowKit, HudKit, HUD.LeftButtons (HudLayoutController draws the Menu cell),
-- Player attributes DF_Insider / DeliveriesLocked. The server checks everything; this only shows and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Titles = require(Shared:WaitForChild("Titles"))
local Achievements = require(Shared:WaitForChild("Achievements")) -- achievement titles (2026-12-05)
local TitleConfig = require(Config:WaitForChild("Titles"))
local Crates = require(Config:WaitForChild("Crates"))
local Skin = require(Config:WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local TitlesController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN = Vector2.new(560, 325)
local GOLD = Color3.fromRGB(255, 200, 58)

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local ui: { [string]: any } = {}
local dots: { GuiObject } = {}
local lastClick = 0

local function log(...)
	if DEBUG then
		print("[TitlesController]", ...)
	end
end

local function attrs(): { [string]: any }
	local a = {}
	for _, def in TitleConfig.Special do
		if def.attribute then -- admin-only titles (Content Creator) have none
			a[def.attribute] = player:GetAttribute(def.attribute)
		end
	end
	a.given = ClientState.Get("titlesGiven") -- titles an admin gave me
	-- achievement titles: worked out from my stats + collection (the server checks the same way before I can wear one)
	a.achievements = Achievements.UnlockedSet({ stats = ClientState.Get("stats"), collection = ClientState.Get("collection") })
	return a
end

local function level(): number
	return tonumber(ClientState.Get("level")) or 1
end

local function claimable(): { number }
	return Titles.Claimable(level(), ClientState.Get("milestonesClaimed") or {})
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local maxText = props.MaxText or 16
	props.MaxText = nil
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.FontFace = props.FontFace or Skin.FONT_TEXT
	props.TextColor3 = props.TextColor3 or C.text
	props.ZIndex = props.ZIndex or 5
	local l = make("TextLabel", props, parent)
	make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 7 }, l)
	return l
end

-- a small chunky button; style = a WindowKit.BUTTON entry
local function button(parent: Instance, text: string, style, position: UDim2, size: Vector2, onClick: () -> ()): TextButton
	local b = make("TextButton", {
		Text = text, Position = position, Size = UDim2.fromOffset(size.X, size.Y), ZIndex = 5, AutoButtonColor = false,
	}, parent) :: TextButton
	WindowKit.Chunky(b, style, 13, 8)
	b.Activated:Connect(function()
		if os.clock() - lastClick < 0.4 then
			return -- no double taps
		end
		lastClick = os.clock()
		onClick()
	end)
	return b
end

-- ===== red dot on the Menu cell while a milestone box waits =====

local function addDot(target: GuiObject)
	local dot = make("Frame", {
		Name = "TitlesDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(235, 64, 52), BorderSizePixel = 0, ZIndex = 20, Visible = false,
	}, target)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	make("UIStroke", { Color = C.ink, Thickness = 2 }, dot)
	table.insert(dots, dot)
end

local function updateDots()
	local show = ClientState.Get("level") ~= nil and #claimable() > 0
	for _, dot in dots do
		dot.Visible = show
	end
end

-- ===== the window =====

local function render()
	if gui == nil or not gui.Enabled then
		return
	end
	local lv = level()
	local a = attrs()
	local choice = ClientState.Get("titleChoice") or ""
	local wearing = Titles.Resolve(choice, lv, a)
	ui.Wearing.Text = player:GetAttribute("DF_LevelTitle") or Titles.Display(wearing) -- the server's text (a VIP's own title)

	-- titles: Auto first, then every title (owned ones can be worn, locked ones show the level they need)
	for _, child in ui.List:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local rows = { { id = "", text = "Auto (best you own)", auto = true } }
	for _, def in TitleConfig.Special do
		if Titles.Owns(def, lv, a) then
			table.insert(rows, def)
		end
	end
	for _, def in Titles.Achievement do -- only the ones earned (the rest are in the Achievements window)
		if Titles.Owns(def, lv, a) then
			table.insert(rows, def)
		end
	end
	for _, def in TitleConfig.Level do
		table.insert(rows, def)
	end
	for order, def in rows do
		local owned = def.auto or Titles.Owns(def, lv, a)
		local isWorn = (def.auto and choice == "") or (not def.auto and choice == def.id and owned)
		local row = make("Frame", { Name = "Row", LayoutOrder = order, Size = UDim2.new(1, -8, 0, 30), BackgroundColor3 = C.walnut, ZIndex = 4 }, ui.List)
		WindowKit.Card(row, if isWorn then C.walnutLight else C.walnut, 8)
		label(row, {
			Text = if def.auto then def.text else Titles.Display(def, nil, if def.board and def.attribute then player:GetAttribute(def.attribute) else nil), FontFace = Skin.FONT_TEXT, MaxText = 14,
			TextColor3 = if owned then C.cream else C.textDim, TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -110, 1, -8),
		})
		if isWorn then
			label(row, { Text = "WEARING", FontFace = Skin.FONT_TITLE, MaxText = 12, TextColor3 = GOLD, Position = UDim2.new(1, -96, 0, 6), Size = UDim2.fromOffset(88, 18) })
		elseif owned then
			button(row, "Wear", WindowKit.BUTTON.Primary, UDim2.new(1, -84, 0, 3), Vector2.new(76, 22), function()
				Remotes.RequestSetTitle:FireServer(def.id)
			end)
		else
			label(row, { Text = `🔒 Lv {def.level}`, FontFace = Skin.FONT_NUMBER, MaxText = 12, TextColor3 = C.textDim, Position = UDim2.new(1, -96, 0, 6), Size = UDim2.fromOffset(88, 18) })
		end
	end

	-- milestone boxes
	for _, child in ui.Boxes:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local claimed = ClientState.Get("milestonesClaimed") or {}
	local full = player:GetAttribute("DeliveriesLocked") == true
	local levels = {}
	for l in TitleConfig.Milestones do
		table.insert(levels, l)
	end
	table.sort(levels)
	for order, l in levels do
		local m = TitleConfig.Milestones[l]
		local crate = Crates[m.crate]
		local row = make("Frame", { Name = "Box", LayoutOrder = order, Size = UDim2.new(1, -8, 0, 30), BackgroundColor3 = C.walnut, ZIndex = 4 }, ui.Boxes)
		WindowKit.Card(row, C.walnut, 8)
		label(row, {
			Text = `Lv {l} · {crate and crate.name or m.crate}{if m.capsule then " + Time Capsule" else ""}`, MaxText = 12,
			TextColor3 = if lv >= l then C.cream else C.textDim, TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -86, 1, -8),
		})
		if claimed[tostring(l)] then
			label(row, { Text = "✓ Claimed", FontFace = Skin.FONT_TITLE, MaxText = 12, TextColor3 = C.good, Position = UDim2.new(1, -78, 0, 6), Size = UDim2.fromOffset(72, 18) })
		elseif lv >= l then
			button(row, "Claim", if full then WindowKit.BUTTON.Disabled else WindowKit.BUTTON.Gold, UDim2.new(1, -74, 0, 3), Vector2.new(66, 22), function()
				if player:GetAttribute("DeliveriesLocked") == true then
					ui.Note.Text = "📦 Your delivery spot is full: open ALL your boxes first!"
					return
				end
				Remotes.RequestClaimMilestone:FireServer(l)
			end)
		else
			label(row, { Text = `🔒 Lv {l}`, FontFace = Skin.FONT_NUMBER, MaxText = 12, TextColor3 = C.textDim, Position = UDim2.new(1, -78, 0, 6), Size = UDim2.fromOffset(72, 18) })
		end
	end
	ui.Note.Text = if full then "📦 Delivery spot full: open ALL your boxes, then claim." else "Boxes arrive at your delivery spot."
end

function TitlesController.Close()
	if gui then
		gui.Enabled = false
	end
end

function TitlesController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = make("ScreenGui", { Name = "Titles", ResetOnSpawn = false, Enabled = false, DisplayOrder = 20, IgnoreGuiInset = true })
	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundColor3 = C.walnut,
	}, screen)
	window:SetAttribute("DfFigma", true) -- WindowKit: draw only the shell
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -70, 0, 36),
		FontFace = Skin.FONT_TITLE, Text = "TITLES & MILESTONES", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.panelTop, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(TitlesController.Close)
	WindowKit.Shell(window, { art = "Star", color = GOLD })
	WindowKit.Fit(window, DESIGN.Y)

	-- left: the title you wear + the list to pick from
	local left = make("Frame", { Name = "TitleCard", Position = UDim2.fromOffset(16, 54), Size = UDim2.fromOffset(300, 256), BackgroundColor3 = C.walnutLight, ZIndex = 3 }, window)
	WindowKit.Card(left, C.walnutLight, 14)
	label(left, { Text = "WEARING", FontFace = Skin.FONT_TITLE, MaxText = 13, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 16) })
	local plaque = make("Frame", { Name = "Plaque", BackgroundColor3 = Color3.fromRGB(28, 20, 30), BorderSizePixel = 0, Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -24, 0, 30), ZIndex = 4 }, left)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, plaque)
	make("UIStroke", { Color = GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plaque)
	ui.Wearing = label(plaque, { FontFace = Font.fromEnum(Enum.Font.GothamBold), MaxText = 16, TextColor3 = C.cream, Position = UDim2.fromOffset(6, 3), Size = UDim2.new(1, -12, 1, -6) })
	local list = make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 62), Size = UDim2.new(1, -12, 1, -68),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = GOLD, ZIndex = 4,
	}, left)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	ui.List = list

	-- right: milestone boxes
	local right = make("Frame", { Name = "Milestones", Position = UDim2.fromOffset(324, 54), Size = UDim2.fromOffset(220, 256), BackgroundColor3 = C.walnutLight, ZIndex = 3 }, window)
	WindowKit.Card(right, C.walnutLight, 14)
	label(right, { Text = "MILESTONE BOXES", FontFace = Skin.FONT_TITLE, MaxText = 13, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 16) })
	local boxes = make("ScrollingFrame", {
		Name = "Boxes", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -12, 1, -64),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = GOLD, ZIndex = 4,
	}, right)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, boxes)
	ui.Boxes = boxes
	ui.Note = label(right, { MaxText = 11, TextColor3 = C.textDim, TextWrapped = true, Position = UDim2.new(0, 10, 1, -36), Size = UDim2.new(1, -20, 0, 30) })

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
end

function TitlesController.Open()
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, TitlesController) -- one window at a time
	;(gui :: ScreenGui).Enabled = true
	render()
end

-- The Menu cell: HUD.LeftButtons.Titles; HudLayoutController turns it into a Menu cell (CELLS.Titles).
local function addHudButton()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 15)
	local column = hud and hud:WaitForChild("LeftButtons", 15)
	if column == nil then
		warn("[TitlesController] HUD.LeftButtons not found: no Titles button")
		return
	end
	if column:FindFirstChild("Titles") then
		return
	end
	local b = make("ImageButton", { Name = "Titles", Image = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 58) }, column)
	b.Activated:Connect(function()
		if TitlesController.IsOpen() then
			TitlesController.Close()
		else
			TitlesController.Open()
		end
	end)
	addDot(b)
	updateDots()
end

function TitlesController.Init(controllers)
	others = controllers
end

function TitlesController.Start()
	for _, key in { "level", "titleChoice", "milestonesClaimed", "stats", "collection", "titlesGiven" } do
		ClientState.OnChanged(key, function()
			updateDots()
			render()
		end)
	end
	for _, attr in { "DF_LevelTitle", "DeliveriesLocked" } do
		player:GetAttributeChangedSignal(attr):Connect(render)
	end
	for _, def in TitleConfig.Special do -- every special title's unlock attribute (leaderboard titles too)
		if def.attribute then
			player:GetAttributeChangedSignal(def.attribute):Connect(render)
		end
	end
	task.spawn(addHudButton)
	log("ready")
end

return TitlesController
