-- DeclineConfirm.luau (StarterPlayerScripts.Client.DeclineConfirm)
-- Purpose: "Take back" for shelf items. If a customer wants the item, ask before declining them (docs/23 step 1b).
-- The server does all checks and applies the penalty; this is only the question.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes, Config.Economy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Economy = require(Shared.Config.Economy)

local player = Players.LocalPlayer
local open: ScreenGui? = nil

local DeclineConfirm = {}

local function reserved(index: number): boolean
	local plots = Workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local slots = plot:FindFirstChild("DisplaySlots")
			for _, slot in if slots then slots:GetChildren() else {} do
				if slot:GetAttribute("SlotIndex") == index then
					return slot:GetAttribute("Reserved") == true
				end
			end
		end
	end
	return false
end

local function close()
	if open then
		open:Destroy()
		open = nil
	end
end

local function make(class: string, props: { [string]: any }, parent: Instance): any
	local object = Instance.new(class)
	for key, value in props do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end

local function ask(index: number)
	close()
	local gui = make("ScreenGui", { Name = "DeclineConfirm", ResetOnSpawn = false, DisplayOrder = 60 }, player:WaitForChild("PlayerGui"))
	open = gui
	local card = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.9, 0, 0, 180),
		BackgroundColor3 = Color3.fromRGB(250, 241, 224),
	}, gui)
	make("UISizeConstraint", { MaxSize = Vector2.new(380, 180) }, card)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, card)
	make("UIStroke", { Color = Color3.fromRGB(74, 50, 36), Thickness = 3 }, card)
	local function label(text: string, y: number, height: number, size: number, font: Enum.Font)
		make("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, height),
			Text = text, TextWrapped = true, TextSize = size, Font = font, TextColor3 = Color3.fromRGB(60, 40, 30),
		}, card)
	end
	label("A customer wants this. Decline them?", 12, 46, 20, Enum.Font.GothamBold)
	label(`No tips on your next {Economy.DeclineNoTipSales} sales, and the next customer comes later.`, 60, 44, 15, Enum.Font.Gotham)
	local function button(text: string, x: number, color: Color3, onClick: () -> ())
		local b = make("TextButton", {
			Position = UDim2.new(x, if x == 0 then 16 else 6, 1, -60), Size = UDim2.new(0.5, -22, 0, 46),
			BackgroundColor3 = color, Text = text, TextSize = 17, Font = Enum.Font.GothamBold,
			TextColor3 = Color3.new(1, 1, 1),
		}, card)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
		b.Activated:Connect(onClick)
	end
	button("Keep for them", 0, Color3.fromRGB(70, 140, 90), close)
	button("Decline", 0.5, Color3.fromRGB(190, 84, 66), function()
		close()
		Remotes.RequestDeclineCustomer:FireServer(index)
	end)
	task.delay(12, function()
		if open == gui then
			close()
		end
	end)
end

-- Takes the item in this slot back, asking first when a customer wants it.
function DeclineConfirm.TakeBack(kind: string, index: number)
	if kind == "Display" and reserved(index) then
		ask(index)
	else
		Remotes.RequestRemoveFromSlot:FireServer(kind, index)
	end
end

return DeclineConfirm
