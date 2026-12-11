-- NotificationDock.luau (StarterPlayerScripts.Client.NotificationDock)
-- Purpose: the ONE place notifications appear. Toasts: a small dock under the top chips with at most 3 stacked toasts
-- (newest on top, older ones fade), identical messages merge ("Crate delivered! x2"). How long a toast stays, how big it
-- is and whether a tap closes it come from its tier (Config/Notifications). Plates: one rarity / event plate at a time
-- across the top (Legendary brass, Mythic red lacquer, Relic bronze, Secret black lacquer, Don Kritiko, last orders),
-- queued by rank so a rich restock never loses its best one. History: every notification is written in a ledger
-- (the bell, NotificationBellController). Quiet toasts wait while the restoration screen is open.
-- Look: the HUD's walnut card with a coloured lip (toasts) and one plate shape for every theme (docs/19 §8, slimmed
-- 2026-12-07: two fonts, Nunito + Merriweather). Reduce effects: no pop, no swing, no glint / embers, just a fade.
-- Built entirely in code, no Studio objects needed.
-- Owner: Dev 1 (Ace); toast look Dev 3 (Sean). Depends on: Shared.Config (UiSkin, Notifications), HudKit (make, Label, Reduced).
-- Used by HudController (Notify / Announcement remotes) and created by HudLayoutController (it owns the ScreenGui).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Skin = require(Config:WaitForChild("UiSkin"))
local N = require(Config:WaitForChild("Notifications"))
local HudKit = require(script.Parent:WaitForChild("HudKit"))

local C = Skin.COLORS
local make = HudKit.make

local NotificationDock = {}

local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
-- reference pixels; HudTop's UIScale scales them with the HUD
local TOAST_SIZES = {
	Desktop = { radius = 18, padL = 8, padR = 18, padY = 8, gap = 10, medallion = 42, icon = 32, title = 18, sub = 14, line = 23, subLine = 17, maxText = 236 },
	Phone = { radius = 14, padL = 6, padR = 12, padY = 5, gap = 8, medallion = 32, icon = 25, title = 14, sub = 11, line = 18, subLine = 14, maxText = 190 },
}
local PLATE_SIZES = {
	Desktop = { width = 600, padL = 104, padR = 30, padY = 14, medallion = 66, icon = 38, tag = 12, title = 25, sub = 14, lip = 6 },
	Phone = { width = 340, padL = 70, padR = 14, padY = 9, medallion = 46, icon = 26, tag = 10, title = 17, sub = 11, lip = 4 },
}
local TOAST_LIP = 3
local STACK_FADE = { 0, 0.1, 0.22 } -- newest, older, oldest

type Toast = { frame: CanvasGroup, key: string, title: string, sub: string, kind: string, count: number, token: number, titleLabel: TextLabel, seconds: number, left: number?, dueAt: number? }
type PlateJob = { text: string, theme: string, suffix: string?, rank: number, seq: number }
export type Entry = { title: string, sub: string, color: Color3, at: number }

local dock: Frame? = nil
local dockList: UIListLayout? = nil
local plateHolder: Frame? = nil
local maxVisible = 3
local compact = false -- phone variant (SetLayout: a narrow dock means a phone)
local dockWidth = 380
local stack: { Toast } = {} -- newest first
local order = 0
local plateQueue: { PlateJob } = {}
local plateSeq = 0
local plateBusy = false
local priorityListener: ((boolean) -> ())? = nil
local soundHook: ((string) -> ())? = nil
local pending: { { any } } = {} -- messages that arrived before Init
local held: { { string } } = {} -- quiet toasts waiting for the restoration screen to close
local history: { Entry } = {}
local unread = 0
local historyListeners: { () -> () } = {}
-- Cards drawn by OTHER screens over the top band (a takeover, the event info card): while one is up, toasts hide and wait
-- and plates wait, so two notifications never sit on top of each other (fix 2026-12-10). reason -> count of open cards.
local yielding: { [string]: number } = {}

function NotificationDock.IsReady(): boolean
	return dock ~= nil
end

-- A callback(active) for "a plate is showing" (the chips hide behind it on phones).
function NotificationDock.OnPriority(callback: (boolean) -> ())
	priorityListener = callback
end

