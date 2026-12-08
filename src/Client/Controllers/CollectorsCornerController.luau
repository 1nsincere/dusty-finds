-- CollectorsCornerController.luau (StarterPlayerScripts.Client.Controllers.CollectorsCornerController)
-- Purpose: the Collector's Corner window (docs/12 Stage 5): every Robux product in one calm place, price always in plain sight.
-- Tabs (Sean, Ace OK 2026-12-05): Passes (the VIP banner + every non-theme pass: Glow Pack, Companion, Storage, Music Box,
-- Doorbell ...), Themes (the "best value" bundle banner + the theme packs, "Try" on each), Boosts (Sean 2026-12-08, Ace OK: the
-- 2x Cash / 2x XP / Longer Potions passes, cash packs, potions; `cashLinked` ones hidden while the Player attribute
-- DF_PaidRandomRestricted is true, set by MonetizationService from PolicyService), Tip jar (the 3 tips only). Opened from
-- the Corner's prompt (Workspace.CollectorsCorner.Counter) or the HUD Passes button. Using what you own (ride, pet, VIP choices,
-- Music Box, Doorbell) moved to the Inventory's Items tab (PerksPanel, Sean 2026-12-05): this window is only the shop now.
-- Look (Sean, 2026-12-05): the Figma window style shared with Titles / Daily / Group (WindowKit shell, cards, chunky buttons,
-- badges) at the 560 x 325 design size, scaled by WindowKit.Fit.
-- Owner: Dev 1 (Ace) logic, Dev 3 (Sean) look. Depends on: Shared.Config.Monetization, Shared.Config.UiSkin, Shared.Remotes
-- (RequestPurchasePass, RequestPurchaseProduct), ClientState (entitlements), PreviewController, WindowKit, HudKit.
-- The server checks every request and only saves a pass after Roblox confirms it; this window only shows and asks.
-- Rules (docs/11): never opened by itself (no pop-up, not on spawn, not while restoring or at the till); a price is never hidden.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local CollectorsCornerController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN = Vector2.new(560, 325)
local GOLD = C.gold
local VIOLET = Skin.TILE.GamePasses.face
local CORAL = Color3.fromRGB(255, 106, 77)

-- Display only (no prices or rules here): the icon and colour of each pass kind.
local KIND = {
	Theme = { emoji = "🎨", color = Color3.fromRGB(255, 107, 142) },
	Bundle = { emoji = "🎁", color = GOLD },
	Effect = { emoji = "✨", color = VIOLET },
	Pet = { emoji = "🐾", color = Color3.fromRGB(255, 138, 61) },
	Convenience = { emoji = "📦", color = Color3.fromRGB(63, 167, 255) },
	VIP = { emoji = "👑", color = GOLD },
	Sound = { emoji = "🎵", color = Color3.fromRGB(46, 196, 182) },
	Bell = { emoji = "🔔", color = Color3.fromRGB(255, 196, 61) },
	Ride = { emoji = "🛹", color = Color3.fromRGB(46, 196, 182) },
	Boost = { emoji = "⚡", color = Color3.fromRGB(255, 196, 61) },
}
-- the passes that live on the Boosts tab (not the Passes tab)
local BOOST_KINDS = { Boost = true }
-- the passes that live on the Themes tab; every other (not hidden, not VIP) pass is on the Passes tab
local THEME_KINDS = { Theme = true, Bundle = true, SetTheme = true }
local TIP_EMOJI = { "☕", "🍰", "🎉" }

local TABS = {
	{ key = "Passes", label = "PASSES" },
	{ key = "Themes", label = "🎨 THEMES" },
	{ key = "Boosts", label = "💰 BOOSTS" },
	{ key = "Tips", label = "TIP JAR" },
}
local MAX_STUDS = 22

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local window: Frame? = nil
local list: ScrollingFrame? = nil
local tabButtons: { [string]: TextButton } = {}
local tab = "Passes"
local lastClick = 0

local function log(...)
	if DEBUG then
		print("[CollectorsCornerController]", ...)
	end
end

local function counter(): BasePart?
	local corner = workspace:FindFirstChild("CollectorsCorner")
	local c = corner and corner:FindFirstChild("Counter")
	return if c and c:IsA("BasePart") then c else nil
