-- PlaytimeService.luau (ServerScriptService.Server.Services.PlaytimeService)
-- Purpose: playtime rewards (Sean 2026-12-08, Ace OK). Counts the seconds each player is in the game TODAY (saved in
-- `playtime`, so rejoining keeps them; a new UTC day starts again at 0) and pays the Config.Playtime ladder when the
-- player claims a reward they reached (RequestClaimPlaytimeReward). The client never sends time: only the index it asks for.
-- The client sees its seconds through the Player attribute DF_PlaytimeSeconds (+ DF_PlaytimeDay), updated every few seconds.
-- Owner: Dev 3 (Sean). Depends on: DataService (GetValue, Set, CommitReward, AfterRewardCommit, IsLoaded, OnPlayerLoaded,
-- OnPlayerReleasing), EconomyService (AddCash, GetLevel), ShipmentService (GrantCrate), PotionService (Give),
-- Shared.PlaytimeRules, Shared.Daily (crateFor), Config (Playtime, Potions, Crates), Shared.Remotes, Lib.RemoteGuard, Lib.Log.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local PlaytimeRules = require(ReplicatedStorage.Shared.PlaytimeRules)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Playtime = require(ReplicatedStorage.Shared.Config.Playtime)
local Potions = require(ReplicatedStorage.Shared.Config.Potions)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)

local PlaytimeService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("PlaytimeService", DEBUG)

local DataService, EconomyService, ShipmentService, PotionService = nil, nil, nil, nil
-- [player] = { day, seconds } while they're in the game (memory is the live count; the save is written every few seconds)
local live: { [any]: { day: number, seconds: number } } = {}

local function isPlayer(player: any): boolean
	return typeof(player) == "Instance" and player:IsA("Player")
end

local function notify(player: any, kind: string, text: string)
	if isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

local function nameOf(player: any): string
	return if typeof(player) == "Instance" then player.Name else tostring(player)
end

-- The live count for today, loaded from the save the first time (or after the day changed: then today starts at 0).
local function today(player: any, now: number): { day: number, seconds: number }?
	local day = PlaytimeRules.dayNumber(now, Playtime.DaySeconds)
	local mine = live[player]
	if mine and mine.day == day then
		return mine
	end
	local saved = DataService.GetValue(player, "playtime")
	if type(saved) ~= "table" then
		return nil
	end
	local d, seconds = PlaytimeRules.today(if mine then nil else saved, now, Playtime)
	if saved.day ~= d or mine ~= nil then
		-- a new day (at join, or the clock passed 00:00 UTC while playing): the ladder starts again
		DataService.Set(player, "playtime", { day = d, seconds = 0, claimed = {} })
		seconds = 0
	end
	mine = { day = d, seconds = seconds }
	live[player] = mine
	return mine
end

local function publish(player: any, mine: { day: number, seconds: number })
	if typeof(player) == "Instance" then
		player:SetAttribute("DF_PlaytimeSeconds", math.floor(mine.seconds))
		player:SetAttribute("DF_PlaytimeDay", mine.day)
	end
end

local function save(player: any)
	local mine = live[player]
	if mine then
		DataService.Set(player, "playtime.seconds", math.floor(mine.seconds))
	end
end

-- Seconds played today (0 if not loaded).
function PlaytimeService.Seconds(player: any, now: number?): number
	local mine = today(player, now or os.time())
	return if mine then math.floor(mine.seconds) else 0
end

-- Adds played time (the tick loop; DevTools and tests). Returns the new seconds today.
function PlaytimeService.AddSeconds(player: any, seconds: number, now: number?): number
	local mine = today(player, now or os.time())
	if mine == nil or type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 then
		return if mine then math.floor(mine.seconds) else 0
	end
	mine.seconds = math.min(mine.seconds + seconds, Playtime.DaySeconds)
	return math.floor(mine.seconds)
end

-- Words for a reward, for the toast ("$1,050", "⚡ XP Potion", "Flea Market Crate").
local function rewardText(reward: { [string]: any }, level: number, crateId: string?): string
	local parts = {}
	local cash = PlaytimeRules.cashFor(reward, level)
	if cash > 0 then
		table.insert(parts, `${cash}`)
	end
	if crateId and Crates[crateId] then
		table.insert(parts, Crates[crateId].name or crateId)
	end
	local potion = reward.potion and Potions.Kinds[reward.potion]
	if potion then
		table.insert(parts, `{potion.icon} {potion.name}`)
	end
	return table.concat(parts, " + ")
end

