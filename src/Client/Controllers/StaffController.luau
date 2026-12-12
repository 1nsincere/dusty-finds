-- StaffController.luau
-- Purpose: the Staff window (docs/17), opened from the HUD button: who is working now (shifts left, how far this shift is) and the staff
-- I bought, each with an Equip button. An equipped one works until the shift ends: there is no way to take them off.
-- Nothing is sold here: new staff sit at a jeepney stop (StaffStop, started here). The footer says which one and its Show me button
-- puts a pin on it (StaffGuide); a red dot on the HUD button = new staff you have not looked at yet.
-- The server decides everything: this window only fires RequestEquipStaff(id). Also starts StaffNpcs (the working staff in every shop).
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: StaffStop, StaffGuide, StaffLook, StaffNpcs, Config.Staff, Config.UiSkin, Remotes, ClientState, HudSkinController, WindowKit, HudKit, OneWindow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Staff = require(Shared.Config:WaitForChild("Staff"))
local Skin = require(Shared.Config:WaitForChild("UiSkin"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow"))
local StaffGuide = require(script.Parent.Parent:WaitForChild("StaffGuide"))
local StaffLook = require(script.Parent.Parent:WaitForChild("StaffLook"))
local StaffStop = require(script.Parent.Parent:WaitForChild("StaffStop"))

local StaffController = {}
local DEBUG = game:GetService("RunService"):IsStudio()
local C = Skin.COLORS
local others: { [string]: any } = {}
local gui: ScreenGui
local ownedHolder: Frame
local workingHolder: Frame
local countLabel: TextLabel
local footer: TextLabel
local showMe: TextButton
local dot: Frame? = nil -- on the HUD Staff button
local seenStock: any = nil -- the stock the player already knows about (this session)

local make = HudKit.make

local RARITY_COLOR = StaffLook.COLOR
local ROLE_KEY = { Restorer = "restorer", Merchandiser = "merchandiser" }

local function log(...)
	if DEBUG then
		print("[StaffController]", ...)
	end
end

local function clear(holder: Instance)
	for _, child in holder:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function card(parent: Instance, order: number, height: number): Frame
	local f = make("Frame", { Name = "Card" .. order, LayoutOrder = order, BackgroundColor3 = C.walnutLight, Size = UDim2.new(1, 0, 0, height) }, parent)
	WindowKit.Card(f, C.walnutLight, 14)
	return f
end

local function label(parent: Instance, name: string, text: string, color: Color3, size: number, font: any, position: UDim2, box: UDim2): TextLabel
	return make("TextLabel", {
		Name = name, BackgroundTransparency = 1, Position = position, Size = box, FontFace = font, Text = text, TextColor3 = color, TextSize = size,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local bars: { [string]: { fill: Frame, text: TextLabel } } = {} -- the running shifts, updated without rebuilding the cards
local drawn = "" -- what the cards show now

-- How far the shift is (the clock is saved every ~30 s).
local function updateBars()
	for role, bar in bars do
		local seconds = tonumber(ClientState.Get("staff." .. ROLE_KEY[role] .. ".secondsIntoShift")) or 0
		local part = math.clamp(seconds / Staff.ShiftSeconds, 0, 1)
		bar.fill.Size = UDim2.fromScale(math.max(part, 0.04), 1)
		bar.text.Text = `{math.max(1, math.ceil((1 - part) * Staff.ShiftSeconds / 60))} min to go`
	end
end

-- One of the two job slots at the top: who works there, or an empty place.
local function drawSlot(order: number, role: string, data: any)
	local f = card(workingHolder, order, 96)
	f.Size = UDim2.new(0.5, -5, 0, 96)
	if data == nil then
		local empty = make("Frame", { Name = "Empty", BackgroundColor3 = C.ink, BackgroundTransparency = 0.5, Position = UDim2.fromOffset(11, 11), Size = UDim2.fromOffset(74, 74) }, f)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, empty)
		make("TextLabel", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = StaffLook.ICON[role], TextSize = 34, TextTransparency = 0.35 }, empty)
		label(f, "Role", string.upper(role), C.textDim, 19, Skin.FONT_TITLE, UDim2.fromOffset(96, 14), UDim2.new(1, -102, 0, 24))
		label(f, "State", "Nobody working. Equip one below.", C.textDim, 15, Skin.FONT_TEXT, UDim2.fromOffset(96, 40), UDim2.new(1, -102, 0, 38))
		return
	end
	StaffLook.Portrait(f, role, data.rarity, 74, UDim2.fromOffset(11, 11))
	label(f, "Role", string.upper(role), C.text, 19, Skin.FONT_TITLE, UDim2.fromOffset(96, 8), UDim2.new(1, -102, 0, 22))
	label(f, "Rarity", string.upper(data.rarity), RARITY_COLOR[data.rarity], 14, Skin.FONT_TITLE, UDim2.fromOffset(96, 29), UDim2.new(1, -102, 0, 16))
	StaffLook.ShiftDots(f, tonumber(data.shiftsLeft) or 0, UDim2.fromOffset(96, 47))
	local back = make("Frame", { Name = "Bar", BackgroundColor3 = C.ink, BorderSizePixel = 0, Position = UDim2.fromOffset(96, 72), Size = UDim2.new(1, -182, 0, 9) }, f)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, back)
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = C.good, BorderSizePixel = 0, Size = UDim2.fromScale(0.04, 1) }, back)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	local text = label(f, "Time", "", C.textDim, 13, Skin.FONT_TEXT, UDim2.new(1, -82, 0, 68), UDim2.fromOffset(78, 17))
	bars[role] = { fill = fill, text = text }
