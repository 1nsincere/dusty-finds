-- VisitController.luau (StarterPlayerScripts.Client.Controllers.VisitController)
-- Purpose: the 👥 Visit window: one row per player on the server (you first, "Go home"); tapping Visit asks the
-- server (RequestVisit) to put you at that shop's door. Live while open: rows update as players join/leave.
-- At night (shops closed, Workspace attribute ShopOpen) other shops' rows show a Doorbell button instead
-- (RequestDoorbell; the owner answers on their DoorbellController card, DoorbellService lets you in).
-- Owner: Dev 3 (Sean). Depends on: Shared.Remotes (RequestVisit, RequestDoorbell), UiTheme, Workspace.Plots (OwnerUserId attribute),
-- StarterGui.Visit (Window.{Title,CloseButton,InviteButton,List,Empty}, RowTemplate → Name, Info, VisitButton), HUD.TopRight.Visit,
-- and the other window controllers (Inventory/Shop/Settings/Collection close when Visit opens).
-- Also hides Counter.LikePrompt where a like cannot work (own shop, empty plot, liked today; ClientState "likes").
-- Window.InviteButton opens Roblox's friend invite popup (SocialService:PromptGameInvite, client only).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time

local VisitController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local LOCAL_PLAYER = Players.LocalPlayer
local TAP_COOLDOWN = 1.2 -- the server allows 1 visit per second; a bit more so a double tap never gets dropped

local others = nil
local visitGui: ScreenGui? = nil
local lastTap = 0

local function log(...)
	if DEBUG then
		print("[VisitController]", ...)
	end
end

local function plotNameOf(userId: number): string?
	local plots = workspace:FindFirstChild("Plots")
	if plots == nil then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == userId then
			return plot.Name
		end
	end
	return nil
end

local function requestVisit(userId: number)
	local now = os.clock()
	if now - lastTap < TAP_COOLDOWN then
		return
	end
	lastTap = now
	Remotes.RequestVisit:FireServer(userId)
	log("asked to visit", userId)
	VisitController.Close() -- you want to see where you landed; the server's toast confirms it
end

-- Shops are closed at night: the row's button rings the owner's doorbell instead (RequestDoorbell; the owner's
-- DoorbellController card lets you in, and the server walks you to that shop's door).
local function requestDoorbell(userId: number)
	local now = os.clock()
	if now - lastTap < TAP_COOLDOWN then
		return
	end
	lastTap = now
	Remotes.RequestDoorbell:FireServer(userId)
	log("rang the doorbell of", userId)
	VisitController.Close() -- wait at the door; the owner's answer arrives as a toast
end

-- Rebuilds every row. Cheap: at most ~6 players per server (one per plot).
local function drawList()
	local gui = visitGui
	if gui == nil then
		return
	end
	local shopsClosed = workspace:GetAttribute("ShopOpen") ~= true -- night: other shops' rows ring instead
	local window = gui.Window
	local list = window.List
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		if a == LOCAL_PLAYER or b == LOCAL_PLAYER then
			return a == LOCAL_PLAYER -- you first
		end
		return a.DisplayName:lower() < b.DisplayName:lower()
	end)

	local otherCount = 0
	for index, player in players do
		local isMe = player == LOCAL_PLAYER
		local plotName = plotNameOf(player.UserId)
		local row = gui.RowTemplate:Clone()
		row.Name = "Row_" .. player.UserId
		row.LayoutOrder = index
		local nameLabel = row:FindFirstChild("Name") :: TextLabel
		nameLabel.Text = if isMe then "🏠 Your shop" else player.DisplayName
		row.Info.Text = if plotName then (plotName:gsub("^Plot(%d+)$", "Plot %1")) else "Setting up shop…"
		local button = row.VisitButton
		-- Night: the shops are closed, so another shop's row rings their doorbell instead (the owner decides).
		local doorbell = (not isMe) and shopsClosed
		button.Text = if isMe then "Go home" elseif doorbell then "Doorbell" else "Visit"
		button.BackgroundColor3 = if isMe then UiTheme.Coral elseif doorbell then UiTheme.Golden else UiTheme.Teal
		button.Active = plotName ~= nil
		button.AutoButtonColor = plotName ~= nil
		if plotName == nil then
			button.BackgroundColor3 = UiTheme.Disabled
		end
		button.Activated:Connect(function()
			if plotName ~= nil then
				if doorbell then
					requestDoorbell(player.UserId)
				else
					requestVisit(player.UserId)
				end
			end
		end)
		row.Visible = true
		row.Parent = list
		if not isMe then
			otherCount += 1
		end
	end
	window.Empty.Visible = otherCount == 0
end

function VisitController.IsOpen(): boolean
	return visitGui ~= nil and visitGui.Window.Visible
end

function VisitController.Close()
	if visitGui and visitGui.Window.Visible then
		visitGui.Window.Visible = false
		log("closed")
	end
end

function VisitController.Open()
	if visitGui == nil then
		return
	end
	local discovery = others and others.DiscoveryController
	if discovery and discovery.IsOpen and discovery.IsOpen() then
		return -- finish the reveal first
	end
	OneWindow.CloseOthers(others, VisitController) -- one window at a time
	drawList()
	visitGui.Window.Visible = true
	log("opened")
end

