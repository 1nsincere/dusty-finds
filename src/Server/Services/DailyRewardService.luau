-- DailyRewardService.luau (ServerScriptService.Server.Services.DailyRewardService)
-- Purpose: daily login rewards (RequestClaimDaily). One claim per reward day (Shared.Daily); a missed day resets the
-- streak to Day 1. The client only ASKS: the day, the streak and the reward all come from the saved data and
-- Config.DailyRewards here, so nothing the client sends can change what is paid.
-- Owner: Dev 3 (Sean). Depends on: DataService (GetValue, Set), EconomyService (AddCash, AddXp), ShipmentService (GrantCrate),
-- Shared.Daily, Shared.Config (DailyRewards, Crates), Shared.Remotes (RequestClaimDaily, Notify), Lib.Validate, Lib.Log.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Daily = require(ReplicatedStorage.Shared.Daily)
local DailyRewards = require(ReplicatedStorage.Shared.Config.DailyRewards)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)

local DailyRewardService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("DailyRewardService", DEBUG)

local DataService, EconomyService, ShipmentService = nil, nil, nil

local function notify(player: any, kind: string, text: string)
	if typeof(player) == "Instance" then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

-- Claims today's reward. Returns ok, reason, dayIndex.
-- Reasons: notLoaded, alreadyClaimed, noCrate, and ShipmentService.GrantCrate's (tooManyBoxes, addFailed, unknown).
-- `now` is only passed by tests (Tests/DailyCheck); the live game always uses os.time().
local function prepareClaim(player: Player, now: number?): (boolean, string?, number?)
	local daily = DataService.GetValue(player, "daily")
	local level = DataService.GetValue(player, "level")
	if type(daily) ~= "table" or type(level) ~= "number" then
		return false, "notLoaded", nil
	end
	local canClaim, dayIndex, today = Daily.status(daily, now or os.time(), DailyRewards)
	if not canClaim then
		return false, "alreadyClaimed", dayIndex
	end
	local reward = DailyRewards.Days[dayIndex]

	-- The crate first: it is the only part that can be refused (box limit). If it is, nothing is paid or saved and the
	-- reward stays claimable today. Nothing below yields, so a second request can't slip in between.
	if reward.crate then
		local crateId = Daily.crateFor(reward.crate, level, Crates)
		if crateId == nil then
			return false, "noCrate", dayIndex
		end
		local ok, reason = ShipmentService.GrantCrate(player, crateId)
		if not ok then
			return false, reason, dayIndex
		end
	end
	if reward.cash and reward.cash > 0 then
		if not EconomyService.AddCash(player, reward.cash, "Daily") then return false, "saveFailed", nil end
	end
	if reward.xp and reward.xp > 0 then
		if not EconomyService.AddXp(player, reward.xp) then return false, "saveFailed", nil end
	end
	-- Simbang Gabi gift: Dec 16-24 (UTC), a little extra cash with every claim
	local gabi = DailyRewards.SimbangGabi
	if gabi then
		local d = os.date("!*t", now or os.time())
		local day, from, to = d.month * 100 + d.day, gabi.fromMonth * 100 + gabi.fromDay, gabi.toMonth * 100 + gabi.toDay
		if day >= from and day <= to then
			if not EconomyService.AddCash(player, gabi.cash, "Daily") then return false, "saveFailed", nil end
			DataService.AfterRewardCommit(player, function()
	if typeof(player) == "Instance" then
					Remotes.Notify:FireClient(player, "Info", `🎄 Simbang Gabi gift: +${gabi.cash}! Maligayang Pasko!`)
				end
			end)
		end
	end
	if not DataService.Set(player, "daily", { lastDay = today, streak = dayIndex }) then return false, "saveFailed", nil end
	DataService.AfterRewardCommit(player, function()
		log.info(`{if typeof(player) == "Instance" then player.Name else tostring(player)} claimed Day {dayIndex}`)
	end)
	return true, nil, dayIndex
end

function DailyRewardService.Claim(player: Player, now: number?)
	return DataService.CommitReward(player, function() return prepareClaim(player, now) end)
end

function DailyRewardService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	ShipmentService = services.ShipmentService
	log.info("Init")
end

function DailyRewardService.Start()
	Remotes.RequestClaimDaily.OnServerEvent:Connect(function(player, ...)
		local valid = select("#", ...) == 0
		if not RemoteGuard.allow(player, "RequestClaimDaily", 1, valid) then
			return
		end
		local ok, reason, dayIndex = DailyRewardService.Claim(player)
		if ok then
			local big = DailyRewards.Days[dayIndex].big
			notify(player, "Info", if big then `🎉 Day {dayIndex} reward! You finished the week, see you tomorrow!` else `Day {dayIndex} reward claimed! Come back tomorrow for Day {dayIndex % #DailyRewards.Days + 1}.`)
		elseif reason == "alreadyClaimed" then
			notify(player, "Info", "You already claimed today's reward. Come back tomorrow!")
		elseif reason == "tooManyBoxes" then
			notify(player, "Info", "Your delivery spot is full! Open ALL your boxes, then claim today's crate.")
		elseif reason ~= "notLoaded" then
			notify(player, "Info", "Couldn't claim the reward right now. Please try again.")
			log.warn(player.Name, "claim refused:", tostring(reason))
		end
	end)
	log.info("Start")
end

return DailyRewardService