end

local function owns(passId: string): boolean
	local entitlements = ClientState.Get("entitlements")
	return type(entitlements) == "table" and entitlements[passId] == true
end

-- ===== Building blocks =====

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local maxText = props.MaxText or 16
	props.MaxText = nil
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.FontFace = props.FontFace or Skin.FONT_TEXT
	props.TextColor3 = props.TextColor3 or C.text
	props.ZIndex = props.ZIndex or 5
	local l = make("TextLabel", props, parent)
	make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 10 }, l) -- bigger text (Sean 2026-12-05: "texts are all too small")
	return l
end

-- A chunky button (style = a WindowKit.BUTTON entry). onClick nil = a disabled look that does nothing.
local function button(parent: Instance, name: string, text: string, style, position: UDim2, size: UDim2, onClick: (() -> ())?, textSize: number?): TextButton
	local b = make("TextButton", { Name = name, Text = text, Position = position, Size = size, ZIndex = 5, AutoButtonColor = false }, parent) :: TextButton
	WindowKit.Chunky(b, style, textSize or 17, 9)
	if onClick then
		b.Activated:Connect(function()
			if os.clock() - lastClick < 0.4 then
				return -- no double taps
			end
			lastClick = os.clock()
			onClick()
		end)
	end
	return b
end

local function card(parent: Instance, name: string, order: number, size: UDim2, edge: Color3?): Frame
	local f = make("Frame", { Name = name, LayoutOrder = order, Size = size, BackgroundColor3 = C.walnutLight, ZIndex = 3 }, parent) :: Frame
	WindowKit.Card(f, C.walnutLight, 12)
	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke and edge then
		stroke.Color = edge
		stroke:SetAttribute("DfBaseColor", edge)
	end
	return f
end

-- The icon of a card: a sticker (Monetization.STICKERS) on a round coloured badge, else the pass's own picture
-- (Monetization.PASS_ICONS) as a rounded tile, else the round coloured badge with an emoji. `passId` may also be a product id.
-- A sticker is drawn STICKER_POP times the badge, so it breaks out of the circle a little (the sticker look).
local STICKER_POP = 1.18
-- The pictures are drawn as a rounded tile on a glow; the crop keeps only the tile (the outer ~10% is background).
local ICON_CROP = 0.1
local function medallion(parent: Instance, emoji: string, color: Color3, size: number, position: UDim2, passId: string?): GuiObject
	local sticker = passId and Monetization.STICKERS[passId]
	local icon = passId and Monetization.PASS_ICONS[passId]
	if icon and not sticker then
		local res = 1024 -- the uploaded art's size; ImageRect is in its pixels
		local img = make("ImageLabel", {
			Name = "Medallion", Image = `rbxassetid://{icon}`, BackgroundTransparency = 1, Position = position, Size = UDim2.fromOffset(size, size),
			ImageRectOffset = Vector2.one * res * ICON_CROP, ImageRectSize = Vector2.one * res * (1 - 2 * ICON_CROP), ScaleType = Enum.ScaleType.Crop, ZIndex = 4,
		}, parent)
		make("UICorner", { CornerRadius = UDim.new(0.2, 0) }, img)
		make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, img)
		return img
	end
	local m = make("Frame", { Name = "Medallion", BackgroundColor3 = color, BorderSizePixel = 0, Position = position, Size = UDim2.fromOffset(size, size), ZIndex = 4 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, m)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, m)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)) }, m)
	if sticker then
		make("ImageLabel", {
			Name = "Sticker", Image = `rbxassetid://{sticker}`, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(STICKER_POP, STICKER_POP), ScaleType = Enum.ScaleType.Fit, ZIndex = 5,
		}, m)
	else
		label(m, { Text = emoji, MaxText = math.floor(size * 0.6), Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), ZIndex = 5 })
	end
	return m
end

-- Icon life (Sean, 2026-12-05): banner icons breathe, tile icons pop when the mouse is over the card. UIScale only (cheap).
local function breathe(icon: GuiObject)
	local s = make("UIScale", { Scale = 1 }, icon) :: UIScale
	TweenService:Create(s, TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.05 }):Play()
end

