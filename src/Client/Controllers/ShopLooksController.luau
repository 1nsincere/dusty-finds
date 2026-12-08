-- ShopLooksController.luau (StarterPlayerScripts.Client.Controllers.ShopLooksController)
-- Purpose: ONE "Shop Looks" window for both warehouse counters (docs/23 follow-up, Ace + Sean OK 2026-12-08): tabs My Looks, Themes,
-- Pieces, Colours. Themes are big picture cards grouped Free / Coins / Premium / Collector Sets, each with ONE button, and a big
-- showcase that repaints itself when you tap a card. Pieces and Colours open the existing Skins Stall / Paint Bar windows on the right
-- tab (their stock, voucher and colour logic stays where it is). Colours mean the same everywhere: green free, gold coins, purple Robux.
-- Owner: Dev 1 (Ace) for Dev 3 (Sean). Depends on: Config.Themes / Paints / Monetization / UiSkin, Remotes (RequestBuyTheme,
-- RequestApplyTheme, RequestPurchasePass: the same calls as the Paint Bar and the Collector's Corner), ClientState, OneWindow,
-- PreviewController (Try), SkinShopController + PaintShopController (Pieces / Colours). The server checks every request.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Themes = require(Config:WaitForChild("Themes"))
local Paints = require(Config:WaitForChild("Paints"))
local Monetization = require(Config:WaitForChild("Monetization"))
local UiSkin = require(Config:WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local ShopLooksController = {}
local DEBUG = RunService:IsStudio()

local player = Players.LocalPlayer
local others: { [string]: any } = {}

-- the one colour language of the window
local C = {
	free = Color3.fromRGB(63, 170, 108),
	coin = Color3.fromRGB(240, 178, 58),
	robux = Color3.fromRGB(128, 84, 222),
	use = Color3.fromRGB(255, 241, 214),
	dim = Color3.fromRGB(120, 100, 84),
	card = Color3.fromRGB(74, 52, 38),
	cardEdge = Color3.fromRGB(120, 88, 64),
	gold = UiSkin.COLORS.accent,
	ink = Color3.fromRGB(43, 27, 20),
	cream = UiSkin.COLORS.text,
	textDim = UiSkin.COLORS.textDim,
	sky = Color3.fromRGB(176, 214, 232),
}

local TABS = {
	{ key = "Mine", icon = "⭐", label = "My Looks" },
	{ key = "Themes", icon = "🏠", label = "Themes" },
	{ key = "Pieces", icon = "🪑", label = "Pieces" },
	{ key = "Colours", icon = "🎨", label = "Colours" },
}
local COUNTERS = { "PaintCounter", "SkinStall" } -- the window closes when you walk away from the one you opened it at

local gui: ScreenGui? = nil
local scroll: ScrollingFrame? = nil
local tabButtons: { [string]: TextButton } = {}
local tab = "Themes"
local at: string? = nil -- "PaintCounter" | "SkinStall" | nil
local selected: any = nil -- the theme shown in the showcase
local showMoreColours = false
local showcase: any = nil -- { shop, name, note, pill, action, try }
local cards: { [string]: Frame } = {}
local lastInUse: string? = nil

local function log(...)
	if DEBUG then
		print("[ShopLooksController]", ...)
	end
end

-- ===== small building blocks =====

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function frame(parent: Instance, name: string, color: Color3?, size: UDim2, position: UDim2?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = position or UDim2.new()
	if color then
		f.BackgroundColor3 = color
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, value: string, size: UDim2, position: UDim2?, color: Color3?, title: boolean?, align: Enum.TextXAlignment?, maxText: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position or UDim2.new()
	l.TextScaled = true
	l.TextWrapped = true
	l.FontFace = if title then UiSkin.FONT_TITLE else UiSkin.FONT_TEXT
	l.TextColor3 = color or C.cream
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Text = value
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxText or 18
	limit.Parent = l
	return l
end

-- a chunky game button: coloured face, darker lip, pops a little when pressed
local function bigButton(parent: Instance, name: string, text: string, color: Color3, size: UDim2, position: UDim2?, onClick: (() -> ())?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Position = position or UDim2.new()
	b.BackgroundColor3 = color
	b.AutoButtonColor = onClick ~= nil
	b.Text = text
	b.TextScaled = true
	b.FontFace = UiSkin.FONT_TITLE
	local light = (color.R * 0.3 + color.G * 0.59 + color.B * 0.11) > 0.62
	b.TextColor3 = if light then C.ink else Color3.new(1, 1, 1)
	b.Parent = parent
	corner(b, 10)
	stroke(b, color:Lerp(Color3.new(0, 0, 0), 0.45), 2)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205))
	grad.Rotation = 90
	grad.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.18, 0), UDim.new(0.18, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = b
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.Parent = b
	if onClick then
		b.Activated:Connect(function()
			local s = b:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			s.Parent = b
			s.Scale = 0.92
			TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			onClick()
		end)
	end
	return b
end

-- ===== theme facts =====

local function paintsState(): any
	local p = ClientState.Get("paints")
	return if type(p) == "table" then p else { owned = {}, wall = "", floor = "", trim = "", accent = "" }
end

local function slotColor(id: string?, slot: string): Color3
	local paint = if type(id) == "string" and id ~= "" then Paints.BY_ID[id] else nil
	return (paint or Paints.DEFAULTS[slot]).color
end

local function themeColors(theme: any): { [string]: Color3 }
	local out = {}
	for _, slot in Themes.SLOTS do
		out[slot] = slotColor(theme.looks[slot], slot)
	end
	return out
end

local function currentColors(): { [string]: Color3 }
	local s = paintsState()
	return { Wall = slotColor(s.wall, "Wall"), Floor = slotColor(s.floor, "Floor"), Trim = slotColor(s.trim, "Trim"), Accent = slotColor(s.accent, "Accent") }
end

local function setCount(theme: any): number
	local skins = ClientState.Get("skins")
	return Themes.setProgress(theme, if type(skins) == "table" and type(skins.owned) == "table" then skins.owned else {})
end

local function near(name: string): boolean
	local part = workspace:FindFirstChild(name)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if part and part:IsA("Model") then
		part = part.PrimaryPart or part:FindFirstChildWhichIsA("BasePart", true)
	end
	return part ~= nil and root ~= nil and (root.Position - (part :: BasePart).Position).Magnitude <= Paints.BuyMaxStuds
end

local function hint(text: string)
	local hud = others.HudController
	if hud and hud.Notify then
		hud.Notify("Info", text)
	end
end

-- What the ONE button of a theme says and does. Returns text, colour, action (nil = nothing to press), and a short "how" line.
local function action(theme: any): (string, Color3, (() -> ())?, string)
	local owned = paintsState().owned or {}
	if Themes.isInUse(theme, paintsState()) then
		return "Using ✓", C.dim, nil, "This is your shop now"
	end
	if Themes.ownsAll(theme, owned) then
		return "Use", C.use, function()
			Remotes.RequestApplyTheme:FireServer(theme.id)
		end, "Yours: use it any time"
	end
	local function atPaintBar(run: () -> ())
		return function()
			if near("PaintCounter") then
				run()
			else
				hint("🎨 Buy themes at the Paint Bar upstairs in the market. You can still tap Try!")
			end
		end
	end
	if theme.tier == "free" then
		return "Get free", C.free, atPaintBar(function()
			Remotes.RequestBuyTheme:FireServer(theme.id)
		end), "Free for everyone"
	elseif theme.tier == "cash" then
		local price, priceText = UiTheme.myPrice(Themes.price(theme, owned) or 0)
		local cash = ClientState.Get("cash") or 0
		return priceText, if cash >= price then C.coin else C.dim, atPaintBar(function()
			if cash < price then
				hint("Not enough coins yet. Sell a few more finds!")
				return
			end
			Remotes.RequestBuyTheme:FireServer(theme.id)
		end), "Buy with coins"
	elseif theme.tier == "skinset" then
		local have, need = setCount(theme), Themes.SET_PIECES_NEEDED
		if have >= need then
			return "Get free", C.free, atPaintBar(function()
				Remotes.RequestBuyTheme:FireServer(theme.id)
			end), `You own all {need} {theme.skinset} pieces!`
		end
		if have > 0 then
			local pass = Monetization.BY_PASS[theme.pass]
			if pass and pass.passId > 0 then
				return `{pass.price} R$`, C.robux, function()
					Remotes.RequestPurchasePass:FireServer(pass.id)
				end, `{have}/{need} pieces: collect all {need} to get it free`
			end
			return "Coming soon", C.dim, nil, `{have}/{need} pieces: collect all {need} to get it free`
		end
		return `🔒 0/{need}`, C.dim, nil, `Collect all {need} {theme.skinset} skins to unlock`
	end
	-- Robux theme pass: the SAME purchase as the Collector's Corner
	local pass = Monetization.BY_PASS[theme.pass]
	if pass and pass.passId > 0 then
		return `{pass.price} R$`, C.robux, function()
			Remotes.RequestPurchasePass:FireServer(pass.id)
		end, "Whole shop: colours, shelves, pedestal, counter + shop front"
	end
	return "Coming soon", C.dim, nil, "Whole shop: colours, shelves, pedestal, counter + shop front"
end

local function tryTheme(theme: any)
	local pv = others.PreviewController
	if not pv then
		return
	end
	local skinIds = {}
	if theme.tier == "skinset" then
		local pieces = Themes.setPieces(theme)
		for _, kind in Themes.SET_KINDS do
			local first = pieces[kind] and pieces[kind][1]
			if first then
				table.insert(skinIds, first)
			end
		end
	elseif theme.tier == "pass" then
		local pass = Monetization.BY_PASS[theme.pass]
		local grants = pass and pass.grants
		for _, id in if grants and grants.skins then grants.skins else {} do
			table.insert(skinIds, id)
		end
	end
	if pv.TryTheme(theme.name, Themes.paintIds(theme), skinIds) then
		ShopLooksController.Close()
	end
end

-- ===== the little shop picture (cards and showcase) =====
-- Wall, a window, a trim band, a plank floor, two shelves and a counter, all in the theme's own colours.

type ShopPic = { wall: Frame, floor: Frame, planks: { Frame }, trims: { GuiObject }, accents: { Frame }, frames: { UIStroke } }

local ITEM_DOTS = { Color3.fromRGB(232, 96, 86), Color3.fromRGB(86, 170, 232), Color3.fromRGB(250, 214, 92), Color3.fromRGB(120, 200, 120) }

local function drawShop(parent: Instance, colors: { [string]: Color3 }, big: boolean?): ShopPic
	local pic: ShopPic = { wall = nil :: any, floor = nil :: any, planks = {}, trims = {}, accents = {}, frames = {} }
	local box = frame(parent, "ShopPic", colors.Wall, UDim2.fromScale(1, 1))
	box.ClipsDescendants = true
	corner(box, if big then 14 else 8)
	pic.wall = box
	-- window with a sky, framed in trim
	local win = frame(box, "Window", C.sky, UDim2.fromScale(0.28, 0.32), UDim2.fromScale(0.36, 0.1))
	corner(win, 4)
	table.insert(pic.frames, stroke(win, colors.Trim, if big then 4 else 2))
	local mullion = frame(win, "Mullion", colors.Trim, UDim2.new(0, if big then 3 else 2, 1, 0), UDim2.fromScale(0.5, 0))
	mullion.AnchorPoint = Vector2.new(0.5, 0)
	table.insert(pic.trims, mullion)
	-- warm lamp
	local lamp = frame(box, "Lamp", Color3.fromRGB(255, 226, 140), UDim2.fromScale(0.07, 0.07), UDim2.fromScale(0.465, 0.0))
	lamp.SizeConstraint = Enum.SizeConstraint.RelativeYY
	corner(lamp, 99)
	-- floor and planks
	local floor = frame(box, "Floor", colors.Floor, UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0.66))
	pic.floor = floor
	for i = 1, 3 do
		local plank = frame(floor, "Plank" .. i, colors.Floor:Lerp(Color3.new(0, 0, 0), 0.18), UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, i * 0.26))
		table.insert(pic.planks, plank)
	end
	local trim = frame(box, "TrimBand", colors.Trim, UDim2.fromScale(1, 0.05), UDim2.fromScale(0, 0.62))
	table.insert(pic.trims, trim)
	-- two shelves with goods
	for side = 0, 1 do
		local shelf = frame(box, "Shelf" .. side, colors.Accent, UDim2.fromScale(0.22, 0.46), UDim2.fromScale(if side == 0 then 0.06 else 0.72, 0.28))
		corner(shelf, 3)
		table.insert(pic.accents, shelf)
		for row = 1, 2 do
			local board = frame(shelf, "Board" .. row, colors.Trim, UDim2.fromScale(0.9, 0.06), UDim2.fromScale(0.05, row * 0.38))
			table.insert(pic.trims, board)
			for k = 0, 2 do
				local dot = frame(shelf, "Item", ITEM_DOTS[(row + k + side) % #ITEM_DOTS + 1], UDim2.fromScale(0.2, 0.15), UDim2.fromScale(0.1 + k * 0.3, row * 0.38 - 0.15))
				corner(dot, 3)
			end
		end
	end
	-- the counter
	local counter = frame(box, "Counter", colors.Trim, UDim2.fromScale(0.3, 0.2), UDim2.fromScale(0.35, 0.6))
	corner(counter, 3)
	table.insert(pic.trims, counter)
	local top = frame(counter, "Top", colors.Accent, UDim2.fromScale(1.08, 0.22), UDim2.fromScale(-0.04, 0))
	corner(top, 2)
	table.insert(pic.accents, top)
	return pic
end

local function paintShop(pic: ShopPic, colors: { [string]: Color3 }, animate: boolean)
	local info = TweenInfo.new(if animate then 0.45 else 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function set(object: Instance, prop: string, value: Color3)
		if animate then
			TweenService:Create(object, info, { [prop] = value }):Play()
		else
			(object :: any)[prop] = value
		end
	end
	set(pic.wall, "BackgroundColor3", colors.Wall)
	set(pic.floor, "BackgroundColor3", colors.Floor)
	for _, p in pic.planks do
		set(p, "BackgroundColor3", colors.Floor:Lerp(Color3.new(0, 0, 0), 0.18))
	end
	for _, t in pic.trims do
		set(t, "BackgroundColor3", colors.Trim)
	end
	for _, a in pic.accents do
		set(a, "BackgroundColor3", colors.Accent)
	end
	for _, s in pic.frames do
		set(s, "Color", colors.Trim)
	end
end

-- a burst of confetti over the showcase picture (when a look is bought or used)
local function celebrate()
	if not showcase then
		return
	end
	local host = showcase.shopHolder :: Frame
	local colors = { C.gold, C.free, C.robux, Color3.fromRGB(255, 120, 150), Color3.fromRGB(110, 200, 255) }
	for i = 1, 26 do
		local bit = frame(host, "Confetti", colors[i % #colors + 1], UDim2.fromOffset(7, 11), UDim2.fromScale(0.5, 0.45))
		bit.ZIndex = 20
		bit.Rotation = math.random(0, 360)
		local angle = math.random() * math.pi * 2
		local dist = 0.25 + math.random() * 0.35
		TweenService:Create(bit, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + math.cos(angle) * dist, 0.45 + math.sin(angle) * dist * 0.8 + 0.15),
			Rotation = bit.Rotation + math.random(-200, 200),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(1, function()
			bit:Destroy()
		end)
	end
	local banner = label(host, "Yay", "✨ Looking good! ✨", UDim2.fromScale(0.9, 0.2), UDim2.fromScale(0.05, 0.02), C.gold, true, nil, 26)
	banner.ZIndex = 21
	local s = Instance.new("UIScale")
	s.Scale = 0.4
	s.Parent = banner
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.6, function()
		banner:Destroy()
	end)
end

-- ===== the showcase (left side) =====

local TIER_PILL = {
	starter = { "Starter", C.free }, free = { "Free", C.free }, cash = { "Coins", C.coin },
	pass = { "Premium", C.robux }, skinset = { "Collector Set", C.robux },
}

local function showTheme(theme: any?, animate: boolean)
	if not showcase then
		return
	end
	selected = theme
	for id, card in cards do
		local s = card:FindFirstChild("Pick") :: UIStroke?
		if s then
			s.Transparency = if theme and id == theme.id then 0 else 1
		end
	end
	local sc = showcase
	if theme == nil then
		paintShop(sc.pic, currentColors(), animate)
		sc.name.Text = "Your shop right now"
		sc.note.Text = "Tap any look to see it here."
		sc.pill.Visible = false
		sc.action.Visible = false
		sc.try.Visible = false
		return
	end
	paintShop(sc.pic, themeColors(theme), animate)
	sc.name.Text = theme.name
	local text, color, run, how = action(theme)
	sc.note.Text = `{theme.note or ""}\n{how}`
	local pill = TIER_PILL[theme.tier] or TIER_PILL.cash
	sc.pill.Visible = true
	sc.pill.Text = pill[1]
	sc.pill.BackgroundColor3 = pill[2]
	sc.action.Visible = true
	sc.action.Text = text
	sc.action.BackgroundColor3 = color
	local edge = sc.action:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = color:Lerp(Color3.new(0, 0, 0), 0.45)
	end
	sc.action.TextColor3 = if (color.R * 0.3 + color.G * 0.59 + color.B * 0.11) > 0.62 then C.ink else Color3.new(1, 1, 1)
	sc.action.AutoButtonColor = run ~= nil
	sc.run = run
	sc.try.Visible = run ~= nil and #Themes.paintIds(theme) > 0
end

-- ===== the list (right side) =====

local function clearList()
	cards = {}
	for _, child in (scroll :: ScrollingFrame):GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function section(title: string, dot: Color3?): Frame
	local head = frame(scroll :: ScrollingFrame, "Head_" .. title, nil, UDim2.new(1, -8, 0, 30))
	head.LayoutOrder = nextOrder()
	if dot then
		local d = frame(head, "Dot", dot, UDim2.fromOffset(14, 14), UDim2.new(0, 2, 0.5, -7))
		corner(d, 99)
	end
	label(head, "Title", title, UDim2.new(1, -24, 1, -6), UDim2.fromOffset(if dot then 24 else 2, 3), C.cream, true, Enum.TextXAlignment.Left, 20)
	local grid = frame(scroll :: ScrollingFrame, "Grid_" .. title, nil, UDim2.new(1, -8, 0, 0))
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = nextOrder()
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(150, 156)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	return grid
end

local function themeCard(grid: Frame, theme: any)
	local card = frame(grid, "Theme_" .. theme.id, C.card, UDim2.new())
	card.LayoutOrder = nextOrder()
	corner(card, 12)
	stroke(card, C.cardEdge, 2)
	local pick = stroke(card, C.gold, 3, 1)
	pick.Name = "Pick"
	cards[theme.id] = card
	local picHolder = frame(card, "Pic", nil, UDim2.new(1, -12, 0, 78), UDim2.fromOffset(6, 6))
	drawShop(picHolder, themeColors(theme))
	local text, color, run = action(theme)
	if Themes.isInUse(theme, paintsState()) then
		local badge = label(picHolder, "Using", "USING", UDim2.fromOffset(54, 18), UDim2.fromOffset(4, 4), C.ink, true, nil, 13)
		badge.BackgroundTransparency = 0
		badge.BackgroundColor3 = C.gold
		corner(badge, 6)
		badge.ZIndex = 5
		stroke(card, C.gold, 2).Name = "UsingEdge"
	end
	label(card, "Name", theme.name, UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 88), C.cream, true, nil, 16)
	-- tapping the card shows it big on the left; the button does the thing
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.new(1, 0, 0, 110)
	tap.Parent = card
	tap.Activated:Connect(function()
		showTheme(theme, true)
	end)
	bigButton(card, "Action", text, color, UDim2.new(1, -16, 0, 36), UDim2.new(0, 8, 1, -42), function()
		showTheme(theme, true)
		if run then
			run()
		end
	end)
end

-- a wide tile that opens another window (Pieces / Colours / My Looks shortcuts)
local function tile(grid: Frame, icon: string, title: string, sub: string, color: Color3, onClick: () -> ())
	local t = Instance.new("TextButton")
	t.Name = "Tile_" .. title
	t.Text = ""
	t.BackgroundColor3 = C.card
	t.AutoButtonColor = true
	t.LayoutOrder = nextOrder()
	t.Parent = grid
	corner(t, 12)
	stroke(t, color, 2)
	local iconBg = frame(t, "Icon", color, UDim2.fromOffset(60, 60), UDim2.new(0.5, -30, 0, 10))
	corner(iconBg, 99)
	label(iconBg, "Emoji", icon, UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.1), nil, nil, nil, 34)
	label(t, "Title", title, UDim2.new(1, -12, 0, 22), UDim2.fromOffset(6, 76), C.cream, true, nil, 18)
	label(t, "Sub", sub, UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 100), C.textDim, false, nil, 13)
	t.Activated:Connect(onClick)
end

local function themesBy(filter: (any) -> boolean): { any }
	local out = {}
	for _, theme in Themes.LIST do
		if filter(theme) then
			table.insert(out, theme)
		end
	end
	return out
end

local function renderThemes()
	local free = section("Free", C.free)
	for _, theme in themesBy(function(t) return t.tier == "starter" or t.tier == "free" end) do
		themeCard(free, theme)
	end
	local coins = section("Buy with coins", C.coin)
	for _, theme in themesBy(function(t) return t.tier == "cash" and t.palette == nil end) do
		themeCard(coins, theme)
	end
	local premium = section("Premium: the whole shop", C.robux)
	for _, theme in themesBy(function(t) return t.tier == "pass" end) do
		themeCard(premium, theme)
	end
	local sets = section("Collector Sets: collect 3 skins, get it free", C.gold)
	for _, theme in themesBy(function(t) return t.tier == "skinset" end) do
		themeCard(sets, theme)
	end
	-- the 21 colour-family mixes stay folded so the tab is not a wall of cards
	local mixes = themesBy(function(t) return t.tier == "cash" and t.palette ~= nil end)
	if #mixes > 0 then
		local more = frame(scroll :: ScrollingFrame, "More", nil, UDim2.new(1, -8, 0, 46))
		more.LayoutOrder = nextOrder()
		bigButton(more, "Toggle", if showMoreColours then "▲ Hide colour mixes" else `▼ {#mixes} more colour mixes (coins)`, C.cardEdge,
			UDim2.new(0.7, 0, 0, 38), UDim2.new(0.15, 0, 0, 4), function()
				showMoreColours = not showMoreColours
				ShopLooksController.Render()
			end)
		if showMoreColours then
			local grid = section("Colour mixes", C.coin)
			for _, theme in mixes do
				themeCard(grid, theme)
			end
		end
	end
end

local function openPieces(startTab: string)
	local skins = others.SkinShopController
	if not skins then
		return
	end
	if at == "SkinStall" or near("SkinStall") then
		skins.Open("SkinStall", startTab)
	else
		skins.OpenOwned() -- away from the booth you can still swap what you own
		hint("🪑 New pieces are sold at the Skins Booth in the market. Here are the ones you own.")
	end
end

local function openColours(startTab: string)
	local paints = others.PaintShopController
	if paints then
		paints.Open(startTab)
		if not near("PaintCounter") then
			hint("🎨 Buying colours works at the Paint Bar upstairs. You can use the ones you own anywhere.")
		end
	end
end

local function renderPieces()
	local grid = section("Shelves, pedestals and counters", C.gold)
	tile(grid, "🗄️", "Shelves", "Today's shelf skins", C.coin, function() openPieces("Shelf") end)
	tile(grid, "🏛️", "Pedestals", "Show off your best finds", C.coin, function() openPieces("Pedestal") end)
	tile(grid, "🧾", "Counters", "Your cash counter", C.coin, function() openPieces("Cashier") end)
	tile(grid, "🎟️", "Vouchers", "Pick any rare skin now (Robux)", C.robux, function() openPieces("Voucher") end)
	tile(grid, "⭐", "My pieces", "Swap the ones you own", C.free, function() openPieces("Owned") end)
end

local function renderColours()
	local grid = section("Mix your own colours", C.gold)
	tile(grid, "🧱", "Walls", "Pick a wall colour", C.coin, function() openColours("Wall") end)
	tile(grid, "🪵", "Floors", "Pick a floor", C.coin, function() openColours("Floor") end)
	tile(grid, "📏", "Trim", "Edges and frames", C.coin, function() openColours("Trim") end)
	tile(grid, "✨", "Accent", "The pop colour", C.coin, function() openColours("Accent") end)
	tile(grid, "💎", "Premium", "Special colours (Robux)", C.robux, function() openColours("Premium") end)
	tile(grid, "⭐", "My colours", "Use the ones you own", C.free, function() openColours("Owned") end)
end

local function renderMine()
	local owned = paintsState().owned or {}
	local grid = section("Looks you own: tap Use", C.free)
	for _, theme in themesBy(function(t) return Themes.ownsAll(t, owned) or t.tier == "starter" end) do
		themeCard(grid, theme)
	end
	local more = section("Fine-tune", C.gold)
	tile(more, "🪑", "My pieces", "Shelves, pedestals, counter", C.free, function() openPieces("Owned") end)
	tile(more, "🎨", "My colours", "Swap one colour", C.free, function() openColours("Owned") end)
	tile(more, "🏠", "Find new looks", "Free, coins and premium", C.coin, function()
		tab = "Themes"
		ShopLooksController.Render()
	end)
end

local function paintTabs()
	for key, b in tabButtons do
		local on = key == tab
		b.BackgroundColor3 = if on then C.use else C.card
		local t = b:FindFirstChild("Label") :: TextLabel?
		if t then
			t.TextColor3 = if on then C.ink else C.cream
		end
		local s = b:FindFirstChild("Edge") :: UIStroke?
		if s then
			s.Color = if on then C.gold else C.cardEdge
		end
	end
end

function ShopLooksController.Render()
	if scroll == nil then
		return
	end
	local keep = (scroll :: ScrollingFrame).CanvasPosition
	clearList()
	order = 0
	if tab == "Themes" then
		renderThemes()
	elseif tab == "Pieces" then
		renderPieces()
	elseif tab == "Colours" then
		renderColours()
	else
		renderMine()
	end
	paintTabs()
	-- keep the showcase on the selected theme (its button may have changed: bought, now in use)
	if selected and (tab == "Themes" or tab == "Mine") then
		showTheme(selected, false)
	else
		showTheme(nil, false)
	end
	(scroll :: ScrollingFrame).CanvasPosition = keep
end

-- ===== window =====

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "ShopLooks"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 15
	local w = frame(screen, "Window", C.ink, UDim2.fromScale(0.94, 0.86), UDim2.fromScale(0.5, 0.53))
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	local skin = others.HudSkinController
	if skin and skin.Panel then
		skin.Panel(w)
	else
		w.BackgroundColor3 = UiSkin.COLORS.panelBottom
		corner(w, 16)
	end
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(860, 500)
	limit.Parent = w

	label(w, "Title", "SHOP LOOKS", UDim2.new(0.4, 0, 0, 32), UDim2.fromOffset(16, 8), C.cream, true, Enum.TextXAlignment.Left, 30)
	label(w, "Legend", "🟢 Free   🟡 Coins   🟣 Robux", UDim2.new(0.4, 0, 0, 18), UDim2.new(0.5, -40, 0, 16), C.textDim, false, Enum.TextXAlignment.Right, 15)
	bigButton(w, "Close", "X", C.cardEdge, UDim2.fromOffset(42, 42), UDim2.new(1, -52, 0, 6), ShopLooksController.Close)

	-- tabs
	local bar = frame(w, "Tabs", nil, UDim2.new(1, -28, 0, 44), UDim2.fromOffset(14, 54))
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar
	for i, t in TABS do
		local b = Instance.new("TextButton")
		b.Name = "Tab" .. t.key
		b.Text = ""
		b.Size = UDim2.new(0.25, -6, 1, 0)
		b.LayoutOrder = i
		b.AutoButtonColor = true
		b.Parent = bar
		corner(b, 12)
		stroke(b, C.cardEdge, 2).Name = "Edge"
		label(b, "Label", `{t.icon} {t.label}`, UDim2.new(1, -10, 1, -12), UDim2.fromOffset(5, 6), C.cream, true, nil, 20)
		b.Activated:Connect(function()
			tab = t.key
			selected = nil
			ShopLooksController.Render()
		end)
		tabButtons[t.key] = b
	end

	-- showcase (left)
	local left = frame(w, "Showcase", C.card, UDim2.new(0.36, -14, 1, -116), UDim2.fromOffset(14, 106))
	corner(left, 14)
	stroke(left, C.cardEdge, 2)
	local holder = frame(left, "ShopHolder", nil, UDim2.new(1, -20, 0.5, 0), UDim2.fromOffset(10, 10))
	local pic = drawShop(holder, currentColors(), true)
	local pill = label(left, "Pill", "", UDim2.fromOffset(110, 22), UDim2.new(0, 12, 0.5, 18), Color3.new(1, 1, 1), true, nil, 14)
	pill.BackgroundTransparency = 0
	corner(pill, 11)
	local name = label(left, "Name", "", UDim2.new(1, -24, 0, 30), UDim2.new(0, 12, 0.5, 44), C.cream, true, Enum.TextXAlignment.Left, 26)
	local note = label(left, "Note", "", UDim2.new(1, -24, 0.2, -12), UDim2.new(0, 12, 0.5, 76), C.textDim, false, Enum.TextXAlignment.Left, 15)
	note.TextYAlignment = Enum.TextYAlignment.Top
	showcase = { pic = pic, shopHolder = holder, name = name, note = note, pill = pill, run = nil }
	showcase.action = bigButton(left, "Action", "", C.free, UDim2.new(0.62, -16, 0, 44), UDim2.new(0, 10, 1, -54), function()
		local run = showcase.run
		if run then
			run()
		end
	end)
	showcase.try = bigButton(left, "Try", "👀 Try", C.cardEdge, UDim2.new(0.38, -4, 0, 44), UDim2.new(0.62, 0, 1, -54), function()
		if selected then
			tryTheme(selected)
		end
	end)

	-- list (right)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.new(0.36, 8, 0, 106)
	list.Size = UDim2.new(0.64, -22, 1, -116)
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = C.gold
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = w
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 2), UDim.new(0, 12)
	pad.Parent = list

	screen.Parent = player:WaitForChild("PlayerGui")
	gui, scroll = screen, list