end

local function drawOwned(order: number, id: string, data: any, busy: boolean)
	local f = card(ownedHolder, order, 100)
	StaffLook.Portrait(f, data.role, data.rarity, 78, UDim2.fromOffset(11, 11))
	label(f, "Role", string.upper(data.role), C.text, 20, Skin.FONT_TITLE, UDim2.fromOffset(101, 8), UDim2.fromOffset(150, 24))
	label(f, "Rarity", string.upper(data.rarity), RARITY_COLOR[data.rarity], 15, Skin.FONT_TITLE, UDim2.fromOffset(101, 30), UDim2.fromOffset(86, 18))
	StaffLook.ShiftDots(f, tonumber(data.shiftsLeft) or 0, UDim2.fromOffset(190, 31))
	StaffLook.Chips(f, data.role, data.rarity, UDim2.fromOffset(101, 60), UDim2.new(1, -109, 0, 24))
	local equip = make("TextButton", {
		Name = "Equip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 11), Size = UDim2.fromOffset(112, 40),
		FontFace = Skin.FONT_TITLE, Text = if busy then "Role busy" else "Equip", TextSize = 19, AutoButtonColor = false,
	}, f)
	WindowKit.Chunky(equip, if busy then WindowKit.BUTTON.Disabled else WindowKit.BUTTON.Gold, 19)
	equip.Activated:Connect(function()
		if not busy then
			Remotes.RequestEquipStaff:FireServer(id)
		end
	end)
end

-- Redraws the cards when somebody was bought, equipped or went home; between that only the bars move.
local function refresh()
	if gui == nil then
		return
	end
	local stop, left = StaffStop.Where()
	if gui.Enabled then
		seenStock = workspace:GetAttribute("StaffStockId")
	end
	if dot then
		dot.Visible = stop ~= nil and seenStock ~= workspace:GetAttribute("StaffStockId")
	end
	if stop == nil and StaffGuide.IsOn() then
		StaffGuide.Hide()
	end
	if not gui.Enabled then
		return -- Open() draws the rest
	end
	local working = {}
	local count, key = 0, ""
	for role, roleKey in ROLE_KEY do
		local data = ClientState.Get("staff." .. roleKey)
		if type(data) == "table" and RARITY_COLOR[data.rarity] then
			working[role] = data
			count += 1
		end
	end
	for _, role in { "Restorer", "Merchandiser" } do
		local data = working[role]
		key ..= if data then `{data.rarity}{data.shiftsLeft};` else "-;"
	end
	-- the staff I bought: best first, then by role, the one with fewer shifts left first
	local list = {}
	for id, data in ClientState.Get("staff.owned") or {} do
		if type(data) == "table" and ROLE_KEY[data.role] and RARITY_COLOR[data.rarity] then
			table.insert(list, { id = id, data = data })
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = table.find(Staff.Rarities, a.data.rarity) or 0, table.find(Staff.Rarities, b.data.rarity) or 0
		if ra ~= rb then
			return ra > rb
		elseif a.data.role ~= b.data.role then
			return a.data.role > b.data.role
		elseif a.data.shiftsLeft ~= b.data.shiftsLeft then
			return (tonumber(a.data.shiftsLeft) or 0) < (tonumber(b.data.shiftsLeft) or 0)
		end
		return a.id < b.id
	end)
	for _, entry in list do
		key ..= entry.id .. tostring(entry.data.shiftsLeft) .. ";"
	end

	showMe.Visible = stop ~= nil
	showMe.Text = if StaffGuide.IsOn() then "Hide pin" else "Show me"
	footer.Text = if stop then `🧳 {left} for hire at the {stop} jeepney stop` else "New staff arrive at a jeepney stop on some nights"
	countLabel.Text = `{count + #list} / {Staff.MaxOwned}`
	if key ~= drawn then
		drawn = key
		table.clear(bars)
		clear(workingHolder)
		for order, role in { "Restorer", "Merchandiser" } do
			drawSlot(order, role, working[role])
		end
		clear(ownedHolder)
		for order, entry in list do
			drawOwned(order, entry.id, entry.data, working[entry.data.role] ~= nil)
		end
		if #list == 0 then
			local f = card(ownedHolder, 1, 64)
			label(f, "Empty", "No staff waiting. Hire some at a jeepney stop!", C.textDim, 17, Skin.FONT_TEXT, UDim2.fromOffset(16, 0), UDim2.new(1, -32, 1, 0))
		end
	end
	updateBars()
