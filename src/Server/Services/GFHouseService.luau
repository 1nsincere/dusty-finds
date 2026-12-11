-- GFHouseService.luau (ServerScriptService.Server.Services.GFHouseService)
-- Purpose: ShinShin's House (Workspace.TownT2.Phase7.DistrictG.GFHouse): a private two-story house whose front door
-- only opens for its owners (OWNER_IDS: ShinShin 12000157673 and Ace 2515374038). The owner can use the "Invite guests" prompt on the door frame to
-- let everyone knock-and-enter for a short window. Nobody else gets in (friendly toast, never a pay prompt).
-- How: two collision groups. The door part is in group GFDoor; admitted characters are in group GFMember; those two
-- groups do not collide, everything else collides as normal. Admitted players (owners included) keep it only while near the house;
-- their normal group (VIP / shop owner / Default via AccessGroups.characterGroup) is restored when they walk away.
-- The lot's front gate (GFHouse.Grounds.Gate, built 2026-12-04) uses the same tags and group: its leaves and blocker are
-- in GFDoor, its Knock prompt is tagged GFDoorPrompt and its Invite prompt GFInvitePrompt. The fence has an invisible
-- 20-stud blocker so nobody jumps over it.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local AccessGroups = require(script.Parent.Parent.Lib.AccessGroups)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local GFHouseService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("GFHouseService", DEBUG)

-- Who may always enter (and send invites): ShinShin, and Ace (2026-12-04: "make me able to enter too just like shinshin").
local OWNER_IDS = {
	[12000157673] = true, -- ShinShin
	[2515374038] = true, -- Ace
}
local HOUSE_NAME = "ShinShin's House"
local DOOR_TAG, DOOR_PROMPT_TAG, INVITE_PROMPT_TAG = "GFDoor", "GFDoorPrompt", "GFInvitePrompt"
local DOOR_GROUP, MEMBER_GROUP = "GFDoor", "GFMember"
local INVITE_WINDOW = 60 -- seconds guests may knock and enter after the owner invites
local NEAR_RADIUS = 90 -- studs: admitted players keep door access while this close (the front gate is ~56 from the door)

-- state
local invitedUntil = 0 -- os.clock timestamp of the open invite window
local admitted: { [Player]: true } = {}
local lastToast: { [Player]: number } = {}

local function getHouse(): Model?
	return Workspace:FindFirstChild("TownT2")
		and Workspace.TownT2:FindFirstChild("Phase7")
		and Workspace.TownT2.Phase7:FindFirstChild("DistrictG")
		and Workspace.TownT2.Phase7.DistrictG:FindFirstChild("GFHouse")
end

local function getDoor(): BasePart?
	local house = getHouse()
	return house and house:FindFirstChild("GF_Door")
end

-- Same VIP / shop-owner logic as VipLoungeService, so restoring never strips anyone of their own access.
local function isVip(player: Player): boolean
	return player:GetAttribute("DF_VIP") == true
end

local function ownedPlotIndex(player: Player): number?
	local plots = Workspace:FindFirstChild("Plots")
	if plots == nil then
		return nil
	end
	for k = 1, AccessGroups.PLOT_COUNT do
		local plot = plots:FindFirstChild("Plot" .. k)
		if plot and plot:GetAttribute("OwnerUserId") == player.UserId then
			return k
		end
	end
	return nil
end

local function normalGroup(player: Player): string
	return AccessGroups.characterGroup(isVip(player), ownedPlotIndex(player))
end

local function setCharacterGroup(character: Instance, group: string)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = group
		end
	end
end

local function isOwner(player: Player): boolean
	return OWNER_IDS[player.UserId] == true
end

local function inviteOpen(): boolean
	return os.clock() < invitedUntil
end

local function distanceToDoor(player: Player): number
	local door = getDoor()
	local character = player.Character
	if door == nil or character == nil then
		return math.huge
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil then
		return math.huge
	end
	return (root.Position - door.Position).Magnitude
end

local function admit(player: Player)
	local character = player.Character
	if character == nil then
		return
	end
	admitted[player] = true
	setCharacterGroup(character, MEMBER_GROUP)
	log.info(string.format("admitted %s (UserId %d)", player.Name, player.UserId))
end

local function restore(player: Player)
	if admitted[player] == nil then
		return
	end
	admitted[player] = nil
	local character = player.Character
	if character then
		setCharacterGroup(character, normalGroup(player))
	end
end