local function popOnHover(card: GuiObject, icon: GuiObject)
	local s = make("UIScale", { Scale = 1 }, icon) :: UIScale
	local info = TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	card.MouseEnter:Connect(function()
		TweenService:Create(s, info, { Scale = 1.08 }):Play()
	end)
	card.MouseLeave:Connect(function()
		TweenService:Create(s, info, { Scale = 1 }):Play()
	end)
end

-- Little tags on a tile's icon. Facts only (docs/11: no fake "popular" / "limited" pressure).
local TAGS = {
	Hoverboard = { text = "⚡ FASTEST", color = CORAL },
	Skateboard = { text = "NEW", color = Color3.fromRGB(46, 196, 182) },
	RollerSkates = { text = "NEW", color = Color3.fromRGB(46, 196, 182) },
}

-- Gold pill with the Robux price (sized to the text).
local function priceBadge(parent: Instance, price: number, position: UDim2, textSize: number?, anchor: Vector2?): TextLabel
	local b = make("TextLabel", { Name = "Price", Text = `R$ {price}`, Position = position, AnchorPoint = anchor or Vector2.zero, Size = UDim2.fromOffset(0, (textSize or 13) + 8), ZIndex = 5 }, parent) :: TextLabel
	WindowKit.Badge(b, GOLD, textSize or 13)
	b.FontFace = Skin.FONT_NUMBER
	return b
end

local function chip(parent: Instance, text: string, color: Color3, position: UDim2?, order: number?): TextLabel
	local b = make("TextLabel", { Name = "Chip", Text = text, Position = position or UDim2.new(), LayoutOrder = order or 0, Size = UDim2.fromOffset(0, 22), ZIndex = 5 }, parent) :: TextLabel
	WindowKit.Badge(b, color, 13)
	return b
end

-- A light sweeping around a card's border (featured cards only). The tween ends by itself when the card is destroyed.
local function shine(f: Frame)
	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke == nil then
		return
	end
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	local g = make("UIGradient", {
		Rotation = 20,
		Offset = Vector2.new(-1, 0),
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD),
			ColorSequenceKeypoint.new(0.42, GOLD),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 252, 235)),
			ColorSequenceKeypoint.new(0.58, GOLD),
			ColorSequenceKeypoint.new(1, GOLD),
		}),
	}, stroke)
	TweenService:Create(g, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 1.4), { Offset = Vector2.new(1, 0) }):Play()
end

local function buyPass(pass: any)
	Remotes.RequestPurchasePass:FireServer(pass.id)
	log("asked to buy", pass.id)
end

-- The bottom-right action: OWNED, COMING SOON or BUY.
local function passAction(parent: Instance, pass: any, position: UDim2, size: UDim2, textSize: number?)
	if owns(pass.id) then
		label(parent, { Name = "State", Text = "✓ OWNED", FontFace = Skin.FONT_TITLE, MaxText = textSize or 19, TextColor3 = C.good, Position = position, Size = size })
	elseif pass.passId <= 0 then
		button(parent, "Buy", "COMING SOON", WindowKit.BUTTON.Disabled, position, size, nil, 14)
	else
		button(parent, "Buy", "BUY", WindowKit.BUTTON.Gold, position, size, function()
			buyPass(pass)
		end, textSize)
	end
end

-- ===== Tab: passes =====

-- The bundle as a wide banner: what's inside, the saving (from the config prices), and the price.
local function bundleBanner(pass: any, order: number)
	local look = KIND.Bundle
	local f = card(list :: ScrollingFrame, "Featured_" .. pass.id, order, UDim2.new(1, -8, 0, 128), GOLD)
	if not owns(pass.id) then
		shine(f)
	end
	breathe(medallion(f, look.emoji, look.color, 96, UDim2.fromOffset(10, 10), pass.id))
	chip(f, "BEST VALUE", CORAL, UDim2.fromOffset(118, 10))
	label(f, { Name = "Name", Text = pass.name, FontFace = Skin.FONT_TITLE, MaxText = 24, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(118, 34), Size = UDim2.new(1, -262, 0, 28) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 16, TextColor3 = C.textDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(118, 64), Size = UDim2.new(1, -262, 0, 58),
	})
	local separate = 0
	for _, id in (pass.grants and pass.grants.passes) or {} do
		local inside = Monetization.BY_PASS[id]
		separate += if inside then inside.price else 0
	end
	priceBadge(f, pass.price, UDim2.new(1, -74, 0, 12), 19, Vector2.new(0.5, 0))
	if separate > pass.price then
		label(f, { Name = "Save", Text = `Save R$ {separate - pass.price}!`, FontFace = Skin.FONT_TITLE, MaxText = 17, TextColor3 = C.good, Position = UDim2.new(1, -134, 0, 44), Size = UDim2.fromOffset(120, 20) })
	end
	passAction(f, pass, UDim2.new(1, -134, 0, 72), UDim2.fromOffset(120, 36), 19)
