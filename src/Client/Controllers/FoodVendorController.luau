-- Owner: Sean. Fishball quote, confirmation and purchase feedback.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FoodVendorController = {}
local reasonText = {
	tooFar = "Move closer to the Fishball cart.",
	capacity = "Eat your current food first.",
	insufficient = "You do not have enough cash.",
	expired = "The offer expired. Ask for a new price.",
	invalidQuote = "Ask the vendor for a new price.",
	unavailable = "Food purchases are unavailable right now.",
	grantFailed = "Could not give you the food. You were not charged.",
	refundFailed = "The purchase could not be completed. Tell a developer if cash was deducted.",
}

function FoodVendorController.Init() end

function FoodVendorController.Mount(remotes)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "FoodVendor"
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 12
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(.5, .5)
	panel.Position = UDim2.fromScale(.5, .5)
	panel.Size = UDim2.fromOffset(306, 188)
	panel.BackgroundColor3 = Color3.fromRGB(35, 36, 41)
	panel.Parent = gui

	local function label(name, value, y, height, size)
		local text = Instance.new("TextLabel")
		text.Name = name
		text.Text = value
		text.Size = UDim2.new(1, -28, 0, height)
		text.Position = UDim2.fromOffset(14, y)
		text.BackgroundTransparency = 1
		text.TextWrapped = true
		text.TextColor3 = Color3.fromRGB(250, 243, 226)
		text.Font = Enum.Font.GothamBold
		text.TextSize = size
		text.Parent = panel
		return text
	end

	local title = label("Title", "Fishball skewer", 10, 28, 20)
	local price = label("Price", "", 40, 24, 16)
	local policy = label("Policy", "Food clears on reset or leaving. Completed purchases stay charged.", 65, 40, 13)
	local status = label("Status", "", 105, 24, 13)

	local function button(name, value, x, color)
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = value
		b.Size = UDim2.fromOffset(132, 44)
		b.Position = UDim2.fromOffset(x, 134)
		b.BackgroundColor3 = color
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 16
		b.Parent = panel
		return b
	end
	local confirm = button("Confirm", "Confirm", 16, Color3.fromRGB(38, 115, 104))
	local cancel = button("Cancel", "Cancel", 158, Color3.fromRGB(78, 80, 88))
	local serial = 0
	local quoteId
	local phase = "closed"

	local function render(nextPhase, message)
		phase = nextPhase
		status.Text = message or ""
		confirm.Active = phase == "ready" or phase == "retry"
		confirm.AutoButtonColor = confirm.Active
		confirm.Text = if phase == "pending" then "Buying…" elseif phase == "retry" then "Check purchase" else "Confirm"
		cancel.Active = phase ~= "pending"
		cancel.AutoButtonColor = cancel.Active
		cancel.Text = if phase == "done" or phase == "error" then "Close" else "Cancel"
		gui.Enabled = phase ~= "closed"
	end

	local function close()
		serial += 1
		quoteId = nil
		render("closed")
	end

	local function open()
		if phase ~= "closed" then return end
		serial += 1
		local generation = serial
		title.Text = "Fishball skewer"
		price.Text = ""
		policy.Visible = true
		render("quote", "Checking price…")
		remotes.RequestFoodQuote:FireServer("Fishball", "FishballSkewer", serial)
		task.delay(5, function()
			if serial == generation and phase == "quote" then render("error", "No response from the vendor.") end
		end)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggeringPlayer)
		local anchor = workspace:FindFirstChild("TownTalkAnchor")
		if triggeringPlayer == player and anchor and prompt == anchor:FindFirstChild("FishballBuyPrompt") then open() end
	end)
	cancel.Activated:Connect(function()
		if phase ~= "pending" then close() end
	end)
	confirm.Activated:Connect(function()
		if not quoteId or (phase ~= "ready" and phase ~= "retry") then return end
		local generation = serial
		render("pending", "Waiting for confirmation…")
		remotes.RequestBuyFood:FireServer(quoteId)
		task.delay(3, function()
			if serial == generation and phase == "pending" then render("retry", "Still waiting. Check the same purchase.") end
		end)
	end)
	remotes.FoodVendorResult.OnClientEvent:Connect(function(response)
		if response.kind == "quote" and phase == "quote" and response.requestId == serial then
			if response.ok then
				quoteId = response.id
				title.Text = response.food.name
				price.Text = "$" .. tostring(response.food.price)
				render("ready")
			else
				render("error", reasonText[response.reason] or "Could not get a price.")
			end
		elseif response.kind == "buy" and (phase == "pending" or phase == "retry") and response.id == quoteId then
			if response.ok then
				policy.Visible = false
				render("done", "Purchased. Equip it from your Backpack.")
			else
				render("error", reasonText[response.reason] or "Purchase unavailable.")
			end
		end
	end)
	player.CharacterRemoving:Connect(close)
	render("closed")
	gui.Parent = player:WaitForChild("PlayerGui")
end

function FoodVendorController.Start()
	FoodVendorController.Mount(require(ReplicatedStorage.Shared.Remotes))
end

return FoodVendorController
