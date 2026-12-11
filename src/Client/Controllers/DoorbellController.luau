-- DoorbellController.luau (StarterPlayerScripts.Client.Controllers.DoorbellController)
-- Purpose: the owner's doorbell card. Someone rings your closed shop's bell (DoorbellPrompt {type="request"}): a card slides in
-- from the LEFT side of the screen (Sean 2026-11-29: it used to sit top-centre and block the view) with the visitor's avatar,
-- "wants to visit your shop", a shrinking timer bar and two buttons: "✓ Let in" / "✕ No" (RequestDoorbellAnswer). It expires on its
-- own after 20 s (the server sweeps the request at the same time). Let them in and the card turns into "X is visiting" with a
-- "Send out" button (RequestKickVisitor) until the server sends cancel (they walked away, left, were sent out, or the shops reopened).
-- The visitor's side is just toasts (DoorbellService).
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes (DoorbellPrompt, RequestDoorbellAnswer, RequestKickVisitor), UiTheme.
-- The card is built here in code (no StarterGui template): one ScreenGui "Doorbell" in PlayerGui, walnut panel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local DoorbellController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local LOCAL_PLAYER = Players.LocalPlayer
local EXPIRY = 20 -- matches DoorbellService.PROMPT_EXPIRY; the card hides itself if the owner ignores it

local WALNUT = Color3.fromRGB(58, 38, 24)
local CREAM = Color3.fromRGB(255, 244, 222)
local GOLD = Color3.fromRGB(242, 193, 78)
local DIM = Color3.fromRGB(200, 182, 160)
local GREEN = Color3.fromRGB(88, 196, 120)
local CARD_W, CARD_H = 290, 132
local SHOWN_POS = UDim2.new(0, 14, 0.62, 0) -- left side; moved under the left HUD tiles when shown (placeUnderTiles)
local HIDDEN_POS = UDim2.new(0, -CARD_W - 40, 0.62, 0)

local card: Frame? = nil
local avatar: ImageLabel? = nil
local header: TextLabel? = nil
local title: TextLabel? = nil
local letIn: TextButton? = nil
local decline: TextButton? = nil
local sendOut: TextButton? = nil
local timerBar: Frame? = nil
local timerTween: Tween? = nil
local expireThread: thread? = nil
local visitorUserId: number? = nil
local mode: string? = nil -- "request" | "admitted"
local headshots: { [number]: string } = {}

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

-- Left side, just under the HUD's left tiles (the lowest of Inventory / Menu / Upgrades), so it never covers a button.
local function placeUnderTiles()
	local frame = card
	local hud = LOCAL_PLAYER.PlayerGui:FindFirstChild("HUD")
	if frame == nil or hud == nil then
		return
	end
	local lowest = 0
	for _, name in { "Inventory", "Menu", "Upgrades" } do
		for _, d in hud:GetDescendants() do
			if d:IsA("GuiButton") and d.Name == name and d.Visible and d.AbsolutePosition.X < 400 then
				lowest = math.max(lowest, d.AbsolutePosition.Y + d.AbsoluteSize.Y)
			end
		end
	end
	-- both in full-screen pixels: this ScreenGui ignores the top-bar inset; add it back if the HUD does not
	local inset = if hud:IsA("ScreenGui") and not hud.IgnoreGuiInset then GuiService:GetGuiInset().Y else 0
	if lowest > 0 then
		SHOWN_POS = UDim2.new(0, 14, 0, lowest + 12 + inset)
		HIDDEN_POS = UDim2.new(0, -CARD_W - 40, 0, lowest + 12 + inset)
	end
end

local function slide(show: boolean)
	local frame = card
	if frame == nil then
		return
	end
	placeUnderTiles()
	if show then
		if not frame.Visible then
			frame.Position = HIDDEN_POS
			frame.Visible = true
		end
		TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = SHOWN_POS }):Play()
	elseif frame.Visible then
		local out = TweenService:Create(frame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = HIDDEN_POS })
		out.Completed:Connect(function()
			if mode == nil then
				frame.Visible = false
			end
		end)
		out:Play()
	end
end

local function hideCard()
	stopTimer()
	visitorUserId = nil
	mode = nil
	slide(false)
end

local function setAvatar(userId: number)
	local image = avatar
	if image == nil then
		return
	end
	if headshots[userId] then
		image.Image = headshots[userId]
		return
	end
	image.Image = ""
	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			headshots[userId] = url
			if visitorUserId == userId and avatar then
				avatar.Image = url
			end
		end
	end)
end

