-- GroupRewardService.luau (ServerScriptService.Server.Services.GroupRewardService)
-- Purpose: the community group reward (RequestClaimGroupReward): once per account, a player who is in the group gets
-- Config.GroupReward's cash, crate and pedestal skin. Also publishes the "Shop Insider" title (player attribute
-- DF_Insider) for group members, checked when they join. Membership is always checked HERE with Roblox, never trusted
-- from the client.
-- Owner: Dev 3 (Sean). Depends on: DataService (GetValue, Set, OnPlayerLoaded), EconomyService (AddCash),
-- ShipmentService (GrantCrate), SkinService (Grant), Shared.Daily (crateFor), Shared.Config (GroupReward, Crates),
-- Shared.Remotes (RequestClaimGroupReward, Notify), Lib.Validate, Lib.Log.
-- Roblox caches group membership per server (docs: Player:IsInGroupAsync). The join check uses IsInGroupAsync and the claim
-- uses GroupService:GetRolesInGroupAsync, so a player who joins the group mid-game usually gets a fresh answer when
-- claiming; if Roblox still says "not a member", the message tells them to rejoin the game.

local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Daily = require(ReplicatedStorage.Shared.Daily)
local GroupReward = require(ReplicatedStorage.Shared.Config.GroupReward)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Alas = require(ReplicatedStorage.Shared.Config.Alas)

local GroupRewardService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("GroupRewardService", DEBUG)

local DataService, EconomyService, ShipmentService, SkinService = nil, nil, nil, nil
local busy: { [any]: boolean } = {} -- a claim waits on Roblox: stops a second claim starting meanwhile

-- Tests replace this (no real Roblox calls). Returns isMember (false when Roblox can't be reached).
local function checkMember(player: any): boolean
	local ok, result = pcall(function()
		return GroupService:GetRolesInGroupAsync(player.UserId, GroupReward.GroupId)
	end)
	return ok and type(result) == "table" and result.IsMember == true
end
GroupRewardService._checkMember = checkMember

local function notify(player: any, kind: string, text: string)
	if typeof(player) == "Instance" then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

local function setInsider(player: any, on: boolean)
	if typeof(player) == "Instance" then
		player:SetAttribute("DF_Insider", on)
	end
end

-- Claims the group reward. Returns ok, reason.
-- Reasons: notLoaded, busy, alreadyClaimed, notMember, noCrate, and ShipmentService.GrantCrate's (tooManyBoxes, addFailed).
function GroupRewardService.Claim(player: any): (boolean, string?)
	if busy[player] then
		return false, "busy"
	end
	if DataService.GetValue(player, "groupRewardClaimed") ~= false then
		return false, if DataService.GetValue(player, "groupRewardClaimed") == true then "alreadyClaimed" else "notLoaded"
	end
	busy[player] = true
	local isMember = GroupRewardService._checkMember(player) -- yields
	busy[player] = nil
	-- the profile may have been released (or claimed elsewhere) while we waited: check again
	if DataService.GetValue(player, "groupRewardClaimed") ~= false then
		return false, "notLoaded"
	end
	if not isMember then
		return false, "notMember"
	end
	return DataService.CommitReward(player, function()
		if DataService.GetValue(player, "groupRewardClaimed") ~= false then return false, "notLoaded" end
		local level = DataService.GetValue(player, "level")
		local crateId = Daily.crateFor(GroupReward.Crate, if type(level) == "number" then level else 1, Crates)
		if crateId == nil then
			return false, "noCrate"
		end
		-- the crate first: the only part that can be refused (box limit); then nothing is given and it stays claimable
		local ok, reason = ShipmentService.GrantCrate(player, crateId)
		if not ok then
			return false, reason
		end
		if not EconomyService.AddCash(player, GroupReward.Cash, "Group") then return false, "saveFailed" end
		if not SkinService.Grant(player, GroupReward.SkinId) then return false, "saveFailed" end
		if not DataService.Set(player, "groupRewardClaimed", true) then return false, "saveFailed" end
		DataService.AfterRewardCommit(player, function()
			setInsider(player, true)
			log.info(`{if typeof(player) == "Instance" then player.Name else tostring(player)} claimed the group reward`)
		end)
		return true, nil
	end)
end

function GroupRewardService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	ShipmentService = services.ShipmentService
	SkinService = services.SkinService
	log.info("Init")
end

function GroupRewardService.Start()
	-- the title: members get DF_Insider when their profile loads (FlairController shows it, PlayerListController badges it)
	DataService.OnPlayerLoaded(function(player)
		-- the ALAS logo (Ace 2026-12-08): only the players in THIS server right now see it; later joiners do not
		if player.UserId == Alas.UserId then
			task.delay(Alas.DelaySeconds, function()
				if player.Parent then
					Remotes.AlasArrived:FireAllClients({ userId = player.UserId })
				end
			end)
		end
		task.spawn(function()
			local ok, isMember = pcall(function()
				return player:IsInGroupAsync(GroupReward.GroupId)
			end)
			if player.Parent then
				setInsider(player, ok and isMember == true)
			end
			-- the Founder title (Sean 2026-11-29): a group role whose name starts with "Founder" unlocks it (DF_Founder).
			-- Checked here with Roblox like Insider, never trusted from the client.
			if ok and isMember == true then
				local okRole, role = pcall(function()
					return player:GetRoleInGroupAsync(GroupReward.GroupId)
				end)
				if not okRole then
					okRole, role = pcall(function()
						return player:GetRoleInGroup(GroupReward.GroupId)
					end)
				end
				local founder = okRole and type(role) == "string" and string.sub(string.lower(role), 1, 7) == "founder"
				if player.Parent and founder then
					player:SetAttribute("DF_Founder", true)
					log.info(player.Name, "wears the Founder title (group role", role .. ")")
					-- the grand welcome for everyone on the server (FounderArrivalController); a moment later so the joining
					-- founder's own screen has loaded too
					task.delay(4, function()
						if player.Parent and player.UserId ~= Alas.UserId then -- Ace gets the ALAS logo instead
							Remotes.FounderArrived:FireAllClients({ userId = player.UserId, name = player.DisplayName })
						end
					end)
				end
			end
		end)
	end)

	Remotes.RequestClaimGroupReward.OnServerEvent:Connect(function(player, ...)
		local valid = select("#", ...) == 0
		if not RemoteGuard.allow(player, "RequestClaimGroupReward", 1, valid) then
			return
		end
		local ok, reason = GroupRewardService.Claim(player)
		if ok then
			notify(player, "Info", `🏷️ Welcome, {GroupReward.Title}! Your reward is in: cash, a crate and a pedestal skin.`)
		elseif reason == "alreadyClaimed" then
			notify(player, "Info", "You already got the group reward. Thanks for being an Insider!")
		elseif reason == "notMember" then
			notify(player, "Info", "Join the group first! If you just joined, leave and rejoin the game, then claim.")
		elseif reason == "tooManyBoxes" then
			notify(player, "Info", "Your delivery spot is full! Open ALL your boxes, then claim the group reward.")
		elseif reason ~= "busy" and reason ~= "notLoaded" then
			notify(player, "Info", "Couldn't claim the reward right now. Please try again.")
			log.warn(player.Name, "group claim refused:", tostring(reason))
		end
	end)
	log.info("Start")
end

return GroupRewardService
