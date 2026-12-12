-- CollectorsCornerController.luau (StarterPlayerScripts.Client.Controllers.CollectorsCornerController)
-- Purpose: the Collector's Corner window (docs/12 Stage 5): every Robux product in one calm place, price always in plain sight.
-- Tabs (Sean, Ace OK 2026-12-05): Passes (Sean 2026-12-08: EVERYTHING but themes and tips, sorted from most needed to least:
-- the VIP / 2x Cash / 2x XP banners, then dividers for shop boosts, potions, cash, rides and extras; `cashLinked` ones hidden
-- while the Player attribute DF_PaidRandomRestricted is true, set by MonetizationService from PolicyService), Themes (the
-- "best value" bundle banner + the theme packs, "Try" on each), Tip jar (the 3 tips only). Opened from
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
	Gear = { emoji = "🎒", color = Color3.fromRGB(255, 138, 61) },
}
-- Each pass's own colour, taken from its icon art (the tile's main colour, measured 2026-12-08), so the card's border, glow
-- and ribbon match the picture. Display only. A pass missing here falls back to its KIND colour.
local ACCENT = {
	DoubleCash = Color3.fromRGB(216, 166, 61), DoubleXp = Color3.fromRGB(33, 147, 216), LongerPotions = Color3.fromRGB(216, 53, 112),
	BusyShop = Color3.fromRGB(216, 100, 26), SwiftHands = Color3.fromRGB(235, 175, 46), OfflineEarnings = Color3.fromRGB(71, 90, 216),
	FastUnbox = Color3.fromRGB(216, 61, 37), GlowPack = Color3.fromRGB(216, 174, 106), Companion = Color3.fromRGB(240, 168, 136),
	BigStorage = Color3.fromRGB(71, 216, 163), MusicBox = Color3.fromRGB(92, 216, 175), Doorbell = Color3.fromRGB(216, 176, 113),
	RollerSkates = Color3.fromRGB(216, 55, 105), Skateboard = Color3.fromRGB(74, 194, 216), Hoverboard = Color3.fromRGB(128, 67, 216),
	VIP = Color3.fromRGB(216, 116, 180),
	ThemeArcade = Color3.fromRGB(216, 68, 153), ThemeCabin = Color3.fromRGB(225, 167, 82), ThemePasko = Color3.fromRGB(216, 71, 88),
	ThemeBeach = Color3.fromRGB(78, 198, 216), ThemeBanig = Color3.fromRGB(226, 153, 118), ThemeSpooky = Color3.fromRGB(216, 88, 164),
	ThemeWinter = Color3.fromRGB(77, 163, 216), ThemeBundle = Color3.fromRGB(237, 193, 128), ThemeSetGalleon = Color3.fromRGB(48, 151, 216),
	ThemeSetRunic = Color3.fromRGB(160, 82, 216), ThemeSetCosmic = Color3.fromRGB(142, 98, 216), ThemeSetSakura = Color3.fromRGB(227, 119, 128),
	ThemeSetPerlas = Color3.fromRGB(100, 199, 216), ThemeSetBakunawa = Color3.fromRGB(216, 66, 85),
	CashPouch = Color3.fromRGB(223, 154, 52), CashBag = Color3.fromRGB(225, 153, 46), CashChest = Color3.fromRGB(227, 154, 43),
	CashVault = Color3.fromRGB(86, 216, 134), PotionMoney = Color3.fromRGB(227, 154, 43), PotionXp = Color3.fromRGB(30, 144, 216),
	PotionSuper = Color3.fromRGB(200, 101, 216), PotionCrate = Color3.fromRGB(199, 96, 216),
}
-- the word on each card's top ribbon, by kind
local KIND_WORD = {
	Boost = "BOOST", Convenience = "HANDY", Effect = "EFFECT", Pet = "PET", Sound = "MUSIC", Bell = "SOUND", Ride = "RIDE", Gear = "GEAR",
	Theme = "THEME", SetTheme = "THEME", Bundle = "BUNDLE", VIP = "VIP",
}
-- the passes that live on the Themes tab; every other (not hidden, not VIP) pass is on the Passes tab
local THEME_KINDS = { Theme = true, Bundle = true, SetTheme = true }
local TIP_EMOJI = { "☕", "🍰", "🎉" }

