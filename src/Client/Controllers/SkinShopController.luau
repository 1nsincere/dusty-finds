-- SkinShopController.luau (StarterPlayerScripts.Client.Controllers.SkinShopController)
-- Purpose: the skins stall window (docs/10_Stock_Shop_And_Skins.md): 4 tabs. Pedestals / Shelves / Cashiers show this
-- restock's skins of that kind with Buy buttons (a live "New stock in m:ss" timer on top); Owned lets you use an owned
-- skin (or Classic) in your shop. Opened from the stall's prompt (Workspace.SkinStall.Counter). Also turns Mythic sparkles off on this
-- screen when Settings "Reduce effects" is on.
-- Owner: Dev 3 (Sean). Depends on: Shared.Stock (same roll as the server, from the server clock), Shared.Config
-- (Skins, Stock), Shared.Remotes (RequestBuySkin, RequestApplySkin), ClientState (skins, cash, settings), UiTheme,
-- UiSkin + HudSkinController (look). The server checks every request; this only shows and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Stock = require(Shared:WaitForChild("Stock"))
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local StockConfig = require(Shared:WaitForChild("Config"):WaitForChild("Stock"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))
local UiSkin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local SkinShopController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local window: Frame? = nil
local list: ScrollingFrame? = nil
local timerLabel: TextLabel? = nil
-- the tabs: one per kind (what is in stock now), Vouchers, and Owned (use an owned skin, or Classic; filter chips All /
-- Pedestals / Shelves / Cashiers with counts narrow it to one kind)
local TABS = {
	{ key = "Pedestal", label = "Pedestals" },
	{ key = "Shelf", label = "Shelves" },
	{ key = "Cashier", label = "Cashiers" },
	{ key = "Voucher", label = "Vouchers" }, -- Robux: buy a voucher, then pick any Epic / Legendary skin
	{ key = "Owned", label = "Owned" },
}
local tab = "Pedestal" -- a kind ("Pedestal" | "Shelf" | "Cashier"), "Voucher" or "Owned"
local emptyLabel: TextLabel? = nil
local shownIndex = -1
local tabButtons: { [string]: GuiObject } = {}
-- Owned tab filter (Sean, 2026-11-28): "All" or one kind. The chip row shows only on the Owned tab.
local ownedFilter = "All"
local filterRow: Frame? = nil
local filterButtons: { [string]: GuiObject } = {}
local LIST_TOP = 90 -- the list's top (px) when no filter row shows; the Owned tab moves it down under the chips
local FILTER_ROW_H = 32

local function log(...)
	if DEBUG then
		print("[SkinShopController]", ...)
	end
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Two stalls sell skins from the same window (Skins Booth and the centre Shelves & Pedestals stall); each opens on its own tab.
local STALLS = { { model = "SkinStall", startTab = "Cashier" }, { model = "ShelfStall", startTab = "Shelf" } }
local activeStall = "SkinStall" -- the stall you opened the window at (walking away from it closes the window)

local function stallCounter(): BasePart?
	local stall = workspace:FindFirstChild(activeStall)
	local counter = stall and stall:FindFirstChild("Counter")
	return if counter and counter:IsA("BasePart") then counter else nil
end

-- ===== Building blocks (text always sits in a child label: the skin's gradient would tint a label's own text) =====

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

-- the classic (no skin) colour of each kind's swatch
local CLASSIC_COLOR = {
	Shelf = Color3.fromRGB(216, 185, 138),
	Pedestal = Color3.fromRGB(217, 210, 197),
	Cashier = Color3.fromRGB(176, 122, 72),
}

-- true if Config.Skins has at least one skin of this kind (a kind with none yet shows "coming soon")
local function kindHasSkins(kind: string): boolean
	for _, skin in Skins.LIST do
		if skin.kind == kind then
			return true
		end
	end
	return false
end

