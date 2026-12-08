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
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Stock = require(Shared:WaitForChild("Stock"))
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local StockConfig = require(Shared:WaitForChild("Config"):WaitForChild("Stock"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))
local UiSkin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local SecretFx = require(script.Parent.Parent:WaitForChild("SecretFx")) -- texture ids for the Secret card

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
-- "My Skins" from the HUD Menu (2026-12-04, Ace): the same window with only your owned skins and Use, from anywhere
-- (RequestApplySkin has no stall check: using a skin you own is fine anywhere). No stall tabs, no timer, no walk-away close.
local fromMenu = false
local MENU_TOP = 46 -- in menu mode the chips sit where the tabs were
local titleLabel: TextLabel? = nil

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

-- ===== The 3D picture (2026-12-04, Ace: "show the look of the skin like the inventory") =====
-- Each card gets an Art frame with the flat swatch as a placeholder; the real model (SkinModelController.Preview: the same
-- template + paint as in the shop) goes into a ViewportFrame only when the card scrolls near view, so a long Owned list
-- doesn't build 80 models at once on a phone.
local ART_H = 64
local pendingArt: { { holder: Frame, skin: any, kind: string } } = {}

local function art(parent: Instance, skin: any, kind: string): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Art"
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(6, 6)
	holder.Size = UDim2.new(1, -12, 0, ART_H)
	holder.Parent = parent
	local sw = swatch(holder, skin, kind)
	sw.AnchorPoint = Vector2.new(0.5, 0.5)
	sw.Position = UDim2.fromScale(0.5, 0.5)
	table.insert(pendingArt, { holder = holder, skin = skin, kind = kind })
	return holder
end

local function buildViewport(job: { holder: Frame, skin: any, kind: string })
	local models = others.SkinModelController
	local model = models and models.Preview and models.Preview(job.skin, job.kind)
	if model == nil then
		return -- keep the flat swatch
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Viewport"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(150, 146, 140)
	vp.LightColor = Color3.fromRGB(255, 248, 236)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.5)
	vp.ZIndex = job.holder.ZIndex
	model.Parent = vp
	-- frame it: a 3/4 view from the front (the template's front is its pivot LookVector), slightly from above
	local pivot = model:GetPivot()
	local boxCf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local aspect = math.max(1, job.holder.AbsoluteSize.X) / math.max(1, job.holder.AbsoluteSize.Y)
	local vHalf = math.tan(math.rad(cam.FieldOfView / 2))
	local footprint = math.max(size.X, size.Z) * 0.92
	local dist = math.max((size.Y / 2) / vHalf, (footprint / 2) / (vHalf * aspect)) * 1.12 + math.min(size.X, size.Z) / 2
	-- cash counters face the other way (their customer side is behind the pivot's LookVector): look from that side
	local yaw = if job.kind == "Cashier" then 180 - 24 else -24
	local dir = (pivot.Rotation * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-14), 0, 0)).LookVector
	local target = boxCf.Position
	cam.CFrame = CFrame.lookAt(target - dir * dist, target)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = job.holder
	local sw = job.holder:FindFirstChild("Swatch")
	if sw then
		sw:Destroy()
	end
end

-- builds the pictures of the cards in (or near) the visible part of the list
local function fillArt()
	if list == nil or #pendingArt == 0 then
		return
	end
	local top = list.AbsolutePosition.Y - 160
	local bottom = list.AbsolutePosition.Y + list.AbsoluteSize.Y + 160
	local keep = {}
	for _, job in pendingArt do
		if job.holder.Parent == nil then
			continue -- the list was redrawn
		end
		local y = job.holder.AbsolutePosition.Y
		if y > top and y < bottom then
			buildViewport(job)
		else
			table.insert(keep, job)
		end
	end
	pendingArt = keep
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

-- ===== Vouchers tab (Robux): buy a voucher, then pick ANY skin of that rarity (Epic / Legendary / Relic / Mythic); you see the skin first, nothing is random =====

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
	art(c, skin, skin.kind)
	text(c, "Name", skin.name, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 74))
	text(c, "Rarity", `{skin.rarity} · {skin.kind}`, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 92), UiTheme.rarityColor(skin.rarity))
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