end

-- A store tile (Sean, 2026-12-05): the big icon on top (price on its corner, a fact tag, a check when owned), then the name,
-- what you get, and BUY (or TRY + BUY for a theme). Icon-first so the art sells the pass; the price and the blurb stay in sight.
local TILE_ICON = 112
local function passCard(parent: Instance, pass: any, order: number)
	local look = KIND[pass.kind] or KIND.Convenience
	local owned = owns(pass.id)
	local f = card(parent, "Pass_" .. pass.id, order, UDim2.new(), if owned then C.good else look.color)
	local icon = medallion(f, look.emoji, look.color, TILE_ICON, UDim2.new(0.5, -TILE_ICON / 2, 0, 8), pass.id)
	popOnHover(f, icon)
	local tag = TAGS[pass.id] or (if pass.kind == "SetTheme" then { text = "FREE WITH SET", color = C.good } else nil)
	if owned then
		chip(icon, "✓ OWNED", C.good, UDim2.fromOffset(-6, -6)).ZIndex = 6
	elseif tag then
		chip(icon, tag.text, tag.color, UDim2.fromOffset(-6, -6)).ZIndex = 6
	end
	priceBadge(icon, pass.price, UDim2.new(1, 6, 1, 4), 17, Vector2.new(1, 1)).ZIndex = 6
	label(f, { Name = "Name", Text = pass.name:gsub("^Theme: ", ""), FontFace = Skin.FONT_TITLE, MaxText = 20, Position = UDim2.fromOffset(8, TILE_ICON + 14), Size = UDim2.new(1, -16, 0, 24) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 15, TextColor3 = C.textDim, TextWrapped = true,
		Position = UDim2.fromOffset(8, TILE_ICON + 40), Size = UDim2.new(1, -16, 0, 66),
	})
	local canTry = not owned and pass.kind == "Theme" and pass.grants ~= nil and others.PreviewController ~= nil
	if canTry then
		button(f, "Preview", "👁 TRY", WindowKit.BUTTON.Walnut, UDim2.new(0, 8, 1, -42), UDim2.new(0.5, -12, 0, 34), function()
			local ok, reason = others.PreviewController.TryTheme(pass.name, pass.grants.paints or {}, pass.grants.skins or {})
			if ok then
				CollectorsCornerController.Close()
			else
				log("preview refused:", reason)
			end
		end)
		passAction(f, pass, UDim2.new(0.5, 4, 1, -42), UDim2.new(0.5, -12, 0, 34))
	else
		passAction(f, pass, UDim2.new(0, 8, 1, -42), UDim2.new(1, -16, 0, 34))
	end
end

local vipBanner -- below (the VIP banner, at the top of the Passes tab)
local render -- below (redraws the open tab)

