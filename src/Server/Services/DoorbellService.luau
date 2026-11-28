-- DoorbellService.luau (ServerScriptService.Server.Services.DoorbellService)
-- Purpose: the doorbell for closed shops: a visitor who wants in rings from the street (RequestDoorbell); the owner
-- gets a prompt card (DoorbellPrompt: let them in / decline) that expires on its own. Let in: the visitor is teleported
-- to the door and put in that shop's guest collision group (Lib/AccessGroups), so they pass ONLY that shop's shutter
-- while they stay near it; walk 60+ studs away, respawn, leave, get kicked (RequestKickVisitor) or the shops reopen, and
-- their normal group is back. Server-only: nothing is saved, access ends with the server.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes (RequestDoorbell, RequestDoorbellAnswer, RequestKickVisitor,
-- DoorbellPrompt, Notify), Lib.AccessGroups, Lib.Validate, Workspace attribute ShopOpen, Workspace.Plots
-- (plot attribute OwnerUserId), plot CustomerPath.Door / Approach.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local AccessGroups = require(script.Parent.Parent.Lib.AccessGroups)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DoorbellService = {}
local DEBUG = true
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
}
local grants: { [Player]: Grant } = {} -- one per visitor
local pending: { [Player]: { visitor: Player, visitorUserId: number, expiresAt: number } } = {} -- keyed by the owner
local lastRing: { [Player]: { [number]: number } } = {} -- visitor -> ownerUserId -> clock

local function notify(player: Player, text: string)
	Remotes.Notify:FireClient(player, "Info", text)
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
	}
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Sit then
		humanoid.Sit = false
	end
	character:PivotTo(CFrame.lookAt(info.outside + LIFT, info.center))
	setGroup(character, grant.group)
	grant.partConn = character.DescendantAdded:Connect(function(part)
		if grants[visitor] == grant and part:IsA("BasePart") then
			part.CollisionGroup = grant.group
		end
	end)
	grants[visitor] = grant
	notify(owner, "You let " .. visitor.DisplayName .. " in. The doorbell card can send them out while they visit.")
	notify(visitor, owner.DisplayName .. " let you in! Walk through the door; walking away ends the visit.")
	Remotes.DoorbellPrompt:FireClient(owner, { type = "admitted", visitorName = visitor.DisplayName, visitorUserId = visitor.UserId })
	log.info(visitor.Name, "admitted to", plot.Name)
end

function DoorbellService.Init(_services)
	log.info("Init")
end

function DoorbellService.Start()
	-- A visitor rings a closed shop's doorbell.
	Remotes.RequestDoorbell.OnServerEvent:Connect(function(visitor, ownerUserId)
		if not Validate.rateLimit(visitor, "RequestDoorbell", 2) or not Validate.isInteger(ownerUserId) then
			return
		end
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
		log.info(visitor.Name, "rang", plot.Name)
	end)

	-- The owner answers the card: let them in or decline.
	Remotes.RequestDoorbellAnswer.OnServerEvent:Connect(function(owner, visitorUserId, accept)
		if not Validate.rateLimit(owner, "RequestDoorbellAnswer", 1) or not Validate.isInteger(visitorUserId) or type(accept) ~= "boolean" then
			return
		end
		local request = pending[owner]
		if request == nil or request.visitorUserId ~= visitorUserId then
			return -- stale, or not theirs to answer
		end
		pending[owner] = nil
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
			notify(visitor, owner.DisplayName .. " can't let you in right now.")
			log.info(owner.Name, "declined", visitor.Name)
		end
	end)

	-- The owner sends a visiting guest back out.
	Remotes.RequestKickVisitor.OnServerEvent:Connect(function(owner, visitorUserId)
		if not Validate.rateLimit(owner, "RequestKickVisitor", 1) or not Validate.isInteger(visitorUserId) then
			return
		end
		local visitor = Players:GetPlayerByUserId(visitorUserId)
		local grant = visitor and grants[visitor]
		if grant == nil or grant.plot:GetAttribute("OwnerUserId") ~= owner.UserId then
			return
		end
		revoke(grant, true)
		notify(visitor, owner.DisplayName .. " asked you to leave their shop.")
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
				elseif (root.Position - grant.doorCenter).Magnitude > LEAVE_DISTANCE then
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