-- fn(soundName): plays a Config/Sounds SFX when a notification actually shows (HudController wires SoundController).
function NotificationDock.SetSoundHook(fn: (string) -> ())
	soundHook = fn
end

local function playSound(name: string?)
	if name and soundHook then
		task.spawn(soundHook, name)
	end
end

-- ===== history (the bell's ledger) =====

local function addHistory(title: string, sub: string, color: Color3)
	table.insert(history, 1, { title = title, sub = sub, color = color, at = os.time() })
	while #history > N.HISTORY_SIZE do
		table.remove(history)
	end
	unread += 1
	for _, listener in historyListeners do
		task.spawn(listener)
	end
end

function NotificationDock.History(): { Entry }
	return history
end

function NotificationDock.Unread(): number
	return unread
end

function NotificationDock.MarkRead()
	if unread == 0 then
		return -- nothing changed (and a listener that marks read again can't loop)
	end
	unread = 0
	for _, listener in historyListeners do
		task.spawn(listener)
	end
end

function NotificationDock.OnHistory(callback: () -> ())
	table.insert(historyListeners, callback)
end

-- Where the dock sits and how wide it may get (reference pixels). Called again when the screen shape changes.
-- Toasts hug their text up to that width; a dock narrower than 300 uses the Phone variant.
function NotificationDock.SetLayout(position: UDim2, anchor: Vector2, width: number, visibleCount: number)
	maxVisible = visibleCount
	compact = width < 300
	dockWidth = width
	if dock then
		dock.Position = position
		dock.AnchorPoint = anchor
		dock.Size = UDim2.fromOffset(width, 0)
	end
	if dockList then
		dockList.HorizontalAlignment = if anchor.X < 0.25 then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
	end
	if plateHolder then
		-- the plate is always centred (it is wider than the dock); on phones it starts where the dock does
		plateHolder.Position = UDim2.new(0.5, 0, position.Y.Scale, position.Y.Offset)
	end
end

-- "Inventory full (16/16)! Sell unrestored items, ..." -> "Inventory full (16/16)!", "Sell unrestored items, ..."
-- Leading emoji/symbols are dropped (the medallion shows the type). A "\n" in the message splits it explicitly.
local function splitMessage(text: string): (string, string)
	local clean = string.gsub(text, "^[^%w%(%$%+%-\"']+", "")
	local first, rest = string.match(clean, "^(.-)\n(.*)$")
	if first then
		return first, rest
	end
	-- the first sentence end within the first 48 characters: "! " / ". " / "? " (kept) or ": " (dropped)
	local bestAt, bestKeep = nil, true
	for _, mark in { "! ", ". ", "? ", ": " } do
		local at = string.find(clean, mark, 1, true)
		if at and at <= 48 and (bestAt == nil or at < bestAt) then
			bestAt, bestKeep = at, mark ~= ": "
		end
	end
	if bestAt then
		local title = string.sub(clean, 1, if bestKeep then bestAt else bestAt - 1)
		local sub = string.gsub(string.sub(clean, bestAt + 2), "^%s+", "")
		if sub ~= "" then
			return title, sub
		end
	end
	return clean, ""
end

local function fadeOutAndDestroy(frame: CanvasGroup)
	if frame.Parent == nil then
		return
	end
	local tween = TweenService:Create(frame, FADE, { GroupTransparency = 1 })
	tween:Play()
	tween.Completed:Once(function()
		frame:Destroy()
	end)
end

local function removeToast(toast: Toast)
	local index = table.find(stack, toast)
	if index then
		table.remove(stack, index)
	end
	fadeOutAndDestroy(toast.frame)
end

local function restack()
	for index, toast in stack do
		if toast.frame.Parent then
			TweenService:Create(toast.frame, FADE, { GroupTransparency = STACK_FADE[math.min(index, #STACK_FADE)] }):Play()
		end
	end
end

-- A label hugs its text, but past `maxWidth` it gets that fixed width and wraps. (AutomaticSize ignores a max width, so the
-- line is measured first. Nunito has no legacy Enum.Font: Gotham is a little wider, so the measure errs on the safe side.)
local function fitWidth(label: TextLabel, text: string, size: number, legacyFont: Enum.Font, maxWidth: number)
	local width = TextService:GetTextSize(text, size, legacyFont, Vector2.new(4000, 1000)).X + 4
	if width > maxWidth then
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.Size = UDim2.fromOffset(maxWidth, 0)
	else
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.Size = UDim2.new()
	end
end

local function textColumn(parent: Instance, s, title: string, sub: string, layoutOrder: number): TextLabel
	local column = make("Frame", {
		Name = "Text", BackgroundTransparency = 1, Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = layoutOrder,
	}, parent)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0) }, column)
	local titleLabel = HudKit.Label(column, {
		Name = "Title", Text = title, FontFace = N.FONT_HEAVY, TextSize = s.title, LineHeight = 1, TextColor3 = C.cream,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, LayoutOrder = 1,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(0, s.line) }, titleLabel)
	fitWidth(titleLabel, title .. "  x99", s.title, Enum.Font.GothamBlack, s.maxText) -- room for a merge counter
	local subLabel = HudKit.Label(column, {
		Name = "Sub", Text = sub, FontFace = N.FONT_BODY, TextSize = s.sub, TextColor3 = C.textDim,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Visible = sub ~= "", LayoutOrder = 2,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(0, s.subLine) }, subLabel)
	fitWidth(subLabel, sub, s.sub, Enum.Font.GothamBold, s.maxText)
	return titleLabel
end

-- One light sweep across a card (Epic toast, Legendary / Critic plates). A soft slanted band (UIGradient), so it needs
-- no rotation and stays inside the card.
local function glint(parent: GuiObject, delay: number, width: number)
	local band = make("Frame", {
		Name = "Glint", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0,
		Position = UDim2.new(0, -width, 0, 0), Size = UDim2.new(0, width, 1, 0), ZIndex = 20,
	}, parent)
	make("UIGradient", {
		Rotation = 0,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }),
	}, band)
	task.delay(delay, function()
		if band.Parent then
			local sweep = TweenService:Create(band, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Position = UDim2.new(1, width, 0, 0) })
			sweep:Play()
			sweep.Completed:Once(function()
				band:Destroy()
			end)
		end
	end)