end

function ShopLooksController.Close()
	if gui then
		gui.Enabled = false
	end
end

function ShopLooksController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

-- startTab: "Mine" | "Themes" | "Pieces" | "Colours"; counter: where it was opened (closes when you walk away from it)
function ShopLooksController.Open(startTab: string?, counter: string?)
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, ShopLooksController)
	at = counter
	tab = startTab or "Themes"
	selected = nil
	showMoreColours = false
	if scroll then
		scroll.CanvasPosition = Vector2.zero
	end
	ShopLooksController.Render()
	local w = (gui :: ScreenGui):FindFirstChild("Window") :: Frame
	local s = w:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = w
	s.Scale = 0.85;
	(gui :: ScreenGui).Enabled = true
	TweenService:Create(s, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	log("opened", tab, counter)
end

function ShopLooksController.Init(controllers)
	others = controllers
end

function ShopLooksController.Start()
	local function refresh()
		if ShopLooksController.IsOpen() then
			ShopLooksController.Render()
		end
	end
	ClientState.OnChanged("paints", function()
		-- a look just went on: celebrate it
		local now = nil
		for _, theme in Themes.LIST do
			if Themes.isInUse(theme, paintsState()) then
				now = theme.id
				break
			end
		end
		refresh()
		if now and now ~= lastInUse and ShopLooksController.IsOpen() then
			celebrate()
		end
		lastInUse = now
	end)
	ClientState.OnChanged("cash", refresh)
	ClientState.OnChanged("skins", refresh)
	ClientState.OnChanged("entitlements", refresh)
	-- walking away from the counter closes the window (like the old stalls)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.5 or not ShopLooksController.IsOpen() or at == nil then
			return
		end
		since = 0
		if table.find(COUNTERS, at) and not near(at :: string) then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local part = workspace:FindFirstChild(at :: string)
			if part and part:IsA("Model") then
				part = part.PrimaryPart or part:FindFirstChildWhichIsA("BasePart", true)
			end
			if root and part and (root.Position - (part :: BasePart).Position).Magnitude > Paints.BuyMaxStuds + 6 then
				ShopLooksController.Close()
			end
		end
	end)
	log("ready")
end

return ShopLooksController
