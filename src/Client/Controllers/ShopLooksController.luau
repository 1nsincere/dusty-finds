-- ShopLooksController.luau (StarterPlayerScripts.Client.Controllers.ShopLooksController)
-- Purpose: ONE "Shop Looks" window for both warehouse counters (Ace + Sean OK 2026-12-08). Three tabs: My Looks, Themes, Pieces.
--   Themes: drawn shop-picture cards grouped Free / Coins / Premium / Collector Sets, ONE button per card.
--   Pieces: shelves, pedestals and counters built right here (3D cards): what's in stock now, then the ones you own.
--   "Change one colour": a tool under the big showcase (wall / floor / trim / accent swatches) instead of a separate tab.
-- The showcase on the left repaints when you tap something. Try = the 60 s preview in your shop; when it ends this window opens
-- again on the same tab and card, so you never walk back and press E to try the next one. A thing you buy here goes on at once.
-- Colours mean the same everywhere: green free, gold coins, purple Robux.
-- Owner: Dev 1 (Ace) for Dev 3 (Sean). Depends on: Config.Themes / Paints / Skins / Stock / Monetization / UiSkin, Shared.Stock,
-- Remotes (RequestBuyTheme, RequestApplyTheme, RequestBuyPaint, RequestApplyPaint, RequestBuySkin, RequestApplySkin,
-- RequestPurchasePass: the same calls as the old windows and the Collector's Corner), ClientState, OneWindow, PreviewController,
-- SkinModelController (3D pictures), SkinShopController / PaintShopController (vouchers and premium colours only).
-- The server checks every request (buying only works at the counters, it checks the distance).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Stock = require(Shared:WaitForChild("Stock"))
local Themes = require(Config:WaitForChild("Themes"))
local Paints = require(Config:WaitForChild("Paints"))
local Skins = require(Config:WaitForChild("Skins"))
local Rarities = require(Config:WaitForChild("Rarities"))
local StockConfig = require(Config:WaitForChild("Stock"))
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
	secret = Color3.fromRGB(14, 10, 14),
	secretGold = Color3.fromRGB(236, 196, 104),
}