end

-- One toast: a transparent CanvasGroup (for fading) holding the lip strip and the walnut card on top of it.
local function buildToast(kind: string, title: string, sub: string): Toast
	local style = N.Kind(kind)
	local tier = N.TIERS[style.tier] or N.TIERS[1]
	local base = if compact then TOAST_SIZES.Phone else TOAST_SIZES.Desktop
	local s = table.clone(base)
	s.maxText = math.max(120, math.min(base.maxText, dockWidth - (base.padL + base.padR + base.medallion + base.gap + 6)))
	order += 1
	local group = make("CanvasGroup", {
		Name = "Toast_" .. kind, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = -order, GroupTransparency = 1,
		Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY,
	}, dock)
	make("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3 + TOAST_LIP) }, group)
	local lip = make("Frame", {
		Name = "Lip", BackgroundColor3 = style.lip, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -3, 1, 3 + TOAST_LIP),
		Size = UDim2.new(1, 6, 0, s.radius * 2), ZIndex = 1,
	}, group)
	make("UICorner", { CornerRadius = UDim.new(0, s.radius + 3) }, lip)
	local card = make("Frame", {
		Name = "Card", BackgroundColor3 = C.walnut, BorderSizePixel = 0, Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 2,
		ClipsDescendants = true,
	}, group)
	make("UICorner", { CornerRadius = UDim.new(0, s.radius) }, card)
	make("UIStroke", { Color = C.ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	-- the row holds the layout, so the card can also hold a glint without the list layout moving it
	local row = make("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 2 }, card)
	make("UIPadding", { PaddingLeft = UDim.new(0, s.padL), PaddingRight = UDim.new(0, s.padR), PaddingTop = UDim.new(0, s.padY), PaddingBottom = UDim.new(0, s.padY) }, row)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, s.gap), SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local medallion = make("Frame", { Name = "Medallion", BackgroundColor3 = style.color, BorderSizePixel = 0, Size = UDim2.fromOffset(s.medallion, s.medallion), LayoutOrder = 1 }, row)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, medallion)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, medallion)
	make("ImageLabel", {
		Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = Skin.Art(style.art), ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s.icon, s.icon),
	}, medallion)
	local titleLabel = textColumn(row, s, title, sub, 2)

	local toast: Toast = {
		frame = group, key = kind .. ":" .. title .. "|" .. sub, title = title, sub = sub, kind = kind, count = 1, token = 0,
		titleLabel = titleLabel, seconds = tier.seconds,
	}
	if tier.tapToClose then
		-- an important toast stays until tapped (or its time runs out): the whole card is the button
		local button = make("TextButton", {
			Name = "Close", BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 30, AutoButtonColor = false,
		}, group)
		button.Activated:Connect(function()
			if group.Parent then
				removeToast(toast)
				restack()
			end
		end)
	end

	local reduced = HudKit.Reduced()
	local scale = make("UIScale", { Scale = (tier.scale or 1) * (if reduced then 1 else 0.9) }, group)
	if not reduced then
		TweenService:Create(scale, POP, { Scale = tier.scale or 1 }):Play()
		if style.shine then
			glint(card, 0.35, 60)
		end
	end
	TweenService:Create(group, FADE, { GroupTransparency = 0 }):Play()
	return toast
