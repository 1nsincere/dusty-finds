-- DoorbellService.luau (ServerScriptService.Server.Services.DoorbellService)
-- Purpose: the doorbell for closed shops: a visitor who wants in rings from the street (RequestDoorbell); the owner
-- gets a prompt card (DoorbellPrompt: let them in / decline) that expires on its own. Let in: the visitor is teleported
-- to the door and put in that shop's guest collision group (Lib/AccessGroups), so they pass ONLY that shop's shutter
-- while they stay near it; walk 60+ studs away, respawn, leave, get kicked (RequestKickVisitor) or the shops reopen, and
-- their normal group is back. If the owner leaves while a guest is inside, the guest is walked out (docs/34 B2-1). Server-only: nothing is saved, access ends with the server.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes (RequestDoorbell, RequestDoorbellAnswer, RequestKickVisitor,
-- DoorbellPrompt, Notify), Lib.AccessGroups, Lib.Validate, Workspace attribute ShopOpen, Workspace.Plots
-- (plot attribute OwnerUserId), plot CustomerPath.Door / Approach.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MovementTelemetry = require(script.Parent.Parent.Lib.MovementTelemetry)
local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local AccessGroups = require(script.Parent.Parent.Lib.AccessGroups)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DoorbellService = {}
local HoursService = nil
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("DoorbellService", DEBUG)

