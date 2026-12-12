-- FavorController.luau (StarterPlayerScripts.Client.Controllers.FavorController)
-- Purpose: shows my active neighbour favor with a button to drop it (docs/23 step 3), fills the town's favor boards
-- (docs/33 Q2, parts tagged "FavorBoard"), and owns the request window a board opens (accept / drop a favor there).
-- The server owns the favor: the window only fires RequestAcceptFavor / RequestDropFavor.
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes, Config/Favors, Shared.FavorRules, ClientState, WindowKit, HudKit, OneWindow,
-- the DF_Favor / DF_FavorsLeft player attributes (FavorService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Favors = require(Shared.Config.Favors)
local Monetization = require(Shared.Config.Monetization)
local Items = require(Shared.Config.Items)
local Skin = require(Shared.Config.UiSkin)
local FavorRules = require(Shared:WaitForChild("FavorRules"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow"))

local controllers: any = nil

local player = Players.LocalPlayer
local FavorController = {}

function FavorController.Init(all)
	controllers = all
end

-- A quiet ride suggestion: only on a long delivery, only if a ride is on sale and I own none. Never a popup.
local function suggestRide(): boolean
	if not player:GetAttribute("DF_FavorFar") then
		return false
	end
	local owned = ClientState.Get("entitlements")
	local onSale = false
	for _, pass in Monetization.PASSES do
		if pass.kind == "Ride" then
			if type(owned) == "table" and owned[pass.id] then
				return false
			end
			onSale = onSale or pass.passId ~= 0
		end
	end
	return onSale
end

function FavorController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FavorTracker"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local chip = Instance.new("Frame")
	chip.AnchorPoint = Vector2.new(0.5, 1)
	chip.Position = UDim2.new(0.5, 0, 1, -110)
	chip.Size = UDim2.new(0.7, 0, 0, 40)
	chip.BackgroundColor3 = Color3.fromRGB(58, 40, 30)
	chip.BackgroundTransparency = 0.1
	chip.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(440, 40)
	limit.Parent = chip
	Instance.new("UICorner").Parent = chip
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(10, 0)
	text.Size = UDim2.new(1, -54, 1, 0)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 236, 200)
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Parent = chip
	local size = Instance.new("UITextSizeConstraint")
	size.MaxTextSize = 15
	size.Parent = text
	local drop = Instance.new("TextButton")
	drop.AnchorPoint = Vector2.new(1, 0.5)
	drop.Position = UDim2.new(1, -4, 0.5, 0)
	drop.Size = UDim2.fromOffset(34, 32)
	drop.BackgroundColor3 = Color3.fromRGB(190, 84, 66)
	drop.Text = "X"
	drop.Font = Enum.Font.GothamBold
	drop.TextSize = 16
	drop.TextColor3 = Color3.new(1, 1, 1)
	drop.Parent = chip
	Instance.new("UICorner").Parent = drop
	drop.Activated:Connect(function()
		Remotes.RequestDropFavor:FireServer()
	end)
	local ride = Instance.new("TextButton")
	ride.AnchorPoint = Vector2.new(0.5, 1)
	ride.Position = UDim2.new(0.5, 0, 0, -6)
	ride.Size = UDim2.fromOffset(190, 30)
	ride.BackgroundColor3 = Color3.fromRGB(250, 241, 224)
	ride.Text = "🛼 Long walk? See rides"
	ride.Font = Enum.Font.GothamBold
	ride.TextSize = 13
	ride.TextColor3 = Color3.fromRGB(60, 40, 30)
	ride.Visible = false
	ride.Parent = chip
	Instance.new("UICorner").Parent = ride
	ride.Activated:Connect(function()
		local corner = controllers and controllers.CollectorsCornerController
		if corner then
			corner.Open(true)
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- my delivery address: only that door's prompt is on, with a big 📦 marker visible from afar
	local marker: BillboardGui? = nil
	local function point()
		local houses = workspace:WaitForChild("FavorHouses", 30)
		if not houses then
			return
		end
		local mine = player:GetAttribute("DF_FavorHouse")
		if marker then
			marker:Destroy()
			marker = nil
		end
		for _, part in houses:GetChildren() do
			local prompt = part:FindFirstChildOfClass("ProximityPrompt")
			local isMine = mine ~= nil and part.Name == "House" .. tostring(mine)
			if prompt then
				prompt.Enabled = isMine
			end
			if isMine then
				local pin = Instance.new("BillboardGui")
				pin.Name = "DeliveryPin"
				pin.Size = UDim2.fromOffset(56, 56)
				pin.StudsOffset = Vector3.new(0, 7, 0)
				pin.AlwaysOnTop = true
				local icon = Instance.new("TextLabel")
				icon.Size = UDim2.fromScale(1, 1)
				icon.BackgroundTransparency = 1
				icon.Text = "📦"
				icon.TextScaled = true
				icon.Parent = pin
				pin.Parent = part
				marker = pin
			end
		end
	end
	player:GetAttributeChangedSignal("DF_FavorHouse"):Connect(point)
	task.spawn(point)

	local function refresh()
		local favor = player:GetAttribute("DF_Favor")
		gui.Enabled = type(favor) == "string"
		text.Text = if type(favor) == "string" then "❗ " .. favor else ""
		ride.Visible = suggestRide()
	end
	player:GetAttributeChangedSignal("DF_Favor"):Connect(refresh)
	player:GetAttributeChangedSignal("DF_FavorFar"):Connect(refresh)
	refresh()

	FavorController.StartBoards()
end

-- ===== Favor boards (docs/33 Q2) =====
-- Studio parts tagged "FavorBoard" (attribute District) get a SurfaceGui with a short line per neighbour (the board's own
-- district first) and a prompt that opens the request window below. Everything here is local; the server decides.
local BOARD_PPS = 100 -- SurfaceGui pixels per stud
local C = Skin.COLORS
local make = HudKit.make

local window: ScreenGui? = nil
local cards: ScrollingFrame
local leftLabel: TextLabel
local openBoard: BasePart? = nil -- the board this window was opened from (closes when I walk away)

local function isActive(def): boolean
	local favor = player:GetAttribute("DF_Favor")
	return type(favor) == "string" and string.sub(favor, -#def.name) == def.name
end

-- the board's own district first, then the rest in config order
local function orderedFor(district: any): { any }
	local ordered = {}
	for _, def in Favors.Neighbours do
		if def.district == district then table.insert(ordered, def) end
	end
	for _, def in Favors.Neighbours do
		if def.district ~= district then table.insert(ordered, def) end
	end
	return ordered
end

local function leftText(): string
	local left = player:GetAttribute("DF_FavorsLeft")
	if type(left) ~= "number" then
		return "Help a neighbour, earn extra"
	elseif left <= 0 then
		return "Done for today. Balik bukas!"
	end
	return `{left} of {Favors.PerDay} left today`
end

local function label(parent: Instance, text: string, height: number, color: Color3, bold: boolean, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, height)
	l.Text = text
	l.TextScaled = true
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	l.TextColor3 = color
	l.LayoutOrder = order
	l.Parent = parent
	return l
end

local function drawBoard(part: BasePart)
	local old = part:FindFirstChild("FavorBoardGui")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FavorBoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = BOARD_PPS
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(48, 34, 26)
	root.BorderSizePixel = 0
	root.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = root
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = root
	local h = part.Size.Y * BOARD_PPS - 20
	label(root, "REQUESTS", h * 0.2, Color3.fromRGB(255, 214, 110), true, 0)
	label(root, leftText(), h * 0.1, Color3.fromRGB(235, 220, 200), false, 1)
	-- two columns of notes: big enough to read from the path, the details are in the window
	local ordered = orderedFor(part:GetAttribute("District"))
	local rows = math.max(1, math.ceil(#ordered / 2))
	local notes = Instance.new("Frame")
	notes.BackgroundTransparency = 1
	notes.Size = UDim2.new(1, 0, 0, h * 0.7 - 12)
	notes.LayoutOrder = 2
	notes.Parent = root
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.CellSize = UDim2.new(0.5, -4, 1 / rows, -8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = notes
	for i, def in ordered do
		local mine = isActive(def)
		local note = Instance.new("Frame")
		note.BackgroundColor3 = if mine then Color3.fromRGB(255, 214, 110) else Color3.fromRGB(250, 241, 224)
		note.BorderSizePixel = 0
		note.LayoutOrder = i
		note.Parent = notes
		Instance.new("UICorner").Parent = note
		local name = label(note, if mine then `📦 {def.name}` else def.name, 0, Color3.fromRGB(60, 40, 30), true, 1)
		name.Position, name.Size = UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.46)
		local want = label(note, FavorRules.short(def), 0, Color3.fromRGB(120, 78, 48), false, 2)
		want.Position, want.Size = UDim2.fromScale(0.04, 0.53), UDim2.fromScale(0.92, 0.4)
	end
	gui.Parent = part
end

-- ===== the request window =====

local function refreshWindow()
	if window == nil then
		return
	end
	leftLabel.Text = leftText()
	for _, child in cards:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local left = player:GetAttribute("DF_FavorsLeft")
	local busy = type(player:GetAttribute("DF_Favor")) == "string"
	local inventory = ClientState.Get("inventory")
	local district = openBoard and openBoard:GetAttribute("District")
	for i, def in orderedFor(district) do
		local mine = isActive(def)
		local card = make("Frame", {
			Name = def.id, LayoutOrder = if mine then 0 else i, BackgroundColor3 = C.walnutLight, Size = UDim2.new(1, -10, 0, 84),
		}, cards)
		WindowKit.Card(card, C.walnutLight, 14)
		local where = (def.district and Favors.DistrictNames[def.district]) or "Town"
		make("TextLabel", {
			Name = "Who", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -156, 0, 22),
			FontFace = Skin.FONT_TITLE, Text = `{def.name}  ·  {where}`, TextColor3 = C.text, TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		make("TextLabel", {
			Name = "Wants", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -156, 0, 20),
			FontFace = Skin.FONT_TEXT, Text = `Wants {def.want}`, TextColor3 = C.text, TextSize = 17, TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, card)
		local uid, item, price = FavorRules.cheapest(def, inventory)
		make("TextLabel", {
			Name = "Have", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 54), Size = UDim2.new(1, -156, 0, 20),
			FontFace = Skin.FONT_TEXT, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
			Text = if uid then `✓ You have {Items[item.itemId].name or item.itemId}: ${math.floor(price * Favors.PayMultiplier + 0.5)} or more`
				elseif mine then "Restore one, then deliver it"
				else "Restore one first, then come back",
			TextColor3 = if uid then C.money else C.textDim,
		}, card)

		local text, style, action = "Accept", WindowKit.BUTTON.Primary, nil
		if mine then
			text, style = "Drop", WindowKit.BUTTON.Danger
			action = function()
				Remotes.RequestDropFavor:FireServer()
			end
		elseif type(left) == "number" and left <= 0 then
			text, style = "Bukas na!", WindowKit.BUTTON.Disabled
		elseif busy then
			text, style = "One at a time", WindowKit.BUTTON.Disabled
		elseif uid == nil then
			text, style = "No item yet", WindowKit.BUTTON.Disabled -- the server refuses it too
		else
			action = function()
				Remotes.RequestAcceptFavor:FireServer(def.id)
			end
		end
		local button = make("TextButton", {
			Name = "Action", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(120, 46),
			Text = text,
		}, card)
		WindowKit.Chunky(button, style, 16)
		if action then
			button.Activated:Connect(action)
		end
	end
end

local function buildWindow()
	local width, height = 560, 420 -- the list scrolls, so a phone still shows everything (WindowKit.Fit scales it)
	local gui = make("ScreenGui", { Name = "FavorRequests", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true, Enabled = false })
	local frame = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = C.walnut,
	}, gui)
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -260, 0, 36),
		FontFace = Skin.FONT_TITLE, Text = "REQUESTS", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, frame)
	leftLabel = make("TextLabel", {
		Name = "Left", AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.new(1, -66, 0, 16), Size = UDim2.fromOffset(190, 22),
		FontFace = Skin.FONT_TEXT, Text = "", TextColor3 = C.text, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right,
	}, frame)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = C.panelTop, FontFace = Skin.FONT_TEXT, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, frame)
	close.Activated:Connect(function()
		FavorController.Close()
	end)
	WindowKit.Shell(frame, { art = "Visit", color = Color3.fromRGB(255, 200, 58) })
	WindowKit.Fit(frame, height)
	cards = make("ScrollingFrame", {
		Name = "Cards", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 58), Size = UDim2.new(1, -32, 1, -104),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0,
	}, frame)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cards)
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }, cards)
	make("TextLabel", {
		Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -32, 0, 28),
		FontFace = Skin.FONT_TEXT, TextColor3 = C.textDim, TextSize = 14, TextWrapped = true,
		Text = `Bring the item to the house marked 📦. Pays {Favors.PayMultiplier}x the shelf price, {Favors.FarPayMultiplier}x for a long trip, +{Favors.Xp} XP.`,
	}, frame)
	gui.Parent = player:WaitForChild("PlayerGui")
	window = gui
