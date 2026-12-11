-- PaintShopController.luau (StarterPlayerScripts.Client.Controllers.PaintShopController)
-- Purpose: the Paint Bar window in the Warehouse Market (docs/12 Stage 2): tabs Themes (one-tap looks), Walls, Floors, Trim, Accent (always in stock, Buy) and
-- Owned (use a paint, or the original look). Opened from the Paint Bar prompt (Workspace.PaintCounter).
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.Paints, Shared.Remotes (RequestBuyPaint, RequestApplyPaint), ClientState
-- (paints, cash), UiTheme, UiSkin + HudSkinController (look). The server checks every request; this only shows and asks.
-- Built like SkinShopController (same card grid) so both stalls feel like one family.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Paints = require(Shared:WaitForChild("Config"):WaitForChild("Paints"))
local Palettes = require(Shared:WaitForChild("Config"):WaitForChild("Palettes"))
local UiSkin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local Themes = require(Shared:WaitForChild("Config"):WaitForChild("Themes"))
local Contrast = require(Shared:WaitForChild("Contrast"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local CollectorConfig = require(Shared:WaitForChild("Config"):WaitForChild("Collector"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local PaintShopController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local list: ScrollingFrame? = nil
local tabButtons: { [string]: GuiObject } = {}
local hintLabel: TextLabel? = nil
local HINT = "Whole looks in one tap, or single colours. Always in stock."
local TABS = {
	{ key = "Theme", label = "Themes" },
	{ key = "Wall", label = "Walls" },
	{ key = "Floor", label = "Floors" },
	{ key = "Trim", label = "Trim" },
	{ key = "Accent", label = "Accent" },
	{ key = "Premium", label = "Premium" },
	{ key = "Owned", label = "Owned" },
}
local tab = "Theme"
local family = "All" -- colour-tab filter: "All" | "Classic" (the hand-made paints) | a Palettes hue key
local barFrame: ScrollingFrame? = nil -- the strip above the list: your four colours (Themes tab) or the family filter (colour tabs)

local function log(...)
	if DEBUG then
		print("[PaintShopController]", ...)
	end
end

local function counter(): BasePart?
	local c = workspace:FindFirstChild("PaintCounter")
	return if c and c:IsA("BasePart") then c else nil
end

-- ===== Building blocks (same pattern as SkinShopController) =====

local function panel(parent: Instance, name: string, size: UDim2, position: UDim2?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = position or UDim2.new()
	f.Parent = parent
	local skin = others.HudSkinController
	if skin and skin.Panel then
		skin.Panel(f)
	else
		f.BackgroundColor3 = UiTheme.Cream
	end
	return f
end

local function text(parent: Instance, name: string, value: string, size: UDim2, position: UDim2?, color: Color3?, font: Font?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position or UDim2.new()
	l.TextScaled = true
	l.FontFace = font or UiSkin.FONT_TEXT
	l.TextColor3 = color or UiSkin.COLORS.text
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Text = value
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, label: string, size: UDim2, position: UDim2?, onClick: () -> (), color: Color3?): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.Image = ""
	b.Size = size
	b.Position = position or UDim2.new()
	b.Parent = parent
	local skin = others.HudSkinController
	if skin and skin.Panel then
		skin.Panel(b)
	end
	if skin and skin.Button then
		skin.Button(b)
	end
	local t = text(b, "Text", label, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4), color or UiSkin.COLORS.text, UiSkin.FONT_TITLE)
	t.ZIndex = b.ZIndex + 1
	b.Activated:Connect(onClick)
	return b
end

-- ===== The list =====

local function state(): any
	local paints = ClientState.Get("paints")
	return if type(paints) == "table" then paints else { owned = {}, wall = "", floor = "", trim = "", accent = "" }
end

local function owned(id: string): boolean
	local s = state()
	return type(s.owned) == "table" and s.owned[id] == true
end

local function inUse(kind: string): string
	local value = state()[Paints.FIELD[kind]]
	return if type(value) == "string" then value else ""
end

-- A small picture: a wall panel in the paint colour, or a floor tile.
local function swatch(parent: Instance, paint: any, kind: string)
	local base = Instance.new("Frame")
	base.Name = "Swatch"
	base.AnchorPoint = Vector2.new(0.5, 0)
	base.Position = UDim2.new(0.5, 0, 0, 8)
	base.Size = UDim2.fromOffset(70, 34)
	local ORIGINAL = { Wall = Color3.fromRGB(234, 227, 213), Floor = Color3.fromRGB(140, 102, 72), Trim = Color3.fromRGB(89, 62, 43), Accent = Color3.fromRGB(201, 138, 75) }
	base.BackgroundColor3 = if paint then paint.color else (ORIGINAL[kind] or Color3.fromRGB(176, 150, 112))
	base.BorderSizePixel = 0
	Instance.new("UICorner", base).CornerRadius = UDim.new(0, 3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Transparency = 0.7
	stroke.Parent = base
	if kind == "Floor" then
		-- tile lines so a floor swatch doesn't look like a wall swatch
		for i = 1, 2 do
			local line = Instance.new("Frame")
			line.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
			line.BackgroundTransparency = 0.8
			line.BorderSizePixel = 0
			line.Size = UDim2.new(1, 0, 0, 1)
			line.Position = UDim2.new(0, 0, i / 3, 0)
			line.Parent = base
		end
	end
	base.Parent = parent
end

local function card(paint: any, kind: string, order: number)
	local c = panel(list :: ScrollingFrame, "Card_" .. (if paint then paint.id else "Original" .. kind), UDim2.new(), nil)
	c.LayoutOrder = order
	swatch(c, paint, kind)
	text(c, "Name", if paint then paint.name else `Original {kind:lower()}`, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 48))
	text(c, "Kind", if paint then (Paints.KIND_LABEL[kind] or kind) else "No paint", UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 66), UiSkin.COLORS.textDim)
	local id = if paint then paint.id else ""
	if tab ~= "Owned" then
		if owned(id) then
			text(c, "State", "Owned", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		else
			local cash = ClientState.Get("cash") or 0
			-- "Try" shows it on YOUR shop for 60 s (client only); the window closes so you can see it
			button(c, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), function()
				local pv = others.PreviewController
				if pv then
					local ok, reason = pv.Try(kind, paint.id)
					if ok then
						PaintShopController.Close()
					else
						log("preview refused:", reason)
					end
				end
			end)
			local pay, payText = UiTheme.myPrice(paint.price) -- VIP sees (and pays) 10% less
			button(c, "Buy", payText, UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
				Remotes.RequestBuyPaint:FireServer(paint.id)
				log("asked to buy", paint.id)
			end, if cash >= pay then UiSkin.COLORS.money else UiSkin.COLORS.textDim)
		end
	else
		if inUse(kind) == id then
			text(c, "State", "In use", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		else
			button(c, "Use", "Use", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -36), function()
				Remotes.RequestApplyPaint:FireServer(kind, id)
				log("asked to use", kind, id)
			end)
		end
	end
end

-- ===== The strip above the list (2026-12-03) =====
-- Themes tab: your four colours in use as chips. Tap one to jump to that kind's tab with the list filtered to its colour family, so
-- you can swap just that slot ("templated but customisable"). Colour tabs: a family filter (All / Classic / each hue).
local render: () -> () -- defined below (renderBar's chips call it)
local KINDS_TAB = { Wall = "Wall", Floor = "Floor", Trim = "Trim", Accent = "Accent" }
local function isColorTab(): boolean
	return KINDS_TAB[tab] ~= nil
end

local function chip(label: string, color: Color3?, width: number, active: boolean, onClick: () -> ()): ImageButton
	local b = button(barFrame :: Instance, "Chip_" .. label, label, UDim2.fromOffset(width, 28), nil, onClick)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = if active then UiSkin.COLORS.accent else UiSkin.COLORS.edge
	stroke.Transparency = if active then 0.05 else 0.6
	stroke.Parent = b
	local t = b:FindFirstChild("Text")
	if color and t and t:IsA("TextLabel") then
		t.Size = UDim2.new(1, -30, 1, -8)
		t.Position = UDim2.fromOffset(26, 4)
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(16, 16)
		dot.Position = UDim2.new(0, 6, 0.5, -8)
		dot.BackgroundColor3 = color
		dot.BorderSizePixel = 0
		dot.ZIndex = b.ZIndex + 2
		Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
		Instance.new("UIStroke", dot).Transparency = 0.6
		dot.Parent = b
	end
	return b
end

local function renderBar()
	if barFrame == nil then
		return
	end
	for _, c in barFrame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local function setList(offset: number)
		if list then
			list.Position = UDim2.fromOffset(12, 90 + offset)
			list.Size = UDim2.new(1, -24, 1, -100 - offset)
		end
	end
	if tab == "Theme" then
		barFrame.Visible = true
		setList(36)
		local s = state()
		local count = 0
		for _, kind in Paints.KINDS do
			local id = s[Paints.FIELD[kind]]
			local paint = if type(id) == "string" and id ~= "" then Paints.BY_ID[id] else nil
			count += 1
			chip(kind, if paint then paint.color else Paints.DEFAULTS[kind].color, 104, false, function()
				tab = kind
				family = if paint and paint.palette then paint.palette elseif paint then "Classic" else "All"
				render()
			end).LayoutOrder = count
		end
		local hint = Instance.new("TextLabel")
		hint.Name = "Tip"
		hint.BackgroundTransparency = 1
		hint.Size = UDim2.fromOffset(250, 28)
		hint.LayoutOrder = 9
		hint.TextScaled = true
		hint.FontFace = UiSkin.FONT_TEXT
		hint.TextColor3 = UiSkin.COLORS.textDim
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.Text = "Your colours. Tap one to swap just that part."
		hint.Parent = barFrame
	elseif isColorTab() then
		barFrame.Visible = true
		setList(36)
		local order = 0
		local function add(key: string, label: string, color: Color3?, width: number)
			order += 1
			chip(label, color, width, family == key, function()
				family = key
				render()
			end).LayoutOrder = order
		end
		add("All", "All", nil, 54)
		add("Classic", "Classic", nil, 78)
		for _, hue in Palettes.HUES do
			local sample = Palettes.color(hue, Palettes.SHADES[3], Palettes.KINDS[tab])
			add(hue.key, hue.name, sample, 24 + #hue.name * 9)
		end
	else
		barFrame.Visible = false
		setList(0)
	end
end

-- A theme card: four colour chips (wall, floor, trim, accent), the name, and what you can do with it.
local THEME_DEFAULT_CHIPS = { Wall = "Wall", Floor = "Floor", Trim = "Trim", Accent = "Accent" }
local function themeCard(theme: any, order: number)
	local c = panel(list :: ScrollingFrame, "Theme_" .. theme.id, UDim2.new(), nil)
	c.LayoutOrder = order
	for i, slot in Themes.SLOTS do
		local id = theme.looks[slot]
		local paint = if id ~= "" then Paints.BY_ID[id] else Paints.DEFAULTS[slot]
		local chip = Instance.new("Frame")
		chip.Name = "Chip" .. slot
		chip.Position = UDim2.new(0, 8 + (i - 1) * 31, 0, 8)
		chip.Size = UDim2.fromOffset(28, 30)
		chip.BackgroundColor3 = if paint then paint.color else Color3.fromRGB(200, 200, 200)
		chip.BorderSizePixel = 0
		Instance.new("UICorner", chip).CornerRadius = UDim.new(0, 4)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(0, 0, 0)
		stroke.Transparency = 0.7
		stroke.Parent = chip
		chip.Parent = c
	end
	text(c, "Name", theme.name, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 44))
	local tierText = ({ starter = "Your starter look", free = "Free", cash = "Bundle", pass = "Robux pass" })[theme.tier] or ""
	-- skin-set themes: how many pieces of the set you own (the server counts the same way, Config.Themes.setProgress)
	local setCount = 0
	if theme.tier == "skinset" then
		local skins = ClientState.Get("skins")
		setCount = Themes.setProgress(theme, if type(skins) == "table" and type(skins.owned) == "table" then skins.owned else {})
		local need = Themes.SET_PIECES_NEEDED
		-- with 1-2 pieces the R$ shortcut shows, so the free route is named right here (docs/11: honest offers)
		tierText = if setCount > 0 and setCount < need then `{theme.rarity} · {setCount}/{need} · all {need} = free`
			else `{theme.rarity} set · {setCount}/{need} pieces`
	end
	text(c, "Tier", tierText, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 62), UiSkin.COLORS.textDim)
	local ownedMap = state().owned or {}
	local ownsAll = Themes.ownsAll(theme, ownedMap)
	local paintIds = Themes.paintIds(theme)
	local function try()
		local pv = others.PreviewController
		if pv and #paintIds > 0 then
			-- a skin-set theme previews its whole shop front: one shelf, pedestal and cashier skin of the set (not only the paints)
			local skinIds = {}
			if theme.tier == "skinset" then
				local pieces = Themes.setPieces(theme)
				for _, kind in Themes.SET_KINDS do
					local first = pieces[kind] and pieces[kind][1]
					if first then
						table.insert(skinIds, first)
					end
				end
			end
			local ok = pv.TryTheme(theme.name, paintIds, skinIds)
			if ok then
				PaintShopController.Close()
			end
		end
	end
	if Themes.isInUse(theme, state()) then
		text(c, "State", "In use", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
	elseif ownsAll then
		button(c, "Use", "Use", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -36), function()
			Remotes.RequestApplyTheme:FireServer(theme.id)
			log("asked to use theme", theme.id)
		end)
	elseif theme.tier == "free" then
		button(c, "Claim", "Free", UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
			Remotes.RequestBuyTheme:FireServer(theme.id)
		end, UiSkin.COLORS.good)
		button(c, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), try)
	elseif theme.tier == "cash" then
		local price, priceText = UiTheme.myPrice(Themes.price(theme, ownedMap) or 0) -- VIP sees (and pays) 10% less
		local cash = ClientState.Get("cash") or 0
		button(c, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), try)
		button(c, "Buy", priceText, UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
			Remotes.RequestBuyTheme:FireServer(theme.id)
			log("asked to buy theme", theme.id)
		end, if cash >= price then UiSkin.COLORS.money else UiSkin.COLORS.textDim)
	elseif theme.tier == "skinset" then
		button(c, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), try)
		if setCount >= Themes.SET_PIECES_NEEDED then
			-- the whole set: the theme is free
			button(c, "Claim", "Free", UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
				Remotes.RequestBuyTheme:FireServer(theme.id)
				log("asked to claim set theme", theme.id)
			end, UiSkin.COLORS.good)
		elseif setCount > 0 then
			-- 1 or 2 pieces: the Robux shortcut, and always the free route next to it (docs/11: honest offers)
			local pass = Monetization.BY_PASS[theme.pass]
			local ready = pass ~= nil and pass.passId > 0
			button(c, "Buy", if ready then `R$ {pass.price}` else "Coming soon", UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
				if ready then
					Remotes.RequestPurchasePass:FireServer(pass.id)
					log("asked to buy set theme pass", pass.id)
				end
			end, if ready then UiSkin.COLORS.accent else UiSkin.COLORS.textDim)
		else
			text(c, "Locked", `Own a {theme.skinset} piece`, UDim2.new(0.62, -10, 0, 22), UDim2.new(0.38, 4, 1, -32), UiSkin.COLORS.textDim)
		end
	else -- pass themes: try it here, buy the pass at the Collector's Corner
		button(c, "Try", "Try", UDim2.new(0.5, -10, 0, 30), UDim2.new(0, 8, 1, -36), try)
		text(c, "Pass", "At the Corner", UDim2.new(0.5, -10, 0, 22), UDim2.new(0.5, 2, 1, -32), UiSkin.COLORS.textDim)
	end