-- One window at a time: if any other window opens, Visit steps aside (no changes needed in those controllers).
local function closeWhenOtherOpens(playerGui: Instance)
	local paths = {
		{ "Inventory", "Window" },
		{ "Supply", "Window" },
		{ "Upgrades", "Window" },
		{ "Settings", "Window" },
		{ "Collection", "Book" },
		{ "Discovery", "Card" },
	}
	for _, path in paths do
		local screen = playerGui:FindFirstChild(path[1])
		local window = screen and screen:FindFirstChild(path[2])
		if window and window:IsA("GuiObject") then
			window:GetPropertyChangedSignal("Visible"):Connect(function()
				if window.Visible then
					VisitController.Close()
				end
			end)
		end
	end
end

-- ===== Invite friends =====
-- Roblox's own invite popup (SocialService). Client only: Roblox sends the invites, nothing for our server to check.

local INVITE_COOLDOWN = 2
local lastInvite = 0

local function toast(text: string)
	local hud = others and others.HudController
	if hud and hud.Notify then
		hud.Notify("Info", text)
	end
end

local function inviteFriends()
	local now = os.clock()
	if now - lastInvite < INVITE_COOLDOWN then
		return
	end
	lastInvite = now
	-- CanSendGameInviteAsync asks Roblox's servers, so it can fail or be slow: pcall it.
	local ok, canSend = pcall(SocialService.CanSendGameInviteAsync, SocialService, LOCAL_PLAYER)
	if not ok then
		log("invite check failed:", canSend)
		toast("Couldn't open invites right now. Try again soon.")
		return
	end
	if not canSend then
		toast("Invites aren't available for your account.")
		return
	end
	local shown, err = pcall(SocialService.PromptGameInvite, SocialService, LOCAL_PLAYER)
	if shown then
		log("invite popup opened")
	else
		log("invite popup failed:", err)
		toast("Couldn't open invites right now. Try again soon.")
	end
end

-- ===== Like prompts =====
-- The server decides every like; this only hides Counter.LikePrompt where it can't work: my own shop, empty plots,
-- and shops I already liked today (likes.givenToday, keyed by the owner's UserId as a string, for likes.day).
-- The server never changes Enabled on LikePrompt, so the client is free to switch it.

local likePrompts: { [Instance]: ProximityPrompt } = {}

local function canLike(plot: Instance): boolean
	local ownerId = plot:GetAttribute("OwnerUserId")
	if type(ownerId) ~= "number" or ownerId == LOCAL_PLAYER.UserId then
		return false
	end
	local likes = ClientState.Get("likes")
	if type(likes) ~= "table" or likes.day ~= os.time() // 86400 then
		return true -- nothing liked today (a new UTC day resets the list on the server too)
	end
	return not (type(likes.givenToday) == "table" and likes.givenToday[tostring(ownerId)] == true)
end

local function refreshAllLikePrompts()
	for plot, prompt in likePrompts do
		prompt.Enabled = canLike(plot)
	end
end

local function watchLikePrompt(plot: Instance)
	local counter = plot:WaitForChild("Counter", 10)
	local prompt = counter and counter:WaitForChild("LikePrompt", 10)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	likePrompts[plot] = prompt
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		prompt.Enabled = canLike(plot)
	end)
	prompt.Enabled = canLike(plot)
end

function VisitController.Init(otherControllers)
	others = otherControllers
	log("Init")
end

function VisitController.Start()
	log("Start")
	task.spawn(function()
		local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")
		visitGui = playerGui:WaitForChild("Visit", 10) :: ScreenGui?
		if visitGui == nil then
			warn("[VisitController] PlayerGui.Visit not found: is StarterGui.Visit missing?")
			return
		end
		visitGui.Window.CloseButton.Activated:Connect(VisitController.Close)
		local inviteButton = visitGui.Window:FindFirstChild("InviteButton")
		if inviteButton then
			inviteButton.BackgroundColor3 = UiTheme.Teal
			inviteButton.Activated:Connect(inviteFriends)
		end

		-- Live list while open: players joining/leaving and plots being assigned.
		local function redrawIfOpen()
			if VisitController.IsOpen() then
				drawList()
			end
		end
		Players.PlayerAdded:Connect(redrawIfOpen)
		Players.PlayerRemoving:Connect(function()
			task.defer(redrawIfOpen) -- after the player is really gone from GetPlayers()
		end)
		-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in; keep retrying.
		local plots = workspace:WaitForChild("Plots", 10)
		while not plots do
			task.wait(5)
			plots = workspace:WaitForChild("Plots", 10)
		end
		for _, plot in plots:GetChildren() do
			plot:GetAttributeChangedSignal("OwnerUserId"):Connect(redrawIfOpen)
			task.spawn(watchLikePrompt, plot)
		end
		ClientState.OnChanged("likes", refreshAllLikePrompts)
		workspace:GetAttributeChangedSignal("ShopOpen"):Connect(redrawIfOpen) -- day / night flips the Visit / Doorbell buttons

		local hud = playerGui:WaitForChild("HUD", 10)
		local hudButton = hud and hud:FindFirstChild("TopRight") and hud.TopRight:FindFirstChild("Visit")
		if hudButton then
			hudButton.Activated:Connect(function()
				if VisitController.IsOpen() then
					VisitController.Close()
				else
					VisitController.Open()
				end
			end)
		else
			warn("[VisitController] HUD.TopRight.Visit not found")
		end
		closeWhenOtherOpens(playerGui)
		log("ready")
	end)
end

return VisitController