-- Relic / Mythic stock cards (2026-12-04, Ace) also get an "R$" button: it buys that tier's voucher and, the moment the voucher arrives,
-- redeems it for THIS skin (one tap for the player; the server still checks everything in RequestRedeemVoucher).
local pendingRedeem: { skinId: string, tier: string }? = nil
local ROBUX_TIERS = { Relic = true, Mythic = true }

local function voucherFor(tier: string): any?
	for _, product in Monetization.PRODUCTS do
		if product.kind == "Voucher" and product.tier == tier then
			return product
		end
	end
	return nil
end

-- ===== The Secret card (2026-12-04, Ace: "make it worth the title secret") =====
-- A Secret card can't look like any other: black lacquer card, a gold border with light running round it, a SECRET sash
-- across the corner, a light sweep over the card every few seconds, glints, and the set's crest on the swatch (the eclipse
-- or the pearl). The teaser (not in stock) is the same card, veiled: a dark seal with a keyhole-like "?" and the odds.
-- Reduce effects keeps the look, no motion.
local SECRET_PAL = {
	bakunawa = { bg = Color3.fromRGB(22, 8, 12), tint = Color3.fromRGB(120, 14, 22), glow = Color3.fromRGB(255, 70, 50) },
	perlas = { bg = Color3.fromRGB(8, 26, 34), tint = Color3.fromRGB(30, 110, 124), glow = Color3.fromRGB(150, 236, 244) },
	kitsune = { bg = Color3.fromRGB(14, 12, 26), tint = Color3.fromRGB(170, 40, 30), glow = Color3.fromRGB(120, 170, 255) },
}
local SECRET_GOLD = Color3.fromRGB(246, 206, 110)

local decorateTier: (c: Frame, rarity: string, veiled: boolean) -> ()

-- Recolours the card's own panel gradient (HudSkinController.Panel's SkinGradient; a second UIGradient would fight it).
local function cardBackground(c: Frame, top: Color3, bottom: Color3, transparency: number)
	c.BackgroundColor3 = Color3.new(1, 1, 1)
	c.BackgroundTransparency = transparency
	local grad = c:FindFirstChild("SkinGradient")
	if not (grad and grad:IsA("UIGradient")) then
		grad = Instance.new("UIGradient")
		grad.Name = "SkinGradient"
		grad.Parent = c
	end
	(grad :: UIGradient).Rotation = 90;
	(grad :: UIGradient).Color = ColorSequence.new(top, bottom)
end
local function loop(inst: Instance, seconds: number, goal: { [string]: any }, reverses: boolean?, delay: number?)
	if ClientState.Get("settings.reduceEffects") == true then
		return
	end
	local t = TweenService:Create(inst, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, reverses == true, delay or 0), goal)
	t:Play()
end