local TABS = {
	{ key = "Passes", label = "PASSES" },
	{ key = "Themes", label = "🎨 THEMES" },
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

-- The banners' version of the card look (2026-12-08): tinted in the pass's icon colour from the left, a coloured rim inside the
-- gold border (the shine keeps sweeping the gold one).
local function tintBanner(f: Frame, accent: Color3)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, accent:Lerp(C.walnut, 0.5)),
			ColorSequenceKeypoint.new(0.45, accent:Lerp(C.walnut, 0.82)),
			ColorSequenceKeypoint.new(1, C.walnut),
		}),
	}, f)
	local rim = make("Frame", { Name = "Rim", BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = 3 }, f)
	make("UICorner", { CornerRadius = UDim.new(0, 9) }, rim)
	make("UIStroke", { Color = accent, Thickness = 2.5, Transparency = 0.15, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rim)
end

-- The bundle as a wide banner: what's inside, the saving (from the config prices), and the price.
local function bundleBanner(pass: any, order: number)
	local look = KIND.Bundle
	local f = card(list :: ScrollingFrame, "Featured_" .. pass.id, order, UDim2.new(1, -8, 0, 128), GOLD)
	tintBanner(f, ACCENT[pass.id] or GOLD)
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

-- A store tile (Sean, 2026-12-05; restyled 2026-12-08 to match the icon art): a chunky cartoon card in the item's own colour
-- (ACCENT, from its icon): a thick ink outline with a coloured rim inside it, a ribbon on top (BOOST, RIDE ... or ✓ OWNED), the
-- card glowing in that colour behind the icon, then the name in cream lettering with a dark outline (like the icons' words).
-- dressTile draws that shell for pass AND product cards; the caller adds the text and the button.
local TILE_ICON = 112
local PRODUCT_ICON = 84
local TILE_TOP = 14 -- room for the ribbon over the top edge
local function dressTile(parent: Instance, name: string, order: number, accent: Color3, owned: boolean, ribbonText: string, ribbonColor: Color3, iconSize: number, emoji: string, iconId: string): (Frame, GuiObject, Frame)
	local holder = make("Frame", { Name = name, LayoutOrder = order, BackgroundTransparency = 1, ZIndex = 3 }, parent) :: Frame
	local f = card(holder, "Card", 1, UDim2.new(1, 0, 1, -TILE_TOP + 4), C.ink)
	f.Position = UDim2.fromOffset(0, TILE_TOP - 4)
	local outer = f:FindFirstChildOfClass("UIStroke")
	if outer then
		outer.Thickness = 3
	end
	-- the card glows in its colour at the top and fades to walnut at the bottom (the icon's sunburst, toned down)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, accent:Lerp(C.walnut, 0.45)),
			ColorSequenceKeypoint.new(0.5, accent:Lerp(C.walnut, 0.78)),
			ColorSequenceKeypoint.new(1, C.walnut),
		}),
	}, f)
	local rim = make("Frame", { Name = "Rim", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 3 }, f)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, rim)
	make("UIStroke", { Color = if owned then C.good else accent, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rim)
	local ribbon = make("TextLabel", { Name = "Ribbon", Text = ribbonText, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(0, 22), ZIndex = 7 }, holder) :: TextLabel
	WindowKit.Badge(ribbon, if owned then C.good else ribbonColor, 13)
	local glowSize = iconSize + 26
	local glow = make("Frame", {
		Name = "Glow", BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.35), BackgroundTransparency = 0.6, BorderSizePixel = 0,
		Position = UDim2.new(0.5, -glowSize / 2, 0, 18 + iconSize / 2 - glowSize / 2), Size = UDim2.fromOffset(glowSize, glowSize), ZIndex = 3,
	}, f)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, glow)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 0.85) }), Rotation = 90 }, glow)
	local icon = medallion(f, emoji, accent, iconSize, UDim2.new(0.5, -iconSize / 2, 0, 18), iconId)
	local iconStroke = icon:FindFirstChildOfClass("UIStroke")
	if iconStroke then
		iconStroke.Color = accent:Lerp(C.ink, 0.55) -- the icon's own frame in a deep shade of its colour
		iconStroke.Thickness = 3
	end
	popOnHover(holder, icon)
	return f, icon, holder