-- Two screens share this window (Ace 2026-12-09): FURNITURE SKINS (shelves, pedestals, counters + vouchers) and
-- SHOP THEMES (the whole shop's look and colours). Each has its own title, colour and tabs.
local TABS = {
	{ key = "Mine", icon = "⭐", label = { furniture = "My Skins", themes = "My Themes" } },
	{ key = "Themes", icon = "🏠", label = { themes = "Themes" } },
	{ key = "Pieces", icon = "🪑", label = { furniture = "Skins Shop" } },
	{ key = "Vouchers", icon = "🎟️", label = { furniture = "Vouchers" } },
}
local MODES = {
	furniture = { title = "FURNITURE SKINS", color = Color3.fromRGB(240, 178, 58) },
	themes = { title = "SHOP THEMES", color = Color3.fromRGB(120, 200, 235) },
}
local KINDS = {
	{ key = "Shelf", icon = "🗄️", label = "Shelves" },
	{ key = "Pedestal", icon = "🏛️", label = "Pedestals" },
	{ key = "Cashier", icon = "🧾", label = "Counters" },
}
local SLOT_ICON = { Wall = "🧱", Floor = "🪵", Trim = "📏", Accent = "✨" }

-- ===== state =====
local gui: ScreenGui? = nil
local scroll: ScrollingFrame? = nil
local tabButtons: { [string]: TextButton } = {}
local tab = "Themes"
local mode = "themes" -- "furniture" | "themes"
local at: string? = nil -- the counter it was opened at ("PaintCounter" | "SkinStall"); walking away from it closes the window
local selected: any = nil -- { theme = ... } | { skin = ..., kind = ... } | nil (= your shop right now)
local colourMode = false -- the "Change one colour" tool is open in the showcase
local colourSlot = "Wall"
local draft: { [string]: string } = {} -- the colours being tried in the tool (paint ids, "" = original)
local pieceKind = "Shelf"
local showMoreColours = false
local showcase: any = nil
local cards: { [string]: Frame } = {}
local stockLabel: TextLabel? = nil
local shownIndex = -1
local pendingArt: { { holder: Frame, skin: any, kind: string } } = {}
local pendingApply = { paints = {} :: { [string]: string }, skins = {} :: { [string]: string } } -- bought here: put it on once it is yours
local reopen: any = nil -- the window's place, saved when Try closes it; reopened when the preview ends
local lastLook: string? = nil
local previewHooked = false

local function log(...)
	if DEBUG then
		print("[ShopLooksController]", ...)
	end
end

local function now(): number
	return workspace:GetServerTimeNow()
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
	-- fixed sizes from one six-step scale (28, 22, 18, 16, 14, 12) so equal things read equal, and regular body text:
	-- titles, tabs and buttons keep Oswald Bold (Shop Looks polish, Sean / Ace 2026-12-11)
	l.TextScaled = false
	l.TextSize = maxText or 14
	l.TextWrapped = true
	l.FontFace = if title then UiSkin.FONT_TITLE else UiSkin.FONT_BODY
	l.TextColor3 = color or C.cream
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Text = value
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxText or 14
	limit.Parent = l
	return l
end

local function isLight(color: Color3): boolean
	return (color.R * 0.3 + color.G * 0.59 + color.B * 0.11) > 0.62
end

local function pop(object: GuiObject)
	local s = object:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = object
	s.Scale = 0.96
	TweenService:Create(s, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- recolour a bigButton (face, edge, readable text)
local function tint(b: TextButton, color: Color3)
	b.BackgroundColor3 = color
	b.TextColor3 = if isLight(color) then C.ink else Color3.new(1, 1, 1)
	local edge = b:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = color:Lerp(Color3.new(0, 0, 0), 0.45)
	end
end

-- a chunky game button: coloured face, darker edge, pops a little when pressed
local function bigButton(parent: Instance, name: string, text: string, color: Color3, size: UDim2, position: UDim2?, onClick: (() -> ())?, textSize: number?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Position = position or UDim2.new()
	b.AutoButtonColor = onClick ~= nil
	b.Text = text
	b.TextScaled = false
	b.TextSize = textSize or 18
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.FontFace = UiSkin.FONT_TITLE
	b.Parent = parent
	corner(b, 8) -- controls 8: fits inside the 10 px window, showcase and cards
	stroke(b, color, 1.5)
	tint(b, color)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205))
	grad.Rotation = 90
	grad.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = b
	if onClick then
		b.Activated:Connect(function()
			pop(b)
			onClick()
		end)
	end
	return b
end

local function hint(text: string)
	local hud = others.HudController
	if hud and hud.Notify then
		hud.Notify("Info", text)
	end
end

local function partOf(name: string): BasePart?
	local thing = workspace:FindFirstChild(name)
	if thing and thing:IsA("Model") then
		thing = thing.PrimaryPart or thing:FindFirstChildWhichIsA("BasePart", true)
	end
	return if thing and thing:IsA("BasePart") then thing else nil
end

local function distanceTo(name: string): number
	local part = partOf(name)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if part == nil or root == nil then
		return math.huge
	end
	return (root.Position - part.Position).Magnitude
end

local function near(name: string): boolean
	return distanceTo(name) <= Paints.BuyMaxStuds
end

-- ===== what the player has =====

local function paintsState(): any
	local p = ClientState.Get("paints")
	return if type(p) == "table" then p else { owned = {}, wall = "", floor = "", trim = "", accent = "" }
end

local function paintOwned(id: string): boolean
	local owned = paintsState().owned
	return id == "" or (type(owned) == "table" and owned[id] == true)
end

local function paintInUse(slot: string): string
	local v = paintsState()[Paints.FIELD[slot]]
	return if type(v) == "string" then v else ""
end

local function skinsState(): any
	local s = ClientState.Get("skins")
	return if type(s) == "table" then s else { owned = {} }
end

local function skinOwned(id: string): boolean
	local owned = skinsState().owned
	return id == "" or (type(owned) == "table" and owned[id] == true)
end

local function skinInUse(kind: string): string
	local v = skinsState()[Skins.FIELD[kind]]
	return if type(v) == "string" then v else ""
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
	local out = {}
	for _, slot in Paints.KINDS do
		out[slot] = slotColor(paintInUse(slot), slot)
	end
	return out
end

local function draftColors(): { [string]: Color3 }
	local out = {}
	for _, slot in Paints.KINDS do
		out[slot] = slotColor(draft[slot], slot)
	end
	return out
end

-- one string for "everything you have on": a change while the window is open = celebrate
local function lookSignature(): string
	local parts = {}
	for _, slot in Paints.KINDS do
		table.insert(parts, paintInUse(slot))
	end
	for _, k in KINDS do
		table.insert(parts, skinInUse(k.key))
	end
	return table.concat(parts, "|")
end

local function setCount(theme: any): number
	return Themes.setProgress(theme, if type(skinsState().owned) == "table" then skinsState().owned else {})
end

-- ===== Try (60 s preview): close, and come back to the same place when it ends =====

local function snapshot(): any
	return { mode = mode,
		tab = tab, at = at, selected = selected, colourMode = colourMode, colourSlot = colourSlot, draft = table.clone(draft),
		pieceKind = pieceKind, showMoreColours = showMoreColours, canvas = if scroll then scroll.CanvasPosition else Vector2.zero,
	}
end

local function hookPreview(pv: any)
	if previewHooked or type(pv.OnStopped) ~= "function" then
		return
	end
	previewHooked = true
	pv.OnStopped(function()
		local back = reopen
		reopen = nil
		if back then
			task.delay(0.35, function() -- after the preview has walked you back to the counter
				ShopLooksController.Open(back.tab, back.at, back)
			end)
		end
	end)
end

local function startTry(run: (pv: any) -> boolean)
	local pv = others.PreviewController
	if not pv then
		return
	end
	hookPreview(pv)
	local back = snapshot()
	if run(pv) then
		reopen = back
		ShopLooksController.Close()
	else
		hint("Can't try that here right now.")
	end
end

local function tryTheme(theme: any)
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
		for _, id in if pass and pass.grants and pass.grants.skins then pass.grants.skins else {} do
			table.insert(skinIds, id)
		end
	end
	startTry(function(pv)
		return (pv.TryTheme(theme.name, Themes.paintIds(theme), skinIds))
	end)
end

local function tryOne(kind: string, id: string)
	startTry(function(pv)
		return (pv.Try(kind, id))
	end)
end

-- ===== the ONE button of each thing: text, colour, action (nil = nothing to press), a short "how" line =====

local function atCounter(counter: string, where: string, run: () -> ()): () -> ()
	return function()
		if near(counter) then
			run()
		else
			hint(where)
		end
	end
end
local AT_PAINT = "🎨 Buy this at the Paint Bar upstairs in the market. You can still tap Try."
local AT_SKINS = "🪑 Buy this at the Skins Booth in the market. You can still tap Try!"

local function themeAction(theme: any): (string, Color3, (() -> ())?, string)
	local owned = paintsState().owned or {}
	if Themes.isInUse(theme, paintsState()) then
		return "Using ✓", C.dim, nil, "This is your shop now"
	end
	if Themes.ownsAll(theme, owned) then
		return "Use", C.use, function()
			Remotes.RequestApplyTheme:FireServer(theme.id)
		end, "Yours: use it any time"
	end
	local function claim()
		Remotes.RequestBuyTheme:FireServer(theme.id) -- the server puts a bought theme straight on
	end
	if theme.tier == "free" then
		return "Get free", C.free, atCounter("PaintCounter", AT_PAINT, claim), "Free for everyone"
	elseif theme.tier == "cash" then
		local price, priceText = UiTheme.myPrice(Themes.price(theme, owned) or 0)
		local cash = ClientState.Get("cash") or 0
		return priceText, if cash >= price then C.coin else C.dim, atCounter("PaintCounter", AT_PAINT, function()
			if cash < price then
				hint("Not enough coins yet. Sell a few more finds.")
				return
			end
			claim()
		end), "Buy with coins"
	elseif theme.tier == "skinset" then
		local have, need = setCount(theme), Themes.SET_PIECES_NEEDED
		if have >= need then
			return "Get free", C.free, atCounter("PaintCounter", AT_PAINT, claim), `You own all {need} {theme.skinset} pieces`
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
		return `🔒 0/{need}`, C.dim, nil, `Collect all {need} {theme.skinset} pieces to unlock it free`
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

local function pieceAction(skin: any?, kind: string): (string, Color3, (() -> ())?)
	local id = if skin then skin.id else ""
	if skinInUse(kind) == id then
		return "Using ✓", C.dim, nil
	end
	if skinOwned(id) then
		return "Use", C.use, function()
			Remotes.RequestApplySkin:FireServer(kind, id)
		end
	end
	local pay, payText = UiTheme.myPrice((skin :: any).price or 0)
	local cash = ClientState.Get("cash") or 0
	return payText, if cash >= pay then C.coin else C.dim, atCounter("SkinStall", AT_SKINS, function()
		if cash < pay then
			hint("Not enough coins yet. Sell a few more finds!")
			return
		end
		pendingApply.skins[id] = kind
		Remotes.RequestBuySkin:FireServer(id)
	end)
end

local function colourAction(slot: string, id: string): (string, Color3, (() -> ())?, string)
	local paint = if id ~= "" then Paints.BY_ID[id] else nil
	local name = if paint then paint.name else "Original"
	if paintInUse(slot) == id then
		return "Using ✓", C.dim, nil, `{name}: on your shop now`
	end
	if paintOwned(id) then
		return "Use", C.use, function()
			Remotes.RequestApplyPaint:FireServer(slot, id)
		end, `{name}: yours`
	end
	if paint and paint.premium then
		return "💎 Get it", C.robux, function()
			local ps = others.PaintShopController
			if ps then
				ps.Open("Premium") -- premium colours are sold as Robux sets there
			end
		end, `{name}: a Premium colour`
	end
	local pay, payText = UiTheme.myPrice((paint :: any).price or 0)
	local cash = ClientState.Get("cash") or 0
	return payText, if cash >= pay then C.coin else C.dim, atCounter("PaintCounter", AT_PAINT, function()
		if cash < pay then
			hint("Not enough coins yet. Sell a few more finds.")
			return
		end
		pendingApply.paints[id] = slot
		Remotes.RequestBuyPaint:FireServer(id)
	end), `{name}: buy with coins`
end

-- ===== pictures =====

type ShopPic = { box: Frame, wall: Frame, floor: Frame, planks: { Frame }, trims: { GuiObject }, accents: { Frame }, frames: { UIStroke } }

local ITEM_DOTS = { Color3.fromRGB(232, 96, 86), Color3.fromRGB(86, 170, 232), Color3.fromRGB(250, 214, 92), Color3.fromRGB(120, 200, 120) }

-- a little drawn shop: wall, window, trim band, plank floor, two shelves with goods and a counter, in the given colours
local function drawShop(parent: Instance, colors: { [string]: Color3 }, big: boolean?): ShopPic
	local pic: ShopPic = { box = nil :: any, wall = nil :: any, floor = nil :: any, planks = {}, trims = {}, accents = {}, frames = {} }
	local box = frame(parent, "ShopPic", colors.Wall, UDim2.fromScale(1, 1))
	box.ClipsDescendants = true
	corner(box, 4) -- nested: the card / showcase radius 10 minus its 8-10 px inset, never under 4
	pic.box, pic.wall = box, box
	local win = frame(box, "Window", C.sky, UDim2.fromScale(0.28, 0.32), UDim2.fromScale(0.36, 0.1))
	corner(win, 4)
	table.insert(pic.frames, stroke(win, colors.Trim, if big then 4 else 2))
	local mullion = frame(win, "Mullion", colors.Trim, UDim2.new(0, if big then 3 else 2, 1, 0), UDim2.fromScale(0.5, 0))
	mullion.AnchorPoint = Vector2.new(0.5, 0)
	table.insert(pic.trims, mullion)
	local lamp = frame(box, "Lamp", Color3.fromRGB(255, 226, 140), UDim2.fromScale(0.07, 0.07), UDim2.fromScale(0.465, 0))
	lamp.SizeConstraint = Enum.SizeConstraint.RelativeYY
	corner(lamp, 99)
	local floor = frame(box, "Floor", colors.Floor, UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0.66))
	pic.floor = floor
	for i = 1, 3 do
		table.insert(pic.planks, frame(floor, "Plank" .. i, colors.Floor:Lerp(Color3.new(0, 0, 0), 0.18), UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, i * 0.26)))
	end
	table.insert(pic.trims, frame(box, "TrimBand", colors.Trim, UDim2.fromScale(1, 0.05), UDim2.fromScale(0, 0.62)))
	for side = 0, 1 do
		local shelf = frame(box, "Shelf" .. side, colors.Accent, UDim2.fromScale(0.22, 0.46), UDim2.fromScale(if side == 0 then 0.06 else 0.72, 0.28))
		corner(shelf, 3)
		table.insert(pic.accents, shelf)
		for row = 1, 2 do
			table.insert(pic.trims, frame(shelf, "Board" .. row, colors.Trim, UDim2.fromScale(0.9, 0.06), UDim2.fromScale(0.05, row * 0.38)))
			for k = 0, 2 do
				local dot = frame(shelf, "Item", ITEM_DOTS[(row + k + side) % #ITEM_DOTS + 1], UDim2.fromScale(0.2, 0.15), UDim2.fromScale(0.1 + k * 0.3, row * 0.38 - 0.15))
				corner(dot, 3)
			end
		end
	end
	local counter = frame(box, "Counter", colors.Trim, UDim2.fromScale(0.3, 0.2), UDim2.fromScale(0.35, 0.6))
	corner(counter, 3)
	table.insert(pic.trims, counter)
	local top = frame(counter, "Top", colors.Accent, UDim2.fromScale(1.08, 0.22), UDim2.fromScale(-0.04, 0))
	corner(top, 2)
	table.insert(pic.accents, top)
	return pic
end

local function paintShop(pic: ShopPic, colors: { [string]: Color3 }, animate: boolean)
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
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

-- the real 3D model of a shelf / pedestal / counter skin in a ViewportFrame (same model as in the shop: SkinModelController.Preview)
local function viewport(holder: Frame, skin: any?, kind: string, spin: boolean?)
	local models = others.SkinModelController
	local ok, model = pcall(function()
		return models and models.Preview and models.Preview(skin, kind)
	end)
	if not ok or model == nil then
		return
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Viewport"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(150, 146, 140)
	vp.LightColor = Color3.fromRGB(255, 248, 236)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.5)
	vp.ZIndex = holder.ZIndex + 1
	model.Parent = vp
	local pivot = model:GetPivot()
	local boxCf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local aspect = math.max(1, holder.AbsoluteSize.X) / math.max(1, holder.AbsoluteSize.Y)
	local vHalf = math.tan(math.rad(cam.FieldOfView / 2))
	local footprint = math.max(size.X, size.Z) * 0.92
	local dist = math.max((size.Y / 2) / vHalf, (footprint / 2) / (vHalf * aspect)) * 1.12 + math.min(size.X, size.Z) / 2
	local baseYaw = if kind == "Cashier" then 180 - 24 else -24 -- cash counters face the other way
	local target = boxCf.Position
	local function aim(yaw: number)
		local dir = (pivot.Rotation * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-14), 0, 0)).LookVector
		cam.CFrame = CFrame.lookAt(target - dir * dist, target)
	end
	aim(baseYaw)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = holder
	if spin then
		-- the showcase turns the piece slowly so it feels like a real object on a turntable
		task.spawn(function()
			local t = 0
			while vp.Parent do
				t += task.wait()
				aim(baseYaw + math.sin(t * 0.8) * 35)
			end
		end)
	end