local function decorateSecret(c: Frame, kindName: string?)
	local pal = SECRET_PAL[kindName or ""] or { bg = Color3.fromRGB(16, 12, 18), tint = Color3.fromRGB(70, 50, 90), glow = SECRET_GOLD }
	c.ClipsDescendants = true
	cardBackground(c, pal.bg, pal.tint, 0)
	-- gold border with a bright highlight running round it (its own frame: the card's UIStroke belongs to the hover effect)
	local border = Instance.new("Frame")
	border.Name = "SecretBorder"
	border.BackgroundTransparency = 1
	border.Size = UDim2.new(1, -4, 1, -4)
	border.Position = UDim2.fromOffset(2, 2)
	border.ZIndex = 8
	border.Active = false
	Instance.new("UICorner", border).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2.5
	stroke.Parent = border
	local run = Instance.new("UIGradient")
	run.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, SECRET_GOLD), ColorSequenceKeypoint.new(0.42, SECRET_GOLD), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.58, pal.glow), ColorSequenceKeypoint.new(1, SECRET_GOLD),
	})
	run.Parent = stroke
	loop(run, 2.4, { Rotation = 360 })
	border.Parent = c
	-- the SECRET sash across the top-right corner
	local sash = Instance.new("TextLabel")
	sash.Name = "SecretSash"
	sash.AnchorPoint = Vector2.new(0.5, 0.5)
	sash.Position = UDim2.new(1, -20, 0, 20)
	sash.Size = UDim2.fromOffset(96, 15)
	sash.Rotation = 45
	sash.BackgroundColor3 = SECRET_GOLD
	sash.BorderSizePixel = 0
	sash.Text = "SECRET"
	sash.FontFace = UiSkin.FONT_TITLE
	sash.TextScaled = true
	sash.TextColor3 = Color3.fromRGB(40, 22, 6)
	sash.ZIndex = 9
	local sg = Instance.new("UIGradient")
	sg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(196, 140, 50)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 236, 170)), ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 140, 50)) })
	sg.Parent = sash
	sash.Parent = c
	-- a light sweep over the whole card every few seconds
	local sweep = Instance.new("Frame")
	sweep.Name = "SecretSweep"
	sweep.Size = UDim2.fromScale(1, 1)
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BackgroundTransparency = 0
	sweep.BorderSizePixel = 0
	sweep.ZIndex = 7
	sweep.Active = false
	local band = Instance.new("UIGradient")
	band.Rotation = 25
	band.Offset = Vector2.new(-1.5, 0)
	band.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.5, 0.75),
		NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1) })
	band.Parent = sweep
	sweep.Parent = c
	loop(band, 3.2, { Offset = Vector2.new(1.5, 0) }, false, 1.2)
	-- glints twinkling on the card
	for i, spot in { Vector2.new(0.14, 0.18), Vector2.new(0.86, 0.5), Vector2.new(0.3, 0.62) } do
		local g = Instance.new("ImageLabel")
		g.Name = "SecretGlint"
		g.BackgroundTransparency = 1
		g.Image = SecretFx.TEX.glint
		g.ImageColor3 = if i == 2 then pal.glow else Color3.new(1, 1, 1)
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(spot.X, spot.Y)
		g.Size = UDim2.fromOffset(18, 18)
		g.ImageTransparency = 1
		g.ZIndex = 9
		g.Active = false
		g.Parent = c
		loop(g, 0.9, { ImageTransparency = 0.05, Size = UDim2.fromOffset(26, 26) }, true, i * 0.7)
	end
	-- names in gold
	for _, name in { "Name", "Rarity" } do
		local l = c:FindFirstChild(name)
		if l and l:IsA("TextLabel") then
			l.TextColor3 = if name == "Name" then Color3.fromRGB(255, 240, 210) else SECRET_GOLD
			l.ZIndex = 9
		end
	end
	for _, b in c:GetChildren() do -- buttons above the overlays
		if b:IsA("GuiButton") then
			b.ZIndex = 10
			for _, d in b:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 11
				end
			end
		end
	end
end