end

local dockHidden = false -- a plate or a card has hidden the dock: toast timers wait

-- seconds: how long it stays (default: its tier's time). While the dock is hidden the clock does not start.
local function scheduleRemoval(toast: Toast, seconds: number?)
	toast.token += 1
	local token = toast.token
	local duration = seconds or toast.seconds
	if dockHidden then
		toast.left = duration
		return
	end
	toast.left = nil
	toast.dueAt = os.clock() + duration
	task.delay(duration, function()
		if toast.token == token and toast.frame.Parent ~= nil then
			removeToast(toast)
			restack()
		end
	end)
end

local function restoring(): boolean
	return Players.LocalPlayer:GetAttribute("DF_Restoring") == true
end

local function yielded(): boolean
	return next(yielding) ~= nil
end

-- Shows or hides the dock. A hidden toast keeps the time it had left (min 1 s) and gets it back when the dock shows
-- again, so no toast runs out where nobody can see it.
local function setDockShown(shown: boolean)
	if dock then
		dock.Visible = shown
	end
	if shown ~= dockHidden then
		return -- no change
	end
	dockHidden = not shown
	local now = os.clock()
	for _, toast in stack do
		if dockHidden and toast.left == nil then
			toast.token += 1 -- stops the running timer
			toast.left = math.max(1, (toast.dueAt or now + toast.seconds) - now)
		elseif not dockHidden and toast.left ~= nil then
			scheduleRemoval(toast, toast.left)
		end
	end
end

-- the dock shows only when no plate and no other card is using the top band
local function refreshDock()
	setDockShown(not plateBusy and not yielded())
	if plateHolder then
		plateHolder.Visible = not yielded() -- a plate already showing steps aside too (its timer keeps running)
	end
end

local function showToast(kind: string, text: string)
	local style = N.Kind(kind)
	local title, sub = splitMessage(text)
	local key = kind .. ":" .. title .. "|" .. sub
	for _, toast in stack do
		if toast.key == key and toast.frame.Parent ~= nil then -- same message again: merge
			toast.count += 1
			toast.titleLabel.Text = `{toast.title}  x{toast.count}`
			scheduleRemoval(toast)
			return
		end
	end
	playSound(style.sound)
	local toast = buildToast(kind, title, sub)
	table.insert(stack, 1, toast)
	while #stack > maxVisible do
		removeToast(stack[#stack])
	end
	restack()
	scheduleRemoval(toast)
end

-- kind = a Config/Notifications KINDS key (unknown = Info). T4 kinds are drawn by AlertController: here they only go in
-- the history. T0 / T1 wait while the restoration screen is open (written in the history straight away).
function NotificationDock.Notify(kind: string, text: string)
	if dock == nil then
		table.insert(pending, { "Toast", kind, text })
		return
	end
	local style = N.Kind(kind)
	local title, sub = splitMessage(text)
	addHistory(title, sub, style.color)
	if style.tier >= 4 then
		return
	end
	if yielded() then
		-- the event card already says what an "Event" heads-up toast says: the ledger keeps it, no repeat later
		if not (kind == "Event" and yielding.event) then
			table.insert(held, { kind, text })
		end
		return
	end
	if N.HOLD_WHILE_RESTORING and style.tier <= 1 and restoring() then
		table.insert(held, { kind, text })
		return
	end
	showToast(kind, text)
end

-- ===== plates (rarity / event / Don Kritiko) =====

local function addEmbers(plate: Frame, seconds: number)
	task.spawn(function()
		local rng = Random.new()
		local untilAt = os.clock() + seconds
		while plate.Parent and os.clock() < untilAt do
			local spark = make("Frame", {
				Name = "Ember", BackgroundColor3 = if rng:NextNumber() < 0.5 then Color3.fromRGB(255, 154, 60) else Color3.fromRGB(255, 200, 58),
				BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(rng:NextNumber(0.2, 0.95), 0, 1, -4),
				Size = UDim2.fromOffset(5, 5), ZIndex = 15,
			}, plate)
			local rise = TweenService:Create(spark, TweenInfo.new(rng:NextNumber(1.6, 2.4), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = spark.Position - UDim2.fromOffset(0, rng:NextInteger(34, 52)), BackgroundTransparency = 1,
			})
			rise:Play()
			rise.Completed:Once(function()
				spark:Destroy()
			end)
			task.wait(rng:NextNumber(0.35, 0.6)) -- never more than ~2 new sparks a second
		end
	end)
end

local function addDust(plate: Frame)
	-- the dust layer: the plate arrives dusty and is wiped clean from left to right (restoration!)
	local dust = make("Frame", {
		Name = "Dust", BackgroundColor3 = Color3.fromRGB(199, 180, 141), BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(1, 1), ZIndex = 18,
	}, plate)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, dust)
	task.delay(0.6, function()
		if dust.Parent then
			local wipe = TweenService:Create(dust, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Size = UDim2.fromScale(0, 1) })
			wipe:Play()
			wipe.Completed:Once(function()
				dust:Destroy()
			end)
		end
	end)
end

local function addPearl(plate: Frame, seconds: number)
	local band = make("Frame", {
		Name = "Pearl", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 4), ZIndex = 16,
	}, plate)
	local gradient = make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(159, 216, 255)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(230, 184, 255)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(255, 214, 168)), ColorSequenceKeypoint.new(1, Color3.fromRGB(184, 240, 216)),
		}),
		Offset = Vector2.new(-1, 0),
	}, band)
	TweenService:Create(gradient, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Offset = Vector2.new(1, 0) }):Play()
