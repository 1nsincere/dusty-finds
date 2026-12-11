-- FavorController.luau (StarterPlayerScripts.Client.Controllers.FavorController)
-- Purpose: shows my active neighbour favor with a button to drop it (docs/23 step 3), and fills the town's favor boards
-- (docs/33 Q2, parts tagged "FavorBoard"). The server owns the favor.
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes, Config/Favors, the DF_Favor / DF_FavorsLeft player attributes (FavorService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Favors = require(Shared.Config.Favors)
local Monetization = require(Shared.Config.Monetization)
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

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
-- Studio parts tagged "FavorBoard" (attribute District) get a read-only SurfaceGui listing every neighbour, the board's own
-- district first, with my status for each. Local only: accepting still happens by talking to the neighbour.
local BOARD_PPS = 50 -- SurfaceGui pixels per stud

local function statusFor(def): (string, Color3)
	local favor = player:GetAttribute("DF_Favor")
	local left = player:GetAttribute("DF_FavorsLeft")
	if type(favor) == "string" and string.sub(favor, -#def.name) == def.name then
		return "📦 Your favor: deliver to the marked house", Color3.fromRGB(255, 214, 110)
	elseif type(left) == "number" and left <= 0 then
		return "Done for today. Balik bukas!", Color3.fromRGB(190, 180, 165)
	elseif type(favor) == "string" then
		return "Open (finish your current favor first)", Color3.fromRGB(205, 225, 190)
	end
	return `Open: go talk to {def.name}`, Color3.fromRGB(160, 235, 150)
end

local function label(parent: Instance, text: string, size: number, color: Color3, bold: boolean, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, size)
	l.Text = text
	l.TextScaled = true
	l.TextWrapped = true
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.LayoutOrder = order
	l.Parent = parent
	return l
end

local function drawBoard(part: BasePart)
	local district = part:GetAttribute("District")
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
	root.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = root
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = root
	local h = part.Size.Y * BOARD_PPS - 16
	local title = (type(district) == "string" and Favors.DistrictNames[district]) or "Town"
	label(root, `FAVORS · {title}`, h * 0.12, Color3.fromRGB(255, 236, 200), true, 0)
	local left = player:GetAttribute("DF_FavorsLeft")
	label(root, if type(left) == "number" then `You can help {left} more today` else "Help a neighbour, earn extra",
		h * 0.07, Color3.fromRGB(230, 210, 180), false, 1)
	-- this district's neighbours first, then the rest in config order
	local ordered = {}
	for _, def in Favors.Neighbours do
		if def.district == district then table.insert(ordered, def) end
	end
	for _, def in Favors.Neighbours do
		if def.district ~= district then table.insert(ordered, def) end
	end
	local rowH = (h * 0.79 - 4 * #ordered) / math.max(1, #ordered)
	for i, def in ordered do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, rowH)
		row.LayoutOrder = 10 + i
		row.Parent = root
		local rowList = Instance.new("UIListLayout")
		rowList.SortOrder = Enum.SortOrder.LayoutOrder
		rowList.Parent = row
		local where = (def.district and Favors.DistrictNames[def.district]) or ""
		local near = def.district == district and "  · near here" or `  · {where}`
		label(row, def.name .. near, rowH * 0.36, Color3.fromRGB(255, 236, 200), true, 1)
		label(row, "Wants " .. def.want, rowH * 0.32, Color3.fromRGB(235, 220, 200), false, 2)
		local status, color = statusFor(def)
		label(row, status, rowH * 0.32, color, false, 3)
	end
	gui.Parent = part
end

function FavorController.StartBoards()
	local function redrawAll()
		for _, part in CollectionService:GetTagged("FavorBoard") do
			if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
				drawBoard(part)
			end
		end
	end
	CollectionService:GetInstanceAddedSignal("FavorBoard"):Connect(function(part)
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			drawBoard(part) -- streamed in (or added) after start
		end
	end)
	player:GetAttributeChangedSignal("DF_Favor"):Connect(redrawAll)
	player:GetAttributeChangedSignal("DF_FavorsLeft"):Connect(redrawAll)
	redrawAll()
end

return FavorController