-- ===== Rarity frames for the other tiers (2026-12-04, Ace: "the similar outline like the secret for mythic, relic,
-- legendary etc") =====
-- Each step up adds something, so a card's tier reads at a glance and Secret stays on top:
--   Common / Uncommon: a thin outline in the rarity colour · Rare: thicker · Epic: a soft glow from the bottom
--   Legendary: the outline has a light running round it, and a sweep crosses the card
--   Relic: faster running light + a RELIC sash · Mythic: a running rainbow outline, MYTHIC sash, glints
-- A teaser (not in stock) gets the outline only, dimmed (Relic / Mythic keep the running light as a tease).
local TIER_LOOK = {
	Common = { thick = 1.5 },
	Uncommon = { thick = 1.5 },
	Rare = { thick = 2 },
	Epic = { thick = 2, glow = 0.8 },
	Legendary = { thick = 2.5, glow = 0.78, run = 3.4, sweep = 4.2 },
	Relic = { thick = 2.5, glow = 0.74, run = 2.6, sweep = 3.6, sash = "RELIC" },
	Mythic = { thick = 3, glow = 0.7, run = 2, sweep = 3.2, sash = "MYTHIC", glints = true, rainbow = true },
}
-- Each tier's card colour (2026-12-04, Ace: "the background colour like the secret for all of them, so kids are enticed"):
-- deep, rich gradients, lighter at the top. Secret keeps its own black lacquer (SECRET_PAL).
local TIER_BG = {
	Common = { Color3.fromRGB(92, 100, 116), Color3.fromRGB(44, 48, 58) },
	Uncommon = { Color3.fromRGB(46, 150, 86), Color3.fromRGB(16, 62, 36) },
	Rare = { Color3.fromRGB(46, 112, 220), Color3.fromRGB(16, 38, 104) },
	Epic = { Color3.fromRGB(146, 70, 226), Color3.fromRGB(52, 20, 104) },
	Legendary = { Color3.fromRGB(232, 160, 36), Color3.fromRGB(110, 56, 8) },
	Relic = { Color3.fromRGB(226, 86, 56), Color3.fromRGB(96, 22, 18) },
	Mythic = { Color3.fromRGB(232, 72, 186), Color3.fromRGB(58, 26, 132) },
}
local MYTHIC_RAINBOW = { Color3.fromRGB(255, 92, 190), Color3.fromRGB(168, 102, 255), Color3.fromRGB(90, 214, 255), Color3.fromRGB(255, 214, 110) }

local function raiseButtons(c: Frame)
	for _, b in c:GetChildren() do -- buttons above the overlays
		if b:IsA("GuiButton") then
			b.ZIndex = 10
			for _, d in b:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 11
				end
			end
		end
	end
end

decorateTier = function(c: Frame, rarity: string, veiled: boolean)
	local spec = TIER_LOOK[rarity]
	if spec == nil then
		return
	end
	local col = UiTheme.rarityColor(rarity)
	local running = spec.run ~= nil and (not veiled or spec.sash ~= nil)
	c.ClipsDescendants = true
	-- the tier's colour behind everything (a teaser: the same colour, darker and see-through)
	local bg = TIER_BG[rarity]
	if bg then
		local dim = if veiled then 0.5 else 0
		cardBackground(c, bg[1]:Lerp(Color3.new(0, 0, 0), dim), bg[2]:Lerp(Color3.new(0, 0, 0), dim), if veiled then 0.15 else 0)
		-- text that reads on any colour: a white name, the rarity in a light tint of its colour, both with a dark outline
		for _, name in { "Name", "Rarity", "State" } do
			local l = c:FindFirstChild(name)
			if l and l:IsA("TextLabel") then
				if name == "Name" then
					l.TextColor3 = Color3.fromRGB(255, 255, 255)
				elseif name == "Rarity" then
					l.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.55)
				elseif name == "State" and not veiled then
					l.TextColor3 = Color3.fromRGB(170, 255, 196) -- "Owned" / "In use": a bright mint that reads on every tier colour
				end
				l.TextStrokeColor3 = Color3.fromRGB(16, 10, 20)
				l.TextStrokeTransparency = 0.35
			end
		end
		-- a soft spotlight behind the picture so the model pops off the colour
		if not veiled then
			local spot = Instance.new("Frame")
			spot.Name = "ArtSpot"
			spot.AnchorPoint = Vector2.new(0.5, 0.5)
			spot.Position = UDim2.new(0.5, 0, 0, 38)
			spot.Size = UDim2.fromOffset(112, 60)
			spot.BackgroundColor3 = Color3.new(1, 1, 1)
			spot.BorderSizePixel = 0
			spot.ZIndex = 0
			spot.Active = false
			Instance.new("UICorner", spot).CornerRadius = UDim.new(0.5, 0)
			local sg = Instance.new("UIGradient")
			sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.78), NumberSequenceKeypoint.new(1, 1) })
			sg.Parent = spot
			spot.Parent = c
		end
	end
	-- the outline: its own frame (the card's UIStroke belongs to the hover effect)
	local border = Instance.new("Frame")
	border.Name = "TierBorder"
	border.BackgroundTransparency = 1
	border.Size = UDim2.new(1, -4, 1, -4)
	border.Position = UDim2.fromOffset(2, 2)
	border.ZIndex = 8
	border.Active = false
	Instance.new("UICorner", border).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new("UIStroke")
	stroke.Color = if running then Color3.new(1, 1, 1) else col
	stroke.Thickness = spec.thick
	stroke.Transparency = if veiled then 0.4 else 0
	stroke.Parent = border
	if running then
		local run = Instance.new("UIGradient")
		if spec.rainbow then
			local r = MYTHIC_RAINBOW
			run.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, r[1]), ColorSequenceKeypoint.new(0.3, r[2]), ColorSequenceKeypoint.new(0.48, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.6, r[3]), ColorSequenceKeypoint.new(0.8, r[4]), ColorSequenceKeypoint.new(1, r[1]),
			})
		else
			run.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, col), ColorSequenceKeypoint.new(0.42, col), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.58, col), ColorSequenceKeypoint.new(1, col),
			})
		end
		run.Parent = stroke
		loop(run, spec.run, { Rotation = 360 })
	end
	border.Parent = c
	if veiled then
		return
	end
	-- a soft glow of the rarity colour rising from the bottom of the card (under everything else)
	if spec.glow then
		local glow = Instance.new("Frame")
		glow.Name = "TierGlow"
		glow.BackgroundColor3 = col
		glow.BorderSizePixel = 0
		glow.Size = UDim2.fromScale(1, 1)
		glow.ZIndex = 0
		glow.Active = false
		local g = Instance.new("UIGradient")
		g.Rotation = -90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, spec.glow), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = glow
		glow.Parent = c
	end
	if spec.sweep then
		local sweep = Instance.new("Frame")
		sweep.Name = "TierSweep"
		sweep.Size = UDim2.fromScale(1, 1)
		sweep.BackgroundColor3 = Color3.new(1, 1, 1)
		sweep.BorderSizePixel = 0
		sweep.ZIndex = 7
		sweep.Active = false
		local band = Instance.new("UIGradient")
		band.Rotation = 25
		band.Offset = Vector2.new(-1.5, 0)
		band.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.46, 1), NumberSequenceKeypoint.new(0.5, 0.82),
			NumberSequenceKeypoint.new(0.54, 1), NumberSequenceKeypoint.new(1, 1) })
		band.Parent = sweep
		sweep.Parent = c
		loop(band, spec.sweep, { Offset = Vector2.new(1.5, 0) }, false, 1.6)
	end
	if spec.sash then
		local sash = Instance.new("TextLabel")
		sash.Name = "TierSash"
		sash.AnchorPoint = Vector2.new(0.5, 0.5)
		sash.Position = UDim2.new(1, -20, 0, 20)
		sash.Size = UDim2.fromOffset(96, 14)
		sash.Rotation = 45
		sash.BackgroundColor3 = Color3.new(1, 1, 1)
		sash.BorderSizePixel = 0
		sash.Text = spec.sash
		sash.FontFace = UiSkin.FONT_TITLE
		sash.TextScaled = true
		sash.TextColor3 = Color3.fromRGB(255, 255, 255)
		sash.TextStrokeTransparency = 0.6
		sash.ZIndex = 9
		local sg = Instance.new("UIGradient")
		sg.Color = if spec.rainbow
			then ColorSequence.new({ ColorSequenceKeypoint.new(0, MYTHIC_RAINBOW[1]), ColorSequenceKeypoint.new(0.5, MYTHIC_RAINBOW[2]), ColorSequenceKeypoint.new(1, MYTHIC_RAINBOW[3]) })
			else ColorSequence.new({ ColorSequenceKeypoint.new(0, col:Lerp(Color3.new(0, 0, 0), 0.25)), ColorSequenceKeypoint.new(0.5, col:Lerp(Color3.new(1, 1, 1), 0.25)), ColorSequenceKeypoint.new(1, col:Lerp(Color3.new(0, 0, 0), 0.25)) })
		sg.Parent = sash
		sash.Parent = c
	end
	if spec.glints then
		for i, spot in { Vector2.new(0.12, 0.2), Vector2.new(0.88, 0.46) } do
			local g = Instance.new("ImageLabel")
			g.Name = "TierGlint"
			g.BackgroundTransparency = 1
			g.Image = SecretFx.TEX.glint
			g.ImageColor3 = MYTHIC_RAINBOW[i + 1]
			g.AnchorPoint = Vector2.new(0.5, 0.5)
			g.Position = UDim2.fromScale(spot.X, spot.Y)
			g.Size = UDim2.fromOffset(14, 14)
			g.ImageTransparency = 1
			g.ZIndex = 9
			g.Active = false
			g.Parent = c
			loop(g, 1.1, { ImageTransparency = 0.1, Size = UDim2.fromOffset(22, 22) }, true, i * 0.8)
		end
	end
	raiseButtons(c)
