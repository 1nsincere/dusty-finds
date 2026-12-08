-- GroupRewardService.luau (ServerScriptService.Server.Services.GroupRewardService)
-- Purpose: the community group reward (RequestClaimGroupReward): once per account, a player who is in the group gets
-- Config.GroupReward's cash, Insider Crates and the Emerald Vault skin set (2026-12-09; players who claimed the old gift
-- get the difference once: ClaimKind "topUp", saved flag groupVaultGift). Also publishes the "Vault Insider" title and the
-- +10% sale perk (player attribute DF_Insider, read by InventoryService) for group members, checked when they join. Membership is always checked HERE with Roblox, never trusted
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
local TitleConfig = require(ReplicatedStorage.Shared.Config.Titles)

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

-- What a claim would give right now: "full" (never claimed), "topUp" (claimed the old gift before the Emerald Vault one,
-- 2026-12-09), nil = already has it all. Returns nil, "notLoaded" while the profile isn't there.
function GroupRewardService.ClaimKind(player: any): (string?, string?)
	local claimed, vault = DataService.GetValue(player, "groupRewardClaimed"), DataService.GetValue(player, "groupVaultGift")
	if type(claimed) ~= "boolean" or type(vault) ~= "boolean" then
		return nil, "notLoaded"
	end
	if vault then
		return nil, "alreadyClaimed"
	end
	return if claimed then "topUp" else "full", nil
end

-- Claims the group reward (or the Emerald Vault top-up). Returns ok, reason, kind ("full" / "topUp").
-- Reasons: notLoaded, busy, alreadyClaimed, notMember, noCrate, and ShipmentService.GrantCrate's (tooManyBoxes, addFailed).
function GroupRewardService.Claim(player: any): (boolean, string?, string?)
	if busy[player] then
		return false, "busy"
	end
	local kind, why = GroupRewardService.ClaimKind(player)
	if kind == nil then
		return false, why
	end
	busy[player] = true
	local isMember = GroupRewardService._checkMember(player) -- yields
	busy[player] = nil
	-- the profile may have been released (or claimed elsewhere) while we waited: check again
	if GroupRewardService.ClaimKind(player) ~= kind then
		return false, "notLoaded"
	end
	if not isMember then
		return false, "notMember"
	end
	return DataService.CommitReward(player, function()
		if GroupRewardService.ClaimKind(player) ~= kind then return false, "notLoaded" end
		local level = DataService.GetValue(player, "level")
		local crateId = Daily.crateFor(GroupReward.Crate, if type(level) == "number" then level else 1, Crates)
		if crateId == nil then
			return false, "noCrate"
		end
		-- the crates first: the only part that can be refused (box limit); then nothing is given (the whole draft is
		-- dropped) and it stays claimable
		for _ = 1, GroupReward.CrateCount or 1 do
			local ok, reason = ShipmentService.GrantCrate(player, crateId)
			if not ok then
				return false, reason
			end
		end
		local cash = if kind == "topUp" then GroupReward.TopUpCash else GroupReward.Cash
		if not EconomyService.AddCash(player, cash, "Group") then return false, "saveFailed" end
		for _, skinId in GroupReward.SkinIds do
			if not SkinService.Grant(player, skinId) then return false, "saveFailed" end
		end
		if not DataService.Set(player, "groupRewardClaimed", true) then return false, "saveFailed" end
		if not DataService.Set(player, "groupVaultGift", true) then return false, "saveFailed" end
		DataService.AfterRewardCommit(player, function()
			setInsider(player, true)
			log.info(`{if typeof(player) == "Instance" then player.Name else tostring(player)} claimed the group reward ({kind})`)
		end)
		return true, nil, kind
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
			-- the Founder title (DF_Founder). Sean 2026-12-08: ONE account only (Config/Titles.FounderUserId), whatever anyone's
			-- group role is (it used to be any group role starting with "Founder"). Server-side UserId check, never trusted from the client.
			do
				local founder = player.UserId == TitleConfig.FounderUserId
				if player.Parent and founder then
					player:SetAttribute("DF_Founder", true)
					log.info(player.Name, "wears the Founder title (Titles.FounderUserId)")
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
		local ok, reason, kind = GroupRewardService.Claim(player)
		if ok then
			local cash = if kind == "topUp" then GroupReward.TopUpCash else GroupReward.Cash
			notify(player, "Good", `{GroupReward.TitleIcon} Welcome, {GroupReward.Title}! +${cash}, {GroupReward.CrateCount} Insider Crates and the {GroupReward.SetName} skin set. Every sale now pays +{math.floor(GroupReward.SaleBonus * 100 + 0.5)}%!`)
		elseif reason == "alreadyClaimed" then
			notify(player, "Info", "You already got the group reward. Thanks for being an Insider!")
		elseif reason == "notMember" then
			notify(player, "Info", "Join the group first! If you just joined, leave and rejoin the game, then claim.")
		elseif reason == "tooManyBoxes" then
			notify(player, "Info", `Your delivery spot needs room for {GroupReward.CrateCount} crates! Open ALL your boxes, then claim the group reward.`)
		elseif reason ~= "busy" and reason ~= "notLoaded" then
			notify(player, "Info", "Couldn't claim the reward right now. Please try again.")
			log.warn(player.Name, "group claim refused:", tostring(reason))
		end
	end)
	log.info("Start")
end

return GroupRewardService