end

-- builds the 3D pictures of the cards that are on (or near) the screen, so a long list never builds every model at once
local function fillArt()
	if scroll == nil or #pendingArt == 0 then
		return
	end
	local top = scroll.AbsolutePosition.Y - 160
	local bottom = scroll.AbsolutePosition.Y + scroll.AbsoluteSize.Y + 160
	local keep = {}
	for _, job in pendingArt do
		if job.holder.Parent == nil then
			continue
		end
		local y = job.holder.AbsolutePosition.Y
		if y > top and y < bottom then
			viewport(job.holder, job.skin, job.kind)
		else
			table.insert(keep, job)
		end
	end
	pendingArt = keep
end

-- confetti over the showcase picture when a new look goes on
local function celebrate()
	if not showcase then
		return
	end
	local host = showcase.holder :: Frame
	local colors = { C.gold, C.free, C.robux, Color3.fromRGB(255, 120, 150), Color3.fromRGB(110, 200, 255) }
	for i = 1, 26 do
		local bit = frame(host, "Confetti", colors[i % #colors + 1], UDim2.fromOffset(7, 11), UDim2.fromScale(0.5, 0.45))
		bit.ZIndex = 20
		bit.Rotation = math.random(0, 360)
		local angle = math.random() * math.pi * 2
		local dist = 0.25 + math.random() * 0.35
		TweenService:Create(bit, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + math.cos(angle) * dist, 0.6 + math.sin(angle) * dist * 0.8),
			Rotation = bit.Rotation + math.random(-200, 200),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(1, function()
			bit:Destroy()
		end)
	end
	local banner = label(host, "Yay", "✨ Looking good! ✨", UDim2.fromScale(0.9, 0.2), UDim2.fromScale(0.05, 0.04), C.gold, true, nil, 26)
	banner.TextScaled = true -- unchanged on purpose (confetti banner not in the approved polish)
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

local function setButton(b: TextButton, text: string, color: Color3, run: (() -> ())?)
	b.Visible = true
	b.Text = text
	tint(b, color)
	b.AutoButtonColor = run ~= nil
end

local renderColourTool: () -> ()

-- Collector Set themes are a mystery (Ace 2026-12-09): no name, colours or preview until all 3 pieces are yours
-- (or the theme already is). The text must not name the set either.
local VEIL = { Wall = Color3.fromRGB(36, 28, 40), Floor = Color3.fromRGB(26, 20, 30), Trim = Color3.fromRGB(58, 46, 66), Accent = Color3.fromRGB(58, 46, 66) }
local function isSecretSet(theme: any): boolean
	return theme.tier == "skinset" and setCount(theme) < Themes.SET_PIECES_NEEDED
		and not Themes.ownsAll(theme, paintsState().owned or {}) and not Themes.isInUse(theme, paintsState())
end
local function secretHint(theme: any): string
	return `Collect the shelf, pedestal and cashier of one {theme.rarity} set to reveal it ({setCount(theme)}/{Themes.SET_PIECES_NEEDED}).`
end

local function showSelected(animate: boolean)
	if not showcase then
		return
	end
	local sc = showcase
	for id, card in cards do
		local s = card:FindFirstChild("Pick") :: UIStroke?
		if s then
			local pickedId = if selected == nil then nil
				elseif selected.theme then "T_" .. selected.theme.id
				else "P_" .. (if selected.skin then selected.skin.id else "Classic" .. selected.kind)
			s.Transparency = if id == pickedId then 0 else 1
		end
	end
	sc.info.Visible = not colourMode
	sc.tool.Visible = colourMode
	sc.colourChip.Text = if colourMode then "✓ Done" else "🎨 Change one colour"
	tint(sc.colourChip, if colourMode then C.use else C.cardEdge)
	sc.runAction, sc.runTry = nil, nil
	-- piece picture vs drawn shop
	local piece = selected and not selected.theme and not colourMode
	sc.pic.box.Visible = not piece
	sc.pieceView.Visible = piece and true or false
	sc.colourChip.Visible = not piece
	if colourMode then
		renderColourTool()
		paintShop(sc.pic, draftColors(), animate)
		local id = draft[colourSlot] or ""
		local text, color, run = colourAction(colourSlot, id)
		setButton(sc.action, text, color, run)
		sc.runAction = run
		sc.try.Visible = id ~= paintInUse(colourSlot)
		sc.runTry = function()
			tryOne(colourSlot, id)
		end
		return
	end
	if selected == nil then
		paintShop(sc.pic, currentColors(), animate)
		sc.pill.Visible = false
		sc.name.Text = "Your shop right now"
		sc.note.Text = if tab == "Pieces" then "Tap a piece to see it here." else "Tap any look to see it here."
		sc.action.Visible = false
		sc.try.Visible = false
		return
	end
	sc.pill.Visible = true
	if selected.theme then
		local theme = selected.theme
		if isSecretSet(theme) then
			paintShop(sc.pic, VEIL, animate)
			sc.name.Text = "???"
			sc.note.Text = secretHint(theme)
			sc.pill.Text = theme.rarity
			sc.pill.BackgroundColor3 = UiTheme.rarityColor(theme.rarity)
			setButton(sc.action, `🔒 {setCount(theme)}/{Themes.SET_PIECES_NEEDED}`, C.dim, nil)
			sc.colourChip.Visible = false
			sc.try.Visible = false
			return
		end
		paintShop(sc.pic, themeColors(theme), animate)
		sc.name.Text = theme.name
		local text, color, run, how = themeAction(theme)
		sc.note.Text = `{theme.note or ""}\n{how}`
		local pill = TIER_PILL[theme.tier] or TIER_PILL.cash
		sc.pill.Text = pill[1]
		sc.pill.BackgroundColor3 = pill[2]
		setButton(sc.action, text, color, run)
		sc.runAction = run
		sc.try.Visible = run ~= nil and #Themes.paintIds(theme) > 0
		sc.runTry = function()
			tryTheme(theme)
		end
		return
	end
	-- a piece
	local skin, kind = selected.skin, selected.kind
	if sc.pieceView:GetAttribute("Showing") ~= (if skin then skin.id else "Classic" .. kind) then
		for _, child in sc.pieceView:GetChildren() do
			child:Destroy()
		end
		sc.pieceView:SetAttribute("Showing", if skin then skin.id else "Classic" .. kind)
		viewport(sc.pieceView, skin, kind, true)
	end
	local kindName = ({ Shelf = "Shelf", Pedestal = "Pedestal", Cashier = "Cash counter" })[kind] or kind
	sc.name.Text = if skin then skin.name else `Classic {kindName:lower()}`
	local rarity = if skin then skin.rarity else "Classic"
	sc.pill.Text = rarity
	sc.pill.BackgroundColor3 = if skin then UiTheme.rarityColor(rarity) else C.dim
	sc.note.Text = `{kindName}` .. (if skin and skin.note then `\n{skin.note}` else "")
	local text, color, run = pieceAction(skin, kind)
	setButton(sc.action, text, color, run)
	sc.runAction = run
	local id = if skin then skin.id else ""
	sc.try.Visible = (kind == "Shelf" or kind == "Pedestal") and id ~= "" and skinInUse(kind) ~= id
	sc.runTry = function()
		tryOne(kind, id)
	end
end

-- ===== the "Change one colour" tool =====

-- the colours a slot can show: the original, yours, the shop's colours (classic first, then the colour families), premium last
local function coloursFor(slot: string): { string }
	local out, seen = { "" }, { [""] = true }
	local function add(id: string)
		if not seen[id] then
			seen[id] = true
			table.insert(out, id)
		end
	end
	for _, paint in Paints.LIST do
		if paint.kind == slot and paintOwned(paint.id) then
			add(paint.id)
		end
	end
	for _, pass in { false, true } do
		for _, paint in Paints.LIST do
			if paint.kind == slot and paint.pass == nil and paint.skinset == nil and not paint.premium and (paint.palette ~= nil) == pass then
				add(paint.id)
			end
		end
	end
	for _, paint in Paints.LIST do
		if paint.kind == slot and paint.premium then
			add(paint.id)
		end
	end
	return out
end

renderColourTool = function()
	local sc = showcase
	if not sc then
		return
	end
	for slot, b in sc.slotButtons do
		local dot = b:FindFirstChild("Dot") :: Frame
		dot.BackgroundColor3 = slotColor(draft[slot], slot)
		local edge = b:FindFirstChild("Edge") :: UIStroke
		edge.Color = if slot == colourSlot then C.gold else C.cardEdge
		edge.Thickness = if slot == colourSlot then 2 else 1.5
	end
	local strip = sc.strip :: ScrollingFrame
	if strip:GetAttribute("Slot") ~= colourSlot then
		strip:SetAttribute("Slot", colourSlot)
		for _, child in strip:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for i, id in coloursFor(colourSlot) do
			local paint = if id ~= "" then Paints.BY_ID[id] else nil
			local d = Instance.new("TextButton")
			d.Name = if id == "" then "Original" else id
			d.Text = ""
			d.LayoutOrder = i
			d.Size = UDim2.fromOffset(40, 40) -- 40 px touch size
			d.BackgroundColor3 = slotColor(id, colourSlot)
			d.Parent = strip
			corner(d, 99)
			local ring = stroke(d, if paint and paint.premium and not paintOwned(id) then C.robux else Color3.new(0, 0, 0), 2, if paint and paint.premium then 0 else 0.6)
			ring.Name = "Ring"
			if paintOwned(id) then
				local tick = label(d, "Owned", "✓", UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.2, 0.2), if isLight(d.BackgroundColor3) then C.ink else Color3.new(1, 1, 1), true, nil, 16)
				tick.TextTransparency = 0.25
			end
			d.Activated:Connect(function()
				draft[colourSlot] = id
				pop(d)
				showSelected(true)
			end)
		end
	end
	for _, d in strip:GetChildren() do
		if d:IsA("TextButton") then
			local id = if d.Name == "Original" then "" else d.Name
			local picked = (draft[colourSlot] or "") == id
			local ring = d:FindFirstChild("Ring") :: UIStroke
			local paint = if id ~= "" then Paints.BY_ID[id] else nil
			ring.Color = if picked then C.gold elseif paint and paint.premium and not paintOwned(id) then C.robux else Color3.new(0, 0, 0)
			ring.Thickness = if picked then 4 else 2
			ring.Transparency = if picked or (paint and paint.premium) then 0 else 0.6
		end
	end
	local _, _, _, how = colourAction(colourSlot, draft[colourSlot] or "")
	sc.toolInfo.Text = how
end

local function setColourMode(on: boolean)
	colourMode = on
	if on then
		selected = nil
		for _, slot in Paints.KINDS do
			draft[slot] = paintInUse(slot)
		end
		if showcase then
			showcase.strip:SetAttribute("Slot", nil)
		end
	end
	showSelected(true)
end

-- ===== the list (right side) =====

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function clearList()
	cards = {}
	pendingArt = {}
	stockLabel = nil
	for _, child in (scroll :: ScrollingFrame):GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function section(title: string, dot: Color3?, extra: string?): Frame
	-- 40 tall: 8 px of air on top (plus the list's 8 px gap = 16 before a group), then a 32 px row for dot and title
	local head = frame(scroll :: ScrollingFrame, "Head_" .. title, nil, UDim2.new(1, -8, 0, 40))
	head.LayoutOrder = nextOrder()
	if dot then
		local d = frame(head, "Dot", dot, UDim2.fromOffset(12, 12), UDim2.fromOffset(4, 18))
		corner(d, 99)
	end
	label(head, "Title", title, UDim2.new(if extra then 0.6 else 1, -24, 0, 24), UDim2.fromOffset(if dot then 24 else 4, 12), C.cream, true, Enum.TextXAlignment.Left, 18)
	if extra then
		label(head, "Extra", extra, UDim2.new(0.4, 0, 0, 20), UDim2.new(0.6, -8, 0, 14), C.gold, true, Enum.TextXAlignment.Right, 14)
	end
	local grid = frame(scroll :: ScrollingFrame, "Grid_" .. title, nil, UDim2.new(1, -8, 0, 0))
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = nextOrder()
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(152, 156)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center -- no empty band on the right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	return grid
end

local function line(text: string, color: Color3?)
	local f = frame(scroll :: ScrollingFrame, "Line", nil, UDim2.new(1, -8, 0, 36))
	f.LayoutOrder = nextOrder()
	label(f, "Text", text, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4), color or C.textDim, false, Enum.TextXAlignment.Left, 14)
end

-- the shared card shell: picture area on top, name, a sub line, ONE button; tapping the card shows it in the showcase
local function cardShell(grid: Frame, key: string, name: string, sub: string, subColor: Color3?, edge: Color3, onPick: () -> ()): (Frame, Frame)
	local card = frame(grid, key, C.card, UDim2.new())
	card.LayoutOrder = nextOrder()
	corner(card, 10)
	stroke(card, edge, 1.5)
	local pick = stroke(card, C.gold, 2, 1)
	pick.Name = "Pick"
	cards[key] = card
	-- 152x156 so one whole card fits the 156 px a 381-tall screen leaves for the list (Sean, option A, 2026-12-11).
	-- 8 px insets: picture 8-60, name 64-84, sub 84-100, button 108-148 (bottom 8)
	local pic = frame(card, "Pic", nil, UDim2.new(1, -16, 0, 52), UDim2.fromOffset(8, 8))
	local nameLabel = label(card, "Name", name, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 64), C.cream, true, nil, 16)
	nameLabel.TextWrapped = false
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd -- the full name shows in the showcase title when picked
	label(card, "Sub", sub, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 84), subColor or C.textDim, false, nil, 14)
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.new(1, 0, 0, 104)
	tap.Parent = card
	tap.Activated:Connect(function()
		pop(card)
		onPick()
	end)
	return card, pic