end

-- A rarity that didn't roll this restock: you see what COULD come, not the skin itself.
-- card() sits below decorateSecret / decorateTier: it calls them (a local is only visible after its line)
local function card(skin: any, kind: string, order: number)
	local c = panel(list :: ScrollingFrame, "Card_" .. (if skin then skin.id else "Classic" .. kind), UDim2.new(), nil)
	c.LayoutOrder = order
	art(c, skin, kind)
	text(c, "Name", if skin then skin.name else `Classic {kind:lower()}`, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 74))
	local rarity = if skin then skin.rarity else "Classic"
	text(c, "Rarity", `{rarity} · {kind}`, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 92), if skin then UiTheme.rarityColor(skin.rarity) else UiSkin.COLORS.textDim)
	local id = if skin then skin.id else ""
	if tab ~= "Owned" then
		if owned(id) then
			text(c, "State", "Owned", UDim2.new(1, -16, 0, 26), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.good, UiSkin.FONT_TITLE)
		else
			local cash = ClientState.Get("cash") or 0
			if tryable(kind) then
				tryButton(c, skin, kind)
			end
			local voucher = if ROBUX_TIERS[skin.rarity] and skin.pass == nil then voucherFor(skin.rarity) else nil
			-- with an R$ button the cash button takes the middle third (or the left half when there is no Try)
			local buySize, buyPos
			if voucher then
				buySize = if tryable(kind) then UDim2.new(0.31, -6, 0, 30) else UDim2.new(0.5, -10, 0, 30)
				buyPos = if tryable(kind) then UDim2.new(0.38, 4, 1, -36) else UDim2.new(0, 8, 1, -36)
			else
				buySize = if tryable(kind) then UDim2.new(0.62, -10, 0, 30) else UDim2.new(1, -16, 0, 30)
				buyPos = if tryable(kind) then UDim2.new(0.38, 4, 1, -36) else UDim2.new(0, 8, 1, -36)
			end
			local pay, payText = UiTheme.myPrice(skin.price) -- VIP sees (and pays) 10% less
			button(c, "Buy", payText, buySize, buyPos, function()
				Remotes.RequestBuySkin:FireServer(skin.id)
				log("asked to buy", skin.id)
			end, if cash >= pay then UiSkin.COLORS.money else UiSkin.COLORS.textDim)
			if voucher then
				local live = voucher.productId > 0
				button(c, "Robux", if live then `R$ {voucher.price}` else "R$ soon",
					if tryable(kind) then UDim2.new(0.31, -8, 0, 30) else UDim2.new(0.5, -10, 0, 30),
					if tryable(kind) then UDim2.new(0.69, 2, 1, -36) else UDim2.new(0.5, 2, 1, -36), function()
						if not live then
							return
						end
						if vouchersHeld(skin.rarity) > 0 then
							Remotes.RequestRedeemVoucher:FireServer(skin.id) -- already holds one: spend it on this skin
						else
							pendingRedeem = { skinId = skin.id, tier = skin.rarity }
							Remotes.RequestPurchaseProduct:FireServer(voucher.id)
						end
						log("robux for", skin.id)
					end, if live then UiSkin.COLORS.accent else UiSkin.COLORS.textDim)
			end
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
	if skin and skin.rarity == "Secret" then
		decorateSecret(c, skin.look and skin.look.secret)
	elseif skin then
		decorateTier(c, skin.rarity, false)
	end