-- A small picture of the skin: the block in its colour, with a band in the trim colour.
local function swatch(parent: Instance, skin: any, kind: string): Frame
	local look = skin and skin.look
	local base = Instance.new("Frame")
	base.Name = "Swatch"
	base.AnchorPoint = Vector2.new(0.5, 0)
	base.Position = UDim2.new(0.5, 0, 0, 8)
	base.Size = if kind == "Pedestal" then UDim2.fromOffset(30, 40) else UDim2.fromOffset(70, 30)
	base.BackgroundColor3 = if look then look.color else (CLASSIC_COLOR[kind] or Color3.fromRGB(217, 210, 197))
	base.BorderSizePixel = 0
	Instance.new("UICorner", base).CornerRadius = UDim.new(0, 3)
	if look and look.trim then
		local band = Instance.new("Frame")
		band.Name = "Trim"
		band.BackgroundColor3 = look.trim
		band.BorderSizePixel = 0
		band.Size = UDim2.new(1, 4, 0, 5)
		band.Position = UDim2.fromOffset(-2, -2)
		band.Parent = base
	end
	if look and look.light then
		local glow = Instance.new("UIStroke")
		glow.Color = look.light
		glow.Thickness = 2
		glow.Parent = base
	end
	base.Parent = parent
	return base
end

-- ===== The list =====

local function owned(id: string): boolean
	local skins = ClientState.Get("skins")
	return type(skins) == "table" and type(skins.owned) == "table" and skins.owned[id] == true
end

local function inUse(kind: string): string
	local skins = ClientState.Get("skins")
	local field = Skins.FIELD[kind]
	return if type(skins) == "table" and type(skins[field]) == "string" then skins[field] else ""
end

-- "Try" (60 s on your own shop, client only): shelves and pedestals; cashier skins are models and can't be previewed yet
local function tryable(kind: string): boolean
	return (kind == "Shelf" or kind == "Pedestal") and others.PreviewController ~= nil
end

local function tryButton(parent: Instance, skin: any, kind: string)
	button(parent, "Try", "Try", UDim2.new(0.38, -8, 0, 30), UDim2.new(0, 8, 1, -36), function()
		local ok, reason = others.PreviewController.Try(kind, skin.id)
		if ok then
			SkinShopController.Close()
		else
			log("preview refused:", reason)
		end
	end)
end

-- ===== Vouchers tab (Robux): buy a voucher, then pick ANY skin of that rarity (Epic / Legendary); you see the skin first, nothing is random =====

local function vouchersHeld(tier: string): number
	local v = ClientState.Get("vouchers")
	return if type(v) == "table" and type(v[tier]) == "number" then v[tier] else 0
end

local function voucherCard(product: any, order: number)
	local c = panel(list :: ScrollingFrame, "Voucher_" .. product.id, UDim2.new(), nil)
	c.LayoutOrder = order
	text(c, "Name", product.name, UDim2.new(1, -10, 0, 20), UDim2.fromOffset(5, 8), UiTheme.rarityColor(product.tier), UiSkin.FONT_TITLE)
	text(c, "Held", `You have {vouchersHeld(product.tier)}`, UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 34), UiSkin.COLORS.text)
	text(c, "Blurb", "Pick any " .. product.tier .. " skin", UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 54), UiSkin.COLORS.textDim)
	local live = product.productId > 0
	button(c, "Buy", if live then `R$ {product.price}` else "Coming soon", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -36), function()
		if live then
			Remotes.RequestPurchaseProduct:FireServer(product.id)
			log("asked to buy", product.id)
		end
	end, if live then UiSkin.COLORS.accent else UiSkin.COLORS.textDim)
end