end

-- the name in the icons' lettering style: cream with a dark outline in the card's colour
local function tileName(f: Frame, text: string, accent: Color3, y: number, maxText: number?)
	local name = label(f, { Name = "Name", Text = text, FontFace = Skin.FONT_TITLE, MaxText = maxText or 20, TextColor3 = Color3.fromRGB(255, 244, 220), Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, 24), ZIndex = 5 })
	make("UIStroke", { Color = accent:Lerp(C.ink, 0.75), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, name)
end

local function passCard(parent: Instance, pass: any, order: number)
	local look = KIND[pass.kind] or KIND.Convenience
	local accent = ACCENT[pass.id] or look.color
	local owned = owns(pass.id)
	local tag = TAGS[pass.id] or (if pass.kind == "SetTheme" then { text = "FREE WITH SET", color = C.good } else nil)
	local f, icon = dressTile(parent, "Pass_" .. pass.id, order, accent, owned, if owned then "✓ OWNED" elseif tag then tag.text else (KIND_WORD[pass.kind] or "PASS"),
		if tag then tag.color else accent, TILE_ICON, look.emoji, pass.id)
	priceBadge(icon, pass.price, UDim2.new(1, 8, 1, 6), 17, Vector2.new(1, 1)).ZIndex = 6
	tileName(f, (pass.name:gsub("^Theme: ", "")), accent, TILE_ICON + 26)
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 15, TextColor3 = C.textDim, TextWrapped = true,
		Position = UDim2.fromOffset(10, TILE_ICON + 52), Size = UDim2.new(1, -20, 0, 66), ZIndex = 5,
	})
	local canTry = not owned and pass.kind == "Theme" and pass.grants ~= nil and others.PreviewController ~= nil
	if canTry then
		button(f, "Preview", "👁 TRY", WindowKit.BUTTON.Walnut, UDim2.new(0, 10, 1, -44), UDim2.new(0.5, -14, 0, 34), function()
			local ok, reason = others.PreviewController.TryTheme(pass.name, pass.grants.paints or {}, pass.grants.skins or {})
			if ok then
				CollectorsCornerController.Close()
			else
				log("preview refused:", reason)
			end
		end)
		passAction(f, pass, UDim2.new(0.5, 4, 1, -44), UDim2.new(0.5, -14, 0, 34))
	else
		passAction(f, pass, UDim2.new(0, 10, 1, -44), UDim2.new(1, -20, 0, 34))
	end
end

local render -- below (redraws the open tab)

-- A grid of pass cards. `ranked` = keep the order given (the Passes tab is sorted by need); else the ones you can still buy first.
local function passGrid(cards: { any }, order: number, ranked: boolean?)
	local grid = make("Frame", { Name = "Grid", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, TILE_ICON + 184), CellPadding = UDim2.fromOffset(8, 12), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i, pass in cards do
		passCard(grid, pass, (if not ranked and owns(pass.id) then 1000 else 0) + i)
	end
end

local restricted -- below (the paid random items policy)
local featureBanner -- below (VIP, 2x Cash, 2x XP)
local productGrid -- below (cash packs, potions)

-- A section divider (Sean 2026-12-08): the title with a gold line running to the right edge.
local function divider(title: string, order: number)
	local row = make("Frame", { Name = "Divider", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 34), ZIndex = 3 }, list)
	local t = label(row, { Name = "Title", Text = title, FontFace = Skin.FONT_TITLE, MaxText = 20, TextColor3 = C.accent, TextXAlignment = Enum.TextXAlignment.Left,
		AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(4, 6), Size = UDim2.fromOffset(0, 26) })
	t.TextScaled = false
	t.TextSize = 20
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, t)
	local line = make("Frame", { Name = "Line", BackgroundColor3 = GOLD, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, 20), Size = UDim2.new(0.62, 0, 0, 3), ZIndex = 3 }, row)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, line)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.2), NumberSequenceKeypoint.new(1, 0) }) }, line)
