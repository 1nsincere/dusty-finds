-- EventInfoCard.luau (StarterPlayerScripts.Client.EventInfoCard)
-- Purpose: the event info card (Sean 2026-12-06): when a mini event is COMING or STARTS (and when the event chip is tapped),
-- one card under the HUD's top row says what the event is, how to prepare, what to do and what you can win. Draws only:
-- EventBannerController decides when to show it and what goes in it (texts from Config/Events.About).
-- Look (premium pass, same day): a header in the event's mood colour with a shine sweep, a round icon badge with a gold
-- ring, the countdown in a pill (coral + pulsing in the last seconds), colour section tags, a gold reward strip, chunky
-- buttons with a lip, a drop shadow and a timer bar that drains until the card closes. Reduce effects = no shine / pulse / pop.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.UiSkin, HudKit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Skin = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiSkin"))
local HudKit = require(script.Parent:WaitForChild("HudKit"))

local EventInfoCard = {}

local C = Skin.COLORS
local make = HudKit.make
local CORAL = Color3.fromRGB(255, 104, 72)
local WHITE = Color3.new(1, 1, 1)
local WIDTH = 540 -- design px (the EventBanner ScreenGui's UIScale fits it to the screen; Show shrinks it further if too tall)
local TOP = 92 -- design px from the top: under the HUD's top chip row
local HEADER_H = 70
local MARGIN = 10 -- design px kept free under the card
local RADIUS = 14

export type Options = {
	icon: string,
	name: string, -- already upper-case
	status: string, -- "STARTS IN 2:45", "IT'S ON! 2:10 LEFT", "TONIGHT"
	urgent: boolean?, -- the last seconds: the status pill turns coral and pulses
	accent: Color3?, -- the event's mood colour (Config Events.Moods)
	tagline: string?,
	extra: string?, -- a live line ("🧸 Toys is the hot category: +20%!")
	sections: { { title: string, lines: { string } } },
	reward: string?, -- first line = the prize; an optional second line (after "\n") = the XP prizes
	actionText: string?, -- an optional second button ("📦 Open Inventory")
	onAction: (() -> ())?,
	onClose: (() -> ())?,
	closeSeconds: number?,
	pop: boolean?, -- false = no entrance (a quiet content update)
}

local current: Frame? = nil
local statusLabel: TextLabel? = nil
local statusPill: Frame? = nil
local pillColor = Color3.new(0, 0, 0)
local pulseTween: Tween? = nil
local isUrgent = false

local function corner(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function shade(color: Color3, k: number): Color3
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

local function lighten(color: Color3, k: number): Color3
	return color:Lerp(WHITE, k)
end

local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

local function escape(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

local function textLine(parent: Instance, order: number, text: string, props: { [string]: any }?): TextLabel
	local base = {
		Text = text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, TextSize = 15,
	}
	for key, value in props or {} do
		base[key] = value
	end
	return HudKit.Label(parent, base)
end

-- A chunky button: a darker lip under the face (the HUD tile look); pressing pushes the face down onto the lip.
local function chunkyButton(parent: Instance, name: string, text: string, face: Color3, width: number, order: number, onClick: () -> ())
	local holder = make("Frame", { Name = name, Size = UDim2.fromOffset(width, 44), BackgroundTransparency = 1, LayoutOrder = order }, parent)
	local lip = make("Frame", {
		Name = "Lip", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -4), BackgroundColor3 = shade(face, 0.62), BorderSizePixel = 0,
	}, holder)
	corner(lip, 12)
	local button = make("TextButton", {
		Name = "Face", Text = text, FontFace = Skin.FONT_TITLE, TextSize = 18, TextColor3 = C.ink, AutoButtonColor = false,
		Size = UDim2.new(1, 0, 1, -4), BackgroundColor3 = face, BorderSizePixel = 0, ZIndex = 2,
	}, holder) :: TextButton
	corner(button, 12)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(lighten(face, 0.25), face) }, button)
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	button.MouseButton1Down:Connect(function()
		button.Position = UDim2.fromOffset(0, 3)
	end)
	button.MouseButton1Up:Connect(function()
		button.Position = UDim2.fromOffset(0, 0)
	end)
	button.MouseLeave:Connect(function()
		button.Position = UDim2.fromOffset(0, 0)
	end)
	button.Activated:Connect(onClick)
	return holder
end

local function stopPulse()
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end
end

local function applyUrgent(urgent: boolean)
	isUrgent = urgent
	local pill = statusPill
	if pill == nil then
		return
	end
	stopPulse()
	pill.BackgroundColor3 = if urgent then CORAL else pillColor
	pill.BackgroundTransparency = if urgent then 0 else 0.35
	local scale = pill:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 1
	end
	if urgent and scale and not HudKit.Reduced() then
		pulseTween = TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.08 })
		pulseTween:Play()
	end
end

function EventInfoCard.IsOpen(): boolean
	return current ~= nil
end

-- Updates the countdown pill without rebuilding the card. urgent = the last seconds (coral, pulsing).
function EventInfoCard.SetStatus(text: string, urgent: boolean?)
	if statusLabel then
		statusLabel.Text = text
	end
	if (urgent == true) ~= isUrgent then
		applyUrgent(urgent == true)
	end