end

local function build()
	gui = make("ScreenGui", { Name = "Staff", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true, Enabled = false })
	local width, height = 600, 430 -- the lists scroll, so a phone-height window still shows everything (WindowKit.Fit scales it)
	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = C.walnut,
	}, gui)
	make("UISizeConstraint", { MaxSize = Vector2.new(width, height) }, window)
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -170, 0, 36),
		FontFace = Skin.FONT_TITLE, Text = "STAFF", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	countLabel = make("TextLabel", {
		Name = "Count", AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.new(1, -70, 0, 14), Size = UDim2.fromOffset(120, 28),
		FontFace = Skin.FONT_TITLE, Text = "", TextColor3 = C.text, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = C.panelTop, FontFace = Skin.FONT_TEXT, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(function()
		StaffController.Close()
	end)
	WindowKit.Shell(window, { art = "Invite", color = Color3.fromRGB(145, 104, 255) })
	WindowKit.Fit(window, height)

	local scroll = make("ScrollingFrame", {
		Name = "Scroll", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 58), Size = UDim2.new(1, -32, 1, -108),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0,
	}, window)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	local function heading(text: string, order: number)
		make("TextLabel", {
			Name = "Heading" .. order, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24),
			FontFace = Skin.FONT_TITLE, Text = text, TextColor3 = C.accent, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
		}, scroll)
	end
	-- room for the cards' outlines and the scrollbar (the ScrollingFrame cuts off anything past its edge)
	make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 6) }, scroll)
	heading("WORKING NOW", 1)
	workingHolder = make("Frame", { Name = "Working", LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, workingHolder)
	heading("MY STAFF", 3)
	ownedHolder = make("Frame", { Name = "Owned", LayoutOrder = 4, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, ownedHolder)

	footer = make("TextLabel", {
		Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -10), Size = UDim2.new(1, -170, 0, 36),
		FontFace = Skin.FONT_TEXT, TextColor3 = C.text, TextSize = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "",
	}, window)
	showMe = make("TextButton", {
		Name = "ShowMe", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -12), Size = UDim2.fromOffset(118, 34), FontFace = Skin.FONT_TITLE, Text = "Show me",
		TextSize = 18, AutoButtonColor = false,
	}, window)
	WindowKit.Chunky(showMe, WindowKit.BUTTON.Primary, 18)
	showMe.Activated:Connect(function()
		if StaffGuide.IsOn() then
			StaffGuide.Hide()
		else
			StaffGuide.Show()
			StaffController.Close() -- out of the way, the pin is on the screen
		end
	end)
	StaffGuide.OnChanged(refresh)
	StaffStop.OnSeen(function()
		seenStock = workspace:GetAttribute("StaffStockId")
		refresh()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function StaffController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function StaffController.Close()
	if gui then
		gui.Enabled = false
	end
end

function StaffController.Open()
	if gui == nil then
		return
	end
	OneWindow.CloseOthers(others, StaffController)
	gui.Enabled = true
	refresh()
end

function StaffController.Init(controllers)
	others = controllers
end

function StaffController.Start()
	if not Staff.Enabled then
		return
	end
	build()
	refresh()
	-- the staff NPCs in every shop (Restorer at the bench, Merchandiser by the shelf), drawn from plot attributes
	task.spawn(require(script.Parent.Parent:WaitForChild("StaffNpcs")).Start, others.SoundController)
	task.spawn(StaffStop.Start)
	ClientState.OnChanged("staff", refresh)
	workspace:GetAttributeChangedSignal("StaffStockId"):Connect(refresh)
	task.spawn(function()
		local skin = others.HudSkinController
		local button = skin and skin.HudButton("Staff", Skin.ICONS.Visit)
		if button then
			-- the same red dot as on the Menu tile
			local mark = make("Frame", {
				Name = "StaffDot", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(235, 64, 52), BorderSizePixel = 0, Position = UDim2.new(1, -6, 0, 6),
				Size = UDim2.fromOffset(16, 16), Visible = false, ZIndex = 20,
			}, button)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, mark)
			make("UIStroke", { Color = C.ink, Thickness = 2 }, mark)
			dot = mark
			refresh()
			button.Activated:Connect(function()
				if StaffController.IsOpen() then
					StaffController.Close()
				else
					StaffController.Open()
				end
			end)
		end
		log("ready")
	end)
end

return StaffController