local RING_COOLDOWN = 30 -- the same visitor ringing the same shop
local PROMPT_EXPIRY = 20 -- the owner's card auto-expires, unanswered
local LEAVE_DISTANCE = 60 -- studs from the door: walking farther ends the visit
local SWEEP_EVERY = 1 -- sweep period (checks distance / expiry, like RobberService's PLAN_EVERY)
local LIFT = Vector3.new(0, 3, 0) -- stand above the ground, not inside it

type Grant = {
	player: Player,
	plot: Model,
	group: string, -- ShopGuestN: passes only this shop's shutter
	originalGroup: string, -- the visitor's real group, put back when the visit ends
	character: Model,
	partConn: RBXScriptConnection?, -- new body parts keep the guest group while granted
	doorCenter: Vector3, -- for the distance check
	doorOutside: Vector3, -- where they are teleported to / where a kick sends them
	ownerUserId: any, -- the plot's OwnerUserId when they were let in; a change (the owner left) ends the visit
}
local grants: { [Player]: Grant } = {} -- one per visitor
local pending: { [Player]: { visitor: Player, visitorUserId: number, expiresAt: number } } = {} -- keyed by the owner
local lastRing: { [Player]: { [number]: number } } = {} -- visitor -> ownerUserId -> clock

local function notify(player: Player, text: string, kind: string?) -- kind: Config/Notifications (docs/19)
	Remotes.Notify:FireClient(player, kind or "Info", text)
end

-- The plot this userId owns (attribute OwnerUserId, like VipLoungeService.ownedPlotIndex).
local function plotOf(ownerUserId: number): (Model?, number?)
	local plots = Workspace:FindFirstChild("Plots")
	if plots == nil then
		return nil, nil
	end
	for k = 1, AccessGroups.PLOT_COUNT do
		local plot = plots:FindFirstChild("Plot" .. k)
		if plot and plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == ownerUserId then
			return plot, k
		end
	end
	return nil, nil
end

-- Where the shop's door is: a point just outside it (approach side) and the door's centre (from CustomerPath, like
-- HoursService.doorGeometry).
local function doorInfo(plot: Model): { outside: Vector3, center: Vector3 }?
	local path = plot:FindFirstChild("CustomerPath")
	local door = path and path:FindFirstChild("Door")
	local approach = path and path:FindFirstChild("Approach")
	if not (door and approach and door:IsA("BasePart") and approach:IsA("BasePart")) then
		return nil
	end
	local dir = (approach.Position - door.Position) * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.01 then
		return nil
	end
	return { outside = door.Position + dir.Unit * 3, center = door.Position }
end

local function setGroup(character: Model, group: string)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = group
		end
	end
end

-- True once the shop a guest was let into has a different owner than when they came in (the owner left, or the plot was
-- claimed by someone else). The sweep then walks the guest out (docs/34 B2-1). Pure, so Tests/DoorbellCheck can call it.
function DoorbellService.OwnerChanged(grant: { plot: Instance, ownerUserId: any }): boolean
	return grant.plot:GetAttribute("OwnerUserId") ~= grant.ownerUserId
end

-- End a visit: disconnect, put the visitor's normal group back, forget the grant, and close the owner's card.
-- teleportOut also walks them out (a kick).
local function revoke(grant: Grant, teleportOut: boolean)
	if grants[grant.player] == grant then
		grants[grant.player] = nil
	end
	if grant.partConn then
		grant.partConn:Disconnect()
	end
	local owner = Players:GetPlayerByUserId(grant.plot:GetAttribute("OwnerUserId") or 0)
	if owner then
		Remotes.DoorbellPrompt:FireClient(owner, { type = "cancel" })
	end
	local character = grant.player.Character
	if character and character.Parent then
		setGroup(character, grant.originalGroup)
		if teleportOut then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Sit then
				humanoid.Sit = false
			end
			MovementTelemetry.MarkDestination(character, grant.doorOutside + LIFT)
			character:PivotTo(CFrame.lookAt(grant.doorOutside + LIFT, grant.doorCenter))
		end
	end
end

-- The owner said yes: teleport the visitor to the door and let them through that one shutter.
local function admit(visitor: Player, plot: Model, plotIndex: number, owner: Player, info: { outside: Vector3, center: Vector3 })
	local character = visitor.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil then
		notify(owner, visitor.DisplayName .. " left before you answered.")
		return
	end
	local old = grants[visitor] -- ringing a second shop ends the first visit
	if old then
		revoke(old, false)
	end
	local grant: Grant = {
		player = visitor,
		plot = plot,
		group = AccessGroups.guestGroup(plotIndex),
		originalGroup = root.CollisionGroup,
		character = character,
		doorCenter = info.center,
		doorOutside = info.outside,
		ownerUserId = plot:GetAttribute("OwnerUserId"),
	}
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Sit then
		humanoid.Sit = false
	end
	MovementTelemetry.MarkDestination(character, info.outside + LIFT)
		character:PivotTo(CFrame.lookAt(info.outside + LIFT, info.center))
	setGroup(character, grant.group)
	grant.partConn = character.DescendantAdded:Connect(function(part)
		if grants[visitor] == grant and part:IsA("BasePart") then
			part.CollisionGroup = grant.group
		end
	end)
	grants[visitor] = grant
	notify(owner, "You let " .. visitor.DisplayName .. " in. The doorbell card can send them out while they visit.")
	notify(visitor, owner.DisplayName .. " let you in! Walk through the door; walking away ends the visit.", "Good")
	Remotes.DoorbellPrompt:FireClient(owner, { type = "admitted", visitorName = visitor.DisplayName, visitorUserId = visitor.UserId })
	log.info(visitor.Name, "admitted to", plot.Name)
end

-- ===== The doorbell on each shop (Sean, 2026-11-29) =====
-- A small brass plate with a red button on the street side of every shop, beside the shutter. Built here in code (Ace's
-- facade art is never edited). Its ProximityPrompt "Ring" works only while the shops are closed; pressing it does the same
-- as the Visit window's Doorbell button. Each ring sets the attribute RangAt on the button so clients play the chime there
-- (SoundController, so the player's Sound effects switch is respected). The owner's client hides the prompt on their own shop.
local BELL = {
	side = -7.9, -- studs from the door centre, sideways: on the wall just past the door frame, the side away from the sign stand
	height = 4.8, -- above the floor top
	out = 1.0, -- fallback distance in front of the door line if no wall is found (the shutter's street face is at ~0.75)
	promptDistance = 8,
	serverDistance = 14, -- the server's own distance check (a bit more than the prompt, for lag)
}
local bells: { [Model]: BasePart } = {} -- plot -> its button

-- The shared ring (Visit window button or the doorbell on the shop). Returns nothing; tells the visitor what happened.
local function ring(visitor: Player, ownerUserId: number)
	do
		if Workspace:GetAttribute("ShopOpen") == true then
			notify(visitor, "The shops are open right now — just walk in!")
			return
		end
		if ownerUserId == visitor.UserId then
			notify(visitor, "That's your own shop — you can always get in.")
			return
		end
		local owner = Players:GetPlayerByUserId(ownerUserId)
		if owner == nil then
			notify(visitor, "That shopkeeper has left the server.")
			return
		end
		local nowClock = os.clock()
		local last = lastRing[visitor] and lastRing[visitor][ownerUserId]
		if last and nowClock - last < RING_COOLDOWN then
			notify(visitor, "You already rang " .. owner.DisplayName .. "'s doorbell — give them a moment.")
			return
		end
		local grant = grants[visitor]
		if grant and grant.plot:GetAttribute("OwnerUserId") == ownerUserId then
			notify(visitor, "You are already welcome at " .. owner.DisplayName .. "'s shop — walk through the door.")
			return
		end
		local plot, plotIndex = plotOf(ownerUserId)
		local info = plot and doorInfo(plot)
		if plot == nil or info == nil or visitor.Character == nil or visitor.Character:FindFirstChild("HumanoidRootPart") == nil then
			return
		end
		lastRing[visitor] = lastRing[visitor] or {}
		lastRing[visitor][ownerUserId] = nowClock
		pending[owner] = { visitor = visitor, visitorUserId = visitor.UserId, expiresAt = nowClock + PROMPT_EXPIRY }
		Remotes.DoorbellPrompt:FireClient(owner, { type = "request", visitorName = visitor.DisplayName, visitorUserId = visitor.UserId })
		notify(visitor, "You rang " .. owner.DisplayName .. "'s doorbell. They have a moment to answer.")
		local button = bells[plot]
		if button then
			button:SetAttribute("RangAt", Workspace:GetServerTimeNow()) -- clients nearby play the chime
		end
		log.info(visitor.Name, "rang", plot.Name)
	end
end

-- Builds (or rebuilds) the doorbell beside one shop's door. Its look: a brass plate, a red push button and a tiny
-- "🔔" sign, all anchored and not solid.
local function buildBell(plot: Model)
	local floor = plot:FindFirstChild("Floor")
	local path = plot:FindFirstChild("CustomerPath")
	local door = path and path:FindFirstChild("Door")
	local approach = path and path:FindFirstChild("Approach")
	if not (floor and floor:IsA("BasePart") and door and door:IsA("BasePart") and approach and approach:IsA("BasePart")) then
		return
	end
	local old = plot:FindFirstChild("Doorbell")
	if old then
		old:Destroy()
	end
	local outDir = ((approach.Position - door.Position) * Vector3.new(1, 0, 1)).Unit
	local sideDir = outDir:Cross(Vector3.yAxis) -- along the shop front
	local floorTop = floor.Position.Y + floor.Size.Y / 2
	local spot = door.Position * Vector3.new(1, 0, 1) + sideDir * BELL.side + outDir * BELL.out + Vector3.new(0, floorTop + BELL.height, 0)
	-- sit flat on whatever wall / door frame is there: look from the street back at the shop
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	local from = spot + outDir * 6
	local hit = Workspace:Raycast(from, -outDir * 10, params)
	if hit and hit.Instance.Transparency < 0.9 then
		spot = hit.Position + outDir * 0.08
	end
	local facing = CFrame.lookAt(spot, spot + outDir) -- front (-Z) faces the street

	local model = Instance.new("Model")
	model.Name = "Doorbell"
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = facing * offset
		part.Color = color
		part.Material = material
		if shape then
			part.Shape = shape
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end
	local plate = piece("Plate", Vector3.new(0.9, 1.3, 0.15), CFrame.identity, Color3.fromRGB(201, 155, 74), Enum.Material.Metal)
	-- a cylinder's round faces are on its X axis: turn it so they face the street
	local button = piece("Button", Vector3.new(0.18, 0.5, 0.5), CFrame.new(0, -0.15, -0.12) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(205, 52, 52), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	plate.CanQuery = false
	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Front
	sign.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.PixelsPerStud = 60
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 0.4)
	icon.Text = "🔔"
	icon.TextScaled = true
	icon.Parent = sign
	sign.Parent = plate

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RingPrompt"
	prompt.ActionText = "Ring doorbell"
	prompt.ObjectText = "Closed shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = BELL.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = button
	prompt.Triggered:Connect(function(visitor)
		local ownerUserId = plot:GetAttribute("OwnerUserId")
		local character = visitor.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if type(ownerUserId) ~= "number" or root == nil or (root.Position - button.Position).Magnitude > BELL.serverDistance then
			return
		end
		if not Validate.rateLimit(visitor, "RequestDoorbell", 2) then
			return
		end
		ring(visitor, ownerUserId)
	end)
	model.PrimaryPart = plate
	model.Parent = plot
	bells[plot] = button
end

-- The prompt is on only at night and only on a shop someone owns (the owner's client hides it on their own shop).
local function refreshBells()
	local closed = Workspace:GetAttribute("ShopOpen") ~= true
	for plot, button in bells do
		local prompt = button:FindFirstChild("RingPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			local ownerUserId = plot:GetAttribute("OwnerUserId")
			local owner = if type(ownerUserId) == "number" then Players:GetPlayerByUserId(ownerUserId) else nil
			prompt.Enabled = closed and owner ~= nil
			prompt.ObjectText = if owner then owner.DisplayName .. "'s shop" else "Empty shop"
		end
	end
end

-- Testing (DevTools `guest`, Studio only): lets `visitor` into shop N as if its owner said yes (messages go to the visitor).
function DoorbellService.DebugAdmit(visitor: Player, plotIndex: number): boolean
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot" .. plotIndex)
	local info = plot and doorInfo(plot)
	if not (plot and plot:IsA("Model") and info) then
		return false
	end
	admit(visitor, plot, plotIndex, visitor, info)
	return true
end

-- True while this player is a doorbell guest of this shop (the owner let them in). HoursService's night sweep leaves them inside.
function DoorbellService.IsGuest(player: Player, plot: Instance): boolean
	local grant = grants[player]
	return grant ~= nil and grant.plot == plot
end

function DoorbellService.Init(services)
	HoursService = services.HoursService -- IsInsideShop: a guest deep inside (upstairs, back room) is still visiting
	log.info("Init")
end

function DoorbellService.Start()
	-- The doorbells on the shops
	local plots = Workspace:FindFirstChild("Plots")
	if plots then
		for k = 1, AccessGroups.PLOT_COUNT do
			local plot = plots:FindFirstChild("Plot" .. k)
			if plot and plot:IsA("Model") then
				buildBell(plot)
				plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refreshBells)
			end
		end
	end
	refreshBells()
	Workspace:GetAttributeChangedSignal("ShopOpen"):Connect(refreshBells)
	Players.PlayerAdded:Connect(refreshBells)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshBells)
	end)

	-- A visitor rings a closed shop's doorbell from the Visit window.
	Remotes.RequestDoorbell.OnServerEvent:Connect(function(visitor, ownerUserId, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(ownerUserId, 1, 9007199254740991)
		if not RemoteGuard.allow(visitor, "RequestDoorbell", 2, valid) then
			return
		end
		ring(visitor, ownerUserId)
	end)

	-- The owner answers the card: let them in or decline.
	Remotes.RequestDoorbellAnswer.OnServerEvent:Connect(function(owner, visitorUserId, accept, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(visitorUserId, 1, 9007199254740991) and visitorUserId ~= owner.UserId and type(accept) == "boolean"
		if not RemoteGuard.allow(owner, "RequestDoorbellAnswer", 1, valid) then
			return
		end
		local request = pending[owner]
		if request == nil or request.visitorUserId ~= visitorUserId then
			return -- stale, or not theirs to answer
		end
		pending[owner] = nil
		if os.clock() >= request.expiresAt then
			Remotes.DoorbellPrompt:FireClient(owner, { type = "cancel" })
			if request.visitor.Parent then
				notify(request.visitor, "No answer at the door. Try again later.")
			end
			return
		end
		local visitor = Players:GetPlayerByUserId(visitorUserId)
		if visitor == nil then
			notify(owner, "They left before you answered.")
			return
		end
		if accept then
			local plot, plotIndex = plotOf(owner.UserId)
			local info = plot and doorInfo(plot)
			if plot and info then
				admit(visitor, plot, plotIndex, owner, info)
			end
		else
			Remotes.DoorbellPrompt:FireClient(owner, { type = "cancel" })
			notify(visitor, owner.DisplayName .. " can't let you in right now.", "Problem")
			log.info(owner.Name, "declined", visitor.Name)
		end
	end)

	-- The owner sends a visiting guest back out.
	Remotes.RequestKickVisitor.OnServerEvent:Connect(function(owner, visitorUserId, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(visitorUserId, 1, 9007199254740991) and visitorUserId ~= owner.UserId
		if not RemoteGuard.allow(owner, "RequestKickVisitor", 1, valid) then
			return
		end
		local visitor = Players:GetPlayerByUserId(visitorUserId)
		local grant = visitor and grants[visitor]
		if grant == nil or grant.plot:GetAttribute("OwnerUserId") ~= owner.UserId then
			return
		end
		revoke(grant, true)
		notify(visitor, owner.DisplayName .. " asked you to leave their shop.", "Problem")
		notify(owner, "You sent " .. visitor.DisplayName .. " out.")
		log.info(owner.Name, "kicked", visitor.Name, "from", grant.plot.Name)
	end)

	-- Clean up when anyone leaves.
	Players.PlayerRemoving:Connect(function(player)
		local grant = grants[player]
		if grant then
			revoke(grant, false)
		end
		pending[player] = nil -- their own unanswered card
		for owner, request in pending do
			if request.visitor == player then
				pending[owner] = nil
				Remotes.DoorbellPrompt:FireClient(owner, { type = "cancel" })
			end
		end
		lastRing[player] = nil
	end)

	-- The sweep (like RobberService's PLAN_EVERY): expire unanswered cards, end visits that walked away, respawned
	-- or left, and restore everyone when the shops reopen (the shutters are up for everyone then anyway).
	task.spawn(function()
		while true do
			task.wait(SWEEP_EVERY)
			local nowClock = os.clock()
			for owner, request in pending do
				if nowClock >= request.expiresAt or request.visitor.Parent == nil then
					pending[owner] = nil
					Remotes.DoorbellPrompt:FireClient(owner, { type = "cancel" })
					if request.visitor.Parent then
						notify(request.visitor, "No answer at the door. Try again later.")
				end
			end
			end
			local shopsOpen = Workspace:GetAttribute("ShopOpen") == true
			for visitor, grant in grants do
				local character = visitor.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if shopsOpen or visitor.Parent == nil or character ~= grant.character or root == nil then
					revoke(grant, false)
				elseif DoorbellService.OwnerChanged(grant) then
					-- the owner left (or the plot changed hands): walk the guest out instead of leaving them in an empty shop
					revoke(grant, true)
					notify(visitor, "The shop's owner left, so you were walked back outside.")
					log.info(visitor.Name, "walked out of", grant.plot.Name, ": owner left")
				elseif (root.Position - grant.doorCenter).Magnitude > LEAVE_DISTANCE
					and not (HoursService and HoursService.IsInsideShop(grant.plot, root.Position)) then -- upstairs / back rooms are farther than 60 studs
					revoke(grant, false) -- walked away: their normal group is back
				elseif root.CollisionGroup ~= grant.group then
					setGroup(character, grant.group) -- another service reset it (e.g. a VIP refresh); they are still near
				end
			end
		end
	end)
	log.info("Start")
end

return DoorbellService
