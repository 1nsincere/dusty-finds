-- CollectorsCornerController.luau (StarterPlayerScripts.Client.Controllers.CollectorsCornerController)
-- Purpose: the Collector's Corner window (docs/12 Stage 5): every Robux product in one calm place, price always in plain sight.
-- Tabs (Sean, Ace OK 2026-12-05): Passes (the VIP banner + every non-theme pass: Glow Pack, Companion, Storage, Music Box,
-- Doorbell ...), Themes (the "best value" bundle banner + the theme packs, "Try" on each), My Perks (the VIP pet / colour / aura /
-- title, Music Box playlist and Doorbell chime pickers for what you own), Tip jar (the 3 tips only). Opened from the Corner's prompt
-- (Workspace.CollectorsCorner.Counter) or the HUD Passes button.
-- Look (Sean, 2026-12-05): the Figma window style shared with Titles / Daily / Group (WindowKit shell, cards, chunky buttons,
-- badges) at the 560 x 325 design size, scaled by WindowKit.Fit.
-- Owner: Dev 1 (Ace) logic, Dev 3 (Sean) look. Depends on: Shared.Config.Monetization, Shared.Config.UiSkin, Shared.Remotes
-- (RequestPurchasePass, RequestPurchaseProduct, RequestSetVip, RequestSetShopSound), Shared.Config.Sounds (MUSIC_BOX, DOORBELLS),
-- ClientState (entitlements, vip, shopSounds), PreviewController, SoundController (chime preview), WindowKit, HudKit.
-- The server checks every request and only saves a pass after Roblox confirms it; this window only shows and asks.
-- Rules (docs/11): never opened by itself (no pop-up, not on spawn, not while restoring or at the till); a price is never hidden.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Sounds = require(Shared:WaitForChild("Config"):WaitForChild("Sounds")) -- Music Box playlists + Doorbell chimes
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
}
-- the passes that live on the Themes tab; every other (not hidden, not VIP) pass is on the Passes tab
local THEME_KINDS = { Theme = true, Bundle = true, SetTheme = true }
local TIP_EMOJI = { "☕", "🍰", "🎉" }

local TABS = {
	{ key = "Passes", label = "PASSES" },
	{ key = "Themes", label = "🎨 THEMES" },
	{ key = "Perks", label = "⭐ MY PERKS" },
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

local function vipChoice(field: string): string
	local vip = ClientState.Get("vip")
	return if type(vip) == "table" and type(vip[field]) == "string" then vip[field] else ""
end

local function shopSoundChoice(kind: string): string
	local picks = ClientState.Get("shopSounds")
	return if type(picks) == "table" and type(picks[kind]) == "string" then picks[kind] else ""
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
	make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 7 }, l)
	return l
end

-- A chunky button (style = a WindowKit.BUTTON entry). onClick nil = a disabled look that does nothing.
local function button(parent: Instance, name: string, text: string, style, position: UDim2, size: UDim2, onClick: (() -> ())?, textSize: number?): TextButton
	local b = make("TextButton", { Name = name, Text = text, Position = position, Size = size, ZIndex = 5, AutoButtonColor = false }, parent) :: TextButton
	WindowKit.Chunky(b, style, textSize or 14, 9)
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