end

local function badge(parent: Instance, text: string, color: Color3)
	local b = label(parent, "Badge", text, UDim2.fromOffset(56, 20), UDim2.fromOffset(4, 4), if isLight(color) then C.ink else Color3.new(1, 1, 1), true, nil, 12)
	b.BackgroundTransparency = 0
	b.BackgroundColor3 = color
	b.ZIndex = 6
	corner(b, 4)
end

-- a greyed-out state ("Coming soon", a lock) is quiet text where the button was, not a button that looks pressable.
-- Same name ("Action") and the whole card still picks it, exactly as the old button did.
local function quiet(card: Frame, text: string)
	label(card, "Action", text, UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 1, -48), C.textDim, false, nil, 14)
	local tap = card:FindFirstChild("Tap") :: TextButton
	tap.Size = UDim2.fromScale(1, 1)
end

local function themeCard(grid: Frame, theme: any)
	local tierText = ({ starter = "Your first look", free = "Free", cash = "Coins", pass = "Whole shop", skinset = `{theme.rarity} set` })[theme.tier] or ""
	if tab == "Themes" and (theme.tier == "free" or theme.tier == "cash" or theme.tier == "pass") then
		tierText = "" -- the section title above already says it
	end
	local function pick()
		colourMode = false
		selected = { theme = theme }
		showSelected(true)
	end
	if isSecretSet(theme) then
		local rc = UiTheme.rarityColor(theme.rarity)
		local card, pic = cardShell(grid, "T_" .. theme.id, "???", tierText, rc, rc, pick)
		drawShop(pic, VEIL)
		label(pic, "Mystery", "?", UDim2.fromScale(1, 1), UDim2.new(), rc, true, nil, 28).ZIndex = 6
		quiet(card, `🔒 {setCount(theme)}/{Themes.SET_PIECES_NEEDED} pieces`)
		return
	end
	local card, pic = cardShell(grid, "T_" .. theme.id, theme.name, tierText, nil, C.cardEdge, pick)
	drawShop(pic, themeColors(theme))
	if Themes.isInUse(theme, paintsState()) then
		badge(pic, "In use", C.gold) -- one gold mark; the 2 px gold outline is only for the card you picked
	end
	local text, color, run = themeAction(theme)
	if text == "Coming soon" then
		quiet(card, text)
		return
	end
	bigButton(card, "Action", text, color, UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 1, -48), function()
		pick()
		if run then
			run()
		end
	end)
