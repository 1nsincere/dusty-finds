-- AchievementsController.luau (StarterPlayerScripts.Client.Controllers.AchievementsController)
-- Purpose: the ACHIEVEMENTS window (Sean, 2026-12-05; Ace's AchievementTitlesProposal part 1) and its Menu cell: every achievement
-- by group with a progress bar ("134 / 250"), ✓ when earned, ??? for hidden ones, and a "Wear" button for the title it unlocks
-- (RequestSetTitle, the same as the Titles window; the server checks you earned it). A toast pops when one unlocks while you play
-- (the ones you already had when you joined stay quiet). Progress comes from ClientState (stats + collection) through
-- Shared/Achievements: nothing is sent to the server except the title you pick.
-- Look: the Figma window style (WindowKit shell, cards, chunky buttons) at a 620 x 340 design size.
-- Owner: Dev 3 (Sean). Depends on: Shared.Achievements, Shared.Config (Achievements, UiSkin), Shared.Remotes, ClientState
-- (stats, collection, titleChoice), WindowKit, HudKit, OneWindow, HudController (Notify), HUD.LeftButtons (HudLayoutController
-- draws the Menu cell, CELLS.Achievements).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Achievements = require(Shared:WaitForChild("Achievements"))
local AchievementConfig = require(Config:WaitForChild("Achievements"))
local Skin = require(Config:WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow"))
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local AchievementsController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN = Vector2.new(620, 340)
local GOLD = Color3.fromRGB(255, 200, 58)
local CORAL = Color3.fromRGB(255, 112, 92)
local ALL = "All"
local ROW_H = 62

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local ui: { [string]: any } = {}
local tab = ALL
local tabButtons: { [string]: TextButton } = {}
local known: { [string]: boolean }? = nil -- achievements unlocked the last time we looked (nil = not looked yet)
local checkQueued = false
local lastClick = 0

local function log(...)
	if DEBUG then
		print("[AchievementsController]", ...)
	end
end

local function myData(): { [string]: any }
	return { stats = ClientState.Get("stats"), collection = ClientState.Get("collection") }
end

-- 1234567 -> "1,234,567"
local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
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
	make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 10 }, l)
	return l
end

local function button(parent: Instance, name: string, text: string, style, position: UDim2, size: Vector2, textSize: number, onClick: () -> ()): TextButton
	local b = make("TextButton", {
		Name = name, Text = text, Position = position, Size = UDim2.fromOffset(size.X, size.Y), ZIndex = 5, AutoButtonColor = false,
	}, parent) :: TextButton
	WindowKit.Chunky(b, style, textSize, 8)
	b.Activated:Connect(function()
		if os.clock() - lastClick < 0.4 then
			return -- no double taps
		end
		lastClick = os.clock()
		onClick()
	end)
	return b
end

local function groupOf(id: string): { [string]: any }?
	for _, g in AchievementConfig.Groups do
		if g.id == id then
			return g
		end
	end
	return nil
end

-- ===== the window =====

local function paintTabs()
	for key, b in tabButtons do
		WindowKit.Chunky(b, if key == tab then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Walnut, 15, 8)
	end
end

