-- DoorbellController.luau (StarterPlayerScripts.Client.Controllers.DoorbellController)
-- Purpose: the owner's doorbell card. Someone rings your closed shop's bell (DoorbellPrompt {type="request"}): a
-- small card drops in with their name, a shrinking timer bar and two buttons — "Let them in" / "Decline"
-- (RequestDoorbellAnswer). It expires on its own after 20 s (the server sweeps the request at the same time). Let
-- them in and the card morphs into "X is visiting — Send out" (RequestKickVisitor) until the server sends cancel
-- (they walked away, left, were sent out, or the shops reopened). The visitor's side is just toasts (DoorbellService).
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes (DoorbellPrompt, RequestDoorbellAnswer, RequestKickVisitor), UiTheme.
-- The card is built here in code (no StarterGui template): one ScreenGui "Doorbell" in PlayerGui, walnut panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local DoorbellController = {}
local DEBUG = true

local LOCAL_PLAYER = Players.LocalPlayer
local EXPIRY = 20 -- matches DoorbellService.PROMPT_EXPIRY; the card hides itself if the owner ignores it

local card: Frame? = nil
local title: TextLabel? = nil
local letIn: TextButton? = nil
local decline: TextButton? = nil
local sendOut: TextButton? = nil
local timerBar: Frame? = nil
local timerTween: Tween? = nil
local expireThread: thread? = nil
local visitorUserId: number? = nil
local mode: string? = nil -- "request" | "admitted"

local function log(...)
	if DEBUG then
		print("[DoorbellController]", ...)
	end
end

local function stopTimer()
	if timerTween then
		timerTween:Cancel()
		timerTween = nil
	end
	if expireThread then
		task.cancel(expireThread)
		expireThread = nil
	end
end

local function hideCard()
	stopTimer()
	if card then
		card.Visible = false
	end
	visitorUserId = nil
	mode = nil
end

-- The request card: name + timer bar + Let them in / Decline.
local function showRequest(name: string, userId: number)
	mode = "request"
	visitorUserId = userId
	title.Text = "🔔 " .. name .. " is at your door"
	letIn.Visible = true
	decline.Visible = true
	sendOut.Visible = false
	timerBar.Visible = true
	timerBar.Size = UDim2.new(1, -24, 0, 4)
	timerTween = TweenService:Create(timerBar, TweenInfo.new(EXPIRY, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 4) })
	timerTween:Play()
	expireThread = task.delay(EXPIRY, hideCard)
	card.Visible = true
	log("request card shown for", name)
end

-- The visiting card: one Send out button, no timer (it stays until the server says the visit ended).
local function showAdmitted(name: string, userId: number)
	stopTimer()
	mode = "admitted"
	visitorUserId = userId
	title.Text = "🔔 " .. name .. " is visiting your shop"
	letIn.Visible = false
	decline.Visible = false
	sendOut.Visible = true
	timerBar.Visible = false
	card.Visible = true
	log("visiting card shown for", name)
end

local function buildCard(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Doorbell"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 96) -- top centre, clear of the HUD status plate
	frame.Size = UDim2.new(0, 340, 0, 124)
	frame.BackgroundColor3 = UiTheme.Cream
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = UiTheme.Golden
	stroke.Thickness = 2
	stroke.Transparency = 0.4
	stroke.Parent = frame
	card = frame

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 12, 0, 12)
	label.Size = UDim2.new(1, -24, 0, 32)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = UiTheme.Ink
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = frame
	title = label

	local function makeButton(name: string, text: string, color: Color3, xPos: UDim2, size: UDim2)
		local button = Instance.new("TextButton")
		button.Name = name
		button.Position = xPos
		button.Size = size
		button.BackgroundColor3 = color
		button.BorderSizePixel = 0
		button.Text = text -- without this every button shows Roblox's default "Button"
		button.Font = Enum.Font.GothamMedium
		button.TextSize = 16
		button.TextColor3 = UiTheme.Ink
		button.AutoButtonColor = true
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = button
		button.Parent = frame
		return button
	end
	letIn = makeButton("LetIn", "Let them in", UiTheme.Teal, UDim2.new(0, 12, 0, 58), UDim2.new(0.5, -18, 0, 40))
	decline = makeButton("Decline", "Decline", UiTheme.Disabled, UDim2.new(0.5, 6, 0, 58), UDim2.new(0.5, -18, 0, 40))
	sendOut = makeButton("SendOut", "Send out", UiTheme.Coral, UDim2.new(0, 12, 0, 58), UDim2.new(1, -24, 0, 40))

	local bar = Instance.new("Frame")
	bar.Name = "Timer"
	bar.Position = UDim2.new(0, 12, 1, -14)
	bar.Size = UDim2.new(1, -24, 0, 4)
	bar.BackgroundColor3 = UiTheme.Golden
	bar.BorderSizePixel = 0
	bar.Parent = frame
	timerBar = bar

	letIn.Activated:Connect(function()
		if mode == "request" and visitorUserId then
			Remotes.RequestDoorbellAnswer:FireServer(visitorUserId, true)
			hideCard() -- the server's toast confirms; the visiting card arrives if they are still there
		end
	end)
	decline.Activated:Connect(function()
		if mode == "request" and visitorUserId then
			Remotes.RequestDoorbellAnswer:FireServer(visitorUserId, false)
			hideCard()
		end
	end)
	sendOut.Activated:Connect(function()
		if mode == "admitted" and visitorUserId then
			Remotes.RequestKickVisitor:FireServer(visitorUserId)
			-- keep the card up: the server's cancel (the revoke) hides it once they are really out
		end
	end)
end

-- The doorbell on each shop (DoorbellService builds Plot.Doorbell, Sean 2026-11-29): my own shop's ring prompt stays off
-- (I can always walk in), and a ring (attribute RangAt on the button) plays the chime there for anyone nearby.
local others = nil
local function hookBell(plot: Instance)
	local bell = plot:WaitForChild("Doorbell", 30)
	local button = bell and bell:WaitForChild("Button", 10)
	local prompt = button and button:WaitForChild("RingPrompt", 10)
	if not (button and prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	local function hideMine()
		if plot:GetAttribute("OwnerUserId") == LOCAL_PLAYER.UserId and prompt.Enabled then
			prompt.Enabled = false -- local only; the server turns it on / off at dusk and dawn, so check again then
		end
	end
	hideMine()
	prompt:GetPropertyChangedSignal("Enabled"):Connect(hideMine)
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(hideMine)
	button:GetAttributeChangedSignal("RangAt"):Connect(function()
		local sound = others and others.SoundController
		if sound and sound.Play then
			sound.Play("doorbell", button)
		end
	end)
end

function DoorbellController.Init(controllers)
	others = controllers
	log("Init")
end

function DoorbellController.Start()
	log("Start")
	task.spawn(function()
		local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")
		buildCard(playerGui)

		Remotes.DoorbellPrompt.OnClientEvent:Connect(function(payload)
			if type(payload) ~= "table" or type(payload.type) ~= "string" then
				return
			end
			local name = payload.visitorName
			local userId = payload.visitorUserId
			local valid = type(name) == "string" and type(userId) == "number"
			if payload.type == "request" then
				if valid then showRequest(name, userId) end
			elseif payload.type == "admitted" then
				if valid then showAdmitted(name, userId) end
			elseif payload.type == "cancel" then
				hideCard()
			end
		end)
		local plots = workspace:WaitForChild("Plots", 30)
		if plots then
			for _, plot in plots:GetChildren() do
				task.spawn(hookBell, plot)
			end
		end
		log("ready")
	end)
end

return DoorbellController