end

-- The Passes tab, everything in one place (Sean 2026-12-08), from what a player needs most to what they need least:
-- the 3 big banners (VIP, 2x Cash, 2x XP), the shop boosts, potions, cash, rides, then the looks-only extras.
-- Ids missing from Config are skipped; a pass not listed here still shows, under EXTRAS.
local FEATURED = { "VIP", "DoubleCash", "DoubleXp" }
local SECTIONS = {
	{ title = "⚡ SHOP BOOSTS", passes = { "BusyShop", "SwiftHands", "OfflineEarnings", "BigStorage", "LongerPotions", "FastUnbox" } },
	{ title = "🧪 POTIONS", products = "Potion" },
	{ title = "💵 CASH", products = "Cash" },
	{ title = "🛹 RIDES", passes = { "Hoverboard", "Skateboard", "RollerSkates" } },
	{ title = "🎒 GEARS", passes = { "CameraPass", "PayongPass" } }, -- 2026-12-12: cheap hotbar toys
	{ title = "✨ EXTRAS", passes = { "Companion", "GlowPack", "MusicBox", "Doorbell" }, rest = true },
}
local BANNER_PERKS = {
	VIP = { "💸 10% off", "🐾 Pet", "🎨 Colour", "✨ Aura", "🏷 Title" },
	DoubleCash = { "💵 2x sale money", "♾ Forever" },
	DoubleXp = { "⭐ 2x XP", "♾ Forever", "🧪 3x with XP Potion" },
}

local function passesTab()
	local hiding = restricted()
	local function shown(pass: any?): boolean
		return pass ~= nil and pass.hidden ~= true and not (hiding and pass.cashLinked and not owns(pass.id))
	end
	local order = 0
	local placed = {}
	for _, id in FEATURED do
		local pass = Monetization.BY_PASS[id]
		placed[id] = true
		if shown(pass) then
			order += 1
			featureBanner(pass, order)
		end
	end
	for _, section in SECTIONS do
		for _, id in section.passes or {} do
			placed[id] = true
		end
	end
	for _, section in SECTIONS do
		local cards = {}
		for _, id in section.passes or {} do
			local pass = Monetization.BY_PASS[id]
			if shown(pass) then
				table.insert(cards, pass)
			end
		end
		if section.rest then -- any other non-theme pass added to Config later lands here instead of vanishing
			for _, pass in Monetization.PASSES do
				if not placed[pass.id] and not THEME_KINDS[pass.kind] and shown(pass) then
					table.insert(cards, pass)
				end
			end
		end
		order += 10
		if section.products then
			if productGrid(section.products, order + 1) then
				divider(section.title, order)
			end
		elseif #cards > 0 then
			divider(section.title, order)
			passGrid(cards, order + 1, true)
		end
	end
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

-- ===== The big banners: VIP, 2x Cash, 2x XP (same size, Sean 2026-12-08) =====

function featureBanner(pass: any, order: number)
	local accent = ACCENT[pass.id] or GOLD
	local f = card(list :: ScrollingFrame, "Banner_" .. pass.id, order, UDim2.new(1, -8, 0, 140), GOLD)
	tintBanner(f, accent)
	if not owns(pass.id) then
		shine(f)
	end
	breathe(medallion(f, (KIND[pass.kind] or KIND.VIP).emoji, accent, 104, UDim2.fromOffset(10, 10), pass.id))
	label(f, { Name = "Name", Text = pass.name, FontFace = Skin.FONT_TITLE, MaxText = 32, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(126, 6), Size = UDim2.new(1, -270, 0, 34) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 16, TextColor3 = C.textDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(126, 42), Size = UDim2.new(1, -270, 0, 56),
	})
	local chips = make("Frame", { Name = "Perks", BackgroundTransparency = 1, Position = UDim2.fromOffset(126, 106), Size = UDim2.new(1, -270, 0, 22), ZIndex = 4 }, f)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, chips)
	for i, text in BANNER_PERKS[pass.id] or {} do
		chip(chips, text, C.cream, nil, i)
	end
	priceBadge(f, pass.price, UDim2.new(1, -74, 0, 14), 21, Vector2.new(0.5, 0))
	passAction(f, pass, UDim2.new(1, -134, 0, 58), UDim2.fromOffset(120, 38), 21)