-- One achievement row: badge, name + goal, progress bar, and the title (Wear / WEARING / locked).
local function row(def: any, order: number, data: any, choice: string)
	local current, target = Achievements.Progress(def, data)
	local done = target > 0 and current >= target
	local secret = def.hidden == true and not done
	local f = make("Frame", { Name = "Ach_" .. def.id, LayoutOrder = order, Size = UDim2.new(1, -8, 0, ROW_H), BackgroundColor3 = C.walnut, ZIndex = 4 }, ui.List)
	WindowKit.Card(f, if done then C.walnutLight else C.walnut, 10)
	if done then
		local stroke = f:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = GOLD
		end
	end

	-- badge
	local badge = make("Frame", {
		Name = "Badge", BackgroundColor3 = if done then GOLD elseif secret then C.ink else C.panelTop, BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 9), Size = UDim2.fromOffset(44, 44), ZIndex = 5,
	}, f)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, badge)
	make("UIStroke", { Color = C.ink, Thickness = 2 }, badge)
	local group = groupOf(def.group)
	label(badge, {
		Text = if done then "🏆" elseif secret then "❓" else (group and group.icon or "⭐"), MaxText = 26,
		Size = UDim2.fromScale(1, 1), ZIndex = 6,
	})

	-- name + goal
	label(f, {
		Name = "Name", Text = if secret then "???" else def.name, FontFace = Skin.FONT_TITLE, MaxText = 18,
		TextColor3 = if done then GOLD else C.cream, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(62, 5), Size = UDim2.new(1, -240, 0, 22),
	})
	label(f, {
		Name = "Goal", Text = if secret then "A secret. Keep collecting to find out!" else def.desc, MaxText = 14,
		TextColor3 = C.textDim, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(62, 27), Size = UDim2.new(1, -240, 0, 16),
	})

	-- progress bar
	local bar = make("Frame", {
		Name = "Bar", BackgroundColor3 = C.ink, BorderSizePixel = 0, Position = UDim2.fromOffset(62, 46), Size = UDim2.new(1, -330, 0, 9), ZIndex = 5,
	}, f)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
	local fill = make("Frame", {
		Name = "Fill", BackgroundColor3 = if done then C.good else CORAL, BorderSizePixel = 0,
		Size = UDim2.fromScale(if target > 0 then math.clamp(current / target, 0, 1) else 0, 1), ZIndex = 6,
	}, bar)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	label(f, {
		Name = "Count", Text = if secret then "?" else `{commas(current)} / {commas(target)}`, FontFace = Skin.FONT_NUMBER, MaxText = 13,
		TextColor3 = if done then C.good else C.cream, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.new(1, -262, 0, 42), Size = UDim2.fromOffset(88, 16),
	})

	-- the title it unlocks
	label(f, {
		Name = "Title", Text = if secret then "🔒 Title: ???" else (if done then "🏆 " else "🔒 ") .. def.title, FontFace = Skin.FONT_TEXT, MaxText = 14,
		TextColor3 = if done then C.cream else C.textDim, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(1, -168, 0, 6), Size = UDim2.fromOffset(160, 18),
	})
	if done then
		if choice == def.id then
			label(f, { Name = "Wearing", Text = "WEARING", FontFace = Skin.FONT_TITLE, MaxText = 15, TextColor3 = GOLD, Position = UDim2.new(1, -150, 0, 30), Size = UDim2.fromOffset(124, 24) })
		else
			button(f, "Wear", "Wear title", WindowKit.BUTTON.Primary, UDim2.new(1, -150, 0, 28), Vector2.new(124, 28), 15, function()
				Remotes.RequestSetTitle:FireServer(def.id)
			end)
		end
	else
		label(f, { Name = "Locked", Text = "Not earned yet", MaxText = 13, TextColor3 = C.textDim, Position = UDim2.new(1, -150, 0, 32), Size = UDim2.fromOffset(124, 20) })
	end
end

local function render()
	if gui == nil or not gui.Enabled then
		return
	end
	local data = myData()
	local choice = ClientState.Get("titleChoice") or ""
	local done, total = Achievements.Count(data)
	ui.Counter.Text = `🏆 {done} / {total} earned`
	for _, child in ui.List:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	-- config order (easy -> hard inside each group), so the next goal is easy to spot
	local order = 0
	for _, def in AchievementConfig.List do
		if tab == ALL or def.group == tab then
			order += 1
			row(def, order, data, choice)
		end
	end
	paintTabs()
end

function AchievementsController.Close()
	if gui then
		gui.Enabled = false
	end
end

