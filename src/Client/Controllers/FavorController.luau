-- FavorController.luau (StarterPlayerScripts.Client.Controllers.FavorController)
-- Purpose: shows my active neighbour favor with a button to drop it (docs/23 step 3). The server owns the favor.
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes, the DF_Favor player attribute (FavorService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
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
end

return FavorController