end

local function teaserCard(kind: string, rarity: string, order: number)
	local c = panel(list :: ScrollingFrame, `Teaser_{kind}_{rarity}`, UDim2.new(), nil)
	c.LayoutOrder = order
	local box = Instance.new("Frame")
	box.Name = "Mystery"
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, if kind == "Pedestal" then 14 else 22)
	box.Size = if kind == "Pedestal" then UDim2.fromOffset(36, 48) else UDim2.fromOffset(80, 34)
	box.BackgroundColor3 = Color3.fromRGB(46, 50, 58)
	box.BorderSizePixel = 0
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.rarityColor(rarity)
	stroke.Transparency = 0.4
	stroke.Parent = box
	box.Parent = c
	text(box, "Q", "?", UDim2.fromScale(1, 1), nil, UiTheme.rarityColor(rarity), UiSkin.FONT_TITLE)
	text(c, "Name", "???", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 74), UiSkin.COLORS.textDim)
	text(c, "Rarity", `{rarity} · {kind}`, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 92), UiTheme.rarityColor(rarity))
	text(c, "State", "Not in stock", UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 1, -32), UiSkin.COLORS.textDim, UiSkin.FONT_TITLE)
	c.BackgroundTransparency = 0.45 -- dimmer than a real card
	if rarity ~= "Secret" then
		decorateTier(c, rarity, true)
	end
	if rarity == "Secret" then
		-- the veiled Secret: still the black-and-gold card, the odds instead of a name
		decorateSecret(c, nil)
		local hours = math.floor((StockConfig.RestockSeconds or 300) / 3600 / (StockConfig.RarityChance.Secret or 0.0015) + 0.5)
		local name = c:FindFirstChild("Name")
		if name and name:IsA("TextLabel") then
			name.Text = "? ? ?"
		end
		local state = c:FindFirstChild("State")
		if state and state:IsA("TextLabel") then
			state.Text = `Very rare · 1 per {hours}h`
			state.TextColor3 = Color3.fromRGB(236, 214, 160)
			state.ZIndex = 9
		end
		box.BackgroundColor3 = Color3.fromRGB(14, 10, 14)
		stroke.Color = SECRET_GOLD
		stroke.Transparency = 0
		box.ZIndex = 9
		for _, d in box:GetDescendants() do
			if d:IsA("TextLabel") then
				d.TextColor3 = SECRET_GOLD
				d.ZIndex = 10
			end
		end
	end
