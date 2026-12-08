-- ProgressionService.luau (ServerScriptService.Server.Services.ProgressionService)
-- Purpose: Restorer titles and milestone boxes (Config/Titles, Shared/Titles; Sean, team OK 2026-11-29). Decides which title a
-- player wears (their saved pick `titleChoice` if they still own it, else Auto) and shows it to everyone through the Player
-- attributes DF_LevelTitle (text) and DF_LevelTitleId; tells the player when a level unlocks a new title or a milestone box;
-- handles RequestSetTitle and RequestClaimMilestone. A milestone box is a free crate through ShipmentService.GrantCrate, so a
-- full delivery spot must be cleared first (the box waits: `milestonesClaimed` only changes once it is given).
-- Achievement titles (2026-12-05): wearable once Shared/Achievements says so from the saved stats + collection (unlockAttrs).
-- Owner: Dev 3 (Sean). Depends on: DataService, ShipmentService (GrantCrate, MaybeAddTimeCapsule), Shared.Titles, Shared.Achievements,
-- Shared.Config (Titles, Crates), Remotes (RequestSetTitle, RequestClaimMilestone, Notify), Lib.Validate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Titles = require(ReplicatedStorage.Shared.Titles)
local Achievements = require(ReplicatedStorage.Shared.Achievements) -- achievement titles (2026-12-05)
local TitleConfig = require(ReplicatedStorage.Shared.Config.Titles)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)

local ProgressionService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("ProgressionService", DEBUG)

local DataService, ShipmentService = nil, nil
local knownLevel: { [any]: number } = {} -- [player] = the level we last saw (to spot level-ups)

local function notify(player: any, kind: string, text: string)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