end

-- ===== Premium tab (Robux; some paints can also be EARNED as a collector) =====

local function robuxText(product: any): (string, Color3)
	if product == nil or product.productId <= 0 then
		return "Coming soon", UiSkin.COLORS.textDim
	end
	return `R$ {product.price}`, UiSkin.COLORS.accent
end

local function premiumCard(paint: any, order: number)
	local c = panel(list :: ScrollingFrame, "Premium_" .. paint.id, UDim2.new(), nil)
	c.LayoutOrder = order
	swatch(c, paint, paint.kind)
	text(c, "Name", paint.name, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 48))
	local sub = if paint.earnTier then `Or earn: {(CollectorConfig.TIERS[paint.earnTier] or { name = "Collector" }).name}` else (Paints.KIND_LABEL[paint.kind] or paint.kind)
	text(c, "Kind", sub, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 66), UiSkin.COLORS.textDim)
	if owned(paint.id) then
		text(c, "State", "Owned", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		return
	end
	button(c, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), function()
		local pv = others.PreviewController
		if pv then
			local ok = pv.Try(paint.kind, paint.id)
			if ok then
				PaintShopController.Close()
			end
		end
	end)
	local product = Monetization.BY_PRODUCT[paint.product]
	local label, color = robuxText(product)
	button(c, "Buy", label, UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
		if product and product.productId > 0 then
			Remotes.RequestPurchaseProduct:FireServer(product.id)
			log("asked to buy", product.id)
		end
	end, color)