end

function FavorController.IsOpen(): boolean
	return window ~= nil and window.Enabled
end

function FavorController.Close()
	if window then
		window.Enabled = false
	end
	openBoard = nil
end

function FavorController.Open(board: BasePart)
	if window == nil then
		return
	end
	OneWindow.CloseOthers(controllers, FavorController) -- one window at a time
	openBoard = board
	refreshWindow()
	cards.CanvasPosition = Vector2.zero
	window.Enabled = true
	-- close when I walk away: the server refuses an accept from further than BoardReach anyway
	task.spawn(function()
		while openBoard == board and FavorController.IsOpen() do
			local character = player.Character
			local body = character and character:FindFirstChild("HumanoidRootPart")
			if not body or not board:IsDescendantOf(workspace) or (body.Position - board.Position).Magnitude > Favors.BoardReach then
				FavorController.Close()
				return
			end
			task.wait(0.3)
		end
	end)
end

local function addPrompt(part: BasePart)
	if part:FindFirstChild("FavorBoardPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FavorBoardPrompt"
	prompt.ObjectText = "Request Board"
	prompt.ActionText = "View requests"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function()
		FavorController.Open(part)
	end)
	prompt.Parent = part
end

function FavorController.StartBoards()
	buildWindow()
	local function setUp(part: Instance)
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			drawBoard(part)
			addPrompt(part)
		end
	end
	local function redrawAll()
		for _, part in CollectionService:GetTagged("FavorBoard") do
			setUp(part)
		end
		if FavorController.IsOpen() then
			refreshWindow()
		end
	end
	CollectionService:GetInstanceAddedSignal("FavorBoard"):Connect(setUp) -- streamed in (or added) after start
	local hadFavor = type(player:GetAttribute("DF_Favor")) == "string"
	player:GetAttributeChangedSignal("DF_Favor"):Connect(function()
		local has = type(player:GetAttribute("DF_Favor")) == "string"
		if has and not hadFavor then
			FavorController.Close() -- accepted: show the town and the 📦 marker
		end
		hadFavor = has
		redrawAll()
	end)
	player:GetAttributeChangedSignal("DF_FavorsLeft"):Connect(redrawAll)
	ClientState.OnChanged("inventory", function()
		if FavorController.IsOpen() then
			refreshWindow()
		end
	end)
	redrawAll()
end

return FavorController