end

-- Builds one plate (rebuilt for each, so it always uses the current Desktop / Phone size). Returns the group to fade.
local function buildPlate(job: PlateJob): CanvasGroup
	local theme = N.Plate(job.theme)
	local s = if compact then PLATE_SIZES.Phone else PLATE_SIZES.Desktop
	local title, sub = splitMessage(job.text)
	local tag = theme.tag
	if job.suffix and N.TAG_SUFFIX[job.suffix] and tag ~= "" then
		tag = `{tag} {N.TAG_SUFFIX[job.suffix]}`
	end
	local width = math.min(s.width, math.max(300, dockWidth + (if compact then 40 else 220)))

	local group = make("CanvasGroup", {
		Name = "Plate_" .. job.theme, AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, BorderSizePixel = 0, GroupTransparency = 1,
		Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(width + 6, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}, plateHolder)
	make("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3 + s.lip) }, group)
	local lip = make("Frame", {
		Name = "Lip", BackgroundColor3 = theme.lip, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -3, 1, 3 + s.lip),
		Size = UDim2.new(1, 6, 0, 30), ZIndex = 1,
	}, group)
	make("UICorner", { CornerRadius = UDim.new(0, 15) }, lip)
	local plate = make("Frame", {
		Name = "Plate", BackgroundColor3 = theme.face, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 2, ClipsDescendants = true,
	}, group)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, plate)
	make("UIStroke", { Color = theme.edge, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plate)
	-- the inner border: the one line that makes it a plate and not a box
	local inner = make("Frame", {
		Name = "Inner", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 3,
	}, plate)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, inner)
	make("UIStroke", { Color = theme.inner, Thickness = if compact then 1.5 else 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inner)

	local medallion = make("Frame", {
		Name = "Medallion", AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = theme.medal, BorderSizePixel = 0,
		Position = UDim2.new(0, math.floor((s.padL - s.medallion) / 2), 0.5, 0), Size = UDim2.fromOffset(s.medallion, s.medallion), ZIndex = 5,
	}, plate)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, medallion)
	make("UIStroke", { Color = theme.edge, Thickness = if compact then 2.5 else 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, medallion)
	make("ImageLabel", {
		Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = Skin.Art(theme.art), ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s.icon, s.icon), ZIndex = 6,
	}, medallion)

	local column = make("Frame", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5 }, plate)
	make("UIPadding", { PaddingLeft = UDim.new(0, s.padL), PaddingRight = UDim.new(0, s.padR), PaddingTop = UDim.new(0, s.padY), PaddingBottom = UDim.new(0, s.padY) }, column)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) }, column)
	-- Wrapped text in a scale-wide label doesn't grow by itself (AutomaticSize keeps one line), so each line is measured
	-- at the width it gets (legacy look-alike fonts, slightly wider, so it errs on an extra line rather than a clipped one).
	local textWidth = width - s.padL - s.padR
	local function line(name: string, text: string, font: Font, legacy: Enum.Font, size: number, color: Color3, layoutOrder: number)
		local height = TextService:GetTextSize(text, size, legacy, Vector2.new(textWidth, 1000)).Y
		return HudKit.Label(column, {
			Name = name, Text = text, FontFace = font, TextSize = size, TextColor3 = color, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, height + 2),
			Visible = text ~= "", LayoutOrder = layoutOrder, ZIndex = 5,
		})
	end
	line("Tag", tag, N.FONT_HEAVY, Enum.Font.GothamBlack, s.tag, theme.tagInk, 1)
	line("Title", title, N.FONT_PLATE, Enum.Font.Merriweather, s.title, theme.ink, 2)
	line("Sub", sub, N.FONT_BODY, Enum.Font.GothamBold, s.sub, theme.tagInk, 3)

	if not HudKit.Reduced() then
		if theme.motion == "glint" then
			glint(plate, 0.8, 90)
		elseif theme.motion == "embers" then
			addEmbers(plate, N.TIERS[3].seconds - 0.5)
		elseif theme.motion == "dust" then
			addDust(plate)
		elseif theme.motion == "pearl" then
			addPearl(plate, N.TIERS[3].seconds)
		end
	end
	return group