end

-- ===== Cash packs and potions (on the Passes tab since 2026-12-08) =====

-- True while Roblox says this account can't be offered paid random items (or before the server knows): cash-linked things hide.
function restricted(): boolean
	return player:GetAttribute("DF_PaidRandomRestricted") ~= false
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local POTION_EMOJI = { Money = "💰", Xp = "⚡", Super = "🌟" }

-- A cash pack / potion in the same card look as the passes (dressTile), 4 to a row: icon (price on its corner), name,
-- what you get, BUY. The ribbon says what it is (CASH, POTION, or "3 POTIONS" for the crate).
local function productCard(parent: Instance, product: any, order: number)
	local accent = ACCENT[product.id] or GOLD
	local isCash = product.kind == "Cash"
	local ribbon = if isCash then "CASH" elseif (product.count or 1) > 1 then `{product.count} POTIONS` else "POTION"
	local f, icon = dressTile(parent, "Product_" .. product.id, order, accent, false, ribbon, accent, PRODUCT_ICON, product.emoji or POTION_EMOJI[product.potion] or "🎁", product.id)
	priceBadge(icon, product.price, UDim2.new(1, 8, 1, 6), 16, Vector2.new(1, 1)).ZIndex = 6
	tileName(f, product.name, accent, PRODUCT_ICON + 26, 18)
	local gives = if isCash then `+${commas(product.cash)}` else `{product.count}x {product.potion == "Xp" and "XP" or product.potion} Potion`
	label(f, { Name = "Gives", Text = gives, FontFace = Skin.FONT_TEXT, MaxText = 17, TextColor3 = if isCash then C.good else C.cream, Position = UDim2.fromOffset(8, PRODUCT_ICON + 50), Size = UDim2.new(1, -16, 0, 22) })
	if product.productId <= 0 then
		button(f, "Buy", "COMING SOON", WindowKit.BUTTON.Disabled, UDim2.new(0, 10, 1, -42), UDim2.new(1, -20, 0, 32), nil, 15)
	else
		button(f, "Buy", "BUY", WindowKit.BUTTON.Gold, UDim2.new(0, 10, 1, -42), UDim2.new(1, -20, 0, 32), function()
			Remotes.RequestPurchaseProduct:FireServer(product.id)
			log("asked to buy", product.id)
		end)
	end
end

-- The products of one kind ("Cash" / "Potion") as a grid at `order`. Returns false when there is nothing to show (all hidden).
function productGrid(kind: string, order: number): boolean
	local hiding = restricted()
	local picks = {}
	for _, product in Monetization.PRODUCTS do
		if product.kind == kind and not (hiding and product.cashLinked) then
			table.insert(picks, product)
		end
	end
	if #picks == 0 then
		return false
	end
	local grid = make("Frame", { Name = kind .. "Grid", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 4, -6, 0, PRODUCT_ICON + 136), CellPadding = UDim2.fromOffset(8, 12), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for n, product in picks do
		productCard(grid, product, n)
	end
	return true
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
		local x = 16
		for j = 1, i - 1 do
			x += (TABS[j].width or 100) + 8
		end
		local b = make("TextButton", { Name = "Tab" .. t.key, Text = t.label, Position = UDim2.fromOffset(x, 50), Size = UDim2.fromOffset(t.width or 100, 28), ZIndex = 5, AutoButtonColor = false }, w) :: TextButton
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
	-- the server learns the paid random items policy a moment after joining: redraw the Passes tab when it does
	player:GetAttributeChangedSignal("DF_PaidRandomRestricted"):Connect(function()
		if gui and gui.Enabled and tab == "Passes" then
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