end

local function pieceCard(grid: Frame, skin: any?, kind: string)
	local rarity = if skin then skin.rarity else "Classic"
	local secret = rarity == "Secret"
	local rc = if skin then UiTheme.rarityColor(rarity) else C.dim
	local key = "P_" .. (if skin then skin.id else "Classic" .. kind)
	local function pick()
		colourMode = false
		selected = { skin = skin, kind = kind }
		showSelected(true)
	end
	local kindName = ({ Shelf = "shelf", Pedestal = "pedestal", Cashier = "counter" })[kind] or kind
	local card, pic = cardShell(grid, key, if skin then skin.name else `Classic {kindName}`, rarity, rc, if secret then C.secretGold else rc, pick)
	if secret then
		card.BackgroundColor3 = C.secret
	end
	table.insert(pendingArt, { holder = pic, skin = skin, kind = kind })
	if skinInUse(kind) == (if skin then skin.id else "") then
		badge(pic, "USING", C.gold)
	end
	local text, color, run = pieceAction(skin, kind)
	bigButton(card, "Action", text, color, UDim2.new(1, -16, 0, 32), UDim2.new(0, 8, 1, -38), function()
		pick()
		if run then
			run()
		end
	end)
end

-- a card-sized tile that does one thing (vouchers, colours...)
local function tile(grid: Frame, icon: string, title: string, sub: string, color: Color3, onClick: () -> ())
	local t = Instance.new("TextButton")
	t.Name = "Tile_" .. title
	t.Text = ""
	t.BackgroundColor3 = C.card
	t.AutoButtonColor = true
	t.LayoutOrder = nextOrder()
	t.Parent = grid
	corner(t, 10)
	stroke(t, color, 1.5)
	local iconBg = frame(t, "Icon", color, UDim2.fromOffset(60, 60), UDim2.new(0.5, -30, 0, 12))
	corner(iconBg, 99)
	label(iconBg, "Emoji", icon, UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.1), nil, nil, nil, 28)
	label(t, "Title", title, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 80), C.cream, true, nil, 18)
	label(t, "Sub", sub, UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 104), C.textDim, false, nil, 14)
	t.Activated:Connect(function()
		pop(t)
		onClick()
	end)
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