-- A grid of pass cards, the ones you can still buy first.
local function passGrid(cards: { any }, order: number)
	local grid = make("Frame", { Name = "Grid", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, TILE_ICON + 164), CellPadding = UDim2.fromOffset(8, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	-- not owned first, so the cards you can still buy come to the top
	for i, pass in cards do
		passCard(grid, pass, (if owns(pass.id) then 1000 else 0) + i)
	end
end

local function passesTab()
	vipBanner(Monetization.BY_PASS.VIP, 1)
	local cards = {}
	for _, pass in Monetization.PASSES do
		if pass.id ~= "VIP" and pass.hidden ~= true and not THEME_KINDS[pass.kind] and not BOOST_KINDS[pass.kind] then
			table.insert(cards, pass)
		end
	end
	passGrid(cards, 2)
end

local function themesTab()
	local order = 0
	local cards = {}
	for _, pass in Monetization.PASSES do
		if pass.hidden ~= true and THEME_KINDS[pass.kind] then
			if pass.kind == "Bundle" then
				order += 1
				bundleBanner(pass, order)
			else
				table.insert(cards, pass)
			end
		end
	end
	passGrid(cards, order + 1)
end

-- ===== VIP banner =====

function vipBanner(pass: any, order: number)
	local f = card(list :: ScrollingFrame, "VipBanner", order, UDim2.new(1, -8, 0, 140), GOLD)
	if not owns(pass.id) then
		shine(f)
	end
	breathe(medallion(f, KIND.VIP.emoji, GOLD, 104, UDim2.fromOffset(10, 10), pass.id))
	label(f, { Name = "Name", Text = "VIP", FontFace = Skin.FONT_TITLE, MaxText = 32, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(126, 6), Size = UDim2.fromOffset(120, 34) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 16, TextColor3 = C.textDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(126, 42), Size = UDim2.new(1, -270, 0, 56),
	})
	local chips = make("Frame", { Name = "Perks", BackgroundTransparency = 1, Position = UDim2.fromOffset(126, 106), Size = UDim2.new(1, -270, 0, 22), ZIndex = 4 }, f)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, chips)
	for i, text in { "💸 10% off", "🐾 Pet", "🎨 Colour", "✨ Aura", "🏷 Title" } do
		chip(chips, text, C.cream, nil, i)
	end
	priceBadge(f, pass.price, UDim2.new(1, -74, 0, 14), 21, Vector2.new(0.5, 0))
	passAction(f, pass, UDim2.new(1, -134, 0, 58), UDim2.fromOffset(120, 38), 21)
end

-- ===== Tab: boosts (cash packs, potions, boost passes) =====

-- True while Roblox says this account can't be offered paid random items (or before the server knows): cash-linked things hide.
local function restricted(): boolean
	return player:GetAttribute("DF_PaidRandomRestricted") ~= false
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local POTION_EMOJI = { Money = "💰", Xp = "⚡", Super = "🌟" }
-- the badge colour behind a product's icon: cash green, each potion its own colour
local POTION_COLOR = { Money = GOLD, Xp = Color3.fromRGB(63, 167, 255), Super = VIOLET }
local PRODUCT_ICON = 80 -- the picture on a cash / potion card (the card is PRODUCT_ICON + 136 tall)

local function productCard(parent: Instance, product: any, order: number)
	local f = card(parent, "Product_" .. product.id, order, UDim2.new(), GOLD)
	local emoji = product.emoji or POTION_EMOJI[product.potion] or "🎁"
	local badge = if product.kind == "Cash" then C.good else (POTION_COLOR[product.potion] or GOLD)
	popOnHover(f, medallion(f, emoji, badge, PRODUCT_ICON, UDim2.new(0.5, -PRODUCT_ICON / 2, 0, 6), product.id))
	label(f, { Name = "Name", Text = product.name, FontFace = Skin.FONT_TITLE, MaxText = 19, Position = UDim2.fromOffset(8, PRODUCT_ICON + 10), Size = UDim2.new(1, -16, 0, 24) })
	local gives = if product.kind == "Cash" then `+${commas(product.cash)}` else `{product.count}x {product.potion == "Xp" and "XP" or product.potion} Potion`
	label(f, { Name = "Gives", Text = gives, FontFace = Skin.FONT_TEXT, MaxText = 17, TextColor3 = if product.kind == "Cash" then C.good else C.cream, Position = UDim2.fromOffset(8, PRODUCT_ICON + 34), Size = UDim2.new(1, -16, 0, 22) })
	priceBadge(f, product.price, UDim2.new(0.5, 0, 0, PRODUCT_ICON + 60), 17, Vector2.new(0.5, 0))
	if product.productId <= 0 then
		button(f, "Buy", "COMING SOON", WindowKit.BUTTON.Disabled, UDim2.new(0, 10, 1, -42), UDim2.new(1, -20, 0, 32), nil, 15)
	else
		button(f, "Buy", "BUY", WindowKit.BUTTON.Gold, UDim2.new(0, 10, 1, -42), UDim2.new(1, -20, 0, 32), function()
			Remotes.RequestPurchaseProduct:FireServer(product.id)
			log("asked to buy", product.id)
		end)
	end
end

local function productRow(kind: string, order: number, title: string)
	local hiding = restricted()
	local picks = {}
	for _, product in Monetization.PRODUCTS do
		if product.kind == kind and not (hiding and product.cashLinked) then
			table.insert(picks, product)
		end
	end
	if #picks == 0 then
		return
	end
	label(list :: ScrollingFrame, { Name = kind .. "Title", LayoutOrder = order, Text = title, FontFace = Skin.FONT_TITLE, MaxText = 18, TextColor3 = C.accent,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -8, 0, 24) })
	local grid = make("Frame", { Name = kind .. "Grid", LayoutOrder = order + 1, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 4, -6, 0, PRODUCT_ICON + 136), CellPadding = UDim2.fromOffset(8, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i, product in picks do
		productCard(grid, product, i)
	end
end

local function boostsTab()
	local hiding = restricted()
	local intro = card(list :: ScrollingFrame, "BoostIntro", 1, UDim2.new(1, -8, 0, 52), GOLD)
	label(intro, {
		Text = if hiding then "⚡ Boosts for your shop. Some items aren't available for your account." else "⚡ Cash, potions and boosts for your shop. Fixed prices, nothing random.",
		FontFace = Skin.FONT_TEXT, MaxText = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 1, -12),
	})
	local passes = {}
	for _, pass in Monetization.PASSES do
		if pass.hidden ~= true and BOOST_KINDS[pass.kind] and not (hiding and pass.cashLinked and not owns(pass.id)) then
			table.insert(passes, pass)
		end
	end
	if #passes > 0 then
		passGrid(passes, 2)
	end
	productRow("Cash", 10, "💵 CASH PACKS")
	productRow("Potion", 20, "🧪 POTIONS")
end

-- ===== Tab: tip jar =====

local function tipsTab()
	local intro = card(list :: ScrollingFrame, "TipIntro", 1, UDim2.new(1, -8, 0, 60), C.good)
	label(intro, {
		Text = "💛 Loving Dusty Finds? A tip helps us make more. It gives nothing in the game, just our thanks!", FontFace = Skin.FONT_TEXT,
		MaxText = 18, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 1, -12),
	})
	local row = make("Frame", { Name = "Tips", LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 164), ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 1, 0), CellPadding = UDim2.fromOffset(8, 0), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local n = 0
	for _, product in Monetization.PRODUCTS do
		if product.kind == nil then -- the tip jar only: paints, sets and vouchers are developer products too, sold elsewhere
			n += 1
			local f = card(row, "Tip_" .. product.id, n, UDim2.new(), GOLD)
			label(f, { Text = TIP_EMOJI[(n - 1) % #TIP_EMOJI + 1], MaxText = 34, Position = UDim2.new(0, 0, 0, 8), Size = UDim2.new(1, 0, 0, 40) })
			label(f, { Name = "Name", Text = product.name, FontFace = Skin.FONT_TITLE, MaxText = 20, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 0, 26) })
			priceBadge(f, product.price, UDim2.new(0.5, 0, 0, 84), 17, Vector2.new(0.5, 0))
			if product.productId <= 0 then
				button(f, "Tip", "COMING SOON", WindowKit.BUTTON.Disabled, UDim2.new(0, 10, 1, -42), UDim2.new(1, -20, 0, 32), nil, 15)
			else
				button(f, "Tip", "TIP", WindowKit.BUTTON.Gold, UDim2.new(0, 10, 1, -42), UDim2.new(1, -20, 0, 32), function()
					Remotes.RequestPurchaseProduct:FireServer(product.id)
				end)
			end
		end
	end
end

local function paintTabs()
	for key, b in tabButtons do
		WindowKit.Chunky(b, if key == tab then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Walnut, 17, 9)
	end
end

function render(toTop: boolean?)
	local scroll = list
	if scroll == nil then
		return
	end
	if toTop then
		scroll.CanvasPosition = Vector2.zero -- a new tab starts at the top; a VIP pick keeps your place
	end
	for _, child in scroll:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if tab == "Passes" then
		passesTab()
	elseif tab == "Themes" then
		themesTab()
	elseif tab == "Boosts" then
		boostsTab()
	else
		tipsTab()
	end
	paintTabs()
end

-- ===== Window =====

local openedFromHud = false -- opened by the HUD Passes button: no need to stand at the counter (the server never checks distance)

function CollectorsCornerController.Close()
	openedFromHud = false
	if gui then
		gui.Enabled = false
	end
end

function CollectorsCornerController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function build()
	local screen = make("ScreenGui", { Name = "CollectorsCorner", ResetOnSpawn = false, Enabled = false, DisplayOrder = 15, IgnoreGuiInset = true }) :: ScreenGui
	local w = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundColor3 = C.walnut,
	}, screen) :: Frame
	w:SetAttribute("DfFigma", true) -- WindowKit: draw only the shell
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(262, 36),
		FontFace = Skin.FONT_TITLE, Text = "COLLECTOR'S CORNER", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, w)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.panelTop, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, w)
	close.Activated:Connect(CollectorsCornerController.Close)
	WindowKit.Shell(w, { art = "GamePasses", color = VIOLET })
	WindowKit.Fit(w, DESIGN.Y)
	-- the promise, always in sight (docs/11)
	label(w, {
		Name = "Hint", Text = "Fixed prices · Nothing random", FontFace = Skin.FONT_TEXT, MaxText = 14, TextColor3 = C.textDim,
		TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -312, 0, 14), Size = UDim2.fromOffset(254, 22),
	})
	for i, t in TABS do
		local b = make("TextButton", { Name = "Tab" .. t.key, Text = t.label, Position = UDim2.fromOffset(16 + (i - 1) * 108, 50), Size = UDim2.fromOffset(100, 28), ZIndex = 5, AutoButtonColor = false }, w) :: TextButton
		WindowKit.Chunky(b, WindowKit.BUTTON.Walnut, 17, 9)
		b.Activated:Connect(function()
			if tab ~= t.key then
				tab = t.key
				render(true)
			end
		end)
		tabButtons[t.key] = b
	end
	local scroll = make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 88), Size = UDim2.new(1, -24, 1, -98),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = GOLD,
		ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3,
	}, w) :: ScrollingFrame
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6) }, scroll)
	screen.Parent = player:WaitForChild("PlayerGui")
	gui, window, list = screen, w, scroll
