-- DevAnnouncementController.luau (StarterPlayerScripts.Client.Controllers)
-- Purpose: the dev announcement banner (Sean 2026-12-06). When a dev announces (admin panel > Announce), AnnounceService fires
-- DevAnnouncement at every player on every server; this draws a big banner sliding down from the top: the sender's avatar
-- face in a gold ring, their display name + @username, their title (OWNER / DEVELOPER), the style tag and the message.
-- One at a time (a queue); stays Config Announce.ShowSeconds (+ longer for long texts); tap ✕ to close. Shows even with
-- Settings "Announcements" off (dev messages matter). Reduce effects = no glow pulse / shine.
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes (DevAnnouncement), Config (Announce, UiSkin), HudKit, SoundController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Announce = require(Shared:WaitForChild("Config"):WaitForChild("Announce"))
local Skin = require(Shared.Config:WaitForChild("UiSkin"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local DevAnnouncementController = {}
local DEBUG = game:GetService("RunService"):IsStudio()

local C = Skin.COLORS
local make = HudKit.make
local WHITE = Color3.new(1, 1, 1)
local WIDTH = 620 -- design px; the UIScale fits it to the screen
local TOP = 14

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local queue: { any } = {}
local showing: Frame? = nil

export type Payload = {
	id: string,
	userId: number,
	name: string,
	displayName: string,
	text: string,
	style: string,
	title: string,
}

local function shade(color: Color3, k: number): Color3
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

local function escape(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

local function corner(parent: Instance, radius: number?)
	make("UICorner", { CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0) }, parent)
end

-- the banner's scale for this screen (on the banner itself: it shrinks around its top-centre anchor)
local function fitScale(): number
	local view = if gui then gui.AbsoluteSize else Vector2.zero
	if view.X <= 0 then
		return 1
	end
	return math.clamp(math.min(view.Y / 540, (view.X - 20) / WIDTH), 0.6, 1.2)
end

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local screen = make("ScreenGui", {
		Name = "DevAnnouncement", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 55, -- above the admin panel (50), so the sender sees it too
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui")) :: ScreenGui
	gui = screen
	make("Frame", { Name = "Holder", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, screen)
	return screen
end

local function pill(parent: Instance, order: number, text: string, bg: Color3, fg: Color3): Frame
	local frame = make("Frame", {
		Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = bg, BorderSizePixel = 0, LayoutOrder = order,
	}, parent) :: Frame
	corner(frame)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, frame)
	HudKit.Label(frame, {
		Text = text, FontFace = Skin.FONT_TITLE, TextSize = 14, TextColor3 = fg, Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X,
	})
	return frame
end

local showNext: () -> ()

-- Draws one banner; `preview` = only on this screen (the admin's Preview button), with a PREVIEW tag.
local function draw(data: Payload, preview: boolean)
	local screen = ensureGui()
	local holder = screen:FindFirstChild("Holder") :: Frame
	local style = Announce.Styles[data.style] or Announce.Styles.Info
	local accent = style.color
	local reduced = HudKit.Reduced()

	local root = make("Frame", {
		Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -260), Size = UDim2.fromOffset(WIDTH, 140),
		BackgroundTransparency = 1,
	}, holder) :: Frame
	showing = root
	local scale = make("UIScale", { Scale = fitScale() }, root) :: UIScale
	local shadow = make("Frame", {
		Name = "Shadow", Position = UDim2.fromOffset(0, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 1,
	}, root)
	corner(shadow, 18)
	local panel = make("Frame", {
		Name = "Panel", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0,
		ZIndex = 2, ClipsDescendants = true, Active = true,
	}, root) :: Frame
	corner(panel, 18)
	-- the accent glows in from the left behind the avatar, fading into the walnut panel
	make("UIGradient", {
		Rotation = 0, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, shade(accent, 0.62)),
			ColorSequenceKeypoint.new(0.3, C.panelTop),
			ColorSequenceKeypoint.new(1, C.panelBottom),
		}),
	}, panel)
	make("UIStroke", { Color = C.gold, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)

	local stack = make("Frame", {
		Name = "Stack", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 3,
	}, panel)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder }, stack)
	-- the banner is exactly as tall as its words (not auto-sized: the tall shine stripe would stretch it)
	local function sizeToStack()
		if stack.AbsoluteSize.Y > 0 then
			root.Size = UDim2.fromOffset(WIDTH, math.ceil(stack.AbsoluteSize.Y / math.max(scale.Scale, 0.01)))
		end
	end
	stack:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeToStack)
	task.defer(sizeToStack)

	local content = make("Frame", {
		Name = "Content", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3,
	}, stack)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 40), PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 14),
	}, content)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 16),
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}, content)

	-- the avatar: a glow, a gold ring, the headshot
	local face = make("Frame", { Name = "Face", Size = UDim2.fromOffset(104, 104), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3 }, content)
	local glow = make("Frame", {
		Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(104, 104),
		BackgroundColor3 = accent, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 3,
	}, face)
	corner(glow)
	local ring = make("Frame", {
		Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(88, 88),
		BackgroundColor3 = shade(accent, 0.45), BorderSizePixel = 0, ZIndex = 4,
	}, face)
	corner(ring)
	make("UIStroke", { Color = C.gold, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ring)
	local headshot = make("ImageLabel", {
		Name = "Headshot", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5,
		Image = `rbxthumb://type=AvatarHeadShot&id={data.userId}&w=150&h=150`,
	}, ring)
	corner(headshot)
	-- the style icon on the ring's corner
	local iconBadge = make("Frame", {
		Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 6,
	}, face)
	corner(iconBadge)
	make("UIStroke", { Color = C.gold, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, iconBadge)
	HudKit.Label(iconBadge, { Text = style.icon, TextSize = 18, Size = UDim2.fromScale(1, 1), ZIndex = 7 })

	-- the words
	local words = make("Frame", {
		Name = "Words", Size = UDim2.new(1, -120, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 3,
	}, content)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, words)
	local tags = make("Frame", { Name = "Tags", Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3 }, words)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, tags)
	pill(tags, 1, `{style.icon} {style.label}`, accent, WHITE)
	pill(tags, 2, `★ {data.title}`, C.gold, C.ink)
	if preview then
		pill(tags, 3, "PREVIEW · only you see this", Color3.fromRGB(60, 60, 70), C.cream)
	end
	local nameLabel = HudKit.Label(words, {
		Name = "Sender", RichText = true, LayoutOrder = 2, TextXAlignment = Enum.TextXAlignment.Left,
		Text = `{escape(data.displayName)} <font size="15" color="{hex(C.textDim)}">@{escape(data.name)}</font>`,
		FontFace = Skin.FONT_TITLE, TextSize = 28, TextColor3 = WHITE, Size = UDim2.new(1, 0, 0, 34), TextTruncate = Enum.TextTruncate.AtEnd,
	})
	make("UIStroke", { Color = C.ink, Thickness = 2 }, nameLabel)
	HudKit.Label(words, {
		Name = "Message", Text = data.text, LayoutOrder = 3, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		FontFace = Skin.FONT_TEXT, TextSize = 20, TextColor3 = C.cream, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})

	-- the timer bar
	local seconds = Announce.ShowSeconds + math.min(#data.text / 40, 6)
	local track = make("Frame", {
		Name = "Timer", Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55,
		BorderSizePixel = 0, LayoutOrder = 2, ZIndex = 3,
	}, stack)
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 4 }, track)

	-- close
	local closeButton = make("TextButton", {
		Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, Text = "X", FontFace = Skin.FONT_TITLE, TextSize = 15,
		TextColor3 = C.cream, AutoButtonColor = true, ZIndex = 8,
	}, panel) :: TextButton
	corner(closeButton)

	-- the shine (not in the stack's layout, so it can sweep over everything)
	local shine = make("Frame", {
		Name = "Shine", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.2, 0.5), Size = UDim2.new(0, 90, 3, 0),
		Rotation = 18, BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 7, Visible = not reduced,
	}, panel)
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1),
		}),
	}, shine)

	local closed = false
	local glowTween: Tween? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		if glowTween then
			glowTween:Cancel()
		end
		local out = TweenService:Create(root, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -260) })
		out.Completed:Connect(function()
			root:Destroy()
			if showing == root then
				showing = nil
			end
			showNext()
		end)
		out:Play()
	end
	closeButton.Activated:Connect(close)

	-- in: slide down with a bounce, chime, shine, glow pulse
	TweenService:Create(root, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, TOP) }):Play()
	if others.SoundController and others.SoundController.Play then
		pcall(others.SoundController.Play, style.sound or "announceInfo") -- each kind has its own soft sound (Config/Announce)
	end
	TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	if not reduced then
		task.delay(0.45, function()
			if shine.Parent then
				TweenService:Create(shine, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Position = UDim2.fromScale(1.2, 0.5) }):Play()
			end
		end)
		glowTween = TweenService:Create(glow, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Size = UDim2.fromOffset(116, 116), BackgroundTransparency = 0.75,
		})
		glowTween:Play()
	end
	task.delay(seconds, close)
end

function showNext()
	if showing ~= nil then
		return
	end
	local data = table.remove(queue, 1)
	if data then
		local ok, err = pcall(draw, data, false)
		if not ok then
			warn("[DevAnnouncementController] banner failed:", err)
			showing = nil
		end
	end
end

local function valid(data: any): boolean
	return type(data) == "table" and type(data.userId) == "number" and type(data.text) == "string" and type(data.name) == "string"
		and type(data.displayName) == "string" and type(data.title) == "string" and type(data.style) == "string"
end

-- The admin panel's Preview: shows the banner right away, only on this screen.
function DevAnnouncementController.Preview(data: Payload)
	if not valid(data) then
		return
	end
	if showing then
		showing:Destroy()
		showing = nil
	end
	draw(data, true)
end

function DevAnnouncementController.Init(controllers)
	others = controllers
end

function DevAnnouncementController.Start()
	Remotes.DevAnnouncement.OnClientEvent:Connect(function(data)
		if not valid(data) or #queue >= 5 then
			return
		end
		table.insert(queue, data)
		showNext()
	end)
	if DEBUG then
		print("[DevAnnouncementController] ready")
	end
end

return DevAnnouncementController