local function byRarity(list: { any }): { any }
	table.sort(list, function(a, b)
		local ra = Rarities[a.rarity] and Rarities[a.rarity].index or 99
		local rb = Rarities[b.rarity] and Rarities[b.rarity].index or 99
		if ra ~= rb then
			return ra < rb
		end
		return a.name < b.name
	end)
	return list
end

local function ownedPieces(kind: string): { any }
	local mine = {}
	for _, skin in Skins.LIST do
		if skin.kind == kind and skinOwned(skin.id) then
			table.insert(mine, skin)
		end
	end
	return byRarity(mine)
end

local function vouchersHeld(tier: string): number
	local held = ClientState.Get("vouchers")
	return if type(held) == "table" and type(held[tier]) == "number" then held[tier] else 0
end

-- One voucher = any one piece of its rarity (theme / pass pieces excluded). You see the piece first: nothing is random.
local function voucherPieceCard(grid: Frame, skin: any, held: number)
	local function pick()
		colourMode = false
		selected = { skin = skin, kind = skin.kind }
		showSelected(true)
	end
	local rc = UiTheme.rarityColor(skin.rarity)
	local card, pic = cardShell(grid, "P_" .. skin.id, skin.name, `{skin.rarity} · {skin.kind}`, rc, rc, pick)
	table.insert(pendingArt, { holder = pic, skin = skin, kind = skin.kind })
	local owned = skinOwned(skin.id)
	local text = if owned then "Owned" elseif held > 0 then "Redeem" else "Needs voucher"
	bigButton(card, "Action", text, if not owned and held > 0 then C.free else C.dim, UDim2.new(1, -16, 0, 32), UDim2.new(0, 8, 1, -38), function()
		pick()
		if not owned and vouchersHeld(skin.rarity) > 0 then
			Remotes.RequestRedeemVoucher:FireServer(skin.id) -- the server checks the voucher and the piece
		end
	end)
end