end

function CollectorsCornerController.Open(fromHud: boolean?)
	openedFromHud = fromHud == true
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, CollectorsCornerController) -- one window at a time
	tab = TABS[1].key
	render(true)
	local screen = gui :: ScreenGui
	screen.Enabled = true
	-- a small pop as it opens
	local w = window :: Frame
	w.Position = UDim2.new(0.5, 0, 0.5, 28)
	TweenService:Create(w, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	log("opened")
end

function CollectorsCornerController.Init(controllers)
	others = controllers
end

function CollectorsCornerController.Start()
	-- the server learns the paid random items policy a moment after joining: redraw the Boosts tab when it does
	player:GetAttributeChangedSignal("DF_PaidRandomRestricted"):Connect(function()
		if gui and gui.Enabled and tab == "Boosts" then
			render()
		end
	end)
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): the Corner only exists on the client once it streams in, and it streams
		-- back out when the player leaves. Keep waiting for each (re)appearance instead of giving up.
		while true do
			local corner = workspace:WaitForChild("CollectorsCorner", 10)
			local c = corner and corner:WaitForChild("Counter", 10)
			local prompt = c and c:FindFirstChildWhichIsA("ProximityPrompt", true)
			if not prompt then
				task.wait(5)
				continue
			end
			prompt.Triggered:Connect(function()
				CollectorsCornerController.Open(false)
			end)
			log("ready: Corner prompt hooked")
			-- the prompt streams out with the Corner: wait for it to go away, then look for the next one
			prompt.Destroying:Wait()
		end
	end)
	for _, key in { "entitlements", "vip", "shopSounds" } do
		ClientState.OnChanged(key, function()
			if CollectorsCornerController.IsOpen() then
				render()
			end
		end)
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.5 or not CollectorsCornerController.IsOpen() then
			return
		end
		since = 0
		local c = counter()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not openedFromHud and c and root and (root.Position - c.Position).Magnitude > MAX_STUDS + 8 then
			CollectorsCornerController.Close()
		end
	end)
end

return CollectorsCornerController