end

local function setCard(product: any, order: number)
	local c = panel(list :: ScrollingFrame, "Set_" .. product.id, UDim2.new(), nil)
	c.LayoutOrder = order
	for i, id in product.paints do
		local paint = Paints.BY_ID[id]
		local chip = Instance.new("Frame")
		chip.Position = UDim2.new(0, 8 + (i - 1) * 31, 0, 8)
		chip.Size = UDim2.fromOffset(28, 30)
		chip.BackgroundColor3 = if paint then paint.color else Color3.fromRGB(200, 200, 200)
		chip.BorderSizePixel = 0
		Instance.new("UICorner", chip).CornerRadius = UDim.new(0, 4)
		chip.Parent = c
	end
	text(c, "Name", product.name, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 44))
	text(c, "Kind", "Full set: 4 paints", UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 62), UiSkin.COLORS.textDim)
	local allOwned = true
	for _, id in product.paints do
		if not owned(id) then
			allOwned = false
		end
	end
	if allOwned then
		text(c, "State", "Owned", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		return
	end
	button(c, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), function()
		local pv = others.PreviewController
		if pv then
			local ok = pv.TryTheme(product.name, product.paints, {})
			if ok then
				PaintShopController.Close()
			end
		end
	end)
	local label, color = robuxText(product)
	button(c, "Buy", label, UDim2.new(0.62, -10, 0, 30), UDim2.new(0.38, 4, 1, -36), function()
		if product.productId > 0 then
			Remotes.RequestPurchaseProduct:FireServer(product.id)
			log("asked to buy", product.id)
		end
	end, color)