end

local function nextPlate(): PlateJob?
	local bestIndex = nil
	for index, job in plateQueue do
		local best = if bestIndex then plateQueue[bestIndex] else nil
		if best == nil or job.rank > best.rank or (job.rank == best.rank and job.seq < best.seq) then
			bestIndex = index
		end
	end
	return if bestIndex then table.remove(plateQueue, bestIndex) else nil
end

local function showNextPlate()
	if plateBusy or plateHolder == nil or yielded() then
		return
	end
	local job = nextPlate()
	if job == nil then
		return
	end
	plateBusy = true
	local theme = N.Plate(job.theme)
	local group = buildPlate(job)
	setDockShown(false)
	if priorityListener then
		priorityListener(true)
	end
	playSound(theme.sound)
	TweenService:Create(group, FADE, { GroupTransparency = 0 }):Play()
	if not HudKit.Reduced() then
		-- it drops in and swings once on its hanging point, like a sign on two hooks
		group.Position = UDim2.new(0.5, 0, 0, -26)
		group.Rotation = -3
		TweenService:Create(group, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0) }):Play()
		task.spawn(function()
			for _, angle in { 2, -1, 0.4, 0 } do
				local swing = TweenService:Create(group, TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Rotation = angle })
				swing:Play()
				swing.Completed:Wait()
			end
		end)
	end
	task.delay(N.TIERS[3].seconds, function()
		local out = TweenService:Create(group, FADE, { GroupTransparency = 1 })
		out:Play()
		out.Completed:Wait()
		group:Destroy()
		plateBusy = false
		if #plateQueue == 0 then
			refreshDock()
			if priorityListener then
				priorityListener(false)
			end
		end
		showNextPlate()
	end)
end