local function redeemCard(skin: any, order: number)
	local c = panel(list :: ScrollingFrame, "Redeem_" .. skin.id, UDim2.new(), nil)
	c.LayoutOrder = order
	swatch(c, skin, skin.kind)
	text(c, "Name", skin.name, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 52))
	text(c, "Rarity", `{skin.rarity} · {skin.kind}`, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 70), UiTheme.rarityColor(skin.rarity))
	if owned(skin.id) then
		text(c, "State", "Owned", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		return
	end
	if tryable(skin.kind) then
		tryButton(c, skin, skin.kind)
	end
	button(c, "Redeem", "Redeem", if tryable(skin.kind) then UDim2.new(0.62, -10, 0, 30) else UDim2.new(1, -16, 0, 30), if tryable(skin.kind) then UDim2.new(0.38, 4, 1, -36) else UDim2.new(0, 8, 1, -36), function()
		Remotes.RequestRedeemVoucher:FireServer(skin.id)
		log("asked to redeem a voucher for", skin.id)
	end, UiSkin.COLORS.good)
end

local function card(skin: any, kind: string, order: number)
	local c = panel(list :: ScrollingFrame, "Card_" .. (if skin then skin.id else "Classic" .. kind), UDim2.new(), nil)
	c.LayoutOrder = order
	swatch(c, skin, kind)
	text(c, "Name", if skin then skin.name else `Classic {kind:lower()}`, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 52))
	local rarity = if skin then skin.rarity else "Classic"
	text(c, "Rarity", `{rarity} · {kind}`, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 70), if skin then UiTheme.rarityColor(skin.rarity) else UiSkin.COLORS.textDim)
	local id = if skin then skin.id else ""
	if tab ~= "Owned" then
		if owned(id) then
			text(c, "State", "Owned", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		else
			local cash = ClientState.Get("cash") or 0
			if tryable(kind) then
				tryButton(c, skin, kind)
			end
			button(c, "Buy", UiTheme.formatCash(skin.price), if tryable(kind) then UDim2.new(0.62, -10, 0, 30) else UDim2.new(1, -16, 0, 30), if tryable(kind) then UDim2.new(0.38, 4, 1, -36) else UDim2.new(0, 8, 1, -36), function()
				Remotes.RequestBuySkin:FireServer(skin.id)
				log("asked to buy", skin.id)
			end, if cash >= skin.price then UiSkin.COLORS.money else UiSkin.COLORS.textDim)
		end
	else
		if inUse(kind) == id then
			text(c, "State", "In use", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		else
			button(c, "Use", "Use", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -36), function()
				Remotes.RequestApplySkin:FireServer(kind, id)
				log("asked to use", kind, id)
			end)
		end
	end
end

-- A rarity that didn't roll this restock: you see what COULD come, not the skin itself.
local function teaserCard(kind: string, rarity: string, order: number)
	local c = panel(list :: ScrollingFrame, `Teaser_{kind}_{rarity}`, UDim2.new(), nil)
	c.LayoutOrder = order
	local box = Instance.new("Frame")
	box.Name = "Mystery"
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 8)
	box.Size = if kind == "Pedestal" then UDim2.fromOffset(30, 40) else UDim2.fromOffset(70, 30)
	box.BackgroundColor3 = Color3.fromRGB(46, 50, 58)
	box.BorderSizePixel = 0
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.rarityColor(rarity)
	stroke.Transparency = 0.4
	stroke.Parent = box
	box.Parent = c
	text(box, "Q", "?", UDim2.fromScale(1, 1), nil, UiTheme.rarityColor(rarity), UiSkin.FONT_TITLE)
	text(c, "Name", "???", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 52), UiSkin.COLORS.textDim)
	text(c, "Rarity", `{rarity} · {kind}`, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 70), UiTheme.rarityColor(rarity))
	text(c, "State", "Not in stock", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.textDim, UiSkin.FONT_TITLE)
	c.BackgroundTransparency = 0.45 -- dimmer than a real card
end