end

local function paintTabs()
	for name, b in tabButtons do
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if name == tab then UiSkin.COLORS.accent else UiSkin.COLORS.edge
			stroke.Transparency = if name == tab then 0.15 else UiSkin.COLORS.edgeTransparency
		end
	end
end

render = function()
	if list == nil then
		return
	end
	for _, child in (list :: ScrollingFrame):GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local order = 0
	-- the contrast guard note: the trim you picked would blend into your wall, so the shop shows it a little lighter or darker
	if hintLabel then
		local s = state()
		local wall = (if s.wall ~= "" then Paints.BY_ID[s.wall] else nil) or Paints.DEFAULTS.Wall
		local trim = (if s.trim ~= "" then Paints.BY_ID[s.trim] else nil) or Paints.DEFAULTS.Trim
		local _, changed = Contrast.fixTrim(wall.color, trim.color)
		hintLabel.Text = if changed then "Your trim is adjusted a little so it stays visible on your wall." else HINT
	end
	if tab == "Theme" then
		local skins = ClientState.Get("skins")
		local owned = if type(skins) == "table" and type(skins.owned) == "table" then skins.owned else {}
		for _, theme in Themes.LIST do
			-- Collector Set themes stay secret until earned (the themes screen shows them as "???")
			if theme.tier ~= "skinset" or Themes.setProgress(theme, owned) >= Themes.SET_PIECES_NEEDED or Themes.ownsAll(theme, state().owned or {}) then
				order += 1
				themeCard(theme, order)
			end
		end
	elseif tab == "Premium" then
		for _, product in Monetization.PRODUCTS do
			if product.kind == "PaintSet" then
				order += 1
				setCard(product, order)
			end
		end
		for _, paint in Paints.LIST do
			if paint.premium then
				order += 1
				premiumCard(paint, order)
			end
		end
	elseif tab ~= "Owned" then
		for _, paint in Paints.LIST do
			local fam = paint.palette or "Classic"
			if paint.kind == tab and paint.pass == nil and not paint.premium and (family == "All" or family == fam) then -- theme and premium paints (Robux passes) never show in the shop; they are in Owned
				order += 1
				card(paint, tab, order)
			end
		end
	else
		for _, kind in Paints.KINDS do
			order += 1
			card(nil, kind, order)
			for _, paint in Paints.LIST do
				if paint.kind == kind and owned(paint.id) then
					order += 1
					card(paint, kind, order)
				end
			end
		end
	end
	renderBar()
	paintTabs()