-- Claims reward `index`. Returns ok, reason, text. Reasons: badIndex, notLoaded, notYet, alreadyClaimed, noCrate, bagFull,
-- saveFailed, and ShipmentService.GrantCrate's (tooManyBoxes, addFailed, unknown). `now` is only passed by tests.
local function prepareClaim(player: any, index: any, now: number): (boolean, string?, string?)
	local mine = today(player, now)
	local level = EconomyService.GetLevel(player)
	local claimed = DataService.GetValue(player, "playtime.claimed")
	if mine == nil or type(level) ~= "number" or type(claimed) ~= "table" then
		return false, "notLoaded", nil
	end
	local ok, reason = PlaytimeRules.canClaim(index, mine.seconds, claimed, Playtime)
	if not ok then
		return false, reason, nil
	end
	local reward = Playtime.Rewards[index]

	-- The crate first, then the potion: the only parts that can be refused (box pile full, potion bag full). If one is,
	-- nothing is paid or saved (CommitReward drops the draft) and the reward stays claimable.
	local crateId = nil
	if reward.crate then
		crateId = Daily.crateFor(reward.crate, level, Crates)
		if crateId == nil then
			return false, "noCrate", nil
		end
		local granted, why = ShipmentService.GrantCrate(player, crateId)
		if not granted then
			return false, why, nil
		end
	end
	if reward.potion then
		local given, why = PotionService.Give(player, reward.potion, 1)
		if not given then
			return false, why, nil
		end
	end
	local cash = PlaytimeRules.cashFor(reward, level)
	if cash > 0 and not EconomyService.AddCash(player, cash, "Playtime") then
		return false, "saveFailed", nil
	end
	if not DataService.Set(player, "playtime.claimed." .. tostring(index), true) then
		return false, "saveFailed", nil
	end
	DataService.Set(player, "playtime.seconds", math.floor(mine.seconds))
	local text = rewardText(reward, level, crateId)
	DataService.AfterRewardCommit(player, function()
		log.info(`{nameOf(player)} claimed playtime reward {index} ({text})`)
	end)
	return true, nil, text
end

function PlaytimeService.Claim(player: any, index: any, now: number?): (boolean, string?, string?)
	local t = now or os.time()
	return DataService.CommitReward(player, function()
		return prepareClaim(player, index, t)
	end)
end

-- Forget a player (after saving). Also used by tests.
function PlaytimeService.Unload(player: any)
	save(player)
	live[player] = nil
end

function PlaytimeService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	ShipmentService = services.ShipmentService
	PotionService = services.PotionService
	log.info("Init")
end

function PlaytimeService.Start()
	DataService.OnPlayerLoaded(function(player)
		local mine = today(player, os.time())
		if mine then
			publish(player, mine)
		end
	end)
	DataService.OnPlayerReleasing(function(player)
		PlaytimeService.Unload(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		live[player] = nil -- normally already gone (OnPlayerReleasing)
	end)

	Remotes.RequestClaimPlaytimeReward.OnServerEvent:Connect(function(player, index, ...)
		local valid = select("#", ...) == 0 and type(index) == "number" and index == index and index % 1 == 0
			and index >= 1 and index <= #Playtime.Rewards
		if not RemoteGuard.allow(player, "RequestClaimPlaytimeReward", 3, valid) then
			return
		end
		local ok, reason, text = PlaytimeService.Claim(player, index)
		if ok then
			notify(player, "Good", `⏰ Playtime reward: {text}!`)
		elseif reason == "notYet" then
			notify(player, "Info", "Keep playing: that reward isn't ready yet.")
		elseif reason == "alreadyClaimed" then
			notify(player, "Info", "You already took that reward today.")
		elseif reason == "tooManyBoxes" then
			notify(player, "Info", "Your delivery spot is full! Open ALL your boxes, then claim this crate.")
		elseif reason == "bagFull" then
			notify(player, "Info", `Your potion bag is full ({Potions.MaxHeld}). Drink one, then claim it.`)
		elseif reason ~= "notLoaded" then
			notify(player, "Info", "Couldn't claim the reward right now. Please try again.")
			log.warn(player.Name, "playtime claim refused:", tostring(reason))
		end
	end)

	-- the clock: every second add the real time that passed to each loaded player; tell the client every few seconds and save
	-- every half minute
	task.spawn(function()
		local last = os.clock()
		local sinceAttr, sinceSave = 0, 0
		while true do
			task.wait(1)
			local nowClock = os.clock()
			local dt = math.clamp(nowClock - last, 0, 10)
			last = nowClock
			sinceAttr += dt
			sinceSave += dt
			local t = os.time()
			for _, player in Players:GetPlayers() do
				if DataService.IsLoaded(player) then
					PlaytimeService.AddSeconds(player, dt, t)
				end
			end
			if sinceAttr >= Playtime.AttributeEverySeconds then
				sinceAttr = 0
				for player, mine in live do
					if typeof(player) == "Instance" and player.Parent ~= nil then
						publish(player, mine)
					end
				end
			end
			if sinceSave >= Playtime.SaveEverySeconds then
				sinceSave = 0
				for player in live do
					if typeof(player) == "Instance" and player.Parent ~= nil then
						save(player)
					end
				end
			end
		end
	end)
	log.info("Start")
end

return PlaytimeService
