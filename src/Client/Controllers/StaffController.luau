-- StaffController.luau
-- Purpose: the Staff window (docs/17). Opened from a HUD button. Top: today's Hiring Board (3 candidates, price and what they do
-- shown BEFORE hiring, Hire button). Bottom: my hired Restorer and Merchandiser (rarity, shifts left, Let go button).
-- The server decides everything: this window only draws the board (Shared.StaffRules.board, the same function the server uses)
-- and fires RequestHireStaff(slot) / RequestFireStaff(role). Nothing the window shows can change a price or a result.
-- Also starts StaffNpcs (the hired staff as NPCs in every shop).
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: Shared.StaffRules, Config.Staff, Config.UiSkin, Remotes, ClientState, HudSkinController, WindowKit, HudKit, OneWindow.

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

local StaffController = {}
local DEBUG = game:GetService("RunService"):IsStudio()
local C = Skin.COLORS
local others: { [string]: any } = {}
local gui: ScreenGui
local boardHolder: Frame
local hiredHolder: Frame
local cashLabel: TextLabel

local make = HudKit.make

local RARITY_COLOR = {
	Common = Color3.fromRGB(214, 190, 160),
	Rare = Color3.fromRGB(63, 167, 255),
	Epic = Color3.fromRGB(145, 104, 255),
	Legendary = Color3.fromRGB(255, 200, 58),
}
local ROLE_ART = { Restorer = "Upgrades", Merchandiser = "Inventory" }
local ROLE_KEY = { Restorer = "restorer", Merchandiser = "merchandiser" }

local function log(...)
	if DEBUG then
		print("[StaffController]", ...)
	end
end

local function money(n: number): string
	return "$" .. string.format("%d", n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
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
		return `Restores dirty items up to {best} for you. About {range[1]}-{range[2]}% on Common ones. Half the XP.`
	end
	local def = Staff.Merchandiser[rarity]
	return `Refills an empty shelf spot after {def.delay} s with a restored item up to {def.maxRarity}. Sales earn +{math.floor(def.saleBonus * 100 + 0.5)}%.`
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

local function refresh()
	if gui == nil then
		return
	end
	local level = tonumber(ClientState.Get("level")) or 1
	local cash = tonumber(ClientState.Get("cash")) or 0
	cashLabel.Text = money(cash)

	-- hired staff first, so the board knows which roles are taken
	local taken = {}
	clear(hiredHolder)
	local any = false
	for order, role in { "Restorer", "Merchandiser" } do
		local data = ClientState.Get("staff." .. ROLE_KEY[role])
		if type(data) == "table" and data.rarity and data.rarity ~= "" then
			any = true
			taken[role] = true
			local f = card(hiredHolder, order, 62)
			badge(f, data.rarity)
			make("TextLabel", {
				Name = "Role", BackgroundTransparency = 1, Position = UDim2.fromOffset(106, 8), Size = UDim2.new(1, -230, 0, 24),
				FontFace = Skin.FONT_TITLE, Text = string.upper(role), TextColor3 = C.text, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
			}, f)
			local left = tonumber(data.shiftsLeft) or 0
			local pct = math.clamp((tonumber(data.secondsIntoShift) or 0) / Staff.ShiftSeconds, 0, 1)
			make("TextLabel", {
				Name = "Shifts", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -140, 0, 18),
				FontFace = Skin.FONT_BODY, Text = `{left} shift{if left == 1 then "" else "s"} left · this shift {math.floor(pct * 100)}% (only counts while you are online)`,
				TextColor3 = C.textDim, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
			}, f)
			local fire = make("TextButton", {
				Name = "Fire", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(96, 36),
				BackgroundColor3 = C.panelTop, FontFace = Skin.FONT_TEXT, Text = "Let go", TextColor3 = C.text, TextSize = 14,
			}, f)
			WindowKit.Button(fire, true)
			fire.Activated:Connect(function()
				Remotes.RequestFireStaff:FireServer(role)
			end)
		end
	end
	if not any then
		make("TextLabel", {
			Name = "Empty", LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28),
			FontFace = Skin.FONT_BODY, Text = "Nobody hired yet. Pick someone from today's board.", TextColor3 = C.textDim, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, hiredHolder)
	end

	-- today's board
	clear(boardHolder)
	for _, c in StaffRules.board(StaffRules.today(), level) do
		local f = card(boardHolder, c.slot, 92)
		badge(f, c.rarity)
		make("TextLabel", {
			Name = "Role", BackgroundTransparency = 1, Position = UDim2.fromOffset(106, 8), Size = UDim2.new(1, -250, 0, 24),
			FontFace = Skin.FONT_TITLE, Text = string.upper(c.role), TextColor3 = C.text, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
		}, f)
		make("TextLabel", {
			Name = "What", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -150, 0, 46),
			FontFace = Skin.FONT_BODY, Text = describe(c.role, c.rarity), TextColor3 = C.textDim, TextSize = 12, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		}, f)
		local busy = taken[c.role] == true
		local poor = cash < c.price
		local hire = make("TextButton", {
			Name = "Hire", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(120, 44),
			BackgroundColor3 = C.accent, FontFace = Skin.FONT_TITLE, TextColor3 = C.ink, TextSize = 16, AutoButtonColor = false,
			Text = if busy then "Hired" else money(c.price),
		}, f)
		WindowKit.Button(hire, true)
		hire.TextColor3 = C.ink
		hire.BackgroundTransparency = if busy or poor then 0.55 else 0
		hire.Activated:Connect(function()
			if busy then
				return
			end
			Remotes.RequestHireStaff:FireServer(c.slot)
		end)
	end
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
	cashLabel = make("TextLabel", {
		Name = "Cash", AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.new(1, -60, 0, 12), Size = UDim2.fromOffset(100, 28),
		FontFace = Skin.FONT_TITLE, Text = "", TextColor3 = C.money, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = C.panelTop, FontFace = Skin.FONT_TEXT, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(function()
		StaffController.Close()
	end)
	WindowKit.Shell(window, { art = "Visit", color = Color3.fromRGB(255, 138, 61) })
	WindowKit.Fit(window, height)

	local scroll = make("ScrollingFrame", {
		Name = "Scroll", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 58), Size = UDim2.new(1, -32, 1, -100),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0,
	}, window)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	local function heading(text: string, order: number)
		make("TextLabel", {
			Name = "Heading" .. order, LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24),
			FontFace = Skin.FONT_TITLE, Text = text, TextColor3 = C.accent, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
		}, scroll)
	end
	heading("YOUR STAFF", 1)
	hiredHolder = make("Frame", { Name = "Hired", LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, hiredHolder)
	heading("TODAY'S HIRING BOARD", 3)
	boardHolder = make("Frame", { Name = "Board", LayoutOrder = 4, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, boardHolder)

	make("TextLabel", {
		Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -32, 0, 28),
		FontFace = Skin.FONT_BODY, TextColor3 = C.textDim, TextSize = 12, TextWrapped = true,
		Text = `A hire works {Staff.ShiftsPerHire} shifts of {Staff.ShiftSeconds // 60} minutes online, then leaves. The board changes every day. Cash only.`,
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
	ClientState.OnChanged("staff", refresh)
	ClientState.OnChanged("cash", function()
		if StaffController.IsOpen() then
			refresh()
		end
	end)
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