-- The open tab keeps a gold outline (the skin's hover effect resets outlines on MouseLeave, so this runs after it too).
local function paintTabs()
	for name, b in tabButtons do
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if name == tab then UiSkin.COLORS.accent else UiSkin.COLORS.edge
			stroke.Transparency = if name == tab then 0.15 else UiSkin.COLORS.edgeTransparency
		end
	end
end

-- How many skins of a kind you own (Classic not counted).
local function ownedCount(kind: string): number
	local n = 0
	for _, skin in Skins.LIST do
		if skin.kind == kind and owned(skin.id) then
			n += 1
		end
	end
	return n
end

-- The Owned tab's filter chips: gold outline on the chosen one, counts in the labels; hidden on the other tabs, and the
-- list moves up / down so it never sits under the chips.
local function paintFilters()
	local onOwned = tab == "Owned"
	if filterRow then
		filterRow.Visible = onOwned
	end
	if list then
		local top = if onOwned then LIST_TOP + FILTER_ROW_H else LIST_TOP
		list.Position = UDim2.fromOffset(12, top)
		list.Size = UDim2.new(1, -24, 1, -(top + 10))
	end
	if not onOwned then
		return
	end
	local total = 0
	for key, b in filterButtons do
		local count = if key == "All" then 0 else ownedCount(key)
		total += count
		local label = b:FindFirstChild("Text")
		if label and label:IsA("TextLabel") and key ~= "All" then
			label.Text = `{b:GetAttribute("Label")} ({count})`
		end
		local stroke = b:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if key == ownedFilter then UiSkin.COLORS.accent else UiSkin.COLORS.edge
			stroke.Transparency = if key == ownedFilter then 0.15 else UiSkin.COLORS.edgeTransparency
		end
	end
	local all = filterButtons.All
	local allLabel = all and all:FindFirstChild("Text")
	if allLabel and allLabel:IsA("TextLabel") then
		allLabel.Text = `All ({total})`
	end
end

local function render()
	if list == nil then
		return
	end
	for _, child in (list :: ScrollingFrame):GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local order = 0
	local empty = ""
	if tab == "Voucher" then
		for _, product in Monetization.PRODUCTS do
			if product.kind == "Voucher" then
				order += 1
				voucherCard(product, order)
			end
		end
		-- for each tier you hold a voucher of: every skin you can pick (theme / pass skins are not for vouchers)
		for _, tier in Monetization.VOUCHER_TIERS do
			if vouchersHeld(tier) > 0 then
				for _, skin in Skins.LIST do
					if skin.rarity == tier and skin.pass == nil then
						order += 1
						redeemCard(skin, order)
					end
				end
			end
		end
	elseif tab ~= "Owned" then
		-- a kind's tab: one card per rarity, the real skin if it rolled this restock, else a greyed "?" teaser
		local kind = tab
		local index = Stock.restockIndex(now())
		shownIndex = index
		if not kindHasSkins(kind) then
			empty = `{kind} skins are coming soon!`
		else
			local rolled: { [string]: any } = {}
			for _, id in Stock.roll(index) do
				local skin = Skins.BY_ID[id]
				if skin and skin.kind == kind then
					rolled[skin.rarity] = skin
				end
			end
			for _, rarity in Stock.RARITY_ORDER do
				order += 1
				local skin = rolled[rarity]
				if skin then
					card(skin, kind, order)
				else
					teaserCard(kind, rarity, order)
				end
			end
		end
	else
		-- Owned: per kind (same order as the tabs), Classic + every owned skin, each with Use; the filter chips pick one kind
		for _, t in TABS do
			local kind = t.key
			if kind ~= "Owned" and kind ~= "Voucher" and kindHasSkins(kind) and (ownedFilter == "All" or ownedFilter == kind) then
				order += 1
				card(nil, kind, order)
				-- Common first, Mythic last (Config.Rarities index, the same order as the stall's cards); same rarity: by name
				local mine = {}
				for _, skin in Skins.LIST do
					if skin.kind == kind and owned(skin.id) then
						table.insert(mine, skin)
					end
				end
				table.sort(mine, function(a, b)
					local ra = Rarities[a.rarity] and Rarities[a.rarity].index or 99
					local rb = Rarities[b.rarity] and Rarities[b.rarity].index or 99
					if ra ~= rb then
						return ra < rb
					end
					return a.name < b.name
				end)
				for _, skin in mine do
					order += 1
					card(skin, kind, order)
				end
			end
		end
	end
	if emptyLabel then
		emptyLabel.Text = empty
		emptyLabel.Visible = empty ~= ""
	end
	paintTabs()
	paintFilters()
end

-- ===== Window =====

function SkinShopController.Close()
	if gui then
		gui.Enabled = false
	end
end

function SkinShopController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "SkinShop"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 15
	local w = panel(screen, "Window", UDim2.fromScale(0.86, 0.8), UDim2.fromScale(0.5, 0.52))
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(660, 430)
	limit.Parent = w
	text(w, "Title", "SKINS STALL", UDim2.new(0.5, 0, 0, 30), UDim2.fromOffset(14, 8), UiSkin.COLORS.text, UiSkin.FONT_TITLE, Enum.TextXAlignment.Left)
	timerLabel = text(w, "Timer", "", UDim2.new(0.42, 0, 0, 20), UDim2.new(0.5, -50, 0, 14), UiSkin.COLORS.accent, UiSkin.FONT_TEXT, Enum.TextXAlignment.Right)
	button(w, "Close", "X", UDim2.fromOffset(40, 40), UDim2.new(1, -48, 0, 6), SkinShopController.Close)
	-- 4 tabs side by side (fits a phone: 4 x 128 px)
	for i, t in TABS do
		tabButtons[t.key] = button(w, "Tab" .. t.key, t.label, UDim2.fromOffset(96, 34), UDim2.fromOffset(14 + (i - 1) * 102, 46), function()
			tab = t.key
			render()
		end)
		tabButtons[t.key].MouseLeave:Connect(function()
			task.defer(paintTabs) -- after the hover effect's own reset
		end)
	end
	-- Owned tab filter chips: All + one per kind that has skins (same order as the tabs)
	local row = Instance.new("Frame")
	row.Name = "OwnedFilters"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(14, LIST_TOP)
	row.Size = UDim2.new(1, -28, 0, FILTER_ROW_H - 6)
	row.Visible = false
	row.Parent = w
	local chips = { { key = "All", label = "All" } }
	for _, t in TABS do
		if t.key ~= "Owned" and t.key ~= "Voucher" and kindHasSkins(t.key) then
			table.insert(chips, { key = t.key, label = t.label })
		end
	end
	for i, chip in chips do
		local b = button(row, "Filter" .. chip.key, chip.label, UDim2.fromOffset(112, FILTER_ROW_H - 6), UDim2.fromOffset((i - 1) * 118, 0), function()
			ownedFilter = chip.key
			render()
		end)
		b:SetAttribute("Label", chip.label)
		b.MouseLeave:Connect(function()
			task.defer(paintFilters) -- after the hover effect's own reset
		end)
		filterButtons[chip.key] = b
	end
	filterRow = row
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
	grid.CellSize = UDim2.fromOffset(140, 128)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft = UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = scroll
	emptyLabel = text(w, "Empty", "", UDim2.new(1, -40, 0, 30), UDim2.new(0, 20, 0.5, -15), UiSkin.COLORS.textDim, UiSkin.FONT_TITLE)
	;(emptyLabel :: TextLabel).Visible = false
	screen.Parent = player:WaitForChild("PlayerGui")
	gui, window, list = screen, w, scroll
end

function SkinShopController.Open(stallName: string?)
	if type(stallName) == "string" then
		activeStall = stallName
	end
	if gui == nil then
		build()
	end
	-- one window at a time
	for _, name in { "InventoryController", "SettingsController", "CollectionController", "VisitController" } do
		local c = others[name]
		if c and c.Close then
			c.Close()
		end
	end
	if others.ShopController and others.ShopController.CloseAll then
		others.ShopController.CloseAll()
	end
	tab = TABS[1].key
	ownedFilter = "All" -- every visit starts with the whole Owned list
	for _, s in STALLS do
		if s.model == activeStall then
			tab = s.startTab -- the stall you walked up to decides the first tab (the centre stall opens on Shelves)
		end
	end
	render();
	(gui :: ScreenGui).Enabled = true
	log("opened at " .. activeStall)
end

-- ===== Mythic sparkles follow Settings "Reduce effects" on this screen =====

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function syncSparkle(emitter: Instance)
	if emitter:IsA("ParticleEmitter") and emitter.Name == "SkinSparkle" and reduceEffects() and emitter.Enabled then
		emitter.Enabled = false -- local only; the server turns it back on when the piece is shown again
	end
end

local function watchSparkles()
	local plots = workspace:WaitForChild("Plots", 30)
	if not plots then
		return
	end
	local function hook(d: Instance)
		if d:IsA("ParticleEmitter") and d.Name == "SkinSparkle" then
			syncSparkle(d)
			d:GetPropertyChangedSignal("Enabled"):Connect(function()
				syncSparkle(d)
			end)
		end
	end
	for _, d in plots:GetDescendants() do
		hook(d)
	end
	plots.DescendantAdded:Connect(hook)
	ClientState.OnChanged("settings", function()
		for _, d in plots:GetDescendants() do
			if d:IsA("ParticleEmitter") and d.Name == "SkinSparkle" then
				local visible = d.Parent and d.Parent:IsA("BasePart") and d.Parent.Transparency < 0.99
				d.Enabled = visible and not reduceEffects()
			end
		end
	end)
end

function SkinShopController.Init(controllers)
	others = controllers
end

function SkinShopController.Start()
	-- the stall's prompt opens the window; walking away closes it
	for _, s in STALLS do
		task.spawn(function()
			local stall = workspace:WaitForChild(s.model, if s.model == "SkinStall" then 60 else 20)
			local counter = stall and stall:WaitForChild("Counter", 10)
			local prompt = counter and counter:FindFirstChildWhichIsA("ProximityPrompt", true)
			if not prompt then
				warn(`[SkinShopController] Workspace.{s.model}.Counter has no ProximityPrompt: that stall can't be opened`)
				return
			end
			-- the centre Shelves & Pedestals stall can be closed for now (Config/Stock.ShelfStallOpen = false)
			local closed = s.model == "ShelfStall" and StockConfig.ShelfStallOpen == false
			if closed then
				-- HoursService (server) puts its own text back each time the market opens; keep "Coming soon" over it ("Closed" at night stays)
				local function comingSoon()
					if prompt.ActionText ~= "Closed" and prompt.ActionText ~= "Coming soon" then
						prompt.ActionText = "Coming soon"
					end
				end
				comingSoon()
				prompt:GetPropertyChangedSignal("ActionText"):Connect(comingSoon)
			end
			prompt.Triggered:Connect(function()
				if closed then
					local hud = others and others.HudController
					if hud and hud.Notify then
						hud.Notify("Info", "Shelves & Pedestals is coming soon! Skins are at the Skins Booth.")
					end
					return
				end
				SkinShopController.Open(s.model)
			end)
			log("ready: stall prompt hooked: " .. s.model)
		end)
	end
	task.spawn(watchSparkles)
	-- a floating "Fresh stock in m:ss" sign over the stall (so you can see the restock from the market floor without opening the window)
	task.spawn(function()
		local stall = workspace:WaitForChild("SkinStall", 60)
		local counter = stall and stall:WaitForChild("Counter", 10)
		if not (counter and counter:IsA("BasePart")) then
			return
		end
		local board = Instance.new("BillboardGui")
		board.Name = "RestockSign"
		board.Adornee = counter
		board.Size = UDim2.fromOffset(190, 34)
		board.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
		board.MaxDistance = 70
		board.AlwaysOnTop = false
		board.Parent = counter
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(34, 36, 42)
		label.BackgroundTransparency = 0.2
		label.TextScaled = true
		label.FontFace = UiSkin.FONT_TITLE
		label.TextColor3 = UiSkin.COLORS.accent
		label.Parent = board
		Instance.new("UICorner", label).CornerRadius = UDim.new(0, 8)
		local acc = 0
		RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 0.5 then
				return
			end
			acc = 0
			local left = math.max(0, math.floor(Stock.secondsLeft(now())))
			label.Text = string.format("Fresh stock in %d:%02d", left // 60, left % 60)
		end)
	end)
	-- live data: re-draw when skins or cash change; timer and restock while open
	ClientState.OnChanged("skins", function()
		if SkinShopController.IsOpen() then
			render()
		end
	end)
	ClientState.OnChanged("vouchers", function()
		if SkinShopController.IsOpen() and tab == "Voucher" then
			render()
		end
	end)
	ClientState.OnChanged("cash", function()
		if SkinShopController.IsOpen() and tab ~= "Owned" then
			render()
		end
	end)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.25 or not SkinShopController.IsOpen() then
			return
		end
		since = 0
		local left = math.max(0, math.floor(Stock.secondsLeft(now())))
		if timerLabel then
			timerLabel.Text = string.format("New stock in %d:%02d", left // 60, left % 60)
		end
		if tab ~= "Owned" and Stock.restockIndex(now()) ~= shownIndex then
			render()
		end
		local counter = stallCounter()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if counter and root and (root.Position - counter.Position).Magnitude > StockConfig.BuyMaxStuds + 6 then
			SkinShopController.Close()
		end
	end)
end

return SkinShopController