-- The attributes that unlock special titles (Config/Titles.Special), read from the Player, plus `achievements` = the achievements
-- unlocked, worked out HERE from the saved stats + collection (never from the client), so an achievement title can't be faked.
local function unlockAttrs(player: any): { [string]: any }
	local attrs = {}
	if typeof(player) == "Instance" then
		for _, def in TitleConfig.Special do
			if def.attribute then -- admin-only titles (Content Creator) have none
				attrs[def.attribute] = player:GetAttribute(def.attribute)
			end
		end
	elseif type(player) == "table" then
		attrs = table.clone(player.attrs or {}) -- tests
	end
	attrs.given = DataService.GetValue(player, "titlesGiven") -- titles an admin gave (saved, so they can't be faked)
	attrs.achievements = Achievements.UnlockedSet({
		stats = DataService.GetValue(player, "stats"),
		collection = DataService.GetValue(player, "collection"),
	})
	return attrs
end

-- The title this player wears right now (their pick if still owned, else Auto).
function ProgressionService.CurrentTitle(player: any): { [string]: any }
	return Titles.Resolve(DataService.GetValue(player, "titleChoice"), DataService.GetValue(player, "level"), unlockAttrs(player))
end

-- Puts the worn title on the Player for everyone to see (FlairController above the head, PlayerListController).
function ProgressionService.Refresh(player: any)
	local def = ProgressionService.CurrentTitle(player)
	if typeof(player) == "Instance" then
		-- DF_Title: a VIP's own title text; a leaderboard title's attribute holds the place (1-5) it shows
		player:SetAttribute("DF_LevelTitle", Titles.Display(def, player:GetAttribute("DF_Title"), if def.board and def.attribute then player:GetAttribute(def.attribute) else nil))
		player:SetAttribute("DF_LevelTitleId", def.id)
	end
end

-- Pick the title to wear: a title id the player owns, or "" for Auto. Returns ok, reason (bad, unknown, locked, noData).
function ProgressionService.SetTitle(player: any, titleId: any): (boolean, string?)
	if type(titleId) ~= "string" or #titleId > 40 then
		return false, "bad"
	end
	if titleId ~= "" then
		local def = Titles.Find(titleId)
		if def == nil then
			return false, "unknown"
		end
		if not Titles.Owns(def, DataService.GetValue(player, "level"), unlockAttrs(player)) then
			return false, "locked"
		end
	end
	if not DataService.Set(player, "titleChoice", titleId) then
		return false, "noData"
	end
	ProgressionService.Refresh(player)
	return true, nil
end

-- Take the milestone box of `level`: a milestone, reached, not taken yet. The crate goes through GrantCrate (the delivery
-- spot must have room); level 50's box also holds a Time Capsule. Returns ok, reason (bad, notReached, claimed, tooManyBoxes...).
function ProgressionService.ClaimMilestone(player: any, level: any): (boolean, string?)
	if not Validate.isInteger(level, 1, 1000) then
		return false, "bad"
	end
	local milestone = TitleConfig.Milestones[level]
	if milestone == nil or Crates[milestone.crate] == nil then
		return false, "bad"
	end
	local playerLevel = DataService.GetValue(player, "level")
	if type(playerLevel) ~= "number" or playerLevel < level then
		return false, "notReached"
	end
	local key = tostring(level)
	if DataService.GetValue(player, "milestonesClaimed." .. key) then
		return false, "claimed"
	end
	-- marked BEFORE granting (no yield in between), undone if the crate can't be given: two requests can't both get it
	if not DataService.Set(player, "milestonesClaimed." .. key, true) then
		return false, "noData"
	end
	local ok, reason, uids = ShipmentService.GrantCrate(player, milestone.crate)
	if not ok then
		DataService.Set(player, "milestonesClaimed." .. key, nil)
		return false, reason
	end
	if milestone.capsule and uids then
		-- force the capsule's chance roll (like the Golden Box), the bonus items themselves roll normally
		local real = Random.new()
		local first = true
		local forced = {
			NextNumber = function(_, a: number?, b: number?)
				if first then
					first = false
					return 0
				end
				return if a and b then real:NextNumber(a, b) else real:NextNumber()
			end,
			NextInteger = function(_, a: number, b: number)
				return real:NextInteger(a, b)
			end,
		}
		local okCapsule, err = pcall(ShipmentService.MaybeAddTimeCapsule, player, milestone.crate, uids, forced)
		if not okCapsule then
			log.warn("milestone capsule failed:", tostring(err))
		end
	end
	log.info(`{player.Name} claimed the level {level} milestone box ({milestone.crate})`)
	return true, nil
end

-- A level went up (one or more levels): toasts for every title and milestone box it unlocked.
local function onLevel(player: Player)
	local level = DataService.GetValue(player, "level")
	if type(level) ~= "number" then
		return
	end
	local before = knownLevel[player]
	knownLevel[player] = level
	ProgressionService.Refresh(player)
	if before == nil or level <= before then
		return -- first look (joining) or no change: no toasts
	end
	for l = before + 1, level do
		local newTitle = Titles.NewAt(l)
		if newTitle then
			notify(player, "LevelUp", `🏅 New title: {newTitle.text}! Wear it from the Titles menu.`)
		end
		if TitleConfig.Milestones[l] then
			local crate = Crates[TitleConfig.Milestones[l].crate]
			notify(player, "Delivery", `🎁 Level {l} milestone box ({crate and crate.name or "crate"}) is waiting: claim it in Titles!`)
		end
	end
end

function ProgressionService.Init(services)
	DataService = services.DataService
	ShipmentService = services.ShipmentService
	log.info("Init")
end

function ProgressionService.Start()
	DataService.OnPlayerLoaded(function(player)
		onLevel(player) -- remembers the level and puts the title on
		player:GetAttributeChangedSignal("DF_Level"):Connect(function()
			onLevel(player)
		end)
		for _, def in TitleConfig.Special do
			if def.attribute then
				player:GetAttributeChangedSignal(def.attribute):Connect(function()
					ProgressionService.Refresh(player)
				end)
			end
		end
		player:GetAttributeChangedSignal("DF_Title"):Connect(function() -- a VIP changed their own title text
			ProgressionService.Refresh(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		knownLevel[player] = nil
	end)

	Remotes.RequestSetTitle.OnServerEvent:Connect(function(player, titleId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(titleId, 40) and (titleId == "" or Titles.Find(titleId) ~= nil)
		if not RemoteGuard.allow(player, "RequestSetTitle", 3, valid) then
			return
		end
		local ok, reason = ProgressionService.SetTitle(player, titleId)
		if not ok and reason == "locked" then
			notify(player, "Info", "You haven't unlocked that title yet.")
		end
	end)

	Remotes.RequestClaimMilestone.OnServerEvent:Connect(function(player, level, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(level, 1, 1000) and TitleConfig.Milestones[level] ~= nil
		if not RemoteGuard.allow(player, "RequestClaimMilestone", 2, valid) then
			return
		end
		local ok, reason = ProgressionService.ClaimMilestone(player, level)
		if not ok and reason == "tooManyBoxes" then
			notify(player, "Info", "📦 Your delivery spot is full! Open ALL your boxes first, then claim your milestone box.")
		elseif not ok and reason == "notReached" then
			notify(player, "Info", "You haven't reached that level yet.")
		end
	end)
	log.info("Start")
end

return ProgressionService