end

-- ===== Window =====

function PaintShopController.Close()
	if gui then
		gui.Enabled = false
	end
end

function PaintShopController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "PaintShop"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 15
	local w = panel(screen, "Window", UDim2.fromScale(0.86, 0.8), UDim2.fromScale(0.5, 0.52))
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(660, 430)
	limit.Parent = w
	text(w, "Title", "PAINT BAR", UDim2.new(0.5, 0, 0, 30), UDim2.fromOffset(14, 8), UiSkin.COLORS.text, UiSkin.FONT_TITLE, Enum.TextXAlignment.Left)
	hintLabel = text(w, "Hint", HINT, UDim2.new(0.55, 0, 0, 18), UDim2.new(0.45, -50, 0, 16), UiSkin.COLORS.accent, UiSkin.FONT_TEXT, Enum.TextXAlignment.Right)
	button(w, "Close", "X", UDim2.fromOffset(40, 40), UDim2.new(1, -48, 0, 6), PaintShopController.Close)
	for i, t in TABS do
		tabButtons[t.key] = button(w, "Tab" .. t.key, t.label, UDim2.fromOffset(74, 34), UDim2.fromOffset(14 + (i - 1) * 79, 46), function()
			tab = t.key
			family = "All"
			render()
		end)
		tabButtons[t.key].MouseLeave:Connect(function()
			task.defer(paintTabs)
		end)
	end
	local strip = Instance.new("ScrollingFrame")
	strip.Name = "Strip"
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromOffset(12, 86)
	strip.Size = UDim2.new(1, -24, 0, 32)
	strip.ScrollBarThickness = 0
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.AutomaticCanvasSize = Enum.AutomaticSize.X
	strip.CanvasSize = UDim2.new()
	strip.Visible = false
	strip.Parent = w
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Parent = strip
	barFrame = strip
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "List"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(12, 90)
	scroll.Size = UDim2.new(1, -24, 1, -100)
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = w
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(140, 118)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft = UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = scroll
	screen.Parent = player:WaitForChild("PlayerGui")
	gui, list = screen, scroll
