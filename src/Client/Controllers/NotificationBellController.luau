-- NotificationBellController.luau (StarterPlayerScripts.Client.Controllers.NotificationBellController)
-- Purpose: the bell (docs/19 §3.5): a round button at the start of the HUD's top chip row with an unread count, and the
-- ledger it opens: the last 30 notifications (NotificationDock keeps them), newest first, with a colour mark and how long
-- ago. Nothing is lost when a toast is missed. Opening the ledger marks everything read. Client only, nothing saved.
-- Owner: Dev 1 (Ace). Depends on: NotificationDock (History / Unread / MarkRead / OnHistory), HudKit, Shared.Config
-- (UiSkin, Notifications), PlayerGui.HudTop.TopChips (HudLayoutController builds it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Skin = require(Config:WaitForChild("UiSkin"))
local N = require(Config:WaitForChild("Notifications"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local NotificationDock = require(script.Parent.Parent:WaitForChild("NotificationDock"))

local NotificationBellController = {}
local DEBUG = game:GetService("RunService"):IsStudio()

local C = Skin.COLORS
local make = HudKit.make
local PAPER = Color3.fromRGB(251, 240, 216)
local RULE = Color3.fromRGB(214, 190, 160)
local INK_SOFT = Color3.fromRGB(122, 90, 64)
local CORAL = Color3.fromRGB(255, 106, 77)
local WIDTH = 340
local ROW_H = 40
local MAX_LIST_H = 300

local badge: TextLabel? = nil
local panel: Frame? = nil
local list: ScrollingFrame? = nil
local emptyLabel: TextLabel? = nil
local isOpen = false

local function ago(at: number): string
	local seconds = os.time() - at
	if seconds < 60 then
		return "now"
	elseif seconds < 3600 then
		return `{math.floor(seconds / 60)}m ago`
	end
	return `{math.floor(seconds / 3600)}h ago`
end

local function updateBadge()
	if badge == nil then
		return
	end
	local count = NotificationDock.Unread()
	badge.Visible = count > 0 and not isOpen
	badge.Text = if count > 9 then "9+" else tostring(count)
end

local function redraw()
	if list == nil then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local entries = NotificationDock.History()
	for index, entry in entries do
		local row = make("Frame", { Name = "Row", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ROW_H), LayoutOrder = index }, list)
		make("Frame", { Name = "Rule", BackgroundColor3 = RULE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1) }, row)
		local mark = make("Frame", {
			Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = entry.color, BorderSizePixel = 0, Position = UDim2.new(0, 10, 0.5, 0),
			Size = UDim2.fromOffset(11, 11), Rotation = 45,
		}, row)
		make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, mark)
		make("TextLabel", {
			Name = "Text", BackgroundTransparency = 1, Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -96, 1, 0),
			Text = entry.title, TextColor3 = C.ink, FontFace = N.FONT_HEAVY, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		make("TextLabel", {
			Name = "When", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.new(0, 56, 1, 0),
			Text = ago(entry.at), TextColor3 = INK_SOFT, FontFace = N.FONT_BODY, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
	end
	local height = math.min(MAX_LIST_H, math.max(1, #entries) * ROW_H)
	list.Size = UDim2.new(1, 0, 0, height)
	list.CanvasSize = UDim2.fromOffset(0, #entries * ROW_H)
	if emptyLabel then
		emptyLabel.Visible = #entries == 0
	end
end

local function setOpen(open: boolean)
	isOpen = open
	if panel == nil then
		return
	end
	if open then
		NotificationDock.MarkRead()
		redraw()
		panel.Visible = true
		if not HudKit.Reduced() then
			local scale = panel:FindFirstChild("Pop") or make("UIScale", { Name = "Pop" }, panel)
			scale.Scale = 0.94
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	else
		panel.Visible = false
	end
	updateBadge()
end

local function build(hudTop: ScreenGui, chips: Frame)
	-- the bell: a round tile with a lip, like the HUD's buttons
	local bell = make("ImageButton", {
		Name = "BellButton", BackgroundColor3 = C.gold, BorderSizePixel = 0, Size = UDim2.fromOffset(34, 34), LayoutOrder = 0, -- HudKit.CHIP_H
		AutoButtonColor = false, Image = "", ZIndex = 2,
	}, chips) :: ImageButton
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, bell)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bell)
	make("ImageLabel", {
		Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = Skin.Art("Bell"), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22), ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
	}, bell)
	local count = make("TextLabel", {
		Name = "Unread", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = CORAL, Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 20),
		Text = "", TextColor3 = C.cream, FontFace = N.FONT_HEAVY, TextSize = 11, Visible = false, ZIndex = 4,
	}, bell) :: TextLabel
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, count)
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, count)
	badge = count

	-- the ledger: cream paper, ruled lines, under the chip row
	local sheet = make("Frame", {
		Name = "Ledger", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = PAPER, BorderSizePixel = 0, Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.fromOffset(WIDTH, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, ZIndex = 20,
	}, hudTop) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, sheet)
	make("UIStroke", { Color = C.ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, sheet)
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }, sheet)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, sheet)
	local head = make("Frame", { Name = "Head", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, ZIndex = 21 }, sheet)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "Today's ledger", TextColor3 = C.ink, FontFace = N.FONT_PLATE, TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21,
	}, head)
	local close = make("TextButton", {
		Name = "Close", AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = C.ink, Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(28, 28),
		Text = "×", TextColor3 = C.cream, FontFace = N.FONT_HEAVY, TextSize = 18, AutoButtonColor = true, ZIndex = 22,
	}, head)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, close)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	make("Frame", { Name = "DoubleRule", BackgroundColor3 = C.walnutLight, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 3), LayoutOrder = 2, ZIndex = 21 }, sheet)
	emptyLabel = make("TextLabel", {
		Name = "Empty", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3,
		Text = "Nothing yet. Sales, finds and events are written here.", TextColor3 = INK_SOFT, FontFace = N.FONT_BODY, TextSize = 14,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21,
	}, sheet) :: TextLabel
	local scroll = make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, ROW_H), LayoutOrder = 4, ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.walnutLight, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 21,
	}, sheet) :: ScrollingFrame
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	list = scroll
	panel = sheet

	bell.Activated:Connect(function()
		setOpen(not isOpen)
	end)
	NotificationDock.OnHistory(function()
		updateBadge()
		if isOpen then
			NotificationDock.MarkRead()
			redraw()
		end
	end)
	updateBadge()
end

function NotificationBellController.Init(_controllers) end

function NotificationBellController.Start()
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local hudTop = playerGui:WaitForChild("HudTop", 30) :: ScreenGui?
		local chips = hudTop and hudTop:WaitForChild("TopChips", 30) :: Frame?
		if hudTop == nil or chips == nil then
			warn("[NotificationBellController] HudTop.TopChips not found: no bell")
			return
		end
		build(hudTop, chips)
		if DEBUG then
			print("[NotificationBellController] ready")
		end
	end)
end

return NotificationBellController