-- A plate. theme = a rarity, "Critic", "Event" (Config/Notifications PLATES; unknown = Default). suffix = "find" | "stock".
function NotificationDock.Plate(text: string, theme: string, suffix: string?)
	if plateHolder == nil then
		table.insert(pending, { "Plate", text, theme, suffix })
		return
	end
	local style = N.Plate(theme)
	local title, sub = splitMessage(text)
	addHistory(title, sub, style.face)
	plateSeq += 1
	table.insert(plateQueue, { text = text, theme = theme, suffix = suffix, rank = style.rank, seq = plateSeq })
	-- too many waiting: the lowest rank goes (the newest of those), never a higher one
	while #plateQueue > N.PLATE_QUEUE do
		local worst = 1
		for index, job in plateQueue do
			local w = plateQueue[worst]
			if job.rank < w.rank or (job.rank == w.rank and job.seq > w.seq) then
				worst = index
			end
		end
		table.remove(plateQueue, worst)
	end
	showNextPlate()
end

-- held toasts come out once nothing holds them (restoration screen closed, no other card up)
local function flushHeld()
	if #held == 0 or yielded() then
		return
	end
	local waiting = held
	held = {}
	for _, message in waiting do
		-- same rule as Notify: only T0 / T1 keep waiting while the restoration screen is open
		if N.HOLD_WHILE_RESTORING and N.Kind(message[1]).tier <= 1 and restoring() then
			table.insert(held, message)
		else
			showToast(message[1], message[2])
		end
	end
end

-- Another screen puts `card` over the top band (AlertController's takeover, the event info card). Until the card leaves
-- the screen, the dock steps aside: visible toasts hide, new ones wait (in the ledger straight away), plates wait.
-- reason "event" also drops a waiting "Event" heads-up toast (the card says the same thing).
-- maxSeconds: the dock comes back after this long even if the card is still there (a card that never closes can't
-- hide toasts / hold a last-orders plate forever).
function NotificationDock.YieldTo(card: Instance, reason: string, maxSeconds: number)
	yielding[reason] = (yielding[reason] or 0) + 1
	refreshDock()
	local released = false
	local function release()
		if released then
			return
		end
		released = true
		local left = (yielding[reason] or 1) - 1
		yielding[reason] = if left > 0 then left else nil
		refreshDock()
		if not yielded() then
			flushHeld()
			showNextPlate()
		end
	end
	card.Destroying:Once(release)
	card.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			release()
		end
	end)
	task.delay(maxSeconds, release)
	if card.Parent == nil then
		release()
	end
end

-- Old name (before 2026-12-07): a gold plate.
function NotificationDock.Priority(text: string)
	NotificationDock.Plate(text, "Default")
end

-- Creates the dock + plate holder inside `screenGui` (HudLayoutController's "HudTop").
function NotificationDock.Init(screenGui: ScreenGui)
	if dock ~= nil then
		return
	end
	dock = make("Frame", {
		Name = "NotificationDock", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.fromOffset(380, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5,
	}, screenGui)
	dockList = make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, dock)

	plateHolder = make("Frame", {
		Name = "PlateHolder", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.fromOffset(0, 0), ZIndex = 6,
	}, screenGui)

	-- held quiet toasts come out when the restoration screen closes
	Players.LocalPlayer:GetAttributeChangedSignal("DF_Restoring"):Connect(flushHeld)

	-- load every toast / plate glyph now, so the first one of each type doesn't show an empty medallion while it downloads
	task.spawn(function()
		local images, seen = {}, {}
		local function add(art: string)
			if not seen[art] then
				seen[art] = true
				table.insert(images, make("ImageLabel", { Image = Skin.Art(art) }))
			end
		end
		for _, style in N.KINDS do
			add(style.art)
		end
		for _, theme in N.PLATES do
			add(theme.art)
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(images)
		end)
		for _, image in images do
			image:Destroy()
		end
	end)

	for _, message in pending do
		if message[1] == "Plate" then
			NotificationDock.Plate(message[2], message[3], message[4])
		else
			NotificationDock.Notify(message[2], message[3])
		end
	end
	table.clear(pending)
end

-- Studio check: NotificationDock._split("Inventory full (16/16)! Sell ...") (not used by the game)
NotificationDock._split = splitMessage

return NotificationDock