local function hookDoorPrompt(prompt: ProximityPrompt)
	prompt.Triggered:Connect(function(player)
		if not Validate.isPlayer(player) then
			return
		end
		local nowTime = os.clock()
		if lastToast[player] and nowTime - lastToast[player] < 3 then
			return
		end
		lastToast[player] = nowTime
		if isOwner(player) then
			admit(player)
			Remotes.Notify:FireClient(player, "Quiet", "Welcome home! The door is always open for you.")
		elseif inviteOpen() then
			admit(player)
			Remotes.Notify:FireClient(player, "Visitor", string.format("%s invited you in! The door is open for %d more seconds.", HOUSE_NAME, math.ceil(invitedUntil - nowTime)))
		else
			Remotes.Notify:FireClient(player, "Problem", string.format("%s is a private house. Only its owner can let you in.", HOUSE_NAME))
		end
	end)
end

local function hookInvitePrompt(prompt: ProximityPrompt)
	prompt.Triggered:Connect(function(player)
		if not Validate.isPlayer(player) then
			return
		end
		if not isOwner(player) then
			local nowTime = os.clock()
			if lastToast[player] and nowTime - lastToast[player] < 3 then
				return
			end			lastToast[player] = nowTime
			Remotes.Notify:FireClient(player, "Problem", "Only the owner of the house can send invitations.")
			return
		end
		invitedUntil = os.clock() + INVITE_WINDOW
		Remotes.Notify:FireClient(player, "Good", string.format("Invitations sent! Guests can knock and enter for the next %d seconds.", INVITE_WINDOW))
		for _, other in Players:GetPlayers() do
			if other ~= player and other.Character and distanceToDoor(other) < NEAR_RADIUS then
				Remotes.Notify:FireClient(other, "Visitor", string.format("You have been invited into %s! Knock on the door to come in.", HOUSE_NAME))
			end
		end
		log.info("invite window opened by owner")
	end)
end

function GFHouseService.Init(_services)
	-- Register the two collision groups and let members pass the door.
	for _, name in {DOOR_GROUP, MEMBER_GROUP} do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(DOOR_GROUP, MEMBER_GROUP, false)
	-- Door itself blocks everyone else (its group collides with Default / VIP / shop groups as normal).
	local door = getDoor()
	if door then
		door.CollisionGroup = DOOR_GROUP
	end
	log.info("Init")
end

function GFHouseService.Start(_services)
	-- Hook the prompts placed in Studio (tags survive cloning / edits).
	for _, inst in CollectionService:GetTagged(DOOR_PROMPT_TAG) do
		if inst:IsA("ProximityPrompt") then
			hookDoorPrompt(inst)
		end
	end
	for _, inst in CollectionService:GetTagged(INVITE_PROMPT_TAG) do
		if inst:IsA("ProximityPrompt") then
			hookInvitePrompt(inst)
		end
	end
	CollectionService:GetInstanceAddedSignal(DOOR_PROMPT_TAG):Connect(function(inst)
		if inst:IsA("ProximityPrompt") then
			hookDoorPrompt(inst)
		end
	end)
	CollectionService:GetInstanceAddedSignal(INVITE_PROMPT_TAG):Connect(function(inst)
		if inst:IsA("ProximityPrompt") then
		hookInvitePrompt(inst)
		end
	end)

	-- Guests lose access when the invite window closes or they walk away. Owners get it back whenever they come near.
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			task.defer(function()
				-- owners too only while near the house (see the loop below); a fresh character starts in its normal group
				if (isOwner(player) or (admitted[player] and inviteOpen())) and distanceToDoor(player) <= NEAR_RADIUS then
					setCharacterGroup(character, MEMBER_GROUP)
				end
			end)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			task.defer(function()
				-- owners too only while near the house (see the loop below); a fresh character starts in its normal group
				if (isOwner(player) or (admitted[player] and inviteOpen())) and distanceToDoor(player) <= NEAR_RADIUS then
					setCharacterGroup(character, MEMBER_GROUP)
				end
			end)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		admitted[player] = nil
		lastToast[player] = nil
	end)

	-- Restore walk-away guests (and close expired invites) on a light loop.
	task.spawn(function()
		while true do
			task.wait(1)
			if not inviteOpen() then
				invitedUntil = 0
			end
			-- 2026-12-04 fix: owners used to stay in GFMember everywhere, and a part has only one group, so they lost their
			-- shop-owner group and their OWN shop shutter blocked them. Now owners are in GFMember only near the house.
			for _, player in Players:GetPlayers() do
				if isOwner(player) and distanceToDoor(player) <= NEAR_RADIUS then
					-- also when something else (a plot claim, VIP) put them back in their normal group while near
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if admitted[player] == nil or (root and (root :: BasePart).CollisionGroup ~= MEMBER_GROUP) then
						admit(player)
					end
				end
			end
			for player in admitted do
				local allowed = isOwner(player) or inviteOpen()
				if not allowed or distanceToDoor(player) > NEAR_RADIUS or player.Parent == nil then
					restore(player)
				end
			end
		end
	end)

	log.info("Start")
end

return GFHouseService