end

function EventInfoCard.Close()
	stopPulse()
	if current then
		current:Destroy()
	end
	current = nil
	statusLabel = nil
	statusPill = nil
	isUrgent = false
end

-- Shows a card (replacing any card already open). `parent` = the EventBanner ScreenGui.
function EventInfoCard.Show(parent: Instance, opts: Options)
	EventInfoCard.Close()
	local accent = opts.accent or C.gold
	local reduced = HudKit.Reduced()

	local root = make("Frame", {
		Name = "EventInfo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, TOP),
		Size = UDim2.fromOffset(WIDTH, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 5,
	}, parent) :: Frame
	current = root
	-- drop shadow (a dark copy of the card, a little lower)
	local shadow = make("Frame", {
		Name = "Shadow", Position = UDim2.fromOffset(0, 7), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 1,
	}, root)
	corner(shadow, RADIUS)

	local panel = make("Frame", {
		Name = "Panel", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = WHITE,
		BorderSizePixel = 0, ZIndex = 2, Active = true,
	}, root) :: Frame
	corner(panel, RADIUS)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.panelTop, C.panelBottom) }, panel)
	make("UIStroke", { Color = C.gold, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder }, panel)

	-- ===== header: mood colour, icon badge, title, countdown pill, shine =====
	local header = make("Frame", {
		Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundColor3 = WHITE, BorderSizePixel = 0, LayoutOrder = 1,
		ZIndex = 3, ClipsDescendants = true,
	}, panel)
	corner(header, RADIUS)
	make("UIGradient", {
		Rotation = 90, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, lighten(accent, 0.3)), ColorSequenceKeypoint.new(1, shade(accent, 0.78)),
		}),
	}, header)
	-- square off the header's bottom corners (only the card's top corners are round)
	local filler = make("Frame", {
		Name = "Square", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, RADIUS),
		BackgroundColor3 = shade(accent, 0.78), BorderSizePixel = 0, ZIndex = 3,
	}, header)
	filler.BackgroundColor3 = shade(accent, 0.8)
	make("Frame", { -- a thin gold line under the header
		Name = "Rule", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 6,
	}, header)
	-- icon badge: cream disc, gold ring
	local badge = make("Frame", {
		Name = "Badge", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, -1), Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = C.cream, BorderSizePixel = 0, ZIndex = 5,
	}, header)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
	make("UIStroke", { Color = C.gold, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, badge)
	HudKit.Label(badge, { Text = opts.icon, TextSize = 30, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	local title = HudKit.Label(header, {
		Name = "Title", Text = opts.name, FontFace = Skin.FONT_TITLE, TextSize = 27, TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(78, 8), Size = UDim2.new(1, -90, 0, 32), ZIndex = 5,
		TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	make("UIStroke", { Color = shade(accent, 0.35), Thickness = 2 }, title)
	pillColor = shade(accent, 0.35)
	local pill = make("Frame", {
		Name = "Status", Position = UDim2.fromOffset(78, 42), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = pillColor, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 5,
	}, header) :: Frame
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, pill)
	make("UIScale", {}, pill)
	statusPill = pill
	statusLabel = HudKit.Label(pill, {
		Name = "Text", Text = opts.status, FontFace = Skin.FONT_NUMBER, TextSize = 15, TextColor3 = WHITE,
		Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 6,
	})
	applyUrgent(opts.urgent == true)
	-- the shine: a soft white band that sweeps across once
	local shine = make("Frame", {
		Name = "Shine", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.new(0, 70, 2, 0),
		Rotation = 18, BackgroundColor3 = WHITE, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 4,
	}, header)
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1),
		}),
	}, shine)
	if reduced or opts.pop == false then
		shine.Visible = false
	end

	-- ===== body =====
	local body = make("Frame", {
		Name = "Body", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 3,
	}, panel)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
	}, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, body)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local function gap(px: number)
		make("Frame", { Size = UDim2.new(1, 0, 0, px), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, body)
	end
	if opts.tagline then
		textLine(body, nextOrder(), opts.tagline, { FontFace = Skin.FONT_TITLE, TextSize = 20, TextColor3 = C.cream, ZIndex = 4 })
	end
	if opts.extra then
		local strip = make("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = accent, BackgroundTransparency = 0.75,
			BorderSizePixel = 0, LayoutOrder = nextOrder(), ZIndex = 4,
		}, body)
		corner(strip, 8)
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, strip)
		textLine(strip, 1, opts.extra, { FontFace = Skin.FONT_TEXT, TextSize = 16, TextColor3 = WHITE, ZIndex = 5 })
	end
	local dot = hex(lighten(accent, 0.2))
	-- the sections: side by side when there are two ("How to prepare" | "What to do"), so the card stays short
	local shown = {}
	for _, section in opts.sections do
		if #section.lines > 0 then
			table.insert(shown, section)
		end
	end
	if #shown > 0 then
		gap(2)
		local columns = make("Frame", {
			Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
			LayoutOrder = nextOrder(), ZIndex = 4,
		}, body)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14) }, columns)
		local share = if #shown >= 2 then 0.5 else 1
		for i, section in shown do
			local col = make("Frame", {
				Name = "Column" .. i, Size = UDim2.new(share, if #shown >= 2 then -7 else 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.78, BorderSizePixel = 0, LayoutOrder = i, ZIndex = 4,
			}, columns)
			corner(col, 10)
			make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 9) }, col)
			make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, col)
			-- a small tag in the event colour
			local tagRow = make("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 5 }, col)
			local tag = make("Frame", {
				Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 5,
			}, tagRow)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, tag)
			make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, tag)
			HudKit.Label(tag, {
				Text = section.title, FontFace = Skin.FONT_TITLE, TextSize = 13, TextColor3 = WHITE,
				Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 6,
			})
			for j, line in section.lines do
				textLine(col, j, `<font color="{dot}">●</font> {escape(line)}`, {
					RichText = true, FontFace = Skin.FONT_BODY, TextSize = 15, TextColor3 = C.cream, ZIndex = 5, LineHeight = 1.05,
				})
			end
		end
	end
	-- the bottom row: the reward strip on the left, the buttons on the right
	gap(4)
	local bottom = make("Frame", {
		Name = "Bottom", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		LayoutOrder = nextOrder(), ZIndex = 4,
	}, body)
	local hasAction = opts.actionText ~= nil and opts.onAction ~= nil
	local buttonsWidth = if hasAction then 150 + 10 + 110 else 120
	if opts.reward then
		local strip = make("Frame", {
			Name = "Reward", Size = UDim2.new(1, -(buttonsWidth + 12), 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.gold,
			BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 4,
		}, bottom)
		corner(strip, 10)
		make("UIStroke", { Color = C.gold, Thickness = 1.5, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, strip)
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, strip)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) }, strip)
		local prize, xp = string.match(opts.reward, "^(.-)\n(.*)$")
		textLine(strip, 1, "🏆 " .. (prize or opts.reward), { FontFace = Skin.FONT_TITLE, TextSize = 16, TextColor3 = C.gold, ZIndex = 5 })
		if xp then
			textLine(strip, 2, xp, { FontFace = Skin.FONT_TEXT, TextSize = 13, TextColor3 = C.cream, ZIndex = 5 })
		end
	end
	local row = make("Frame", {
		Name = "Buttons", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(buttonsWidth, 44),
		BackgroundTransparency = 1, ZIndex = 4,
	}, bottom)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10),
	}, row)
	if hasAction then
		local onAction = opts.onAction :: () -> ()
		chunkyButton(row, "Action", opts.actionText :: string, C.cream, 150, 1, function()
			EventInfoCard.Close()
			onAction()
		end)
	end
	chunkyButton(row, "Ok", "Got it!", C.gold, if hasAction then 110 else 120, 2, function()
		EventInfoCard.Close()
		if opts.onClose then
			opts.onClose()
		end
	end)
	-- the row is as tall as the taller of the two (the reward strip may wrap to 3 lines)
	make("Frame", { Name = "MinHeight", Size = UDim2.fromOffset(1, 46), BackgroundTransparency = 1 }, bottom)

	-- the timer bar: drains until the card closes by itself
	local seconds = opts.closeSeconds or 15
	local track = make("Frame", {
		Name = "Timer", Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6,
		BorderSizePixel = 0, LayoutOrder = 3, ZIndex = 3,
	}, panel)
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 4 }, track)
	TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	make("Frame", { Size = UDim2.new(1, 0, 0, RADIUS - 4), BackgroundTransparency = 1, LayoutOrder = 4 }, panel) -- room for the round bottom corners

	-- fit: shrink the card (never grow it) so it always fits between the top chip row and the bottom of the screen
	local scale = make("UIScale", { Scale = 1 }, root) :: UIScale
	local function fitScale(): number
		local screen = (parent :: any).AbsoluteSize
		local height = root.AbsoluteSize.Y / math.max(scale.Scale, 0.01) -- the unscaled height in screen px
		local top = root.AbsolutePosition.Y - (parent :: any).AbsolutePosition.Y
		local room = screen.Y - top - MARGIN
		local width = root.AbsoluteSize.X / math.max(scale.Scale, 0.01)
		local byWidth = if width > 0 then (screen.X - 16) / width else 1
		local byHeight = if height > 0 and room > 0 then room / height else 1
		return math.clamp(math.min(byWidth, byHeight), 0.55, 1)
	end
	task.defer(function()
		if current ~= root then
			return
		end
		local fit = fitScale()
		-- entrance: slide down + pop, then the shine sweeps across the header
		if opts.pop ~= false and not reduced then
			scale.Scale = fit * 0.9
			root.Position = UDim2.new(0.5, 0, 0, TOP - 24)
			TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, TOP) }):Play()
			TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
			task.delay(0.25, function()
				if shine.Parent then
					TweenService:Create(shine, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Position = UDim2.fromScale(1.3, 0.5) }):Play()
				end
			end)
		else
			scale.Scale = fit
		end
	end)
	task.delay(seconds, function()
		if current == root then
			EventInfoCard.Close()
		end
	end)
	return root
end

return EventInfoCard