local function renderVouchers()
	local shop = section("Buy a voucher, then pick the piece you want", C.robux)
	for _, product in Monetization.PRODUCTS do
		if product.kind == "Voucher" then
			local live = product.productId > 0
			tile(shop, "🎟️", product.tier, if live then `R$ {product.price} · you have {vouchersHeld(product.tier)}` else "Coming soon", UiTheme.rarityColor(product.tier), function()
				if live then
					Remotes.RequestPurchaseProduct:FireServer(product.id)
				else
					hint("🎟️ Vouchers are not on sale yet.")
				end
			end)
		end
	end
	for _, tier in Monetization.VOUCHER_TIERS do
		local held = vouchersHeld(tier)
		local grid = section(`{tier} pieces`, UiTheme.rarityColor(tier), if held > 0 then `{held} voucher(s) to use` else nil)
		for _, skin in Skins.LIST do
			if skin.rarity == tier and skin.pass == nil then
				voucherPieceCard(grid, skin, held)
			end
		end
	end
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
	local sets = section("Collector sets: collect 3 pieces, get it free", C.gold)
	for _, theme in themesBy(function(t) return t.tier == "skinset" end) do
		themeCard(sets, theme)
	end
	-- the colour-family mixes stay folded so the tab is not a wall of cards
	local mixes = themesBy(function(t) return t.tier == "cash" and t.palette ~= nil end)
	if #mixes > 0 then
		local more = frame(scroll :: ScrollingFrame, "More", nil, UDim2.new(1, -8, 0, 48))
		more.LayoutOrder = nextOrder()
		bigButton(more, "Toggle", if showMoreColours then "▲ Hide colour mixes" else `▼ {#mixes} more colour mixes (coins)`, C.cardEdge,
			UDim2.new(0.7, 0, 0, 40), UDim2.new(0.15, 0, 0, 4), function()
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

local function stockText(): string
	local left = math.max(0, math.floor(Stock.secondsLeft(now())))
	return string.format("New stock in %d:%02d", left // 60, left % 60)
end

local function renderPieces()
	-- the kind filter: three big buttons
	local bar = frame(scroll :: ScrollingFrame, "Kinds", nil, UDim2.new(1, -8, 0, 46))
	bar.LayoutOrder = nextOrder()
	for i, k in KINDS do
		local on = k.key == pieceKind
		local b = bigButton(bar, "Kind" .. k.key, `{k.icon} {k.label}`, if on then C.use else C.card, UDim2.new(1 / 3, -6, 0, 40), UDim2.new((i - 1) / 3, 3, 0, 3), function()
			pieceKind = k.key
			selected = nil
			ShopLooksController.Render()
		end)
		if on then
			(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = C.gold
		end
	end
	-- in stock now (the same stock for everyone, it changes every few minutes)
	local index = Stock.restockIndex(now())
	shownIndex = index
	local rolled = {}
	for _, id in Stock.roll(index) do
		local skin = Skins.BY_ID[id]
		if skin and skin.kind == pieceKind then
			table.insert(rolled, skin)
		end
	end
	local stockGrid = section("In stock now", C.coin, stockText())
	stockLabel = (scroll :: ScrollingFrame):FindFirstChild("Head_In stock now"):FindFirstChild("Extra") :: TextLabel
	for _, skin in byRarity(rolled) do
		pieceCard(stockGrid, skin, pieceKind)
	end
	local rareHours = math.floor((StockConfig.RestockSeconds or 300) / 3600 / (StockConfig.RarityChance.Mythic or 0.02) + 0.5)
	line(`✨ Rarer pieces (Legendary, Mythic, even Secret) show up sometimes. Mythic about every {rareHours}h: check back!`)
	-- yours
	local mineGrid = section("Yours", C.free)
	pieceCard(mineGrid, nil, pieceKind)
	for _, skin in ownedPieces(pieceKind) do
		pieceCard(mineGrid, skin, pieceKind)
	end
end

local function renderMine()
	if mode == "furniture" then
		local piecesGrid = section("Your skins", C.free)
		for _, k in KINDS do
			for _, skin in ownedPieces(k.key) do
				pieceCard(piecesGrid, skin, k.key)
			end
		end
		tile(piecesGrid, "🪑", "Get more skins", "Shelves, pedestals, counters", C.coin, function()
			tab = "Pieces"
			selected = nil
			ShopLooksController.Render()
		end)
		return
	end
	local owned = paintsState().owned or {}
	local themesGrid = section("Your themes", C.free)
	for _, theme in themesBy(function(t) return t.tier == "starter" or Themes.ownsAll(t, owned) end) do
		themeCard(themesGrid, theme)
	end
	local coloursGrid = section("Your colours", C.free)
	tile(coloursGrid, "🎨", "Change one colour", "Wall, floor, trim or accent", C.coin, function()
		setColourMode(true)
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
	elseif tab == "Vouchers" then
		renderVouchers()
	else
		renderMine()
	end
	paintTabs()
	showSelected(false)
	if mode == "furniture" and showcase then
		showcase.colourChip.Visible = false -- wall and floor colours belong to the themes screen
	end;
	(scroll :: ScrollingFrame).CanvasPosition = keep
	task.delay(0.05, fillArt) -- after the grids have placed the new cards
end

-- ===== window =====

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "ShopLooks"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.DisplayOrder = 15
	local w = frame(screen, "Window", UiSkin.COLORS.panelBottom, UDim2.fromScale(0.94, 0.86), UDim2.fromScale(0.5, 0.53))
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	local skin = others.HudSkinController
	if skin and skin.Panel then
		skin.Panel(w)
	else
		corner(w, 16)
	end
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(860, 500)
	limit.Parent = w

	label(w, "Title", "SHOP LOOKS", UDim2.new(0.4, 0, 0, 32), UDim2.fromOffset(16, 8), C.cream, true, Enum.TextXAlignment.Left, 28)
	label(w, "Legend", "🟢 Free   🟡 Coins   🟣 Robux", UDim2.new(0.4, 0, 0, 20), UDim2.new(0.5, -40, 0, 16), C.textDim, false, Enum.TextXAlignment.Right, 14)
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
		b.Size = UDim2.new(0.5, -6, 1, 0)
		b.LayoutOrder = i
		b.AutoButtonColor = true
		b.Parent = bar
		corner(b, 10)
		stroke(b, C.cardEdge, 1.5).Name = "Edge"
		label(b, "Label", t.icon, UDim2.new(1, -8, 1, -12), UDim2.fromOffset(4, 6), C.cream, true, nil, 18)
		b.Activated:Connect(function()
			pop(b)
			tab = t.key
			selected = nil
			colourMode = false
			if scroll then
				scroll.CanvasPosition = Vector2.zero
			end
			ShopLooksController.Render()
		end)
		tabButtons[t.key] = b
	end

	-- showcase (left): the picture on top, then the info (or the colour tool), then the two buttons
	local left = frame(w, "Showcase", C.card, UDim2.new(0.36, -14, 1, -116), UDim2.fromOffset(14, 106))
	corner(left, 10)
	stroke(left, C.cardEdge, 1.5)
	-- Short screens (640x381, 750x381, phones held sideways) leave the showcase only about 160 px, less than the fixed rows
	-- need, which gave the picture a NEGATIVE height (it drew over the tabs and the colour chip got no taps). Now the two
	-- buttons stay pinned at the bottom of the showcase and the picture + info / colour tool sit in a vertical-only scroll
	-- area above them; the picture never goes under PIC_MIN_H. On tall screens (1280x720) the area fits exactly, so nothing
	-- scrolls and every piece sits where it always did.
	local PIC_MIN_H = 72
	local area = Instance.new("ScrollingFrame")
	area.Name = "Scroll"
	area.BackgroundTransparency = 1
	area.BorderSizePixel = 0
	area.Size = UDim2.new(1, 0, 1, -62) -- everything above the pinned buttons (they start 54 px up, plus an 8 px gap)
	area.ScrollingDirection = Enum.ScrollingDirection.Y -- vertical only: the colour strip inside keeps the sideways drags
	area.ScrollBarThickness = 6 -- sits in the 10 px right margin, so it never covers the picture or the text
	area.ScrollBarImageColor3 = C.gold
	area.CanvasSize = UDim2.new()
	area.AutomaticCanvasSize = Enum.AutomaticSize.Y
	area.Parent = left
	local holder = frame(area, "Holder", nil, UDim2.new(1, -20, 0, PIC_MIN_H), UDim2.fromOffset(10, 10))
	local pic = drawShop(holder, currentColors(), true)
	local pieceView = frame(holder, "PieceView", Color3.fromRGB(58, 40, 30), UDim2.fromScale(1, 1))
	corner(pieceView, 4)
	pieceView.Visible = false
	local floorGlow = Instance.new("UIGradient")
	floorGlow.Color = ColorSequence.new(Color3.fromRGB(120, 92, 70), Color3.fromRGB(46, 32, 24))
	floorGlow.Rotation = 90
	floorGlow.Parent = pieceView

	local info = frame(area, "Info", nil, UDim2.new(1, -24, 0, 128), UDim2.new(0, 12, 0, PIC_MIN_H + 16))
	local pill = label(info, "Pill", "", UDim2.fromOffset(120, 24), UDim2.fromOffset(0, 0), Color3.new(1, 1, 1), true, nil, 12)
	pill.BackgroundTransparency = 0
	corner(pill, 12)
	local name = label(info, "Name", "", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 28), C.cream, true, Enum.TextXAlignment.Left, 22)
	local note = label(info, "Note", "", UDim2.new(1, 0, 0, 68), UDim2.fromOffset(0, 60), C.textDim, false, Enum.TextXAlignment.Left, 14)
	note.TextYAlignment = Enum.TextYAlignment.Top

	-- the colour tool: 4 slot buttons, a strip of colour dots, one line of info
	local tool = frame(area, "ColourTool", nil, UDim2.new(1, -24, 0, 128), UDim2.new(0, 12, 0, PIC_MIN_H + 16))
	tool.Visible = false
	local slotButtons = {}
	for i, slot in Paints.KINDS do
		local b = Instance.new("TextButton")
		b.Name = "Slot" .. slot
		b.Text = ""
		b.BackgroundColor3 = C.ink
		b.Size = UDim2.new(0.25, -4, 0, 40)
		b.Position = UDim2.new((i - 1) * 0.25, 2, 0, 0)
		b.Parent = tool
		corner(b, 8)
		stroke(b, C.cardEdge, 1.5).Name = "Edge"
		local dot = frame(b, "Dot", Color3.new(1, 1, 1), UDim2.fromOffset(16, 16), UDim2.new(0, 4, 0, 4))
		corner(dot, 99)
		label(b, "Icon", SLOT_ICON[slot], UDim2.fromOffset(16, 16), UDim2.new(1, -20, 0, 4), nil, nil, nil, 12)
		label(b, "Label", slot, UDim2.new(1, -8, 0, 12), UDim2.new(0, 4, 1, -16), C.cream, true, nil, 12)
		b.Activated:Connect(function()
			pop(b)
			colourSlot = slot
			showSelected(false)
		end)
		slotButtons[slot] = b
	end
	local strip = Instance.new("ScrollingFrame")
	strip.Name = "Strip"
	strip.BackgroundColor3 = C.ink
	strip.BackgroundTransparency = 0.3
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromOffset(0, 48)
	strip.Size = UDim2.new(1, 0, 0, 48)
	strip.ScrollBarThickness = 4
	strip.ScrollBarImageColor3 = C.gold
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.AutomaticCanvasSize = Enum.AutomaticSize.X
	strip.CanvasSize = UDim2.new()
	strip.Parent = tool
	corner(strip, 8)
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.Padding = UDim.new(0, 4)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Parent = strip
	local stripPad = Instance.new("UIPadding")
	stripPad.PaddingLeft, stripPad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
	stripPad.Parent = strip
	local toolInfo = label(tool, "Info", "", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 100), C.cream, false, Enum.TextXAlignment.Left, 14)
	-- the picture gets what the scroll area has left after 144 px (10 top + 6 gap + 128 info), never less than PIC_MIN_H
	local function fitShowcase()
		local picH = math.max(PIC_MIN_H, math.floor(area.AbsoluteSize.Y) - 144)
		holder.Size = UDim2.new(1, -20, 0, picH)
		info.Position = UDim2.new(0, 12, 0, picH + 16)
		tool.Position = UDim2.new(0, 12, 0, picH + 16)
	end
	area:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitShowcase)
	fitShowcase()

	showcase = {
		pic = pic, holder = holder, pieceView = pieceView, info = info, name = name, note = note, pill = pill,
		tool = tool, slotButtons = slotButtons, strip = strip, toolInfo = toolInfo,
	}
	showcase.colourChip = bigButton(holder, "ColourChip", "🎨 Change one colour", C.cardEdge, UDim2.new(0.62, -4, 0, 36), UDim2.new(0.38, 0, 1, -40), function()
		setColourMode(not colourMode)
	end, 14)
	showcase.colourChip.ZIndex = 8
	showcase.action = bigButton(left, "Action", "", C.free, UDim2.new(0.62, -16, 0, 44), UDim2.new(0, 10, 1, -54), function()
		local run = showcase.runAction
		if run then
			run()
		end
	end)
	showcase.try = bigButton(left, "Try", "👀 Try", C.cardEdge, UDim2.new(0.38, -4, 0, 44), UDim2.new(0.62, 0, 1, -54), function()
		local run = showcase.runTry
		if run then
			run()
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
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 12)
	pad.Parent = list
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(fillArt)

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

-- Show the screen's own title, colour and tabs.
local function applyMode()
	local w = (gui :: ScreenGui):FindFirstChild("Window") :: Frame
	local title = w:FindFirstChild("Title") :: TextLabel
	title.Text = MODES[mode].title
	title.TextColor3 = MODES[mode].color
	local count = 0
	for _, t in TABS do
		if t.label[mode] then
			count += 1
		end
	end
	for _, t in TABS do
		local b = tabButtons[t.key]
		local name = t.label[mode]
		b.Visible = name ~= nil
		b.Size = UDim2.new(1 / count, -6, 1, 0)
		if name then
			(b:FindFirstChild("Label") :: TextLabel).Text = `{t.icon} {name}`
		end
	end
end

-- startTab: "Themes" | "Pieces" | "Vouchers" | "MySkins" ("Colours" = Themes with the colour tool open); counter: where it was opened;
-- back: a saved place (after Try) to come back to exactly
function ShopLooksController.Open(startTab: string?, counter: string?, back: any?)
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, ShopLooksController)
	if back then
		mode = back.mode
	else
		mode = if startTab == "Pieces" or startTab == "Vouchers" or startTab == "MySkins" then "furniture" else "themes"
	end
	tab = if startTab == "MySkins" then "Mine"
		elseif startTab == "Mine" or startTab == "Pieces" or startTab == "Vouchers" then startTab
		elseif mode == "furniture" then "Pieces"
		else "Themes"
	applyMode()
	at = counter
	if back then
		selected, colourMode, colourSlot, draft = back.selected, back.colourMode, back.colourSlot, back.draft
		pieceKind, showMoreColours = back.pieceKind, back.showMoreColours
		if at and distanceTo(at) > Paints.BuyMaxStuds + 6 then
			at = nil -- not back at the counter: stay open (buying still tells you where to go)
		end
	else
		selected, colourMode, showMoreColours = nil, false, false
		if scroll then
			scroll.CanvasPosition = Vector2.zero
		end
	end
	if showcase then
		showcase.strip:SetAttribute("Slot", nil)
	end
	lastLook = lookSignature()
	ShopLooksController.Render()
	if startTab == "Colours" and not back then
		setColourMode(true)
	end
	if back and scroll then
		scroll.CanvasPosition = back.canvas
	end
	local w = (gui :: ScreenGui):FindFirstChild("Window") :: Frame
	local s = w:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = w
	s.Scale = 0.96;
	(gui :: ScreenGui).Enabled = true
	TweenService:Create(s, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	log("opened", tab, counter, back and "(back from Try)" or "")
end

function ShopLooksController.Init(controllers)
	others = controllers
end

function ShopLooksController.Start()
	local function changed()
		-- bought here: put it on as soon as it is yours (no second tap)
		for id, slot in pendingApply.paints do
			if paintOwned(id) then
				pendingApply.paints[id] = nil
				Remotes.RequestApplyPaint:FireServer(slot, id)
			end
		end
		for id, kind in pendingApply.skins do
			if skinOwned(id) then
				pendingApply.skins[id] = nil
				Remotes.RequestApplySkin:FireServer(kind, id)
			end
		end
		if not ShopLooksController.IsOpen() then
			return
		end
		if showcase then
			showcase.strip:SetAttribute("Slot", nil) -- owned ticks may have changed
		end
		ShopLooksController.Render()
		local sig = lookSignature()
		if sig ~= lastLook then
			lastLook = sig
			celebrate()
		end
	end
	ClientState.OnChanged("paints", changed)
	ClientState.OnChanged("skins", changed)
	ClientState.OnChanged("vouchers", function()
		if ShopLooksController.IsOpen() then
			ShopLooksController.Render()
		end
	end)
	ClientState.OnChanged("cash", function()
		if ShopLooksController.IsOpen() then
			ShopLooksController.Render()
		end
	end)
	ClientState.OnChanged("entitlements", function()
		if ShopLooksController.IsOpen() then
			ShopLooksController.Render()
		end
	end)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.5 or not ShopLooksController.IsOpen() then
			return
		end
		since = 0
		-- the stock timer, and new stock while you look
		if tab == "Pieces" then
			if Stock.restockIndex(now()) ~= shownIndex then
				ShopLooksController.Render()
			elseif stockLabel then
				stockLabel.Text = stockText()
			end
		end
		-- walking away from the counter closes the window (like the old stalls)
		if at and distanceTo(at) > Paints.BuyMaxStuds + 6 then
			ShopLooksController.Close()
		end
	end)
	log("ready")
end

return ShopLooksController