-- The icon of a card: the pass's own picture (Monetization.PASS_ICONS) as a rounded tile, or a round coloured badge with an emoji.
-- The pictures are drawn as a rounded tile on a glow; the crop keeps only the tile (the outer ~10% is background).
local ICON_CROP = 0.1
local function medallion(parent: Instance, emoji: string, color: Color3, size: number, position: UDim2, passId: string?): GuiObject
	local icon = passId and Monetization.PASS_ICONS[passId]
	if icon then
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
	label(m, { Text = emoji, MaxText = math.floor(size * 0.6), Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), ZIndex = 5 })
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
	local b = make("TextLabel", { Name = "Chip", Text = text, Position = position or UDim2.new(), LayoutOrder = order or 0, Size = UDim2.fromOffset(0, 18), ZIndex = 5 }, parent) :: TextLabel
	WindowKit.Badge(b, color, 11)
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
		label(parent, { Name = "State", Text = "✓ OWNED", FontFace = Skin.FONT_TITLE, MaxText = textSize or 16, TextColor3 = C.good, Position = position, Size = size })
	elseif pass.passId <= 0 then
		button(parent, "Buy", "COMING SOON", WindowKit.BUTTON.Disabled, position, size, nil, 12)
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
	local f = card(list :: ScrollingFrame, "Featured_" .. pass.id, order, UDim2.new(1, -8, 0, 116), GOLD)
	if not owns(pass.id) then
		shine(f)
	end
	breathe(medallion(f, look.emoji, look.color, 96, UDim2.fromOffset(10, 10), pass.id))
	chip(f, "BEST VALUE", CORAL, UDim2.fromOffset(118, 10))
	label(f, { Name = "Name", Text = pass.name, FontFace = Skin.FONT_TITLE, MaxText = 20, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(118, 32), Size = UDim2.new(1, -262, 0, 24) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(118, 58), Size = UDim2.new(1, -262, 0, 50),
	})
	local separate = 0
	for _, id in (pass.grants and pass.grants.passes) or {} do
		local inside = Monetization.BY_PASS[id]
		separate += if inside then inside.price else 0
	end
	priceBadge(f, pass.price, UDim2.new(1, -74, 0, 12), 16, Vector2.new(0.5, 0))
	if separate > pass.price then
		label(f, { Name = "Save", Text = `Save R$ {separate - pass.price}!`, FontFace = Skin.FONT_TITLE, MaxText = 14, TextColor3 = C.good, Position = UDim2.new(1, -134, 0, 42), Size = UDim2.fromOffset(120, 18) })
	end
	passAction(f, pass, UDim2.new(1, -134, 0, 64), UDim2.fromOffset(120, 30), 16)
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
	priceBadge(icon, pass.price, UDim2.new(1, 6, 1, 4), 14, Vector2.new(1, 1)).ZIndex = 6
	label(f, { Name = "Name", Text = pass.name:gsub("^Theme: ", ""), FontFace = Skin.FONT_TITLE, MaxText = 15, Position = UDim2.fromOffset(8, TILE_ICON + 14), Size = UDim2.new(1, -16, 0, 20) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 11, TextColor3 = C.textDim, TextWrapped = true,
		Position = UDim2.fromOffset(8, TILE_ICON + 34), Size = UDim2.new(1, -16, 0, 40),
	})
	local canTry = not owned and pass.kind == "Theme" and pass.grants ~= nil and others.PreviewController ~= nil
	if canTry then
		button(f, "Preview", "👁 TRY", WindowKit.BUTTON.Walnut, UDim2.new(0, 8, 1, -36), UDim2.new(0.5, -12, 0, 28), function()
			local ok, reason = others.PreviewController.TryTheme(pass.name, pass.grants.paints or {}, pass.grants.skins or {})
			if ok then
				CollectorsCornerController.Close()
			else
				log("preview refused:", reason)
			end
		end)
		passAction(f, pass, UDim2.new(0.5, 4, 1, -36), UDim2.new(0.5, -12, 0, 28))
	else
		passAction(f, pass, UDim2.new(0, 8, 1, -36), UDim2.new(1, -16, 0, 28))
	end
end

local vipBanner -- below (the VIP banner, at the top of the Passes tab)
local render -- below (redraws the open tab)

