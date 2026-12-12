-- StaffController.luau
-- Purpose: the Staff window (docs/17), opened from the HUD button: who is working now (shifts left, how far this shift is) and the staff
-- I bought, each with an Equip button. An equipped one works until the shift ends: there is no way to take them off.
-- Nothing is sold here: new staff sit at a jeepney stop (StaffStop, started here); the footer says which one.
-- The server decides everything: this window only fires RequestEquipStaff(id). Also starts StaffNpcs (the working staff in every shop).
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: StaffStop, StaffLook, StaffNpcs, Shared.StaffRules, Config.Staff, Config.UiSkin, Remotes, ClientState, HudSkinController, WindowKit, HudKit, OneWindow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Staff = require(Shared.Config:WaitForChild("Staff"))
local StaffRules = require(Shared:WaitForChild("StaffRules"))
local Skin = require(Shared.Config:WaitForChild("UiSkin"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow"))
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

local make = HudKit.make

local RARITY_COLOR = StaffLook.COLOR
local ROLE_KEY = { Restorer = "restorer", Merchandiser = "merchandiser" }

local function log(...)
	if DEBUG then
		print("[StaffController]", ...)
	end
end

-- One line saying what this staff does, built from Config.Staff so the numbers can never disagree with the server.
local function describe(role: string, rarity: string): string
	if role == "Restorer" then
		local range = StaffRules.accuracyRange(rarity, "Common")
		local best = "Common"
		for _, name in { "Uncommon", "Rare", "Epic", "Legendary" } do
			if StaffRules.canRestore(rarity, name) then
				best = name
			end
		end
		return `Restores dirty items up to {best}. About {range[1]}-{range[2]}% on Common ones. You get half the XP.`
	end
	local def = Staff.Merchandiser[rarity]
	return `Refills an empty shelf spot in about {def.delay} s with items up to {def.maxRarity}. Sales earn +{math.floor(def.saleBonus * 100 + 0.5)}%.`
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

local function badge(parent: Instance, rarity: string)
	local b = make("TextLabel", {
		Name = "Rarity", BackgroundColor3 = RARITY_COLOR[rarity], Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(86, 22),
		FontFace = Skin.FONT_TITLE, Text = string.upper(rarity), TextColor3 = C.ink, TextScaled = true,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, b)
end

local function emptyLine(parent: Instance, text: string)
	make("TextLabel", {
		Name = "Empty", LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), FontFace = Skin.FONT_TEXT, Text = text,
		TextColor3 = C.textDim, TextSize = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function title(parent: Instance, role: string)
	make("TextLabel", {
		Name = "Role", BackgroundTransparency = 1, Position = UDim2.fromOffset(106, 8), Size = UDim2.new(1, -250, 0, 24),
		FontFace = Skin.FONT_TITLE, Text = string.upper(role), TextColor3 = C.text, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function shifts(n: number): string
	return `{n} shift{if n == 1 then "" else "s"} left`
end

local function refresh()
	if gui == nil then
		return
	end
	-- who is working now
	local working = {}
	local count = 0
	clear(workingHolder)
	for order, role in { "Restorer", "Merchandiser" } do
		local data = ClientState.Get("staff." .. ROLE_KEY[role])
		if type(data) == "table" and data.rarity and data.rarity ~= "" then
			working[role] = true
			count += 1
			local f = card(workingHolder, order, 78)
			badge(f, data.rarity)
			title(f, role)
			local pct = math.clamp((tonumber(data.secondsIntoShift) or 0) / Staff.ShiftSeconds, 0, 1)
			local minutes = math.max(1, math.ceil((1 - pct) * Staff.ShiftSeconds / 60))
			make("TextLabel", {
				Name = "Shifts", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -150, 0, 22),
				FontFace = Skin.FONT_TEXT, Text = `{shifts(tonumber(data.shiftsLeft) or 0)} · this one ends in {minutes} min`,
				TextColor3 = C.textDim, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
			}, f)
			local bar = make("Frame", { Name = "Bar", BackgroundColor3 = C.ink, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 62), Size = UDim2.new(1, -160, 0, 8) }, f)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
			local fill = make("Frame", { Name = "Fill", BackgroundColor3 = C.money, BorderSizePixel = 0, Size = UDim2.fromScale(math.max(pct, 0.02), 1) }, bar)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
			make("TextLabel", {
				Name = "State", AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(120, 30),
				FontFace = Skin.FONT_TITLE, Text = "WORKING", TextColor3 = C.money, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right,
			}, f)
		end
	end
	if count == 0 then
		emptyLine(workingHolder, "Nobody is working right now.")
	end

	-- the staff I bought, best first
	clear(ownedHolder)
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
		end
		return a.id < b.id
	end)
	for order, entry in list do
		local data = entry.data
		local f = card(ownedHolder, order, 104)
		badge(f, data.rarity)
		title(f, data.role)
		make("TextLabel", {
			Name = "What", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -156, 0, 64),
			FontFace = Skin.FONT_TEXT, Text = `{shifts(tonumber(data.shiftsLeft) or 0)} · {describe(data.role, data.rarity)}`, TextColor3 = C.textDim, TextSize = 16,
			TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		}, f)
		local busy = working[data.role] == true
		local equip = make("TextButton", {
			Name = "Equip", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(120, 46),
			FontFace = Skin.FONT_TITLE, Text = if busy then "Role busy" else "Equip", TextSize = 20, AutoButtonColor = false,
		}, f)
		WindowKit.Chunky(equip, if busy then WindowKit.BUTTON.Disabled else WindowKit.BUTTON.Gold, 20)
		equip.Activated:Connect(function()
			if not busy then
				Remotes.RequestEquipStaff:FireServer(entry.id)
			end
		end)
	end
	if #list == 0 then
		emptyLine(ownedHolder, "No staff waiting. Hire some at a jeepney stop!")
	end
	countLabel.Text = `{count + #list} / {Staff.MaxOwned}`

	local stop, left = StaffStop.Where()
	footer.Text = if stop then `🧳 {left} for hire on the bench at the {stop} jeepney stop.` else "New staff arrive at a jeepney stop on some nights."
end

local function build()
	gui = make("ScreenGui", { Name = "Staff", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true, Enabled = false })
	local width, height = 560, 420 -- the lists scroll, so a phone-height window still shows everything (WindowKit.Fit scales it)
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
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, workingHolder)
	heading("MY STAFF", 3)
	ownedHolder = make("Frame", { Name = "Owned", LayoutOrder = 4, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, ownedHolder)

	footer = make("TextLabel", {
		Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -32, 0, 34),
		FontFace = Skin.FONT_TEXT, TextColor3 = C.textDim, TextSize = 15, TextWrapped = true,
		Text = "",
	}, window)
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
	refresh()
	gui.Enabled = true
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
	task.spawn(StaffStop.Start, describe)
	ClientState.OnChanged("staff", refresh)
	workspace:GetAttributeChangedSignal("StaffStockId"):Connect(refresh)
	task.spawn(function()
		local skin = others.HudSkinController
		local button = skin and skin.HudButton("Staff", Skin.ICONS.Visit)
		if button then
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