function AchievementsController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = make("ScreenGui", { Name = "Achievements", ResetOnSpawn = false, Enabled = false, DisplayOrder = 20, IgnoreGuiInset = true })
	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundColor3 = C.walnut,
	}, screen)
	window:SetAttribute("DfFigma", true) -- WindowKit: draw only the shell
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(240, 36),
		FontFace = Skin.FONT_TITLE, Text = "ACHIEVEMENTS", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.panelTop, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(AchievementsController.Close)
	WindowKit.Shell(window, { art = "Museum", color = CORAL })
	WindowKit.Fit(window, DESIGN.Y)
	ui.Counter = label(window, {
		Name = "Counter", FontFace = Skin.FONT_TITLE, MaxText = 17, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -250, 0, 14), Size = UDim2.fromOffset(190, 24),
	})

	-- tabs: All + one per group
	local tabs = { { id = ALL, name = "All" } }
	for _, g in AchievementConfig.Groups do
		table.insert(tabs, g)
	end
	local tabW = math.floor((DESIGN.X - 32 - (#tabs - 1) * 6) / #tabs)
	for i, t in tabs do
		local b = make("TextButton", {
			Name = "Tab" .. t.id, Text = t.name, Position = UDim2.fromOffset(16 + (i - 1) * (tabW + 6), 50), Size = UDim2.fromOffset(tabW, 30),
			ZIndex = 5, AutoButtonColor = false,
		}, window) :: TextButton
		WindowKit.Chunky(b, WindowKit.BUTTON.Walnut, 15, 8)
		b.Activated:Connect(function()
			if tab ~= t.id then
				tab = t.id
				ui.List.CanvasPosition = Vector2.zero
				render()
			end
		end)
		tabButtons[t.id] = b
	end

	local list = make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(16, 90), Size = UDim2.new(1, -24, 1, -102),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = GOLD, ZIndex = 4,
	}, window)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2) }, list)
	ui.List = list

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
end

function AchievementsController.Open()
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, AchievementsController) -- one window at a time
	;(gui :: ScreenGui).Enabled = true
	render()
end

-- ===== unlock toasts =====

-- Compares what is unlocked now with last time; a toast for each new one. The first look (joining) only remembers.
local function checkUnlocks()
	checkQueued = false
	local stats = ClientState.Get("stats")
	if stats == nil then
		return -- no data yet
	end
	local now = Achievements.UnlockedSet(myData())
	local before = known
	known = now
	if before == nil then
		return
	end
	for _, def in AchievementConfig.List do
		if now[def.id] and not before[def.id] then
			log("unlocked", def.id)
			local hud = others.HudController
			if hud and hud.Notify then
				hud.Notify("LevelUp", `🏆 Achievement: {def.name}! New title: {def.title}`)
			end
		end
	end
	render()
end

-- stats.earned changes on every sale: look at most twice a second
local function queueCheck()
	if not checkQueued then
		checkQueued = true
		task.delay(0.5, checkUnlocks)
	end
end

-- The Menu cell: HUD.LeftButtons.Achievements; HudLayoutController turns it into a Menu cell (CELLS.Achievements).
local function addHudButton()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 15)
	local column = hud and hud:WaitForChild("LeftButtons", 15)
	if column == nil then
		warn("[AchievementsController] HUD.LeftButtons not found: no Achievements button")
		return
	end
	if column:FindFirstChild("Achievements") then
		return
	end
	local b = make("ImageButton", { Name = "Achievements", Image = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 58) }, column)
	b.Activated:Connect(function()
		if AchievementsController.IsOpen() then
			AchievementsController.Close()
		else
			AchievementsController.Open()
		end
	end)
end

function AchievementsController.Init(controllers)
	others = controllers
end

function AchievementsController.Start()
	checkUnlocks() -- remember what is already earned (no toasts for those)
	for _, key in { "stats", "collection" } do
		ClientState.OnChanged(key, queueCheck)
	end
	ClientState.OnChanged("titleChoice", function()
		render()
	end)
	task.spawn(addHudButton)
	local done, total = Achievements.Count(myData())
	log(`ready: {done} / {total} earned`)
end

return AchievementsController