end

-- startTab (optional): open on that tab ("Wall", "Premium", "Owned"...), used by the Shop Looks window's Colours tiles
function PaintShopController.Open(startTab: string?)
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, PaintShopController) -- one window at a time
	tab = TABS[1].key
	for _, t in TABS do
		if t.key == startTab then
			tab = t.key
		end
	end
	family = "All"
	render();
	(gui :: ScreenGui).Enabled = true
	log("opened")
end

function PaintShopController.Init(controllers)
	others = controllers
end

function PaintShopController.Start()
	-- the Paint Bar prompt opens the window; walking away closes it
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): the Paint Counter only exists on the client once it streams in, and it
		-- streams back out when the player leaves. Keep waiting for each (re)appearance instead of giving up.
		while true do
			local c = workspace:WaitForChild("PaintCounter", 10)
			local prompt = c and c:FindFirstChildWhichIsA("ProximityPrompt", true)
			if not prompt then
				task.wait(5)
				continue
			end
			-- 2026-12-08: the counter opens the Shop Looks window (themes first); its Colours tiles open this window on a tab
			prompt.Triggered:Connect(function()
				local looks = others.ShopLooksController
				if looks and looks.Open then
					looks.Open("Themes", "PaintCounter")
				else
					PaintShopController.Open()
				end
			end)
			log("ready: Paint Bar prompt hooked")
			-- the prompt streams out with the counter: wait for it to go away, then look for the next one
			prompt.Destroying:Wait()
		end
	end)
	ClientState.OnChanged("paints", function()
		if PaintShopController.IsOpen() then
			render()
		end
	end)
	ClientState.OnChanged("cash", function()
		if PaintShopController.IsOpen() and tab ~= "Owned" then
			render()
		end
	end)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.5 or not PaintShopController.IsOpen() then
			return
		end
		since = 0
		local c = counter()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if c and root and (root.Position - c.Position).Magnitude > Paints.BuyMaxStuds + 6 then
			PaintShopController.Close()
		end
	end)
end

return PaintShopController