end

-- The open tab keeps a gold outline (the skin's hover effect resets outlines on MouseLeave, so this runs after it too).
local function paintTabs()
	for name, b in tabButtons do
		b.Visible = not fromMenu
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
	local listTop = if fromMenu then MENU_TOP else LIST_TOP
	if filterRow then
		filterRow.Visible = onOwned
		filterRow.Position = UDim2.fromOffset(14, listTop)
	end
	if list then
		local top = if onOwned then listTop + FILTER_ROW_H else listTop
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
	pendingArt = {}
	task.delay(0.05, fillArt) -- after the grid has placed the new cards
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
	titleLabel = text(w, "Title", "SKINS STALL", UDim2.new(0.5, 0, 0, 30), UDim2.fromOffset(14, 8), UiSkin.COLORS.text, UiSkin.FONT_TITLE, Enum.TextXAlignment.Left)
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
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(fillArt) -- pictures for cards scrolled into view
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(140, 150) -- taller (2026-12-04): room for the 3D picture of the skin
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

-- startTab (optional): open on that tab ("Shelf", "Voucher", "Owned"...), used by the Shop Looks window's Pieces tiles
function SkinShopController.Open(stallName: string?, startTab: string?)
	if type(stallName) == "string" then
		activeStall = stallName
	end
	if gui == nil then
		build()
	end
	fromMenu = false
	if titleLabel then
		titleLabel.Text = "SKINS STALL"
	end
	if timerLabel then
		timerLabel.Visible = true
	end
	OneWindow.CloseOthers(others, SkinShopController) -- one window at a time
	tab = TABS[1].key
	ownedFilter = "All" -- every visit starts with the whole Owned list
	for _, s in STALLS do
		if s.model == activeStall then
			tab = s.startTab -- the stall you walked up to decides the first tab (the centre stall opens on Shelves)
		end
	end
	for _, t in TABS do
		if t.key == startTab then
			tab = t.key
		end
	end
	render();
	(gui :: ScreenGui).Enabled = true
	log("opened at " .. activeStall)
end

-- From the HUD Menu: your owned skins only (Use / In use), anywhere on the map.
function SkinShopController.OpenOwned()
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, SkinShopController)
	fromMenu = true
	tab = "Owned"
	ownedFilter = "All"
	if titleLabel then
		titleLabel.Text = "MY SKINS"
	end
	if timerLabel then
		timerLabel.Visible = false
	end
	render();
	(gui :: ScreenGui).Enabled = true
	log("opened from the menu")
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
	-- Streaming-safe (Phase 2.1): the Plots folder only exists on the client once a plot streams in, so
	-- keep retrying instead of giving up after one timed wait (the hook below covers plots that stream in later).
	local plots = workspace:WaitForChild("Plots", 30)
	while not plots do
		task.wait(5)
		plots = workspace:WaitForChild("Plots", 30)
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
			-- Streaming-safe (Phase 2.1): stalls stream in and back out; wait for each (re)appearance and
			-- hook the prompt again instead of giving up after one timed wait.
			while true do
				local stall = workspace:WaitForChild(s.model, if s.model == "SkinStall" then 60 else 20)
				local counter = stall and stall:WaitForChild("Counter", 10)
				local prompt = counter and counter:FindFirstChildWhichIsA("ProximityPrompt", true)
				if not prompt then
					warn(`[SkinShopController] Workspace.{s.model}.Counter not streamed in yet; retrying until it is`)
					task.wait(5)
					continue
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
				-- 2026-12-08: the booth opens the Shop Looks window on Pieces; its tiles open this window on a tab
				local looks = others.ShopLooksController
				if looks and looks.Open and s.model == "SkinStall" then
					looks.Open("Pieces", "SkinStall")
				else
					SkinShopController.Open(s.model)
				end
			end)
			log("ready: stall prompt hooked: " .. s.model)
			-- the prompt streams out with the stall: wait for it to go away, then look for the next one
			prompt.Destroying:Wait()
			end
		end)
	end
	task.spawn(watchSparkles)
	-- a floating "Fresh stock in m:ss" sign over the stall (so you can see the restock from the market floor without opening the window)
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): the stall streams in and back out; re-create the sign each time it appears.
		while true do
			local stall = workspace:WaitForChild("SkinStall", 60)
			local counter = stall and stall:WaitForChild("Counter", 10)
			if not (counter and counter:IsA("BasePart")) then
				task.wait(5)
				continue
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
		local beat = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 0.5 then
				return
			end
			acc = 0
			local left = math.max(0, math.floor(Stock.secondsLeft(now())))
			label.Text = string.format("Fresh stock in %d:%02d", left // 60, left % 60)
		end)
		-- the sign streams out with the counter: stop the timer, then wait for the stall to come back
		counter.Destroying:Wait()
		beat:Disconnect()
		end
	end)
	-- live data: re-draw when skins or cash change; timer and restock while open
	ClientState.OnChanged("skins", function()
		if SkinShopController.IsOpen() then
			render()
		end
	end)
	ClientState.OnChanged("vouchers", function()
		-- a voucher bought from a stock card's R$ button: redeem it for that skin right away
		local want = pendingRedeem
		if want and vouchersHeld(want.tier) > 0 then
			pendingRedeem = nil
			Remotes.RequestRedeemVoucher:FireServer(want.skinId)
			log("redeeming the new voucher for", want.skinId)
		end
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
		if tab ~= "Owned" and not fromMenu and Stock.restockIndex(now()) ~= shownIndex then
			render()
		end
		local counter = if fromMenu then nil else stallCounter()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if counter and root and (root.Position - counter.Position).Magnitude > StockConfig.BuyMaxStuds + 6 then
			SkinShopController.Close()
		end
	end)
end

return SkinShopController