-- A grid of pass cards, the ones you can still buy first.
local function passGrid(cards: { any }, order: number)
	local grid = make("Frame", { Name = "Grid", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, TILE_ICON + 120), CellPadding = UDim2.fromOffset(8, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	-- not owned first, so the cards you can still buy come to the top
	for i, pass in cards do
		passCard(grid, pass, (if owns(pass.id) then 1000 else 0) + i)
	end
end

local function passesTab()
	vipBanner(Monetization.BY_PASS.VIP, 1)
	local cards = {}
	for _, pass in Monetization.PASSES do
		if pass.id ~= "VIP" and pass.hidden ~= true and not THEME_KINDS[pass.kind] then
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

-- ===== Tab: VIP =====

local function names(options: { any }): string
	local out = {}
	for _, o in options do
		table.insert(out, if type(o) == "table" then o.name else tostring(o))
	end
	return table.concat(out, ", ")
end

function vipBanner(pass: any, order: number)
	local f = card(list :: ScrollingFrame, "VipBanner", order, UDim2.new(1, -8, 0, 124), GOLD)
	if not owns(pass.id) then
		shine(f)
	end
	breathe(medallion(f, KIND.VIP.emoji, GOLD, 104, UDim2.fromOffset(10, 10), pass.id))
	label(f, { Name = "Name", Text = "VIP", FontFace = Skin.FONT_TITLE, MaxText = 28, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(126, 6), Size = UDim2.fromOffset(120, 32) })
	label(f, {
		Name = "Blurb", Text = pass.blurb, FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(126, 40), Size = UDim2.new(1, -270, 0, 44),
	})
	local chips = make("Frame", { Name = "Perks", BackgroundTransparency = 1, Position = UDim2.fromOffset(126, 92), Size = UDim2.new(1, -270, 0, 18), ZIndex = 4 }, f)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, chips)
	for i, text in { "💸 10% off", "🐾 Pet", "🎨 Colour", "✨ Aura", "🏷 Title" } do
		chip(chips, text, C.cream, nil, i)
	end
	priceBadge(f, pass.price, UDim2.new(1, -74, 0, 14), 18, Vector2.new(0.5, 0))
	passAction(f, pass, UDim2.new(1, -134, 0, 52), UDim2.fromOffset(120, 34), 18)
end

-- What VIP gives, read from the config, for players who don't own it yet.
local function vipPerks(order: number)
	local f = card(list :: ScrollingFrame, "VipPerks", order, UDim2.new(1, -8, 0, 147))
	label(f, { Text = "WHAT YOU GET", FontFace = Skin.FONT_TITLE, MaxText = 14, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 18) })
	local lines = {
		`💸  {math.floor(Monetization.VipCashDiscount * 100 + 0.5)}% off everything you buy with cash (crates, upgrades, decor, skins, paints)`,
		`🐾  A pet that follows you: {names(Monetization.VIP.Pets)}`,
		`🎨  Pet colours: {names(Monetization.VIP.PetColors)}`,
		`✨  Aura styles: {names(Monetization.VIP.AuraStyles)}`,
		`🏷  Titles: {names(Monetization.VIP.Titles)}`,
	}
	for i, text in lines do
		label(f, { Text = text, FontFace = Skin.FONT_BODY, MaxText = 13, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 4 + i * 23), Size = UDim2.new(1, -28, 0, 20) })
	end
end