-- The request card: avatar + name + timer bar + Let in / No.
local function showRequest(name: string, userId: number)
	stopTimer()
	mode = "request"
	visitorUserId = userId
	setAvatar(userId)
	header.Text = "🔔 DOORBELL"
	title.Text = `<b>{name}</b> wants to visit your shop`
	letIn.Visible = true
	decline.Visible = true
	sendOut.Visible = false
	timerBar.Visible = true
	timerBar.Size = UDim2.new(1, -24, 0, 4)
	timerTween = TweenService:Create(timerBar, TweenInfo.new(EXPIRY, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 4) })
	timerTween:Play()
	expireThread = task.delay(EXPIRY, hideCard)
	slide(true)
	log("request card shown for", name)
end

-- The visiting card: one Send out button, no timer (it stays until the server says the visit ended).
local function showAdmitted(name: string, userId: number)
	stopTimer()
	mode = "admitted"
	visitorUserId = userId
	setAvatar(userId)
	header.Text = "👋 VISITING"
	title.Text = `<b>{name}</b> is visiting your shop`
	letIn.Visible = false
	decline.Visible = false
	sendOut.Visible = true
	timerBar.Visible = false
	slide(true)
	log("visiting card shown for", name)
end

local function makeButton(parent: Instance, name: string, text: string, color: Color3, pos: UDim2, size: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = pos
	button.Size = size
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Text = text -- without this every button shows Roblox's default "Button"
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.TextColor3 = Color3.fromRGB(40, 26, 14)
	button.AutoButtonColor = true
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = button
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.fromRGB(40, 26, 14)
	s.Thickness = 1.5
	s.Transparency = 0.3
	s.Parent = button
	button.Parent = parent
	return button
end

local function buildCard(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Doorbell"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = HIDDEN_POS
	frame.Size = UDim2.fromOffset(CARD_W, CARD_H)
	frame.BackgroundColor3 = WALNUT
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2.5
	stroke.Transparency = 0.15
	stroke.Parent = frame
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 190, 180))
	shade.Parent = frame
	local scale = Instance.new("UIScale") -- smaller on phones
	scale.Parent = frame
	local function fit()
		local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(view.X / 1000, view.Y / 640), 0.62, 1)
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	card = frame

	local pic = Instance.new("ImageLabel")
	pic.Name = "Avatar"
	pic.Position = UDim2.fromOffset(12, 14)
	pic.Size = UDim2.fromOffset(52, 52)
	pic.BackgroundColor3 = Color3.fromRGB(63, 167, 255)
	pic.BorderSizePixel = 0
	pic.Parent = frame
	local picCorner = Instance.new("UICorner")
	picCorner.CornerRadius = UDim.new(1, 0)
	picCorner.Parent = pic
	local picStroke = Instance.new("UIStroke")
	picStroke.Color = GOLD
	picStroke.Thickness = 2
	picStroke.Parent = pic
	avatar = pic

	local head = Instance.new("TextLabel")
	head.Name = "Header"
	head.BackgroundTransparency = 1
	head.Position = UDim2.fromOffset(74, 12)
	head.Size = UDim2.new(1, -86, 0, 16)
	head.Font = Enum.Font.GothamBlack
	head.TextSize = 13
	head.TextColor3 = GOLD
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.Parent = frame
	header = head

	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(74, 30)
	label.Size = UDim2.new(1, -86, 0, 38)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 15
	label.TextColor3 = CREAM
	label.TextWrapped = true
	label.RichText = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = frame
	title = label

	letIn = makeButton(frame, "LetIn", "✓  Let in", GREEN, UDim2.fromOffset(12, 78), UDim2.new(0.5, -18, 0, 38))
	decline = makeButton(frame, "Decline", "✕  No", DIM, UDim2.new(0.5, 6, 0, 78), UDim2.new(0.5, -18, 0, 38))
	sendOut = makeButton(frame, "SendOut", "Send out", UiTheme.Coral, UDim2.fromOffset(12, 78), UDim2.new(1, -24, 0, 38))

	local bar = Instance.new("Frame")
	bar.Name = "Timer"
	bar.Position = UDim2.new(0, 12, 1, -10)
	bar.Size = UDim2.new(1, -24, 0, 4)
	bar.BackgroundColor3 = GOLD
	bar.BorderSizePixel = 0
	bar.Parent = frame
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = bar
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
		-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in; keep retrying.
		local plots = workspace:WaitForChild("Plots", 30)
		while not plots do
			task.wait(5)
			plots = workspace:WaitForChild("Plots", 30)
		end
		for _, plot in plots:GetChildren() do
			task.spawn(hookBell, plot)
		end
		log("ready")
	end)
end

return DoorbellController