-- One row of VIP choices. Options with a colour (pet colours, aura styles) show that colour.
local function choiceRow(title: string, field: string, options: { any }, order: number, current: string?, pick: ((string) -> ())?)
	local f = card(list :: ScrollingFrame, "Row_" .. field, order, UDim2.new(1, -8, 0, 64))
	label(f, { Text = title, FontFace = Skin.FONT_TITLE, MaxText = 13, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 18) })
	local row = make("Frame", { Name = "Options", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 30), ZIndex = 4 }, f)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }, row)
	current = current or vipChoice(field)
	local width = math.min(96, math.floor((508 - 6 * (#options - 1)) / #options))
	for i, option in options do
		local on = option.id == current
		local style = WindowKit.BUTTON.Walnut
		if option.color then
			style = { face = option.color, lip = option.color:Lerp(Color3.new(0, 0, 0), 0.38) }
		elseif on then
			style = WindowKit.BUTTON.Gold
		end
		local b = button(row, "Opt_" .. option.id, if on then "✓ " .. option.name else option.name, style, UDim2.new(), UDim2.fromOffset(width, 26), function()
			if pick then
				pick(option.id)
			else
				Remotes.RequestSetVip:FireServer(field, if on then "" else option.id)
			end
		end, 12)
		b.LayoutOrder = i
		if on then
			local face = b:FindFirstChild("DfFace")
			local stroke = face and face:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = Color3.new(1, 1, 1)
				stroke.Thickness = 3
			end
		end
	end
end

-- A pass you don't own yet, on My Perks: what it would let you pick here, and a button to its card on the Passes tab.
local function lockedRow(passId: string, text: string, order: number)
	local pass = Monetization.BY_PASS[passId]
	local look = KIND[pass.kind] or KIND.Convenience
	local f = card(list :: ScrollingFrame, "Locked_" .. passId, order, UDim2.new(1, -8, 0, 56))
	medallion(f, look.emoji, look.color, 38, UDim2.fromOffset(10, 9), passId)
	label(f, { Text = `🔒 {pass.name}`, FontFace = Skin.FONT_TITLE, MaxText = 14, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -190, 0, 20) })
	label(f, { Text = text, FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(58, 26), Size = UDim2.new(1, -190, 0, 26) })
	button(f, "See", "SEE PASS", WindowKit.BUTTON.Gold, UDim2.new(1, -124, 0, 13), UDim2.fromOffset(112, 30), function()
		tab = "Passes"
		render(true)
	end, 13)
end

-- Music Box / Doorbell pickers: the normal one first, then the Config/Sounds list. A chime also plays for you when you tap it.
local function soundRow(title: string, kind: string, choices: { any }, normalName: string, order: number)
	local options = { { id = "", name = normalName } }
	for _, entry in choices do
		table.insert(options, { id = entry.id, name = entry.name })
	end
	local current = shopSoundChoice(kind)
	local f = card(list :: ScrollingFrame, "Row_" .. kind, order, UDim2.new(1, -8, 0, 26 + math.ceil(#options / 4) * 32 + 6))
	label(f, { Text = title, FontFace = Skin.FONT_TITLE, MaxText = 13, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 18) })
	local grid = make("Frame", { Name = "Options", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 1, -30), ZIndex = 4 }, f)
	make("UIGridLayout", { CellSize = UDim2.new(0.25, -5, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i, option in options do
		local on = option.id == current
		local b = button(grid, "Opt_" .. (if option.id == "" then "Normal" else option.id), if on then "✓ " .. option.name else option.name,
			if on then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Walnut, UDim2.new(), UDim2.new(), function()
				if kind == "doorbell" and others.SoundController then
					others.SoundController.Play(if option.id == "" then "doorbell" else "bell_" .. option.id)
				end
				if not on then
					Remotes.RequestSetShopSound:FireServer(kind, option.id)
				end
			end, 12)
		b.LayoutOrder = i
	end
end

local function perksTab()
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if owns("VIP") then
		choiceRow("PET  (tap it again to put it away)", "pet", Monetization.VIP.Pets, nextOrder())
		choiceRow("PET COLOUR", "petColor", Monetization.VIP.PetColors, nextOrder())
		choiceRow("AURA STYLE  (its strength is still earned)", "auraStyle", Monetization.VIP.AuraStyles, nextOrder())
		local titles = {}
		for _, t in Monetization.VIP.Titles do
			table.insert(titles, { id = t, name = t })
		end
		choiceRow("TITLE ABOVE YOUR HEAD", "title", titles, nextOrder())
	else
		lockedRow("VIP", "Pick your pet, its colour, your aura style and a title here. Plus 10% off everything you buy with cash.", nextOrder())
		vipPerks(nextOrder())
	end
	if owns("MusicBox") then
		soundRow("SHOP MUSIC  (everyone inside your shop hears it)", "music", Sounds.MUSIC_BOX, "Normal", nextOrder())
	else
		lockedRow("MusicBox", "Pick your shop's music from extra playlists here.", nextOrder())
	end
	if owns("Doorbell") then
		soundRow("DOORBELL  (tap one to hear it)", "doorbell", Sounds.DOORBELLS, "Classic", nextOrder())
	else
		lockedRow("Doorbell", "Pick the chime that rings when a customer walks in here.", nextOrder())
	end
	-- rides: tap one to hop on it now (the Ride tile / Q then uses it); tap it again to step off
	local rides = others.RideController
	if rides then
		local mine = {}
		for _, pass in rides.List() do
			if owns(pass.id) then
				table.insert(mine, { id = pass.id, name = `{pass.name} ({pass.ride.speed})` })
			end
		end
		if #mine > 0 then
			choiceRow("RIDE  (tap to hop on / off; Ride button or Q)", "ride", mine, nextOrder(), rides.Current() or "", function(id)
				rides.Choose(id)
				task.delay(0.4, function()
					if CollectorsCornerController.IsOpen() and tab == "Perks" then
						render()
					end
				end)
			end)
		else
			lockedRow("Skateboard", "Roller Skates, a Skateboard or a Hoverboard: faster than Sprint, with a trail.", nextOrder())
		end
	end
end

-- ===== Tab: tip jar =====

local function tipsTab()
	local intro = card(list :: ScrollingFrame, "TipIntro", 1, UDim2.new(1, -8, 0, 52), C.good)
	label(intro, {
		Text = "💛 Loving Dusty Finds? A tip helps us make more. It gives nothing in the game, just our thanks!", FontFace = Skin.FONT_TEXT,
		MaxText = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 1, -12),
	})
	local row = make("Frame", { Name = "Tips", LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 150), ZIndex = 3 }, list)
	make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 1, 0), CellPadding = UDim2.fromOffset(8, 0), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local n = 0
	for _, product in Monetization.PRODUCTS do
		if product.kind == nil then -- the tip jar only: paints, sets and vouchers are developer products too, sold elsewhere
			n += 1
			local f = card(row, "Tip_" .. product.id, n, UDim2.new(), GOLD)
			label(f, { Text = TIP_EMOJI[(n - 1) % #TIP_EMOJI + 1], MaxText = 34, Position = UDim2.new(0, 0, 0, 8), Size = UDim2.new(1, 0, 0, 40) })
			label(f, { Name = "Name", Text = product.name, FontFace = Skin.FONT_TITLE, MaxText = 16, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 0, 22) })
			priceBadge(f, product.price, UDim2.new(0.5, 0, 0, 78), 13, Vector2.new(0.5, 0))
			if product.productId <= 0 then
				button(f, "Tip", "COMING SOON", WindowKit.BUTTON.Disabled, UDim2.new(0, 10, 1, -38), UDim2.new(1, -20, 0, 28), nil, 12)
			else
				button(f, "Tip", "TIP", WindowKit.BUTTON.Gold, UDim2.new(0, 10, 1, -38), UDim2.new(1, -20, 0, 28), function()
					Remotes.RequestPurchaseProduct:FireServer(product.id)
				end)
			end
		end
	end
end

local function paintTabs()
	for key, b in tabButtons do
		WindowKit.Chunky(b, if key == tab then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Walnut, 14, 9)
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
	elseif tab == "Perks" then
		perksTab()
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
		Name = "Hint", Text = "Fixed prices · Nothing random · Looks only", FontFace = Skin.FONT_TEXT, MaxText = 12, TextColor3 = C.textDim,
		TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -262, 0, 16), Size = UDim2.fromOffset(204, 18),
	})
	for i, t in TABS do
		local b = make("TextButton", { Name = "Tab" .. t.key, Text = t.label, Position = UDim2.fromOffset(16 + (i - 1) * 108, 50), Size = UDim2.fromOffset(100, 28), ZIndex = 5, AutoButtonColor = false }, w) :: TextButton
		WindowKit.Chunky(b, WindowKit.BUTTON.Walnut, 14, 9)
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
	task.spawn(function()
		local corner = workspace:WaitForChild("CollectorsCorner", 60)
		local c = corner and corner:WaitForChild("Counter", 10)
		local prompt = c and c:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			warn("[CollectorsCornerController] Workspace.CollectorsCorner.Counter has no ProximityPrompt: the Corner can't be opened")
			return
		end
		prompt.Triggered:Connect(function()
			CollectorsCornerController.Open(false)
		end)
		log("ready: Corner prompt hooked")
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
